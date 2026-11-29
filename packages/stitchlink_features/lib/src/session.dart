/// Signing in, shared by the provider apps.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'shared_api.dart';

/// What differs between the apps. Each app overrides [appSpecProvider].
class AppSpec {
  const AppSpec({
    required this.accountType,
    required this.name,
    required this.tagline,
    required this.slides,
    this.registerTitle = 'Create Account',
  });

  /// `tailor` or `rider`.
  final String accountType;
  final String name;
  final String tagline;

  /// Onboarding pages: (title, text).
  final List<(String, String)> slides;
  final String registerTitle;
}

final appSpecProvider = Provider<AppSpec>((ref) => throw UnimplementedError('Override appSpecProvider in main.'));

class AccountUser {
  const AccountUser({required this.id, required this.fullName, this.phone, this.email, this.avatarFileId});

  factory AccountUser.fromJson(Json json) => AccountUser(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    avatarFileId: json['avatar_file_id'] as String?,
  );

  final String id;
  final String fullName;
  final String? phone;
  final String? email;
  final String? avatarFileId;
}

/// Where the visitor is in signing in.
sealed class SessionState {
  const SessionState();
}

class Starting extends SessionState {
  const Starting();
}

/// First launch: the introduction has not been seen.
class Onboarding extends SessionState {
  const Onboarding();
}

class SignedOut extends SessionState {
  const SignedOut({this.notice});

  final String? notice;
}

/// A one-time code was sent to confirm a new account.
class Verifying extends SessionState {
  const Verifying(this.identifier, this.otp);

  final String identifier;
  final OtpInfo otp;
}

class SecondFactor extends SessionState {
  const SecondFactor(this.challenge, this.method, {required this.remember});

  final String challenge;
  final String method;
  final bool remember;
}

class SignedIn extends SessionState {
  const SignedIn(this.user);

  final AccountUser user;
}

const sessionExpiredNotice = 'Your session has expired. Please sign in again.';

/// Small per-device flags.
abstract interface class LaunchStore {
  Future<bool> seenOnboarding();
  Future<void> markOnboardingSeen();
}

class PrefsLaunchStore implements LaunchStore {
  static const _key = 'onboarding_seen';

  @override
  Future<bool> seenOnboarding() async => await SharedPreferencesAsync().getBool(_key) ?? false;

  @override
  Future<void> markOnboardingSeen() => SharedPreferencesAsync().setBool(_key, true);
}

final launchStoreProvider = Provider<LaunchStore>((ref) => PrefsLaunchStore());

final authApiProvider = Provider<AuthApi>((ref) {
  final spec = ref.watch(appSpecProvider);
  return AuthApi(
    ref.watch(apiClientProvider),
    accountType: spec.accountType,
    device: {'device_name': spec.name, 'platform': 'mobile'},
  );
});

class SessionViewModel extends Notifier<SessionState> {
  AuthApi get _auth => ref.read(authApiProvider);

  @override
  SessionState build() {
    ref.watch(apiClientProvider).onSessionExpired = () => state = const SignedOut(notice: sessionExpiredNotice);
    Future.microtask(_start);
    return const Starting();
  }

  Future<void> _start() async {
    AccountUser? user;
    String? notice;
    try {
      final json = await _auth.restore();
      if (json != null) user = AccountUser.fromJson(json);
    } on ApiException catch (e) {
      notice = e.message;
    }
    final seen = await ref.read(launchStoreProvider).seenOnboarding();
    if (state is! Starting) return;
    state = user != null
        ? SignedIn(user)
        : seen
        ? SignedOut(notice: notice)
        : const Onboarding();
  }

  Future<void> finishOnboarding() async {
    await ref.read(launchStoreProvider).markOnboardingSeen();
    state = const SignedOut();
  }

  /// Actions throw [ApiException]; the calling form shows it.
  Future<void> signIn(String identifier, String password, {required bool remember}) async {
    try {
      state = switch (await _auth.login(identifier.trim(), password, remember: remember)) {
        SignInDone(:final user) => SignedIn(AccountUser.fromJson(user)),
        SignInNeedsCode(:final challenge, :final method) => SecondFactor(challenge, method, remember: remember),
      };
    } on ApiException catch (e) {
      if (e.code != 'verification_required') rethrow;
      // The server has already sent a fresh code.
      final length = ref.read(appSpecProvider).accountType == 'rider' ? 4 : 6;
      state = Verifying(identifier.trim(), OtpInfo(destination: identifier.trim(), length: length, resendIn: 30));
    }
  }

  Future<void> signInWithFirebasePhone(String idToken, {String? fullName, bool remember = true}) async {
    state = SignedIn(
      AccountUser.fromJson(await _auth.firebasePhoneLogin(idToken, fullName: fullName, remember: remember)),
    );
  }

  Future<void> registerWithFirebase({
    required String idToken,
    required String fullName,
    String? email,
    String? password,
    required bool acceptTerms,
  }) async {
    state = SignedIn(
      AccountUser.fromJson(
        await _auth.registerWithFirebase(
          idToken: idToken,
          fullName: fullName,
          email: email,
          password: password,
          acceptTerms: acceptTerms,
        ),
      ),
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
      password: password,
      acceptTerms: acceptTerms,
      phone: phone,
      email: email,
    );
    state = Verifying(otp.destination, otp);
  }

  Future<void> submitCode(String code) async {
    switch (state) {
      case Verifying(:final identifier):
        state = SignedIn(AccountUser.fromJson(await _auth.verify(identifier, code)));
      case SecondFactor(:final challenge, :final remember):
        state = SignedIn(AccountUser.fromJson(await _auth.completeTwoFactor(challenge, code, remember: remember)));
      default:
        return;
    }
  }

  Future<void> resendCode() async {
    if (state case Verifying(:final identifier)) await _auth.resendCode(identifier);
  }

  Future<void> forgotPassword(String identifier) => _auth.forgotPassword(identifier);

  Future<void> resetPassword(String identifier, String code, String password) =>
      _auth.resetPassword(identifier, code, password);

  void cancel() => state = const SignedOut();

  /// The server has ended the account's session (deactivation or deletion).
  Future<void> ended(String notice) async {
    await ref.read(apiClientProvider).clearSession();
    state = SignedOut(notice: notice);
  }

  Future<void> signOut() async {
    try {
      await _auth.logout();
    } on ApiException {
      // The local session is cleared regardless.
    }
    state = const SignedOut();
  }
}

final sessionProvider = NotifierProvider<SessionViewModel, SessionState>(SessionViewModel.new);

/// The light or dark choice from the profile settings.
class ThemeViewModel extends Notifier<String> {
  @override
  String build() {
    if (ref.watch(signedInProvider)) _load();
    return 'light';
  }

  Future<void> _load() async {
    try {
      final profile = asMap(await ref.read(dataRepositoryProvider).read(SharedQueries.profile()));
      if (ref.mounted) state = profile.text('theme', 'light');
    } on ApiException {
      // The default theme is fine until the profile can be read.
    }
  }

  void choose(String value) => state = value;
}

final themeProvider = NotifierProvider<ThemeViewModel, String>(ThemeViewModel.new);
