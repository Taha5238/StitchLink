import 'package:shared_preferences/shared_preferences.dart';
import 'package:stitchlink_core/stitchlink_core.dart';

import '../domain/entities.dart';
import '../domain/repositories.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._auth);

  final AuthApi _auth;

  @override
  Future<LoginOutcome> login(String identifier, String password, {required bool remember}) async =>
      switch (await _auth.login(identifier, password, remember: remember)) {
        SignInDone(:final user) => LoggedIn(CustomerUser.fromJson(user)),
        SignInNeedsCode(:final challenge, :final method) => SecondFactorRequired(challenge: challenge, method: method),
      };

  @override
  Future<CustomerUser> completeTwoFactor(String challenge, String code, {required bool remember}) async =>
      CustomerUser.fromJson(await _auth.completeTwoFactor(challenge, code, remember: remember));

  @override
  Future<OtpInfo> register({
    required String fullName,
    required String password,
    required bool acceptTerms,
    String? phone,
    String? email,
  }) => _auth.register(fullName: fullName, password: password, acceptTerms: acceptTerms, phone: phone, email: email);

  @override
  Future<CustomerUser> verify(String identifier, String code) async =>
      CustomerUser.fromJson(await _auth.verify(identifier, code));

  @override
  Future<void> resendCode(String identifier) => _auth.resendCode(identifier);

  @override
  Future<void> forgotPassword(String identifier) => _auth.forgotPassword(identifier);

  @override
  Future<void> resetPassword(String identifier, String code, String password) =>
      _auth.resetPassword(identifier, code, password);

  @override
  Future<CustomerUser?> restore() async {
    final user = await _auth.restore();
    return user == null ? null : CustomerUser.fromJson(user);
  }

  @override
  Future<void> logout() => _auth.logout();
}

class ApiContentRepository implements ContentRepository {
  ApiContentRepository(this._api);

  final ApiClient _api;

  @override
  Future<ContentPage> page(String slug) async =>
      ContentPage.fromJson((await _api.request('GET', '/support/pages/$slug'))['data'] as Json);
}

class PrefsLaunchStore implements LaunchStore {
  static const _key = 'onboarding_seen';

  @override
  Future<bool> seenOnboarding() async => await SharedPreferencesAsync().getBool(_key) ?? false;

  @override
  Future<void> markOnboardingSeen() => SharedPreferencesAsync().setBool(_key, true);
}
