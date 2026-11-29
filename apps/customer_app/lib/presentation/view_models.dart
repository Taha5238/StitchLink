/// Dependency injection and view models.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../core/config.dart';
import '../data/repositories_impl.dart';
import '../domain/customer_api.dart';
import '../domain/entities.dart';
import '../domain/repositories.dart';

part 'view_models.freezed.dart';

/// The app's own settings for the shared providers.
final appOverrides = [
  apiBaseUrlProvider.overrideWithValue(AppConfig.apiBaseUrl),
  tokenStoreProvider.overrideWithValue(const SecureTokenStore('stitchlink.customer.refresh')),
  signedInProvider.overrideWith((ref) => ref.watch(sessionProvider) is SignedIn),
];

final deviceProvider = Provider<DeviceActions>((ref) => PluginDeviceActions());
final searchHistoryProvider = Provider<SearchHistory>((ref) => PrefsSearchHistory());

final platformProvider = FutureProvider<JsonMap>(
  (ref) async => asMap(await ref.watch(dataRepositoryProvider).read(Queries.platform())),
);

/// The device position once the visitor has allowed it.
class LocationViewModel extends Notifier<(double, double)?> {
  @override
  (double, double)? build() => null;

  /// Returns null on success, otherwise why the position is not available.
  Future<String?> request() async {
    try {
      state = await ref.read(deviceProvider).position();
      return null;
    } on DeviceException catch (e) {
      return e.message;
    }
  }
}

final locationProvider = NotifierProvider<LocationViewModel, (double, double)?>(LocationViewModel.new);

/// The light or dark choice from the profile settings.
class ThemeViewModel extends Notifier<String> {
  @override
  String build() {
    if (ref.watch(signedInProvider)) _load();
    return 'light';
  }

  Future<void> _load() async {
    try {
      final profile = asMap(await ref.read(dataRepositoryProvider).read(Queries.profile()));
      if (ref.mounted) state = profile.text('theme', 'light');
    } on ApiException {
      // The default theme is fine until the profile can be read.
    }
  }

  void choose(String value) => state = value;
}

final themeProvider = NotifierProvider<ThemeViewModel, String>(ThemeViewModel.new);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ApiAuthRepository(
    AuthApi(
      ref.watch(apiClientProvider),
      accountType: 'customer',
      device: {'device_name': 'Customer app', 'platform': kIsWeb ? 'web' : defaultTargetPlatform.name},
    ),
  ),
);
final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ApiContentRepository(ref.watch(apiClientProvider)),
);
final launchStoreProvider = Provider<LaunchStore>((ref) => PrefsLaunchStore());

final contentPageProvider = FutureProvider.autoDispose.family<ContentPage, String>(
  (ref, slug) => ref.watch(contentRepositoryProvider).page(slug),
);

const sessionExpiredNotice = 'Your session has expired. Please sign in again.';

/// Where the visitor is in signing in.
@freezed
sealed class SessionState with _$SessionState {
  const factory SessionState.starting() = Starting;

  /// First launch: the introduction has not been seen.
  const factory SessionState.onboarding() = Onboarding;
  const factory SessionState.signedOut({String? notice}) = SignedOut;

  /// A one-time code was sent to confirm a new account.
  const factory SessionState.verifying({
    required String identifier,
    required OtpInfo otp,
    @Default(false) bool registered,
  }) = Verifying;
  const factory SessionState.secondFactor({required String challenge, required String method, required bool remember}) =
      SecondFactor;

  /// [isNew] sends a freshly verified account through profile setup.
  const factory SessionState.signedIn(CustomerUser user, {@Default(false) bool isNew}) = SignedIn;
}

class SessionViewModel extends Notifier<SessionState> {
  AuthRepository get _auth => ref.read(authRepositoryProvider);

  @override
  SessionState build() {
    ref.watch(apiClientProvider).onSessionExpired = () =>
        state = const SessionState.signedOut(notice: sessionExpiredNotice);
    Future.microtask(_start);
    return const SessionState.starting();
  }

  Future<void> _start() async {
    CustomerUser? user;
    String? notice;
    try {
      user = await _auth.restore();
    } on ApiException catch (e) {
      notice = e.message;
    }
    final seen = await ref.read(launchStoreProvider).seenOnboarding();
    if (state is! Starting) return;
    state = user != null
        ? SessionState.signedIn(user)
        : seen
        ? SessionState.signedOut(notice: notice)
        : const SessionState.onboarding();
  }

  Future<void> finishOnboarding() async {
    await ref.read(launchStoreProvider).markOnboardingSeen();
    state = const SessionState.signedOut();
  }

  /// Actions throw [ApiException]; the calling form shows it.
  Future<void> signIn(String identifier, String password, {required bool remember}) async {
    try {
      state = switch (await _auth.login(identifier.trim(), password, remember: remember)) {
        LoggedIn(:final user) => SessionState.signedIn(user),
        SecondFactorRequired(:final challenge, :final method) => SessionState.secondFactor(
          challenge: challenge,
          method: method,
          remember: remember,
        ),
      };
    } on ApiException catch (e) {
      if (e.code != 'verification_required') rethrow;
      // The server has already sent a fresh code.
      state = SessionState.verifying(
        identifier: identifier.trim(),
        otp: OtpInfo(destination: identifier.trim(), length: 6, resendIn: 30),
      );
    }
  }

  Future<void> signInWithFirebasePhone(String idToken, {String? fullName, bool remember = true}) async {
    state = SessionState.signedIn(
      await _auth.firebasePhoneLogin(idToken, fullName: fullName, remember: remember),
    );
  }

  Future<void> registerWithFirebase({
    required String idToken,
    required String fullName,
    String? email,
    String? password,
    required bool acceptTerms,
  }) async {
    state = SessionState.signedIn(
      await _auth.registerWithFirebase(
        idToken: idToken,
        fullName: fullName,
        email: email,
        password: password,
        acceptTerms: acceptTerms,
      ),
      isNew: true,
    );
  }

  Future<void> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
    required bool acceptTerms,
  }) async {
    final otp = await _auth.register(
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
      acceptTerms: acceptTerms,
    );
    state = SessionState.verifying(identifier: otp.destination, otp: otp, registered: true);
  }

  Future<void> submitCode(String code) async {
    switch (state) {
      case Verifying(:final identifier, :final registered):
        state = SessionState.signedIn(await _auth.verify(identifier, code), isNew: registered);
      case SecondFactor(:final challenge, :final remember):
        state = SessionState.signedIn(await _auth.completeTwoFactor(challenge, code, remember: remember));
      default:
        return;
    }
  }

  Future<void> resendCode() async {
    if (state case Verifying(:final identifier)) await _auth.resendCode(identifier);
  }

  void cancel() => state = const SessionState.signedOut();

  /// The server has ended the account's session (deactivation or deletion).
  Future<void> ended(String notice) async {
    await ref.read(apiClientProvider).clearSession();
    state = SessionState.signedOut(notice: notice);
  }

  Future<void> signOut() async {
    try {
      await _auth.logout();
    } on ApiException {
      // The local session is cleared regardless.
    }
    state = const SessionState.signedOut();
  }
}

final sessionProvider = NotifierProvider<SessionViewModel, SessionState>(SessionViewModel.new);
