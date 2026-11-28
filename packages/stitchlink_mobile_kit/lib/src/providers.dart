import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_core/stitchlink_core.dart';

import 'data.dart';

/// Override both in `main` with the app's own values.
final apiBaseUrlProvider = Provider<String>((ref) => 'http://10.0.2.2:8000/api/v1');
final tokenStoreProvider = Provider<TokenStore>((ref) => const SecureTokenStore('stitchlink.refresh'));

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(baseUrl: ref.watch(apiBaseUrlProvider), store: ref.watch(tokenStoreProvider)),
);
final dataRepositoryProvider = Provider<DataRepository>((ref) => ApiDataRepository(ref.watch(apiClientProvider)));

/// Bumped after every successful command so visible data reloads.
class DataVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final dataVersionProvider = NotifierProvider<DataVersion, int>(DataVersion.new);

final queryProvider = FutureProvider.autoDispose.family<Object?, Query>((ref, query) {
  ref.watch(dataVersionProvider);
  return ref.watch(dataRepositoryProvider).read(query);
});

/// A list that grows page by page.
class PagedViewModel extends AsyncNotifier<PageResult> {
  PagedViewModel(this.query);

  final Query query;
  bool _loadingMore = false;

  @override
  Future<PageResult> build() {
    ref.watch(dataVersionProvider);
    return ref.watch(dataRepositoryProvider).page(query);
  }

  /// Appends the next page. A failure keeps what is already shown.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore) return;
    _loadingMore = true;
    try {
      final next = await ref.read(dataRepositoryProvider).page(query.withParams({'page': current.page + 1}));
      if (!ref.mounted) return;
      state = AsyncData(
        PageResult(items: [...current.items, ...next.items], page: next.page, pages: next.pages, total: next.total),
      );
    } on ApiException {
      // The "Load more" button stays available.
    } finally {
      _loadingMore = false;
    }
  }
}

final pagedProvider = AsyncNotifierProvider.autoDispose.family<PagedViewModel, PageResult, Query>(PagedViewModel.new);

sealed class ActionResult {
  const ActionResult();
}

class ActionSuccess extends ActionResult {
  const ActionSuccess(this.data);

  final Object? data;
}

class ActionFailure extends ActionResult {
  const ActionFailure(this.message);

  final String message;
}

/// Runs commands and uploads, turning errors into messages a view can show. State: busy.
class ActionViewModel extends Notifier<bool> {
  int _running = 0;

  @override
  bool build() => false;

  Future<ActionResult> run(Command command, {bool refresh = true}) => _guard(() async {
    final data = await ref.read(dataRepositoryProvider).execute(command);
    if (refresh) ref.read(dataVersionProvider.notifier).bump();
    return data;
  });

  Future<ActionResult> upload(String purpose, Uint8List bytes, String filename) =>
      _guard(() => ref.read(dataRepositoryProvider).upload(purpose, bytes, filename));

  Future<ActionResult> read(Query query) => _guard(() => ref.read(dataRepositoryProvider).read(query));

  Future<ActionResult> _guard(Future<Object?> Function() work) async {
    _running++;
    state = true;
    try {
      return ActionSuccess(await work());
    } on ApiException catch (e) {
      return ActionFailure(e.fullMessage);
    } finally {
      if (--_running == 0) state = false;
    }
  }
}

final actionProvider = NotifierProvider<ActionViewModel, bool>(ActionViewModel.new);

// ---------------------------------------------------------------- realtime

final socketOpenerProvider = Provider<SocketOpener>((ref) => WebSocketRealtimeSocket.new);

/// True while someone is signed in. Each app overrides it from its session.
final signedInProvider = Provider<bool>((ref) => false);

/// Open while signed in; any server event reloads the visible data.
final realtimeProvider = Provider<RealtimeClient?>((ref) {
  if (!ref.watch(signedInProvider)) return null;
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
