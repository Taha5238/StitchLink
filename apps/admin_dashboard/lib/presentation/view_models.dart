/// Dependency injection and view models.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:stitchlink_core/stitchlink_core.dart';

import '../core/config.dart';
import '../data/repositories_impl.dart';
import '../domain/admin_api.dart';
import '../domain/entities.dart';
import '../domain/repositories.dart';

part 'view_models.freezed.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => const SecureTokenStore('stitchlink.admin.refresh'));
final apiBaseUrlProvider = Provider<String>((ref) => AppConfig.apiBaseUrl);
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(baseUrl: ref.watch(apiBaseUrlProvider), store: ref.watch(tokenStoreProvider)),
);
final authRepositoryProvider = Provider<AuthRepository>((ref) => ApiAuthRepository(ref.watch(apiClientProvider)));
final adminRepositoryProvider = Provider<AdminRepository>((ref) => ApiAdminRepository(ref.watch(apiClientProvider)));

// ---------------------------------------------------------------- session

@freezed
sealed class SessionState with _$SessionState {
  const factory SessionState.restoring() = Restoring;
  const factory SessionState.signedOut({String? notice, String? error, @Default(false) bool busy}) = SignedOut;
  const factory SessionState.awaitingCode({
    required String challenge,
    required String method,
    required bool remember,
    String? error,
    @Default(false) bool busy,
  }) = AwaitingCode;
  const factory SessionState.signedIn(SessionUser user) = SignedIn;
}

class SessionViewModel extends Notifier<SessionState> {
  AuthRepository get _auth => ref.read(authRepositoryProvider);

  @override
  SessionState build() {
    ref.watch(apiClientProvider).onSessionExpired = () =>
        state = const SessionState.signedOut(notice: 'Your session has expired. Please sign in again.');
    Future.microtask(_restore);
    return const SessionState.restoring();
  }

  Future<void> _restore() async {
    try {
      final user = await _auth.restore();
      if (state is Restoring) {
        state = user == null ? const SessionState.signedOut() : SessionState.signedIn(user);
      }
    } catch (_) {
      if (state is Restoring) state = const SessionState.signedOut();
    }
  }

  Future<void> signIn(String email, String password, {required bool remember}) async {
    state = const SessionState.signedOut(busy: true);
    try {
      final outcome = await _auth.login(email.trim(), password, remember: remember);
      state = switch (outcome) {
        SignedInOutcome(:final user) => SessionState.signedIn(user),
        NeedsCodeOutcome(:final challenge, :final method) => SessionState.awaitingCode(
          challenge: challenge,
          method: method,
          remember: remember,
        ),
      };
    } on ApiException catch (e) {
      state = SessionState.signedOut(error: e.fullMessage);
    }
  }

  Future<void> signInWithFirebasePhone(
    String idToken, {
    String? adminEmail,
    String? adminPassword,
    bool remember = true,
  }) async {
    state = const SessionState.signedOut(busy: true);
    try {
      final user = await _auth.firebasePhoneLogin(
        idToken,
        adminEmail: adminEmail,
        adminPassword: adminPassword,
        remember: remember,
      );
      state = SessionState.signedIn(user);
    } on ApiException catch (e) {
      state = SessionState.signedOut(error: e.fullMessage);
    } catch (e) {
      state = SessionState.signedOut(error: e.toString());
    }
  }

  Future<void> verifyPhoneFirebase(String idToken) async {
    await _auth.verifyPhoneFirebase(idToken);
    await reload();
  }

  Future<void> submitCode(String code) async {
    final current = state;
    if (current is! AwaitingCode) return;
    state = current.copyWith(busy: true, error: null);
    try {
      final user = await _auth.completeTwoFactor(current.challenge, code.trim(), remember: current.remember);
      state = SessionState.signedIn(user);
    } on ApiException catch (e) {
      state = current.copyWith(busy: false, error: e.message);
    }
  }

  void backToLogin() => state = const SessionState.signedOut();

  Future<void> reload() async {
    if (state is SignedIn) state = SessionState.signedIn(await _auth.currentUser());
  }

  Future<void> signOut({bool everywhere = false}) async {
    try {
      await _auth.logout(everywhere: everywhere);
    } on ApiException {
      // The local session is cleared regardless.
    }
    state = const SessionState.signedOut();
  }
}

final sessionProvider = NotifierProvider<SessionViewModel, SessionState>(SessionViewModel.new);

final currentUserProvider = Provider<SessionUser?>((ref) {
  final state = ref.watch(sessionProvider);
  return state is SignedIn ? state.user : null;
});

// ---------------------------------------------------------------- reads

/// Bumped after every successful command so visible data reloads.
class DataVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final dataVersionProvider = NotifierProvider<DataVersion, int>(DataVersion.new);

final queryProvider = FutureProvider.autoDispose.family<Object?, Query>((ref, query) {
  ref.watch(dataVersionProvider);
  return ref.watch(adminRepositoryProvider).read(query);
});

final pageProvider = FutureProvider.autoDispose.family<PageResult, Query>((ref, query) {
  ref.watch(dataVersionProvider);
  return ref.watch(adminRepositoryProvider).page(query);
});

// ---------------------------------------------------------------- realtime

final socketOpenerProvider = Provider<SocketOpener>((ref) => WebSocketRealtimeSocket.new);

/// Open while someone is signed in; any server event reloads the visible data.
final realtimeProvider = Provider.autoDispose<RealtimeClient?>((ref) {
  if (ref.watch(currentUserProvider.select((user) => user?.id)) == null) return null;
  Timer? debounce;
  final client = RealtimeClient(
    url: RealtimeClient.socketUrl(ref.watch(apiBaseUrlProvider)),
    token: ref.watch(apiClientProvider).currentAccessToken,
    open: ref.watch(socketOpenerProvider),
    // Rider positions arrive often, so bursts are folded into one reload.
    onEvent: (_) => debounce ??= Timer(const Duration(seconds: 1), () {
      debounce = null;
      ref.read(dataVersionProvider.notifier).bump();
    }),
  );
  ref.onDispose(() {
    debounce?.cancel();
    client.dispose();
  });
  unawaited(client.start());
  return client;
});

// ---------------------------------------------------------------- list state

@freezed
abstract class ListState with _$ListState {
  const factory ListState({
    @Default(1) int page,
    @Default('') String search,
    String? sort,
    @Default(0) int tab,
    @Default(<String, String>{}) Map<String, String> filters,
  }) = _ListState;
}

/// Search, tab, filter, sort and page of one list screen.
class ListViewModel extends Notifier<ListState> {
  ListViewModel(this.id);

  final String id;

  @override
  ListState build() => const ListState();

  void search(String value) => state = state.copyWith(search: value.trim(), page: 1);
  void selectTab(int index) => state = state.copyWith(tab: index, page: 1);
  void goTo(int page) => state = state.copyWith(page: page);

  /// First press sorts ascending, the second descending.
  void sortBy(String field) => state = state.copyWith(sort: state.sort == field ? '-$field' : field, page: 1);

  void filter(String key, String? value) {
    final filters = {...state.filters};
    value == null || value.isEmpty ? filters.remove(key) : filters[key] = value;
    state = state.copyWith(filters: filters, page: 1);
  }
}

final listProvider = NotifierProvider.autoDispose.family<ListViewModel, ListState, String>(ListViewModel.new);

// ---------------------------------------------------------------- actions

@freezed
sealed class ActionResult with _$ActionResult {
  const factory ActionResult.success(Object? data) = ActionSuccess;
  const factory ActionResult.failure(String message) = ActionFailure;
}

/// Runs commands, downloads and uploads, turning errors into messages the view can show.
class ActionViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  Future<ActionResult> run(Command command, {bool refresh = true}) => _guard(() async {
    final data = await ref.read(adminRepositoryProvider).execute(command);
    if (refresh) ref.read(dataVersionProvider.notifier).bump();
    return data;
  });

  Future<ActionResult> export(Query query, String filename) => _guard(() async {
    final bytes = await ref.read(adminRepositoryProvider).download(query);
    await saveFile(bytes, filename);
    return null;
  });

  Future<ActionResult> upload(String purpose, Uint8List bytes, String filename) =>
      _guard(() => ref.read(adminRepositoryProvider).upload(purpose, bytes, filename));

  Future<ActionResult> signedUrl(String fileId) => _guard(() async {
    final data = await ref.read(adminRepositoryProvider).read(Queries.fileUrl(fileId));
    return (data as Map)['url'];
  });

  Future<ActionResult> _guard(Future<Object?> Function() work) async {
    state = true;
    try {
      return ActionResult.success(await work());
    } on ApiException catch (e) {
      return ActionResult.failure(e.fullMessage);
    } on UnsupportedError catch (e) {
      return ActionResult.failure(e.message ?? 'Not supported on this device.');
    } finally {
      state = false;
    }
  }
}

final actionProvider = NotifierProvider<ActionViewModel, bool>(ActionViewModel.new);
