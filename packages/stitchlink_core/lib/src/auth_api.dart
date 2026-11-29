/// The authentication endpoints every mobile app uses; only the account type differs.
library;

import 'api_client.dart';

/// Where a one-time code was sent and how long it is.
class OtpInfo {
  const OtpInfo({required this.destination, required this.length, required this.resendIn});

  factory OtpInfo.fromJson(Json json) => OtpInfo(
        destination: json['destination'] as String,
        length: json['length'] as int,
        resendIn: json['resend_in'] as int,
      );

  final String destination;
  final int length;
  final int resendIn;
}

/// A password login either opens a session or asks for a second factor.
sealed class SignInResult {
  const SignInResult();
}

class SignInDone extends SignInResult {
  const SignInDone(this.user);

  final Json user;
}

class SignInNeedsCode extends SignInResult {
  const SignInNeedsCode({required this.challenge, required this.method});

  final String challenge;
  final String method;
}

class AuthApi {
  AuthApi(this._api, {required this.accountType, required this.device});

  final ApiClient _api;

  /// `customer`, `tailor` or `rider`.
  final String accountType;

  /// `device_name` / `platform` shown in the session list.
  final Map<String, String> device;

  Json _identity(String identifier) => {'account_type': accountType, 'identifier': identifier.trim()};

  Future<Json> _post(String path, Json body) async =>
      (await _api.request('POST', path, body: body))['data'] as Json;

  Future<Json> _open(Json tokens, bool remember) async {
    await _api.setSession(tokens['access_token'] as String, tokens['refresh_token'] as String, remember: remember);
    return tokens['user'] as Json;
  }

  Future<SignInResult> login(String identifier, String password, {required bool remember}) async {
    final data = await _post('/auth/login', {..._identity(identifier), 'password': password, ...device});
    if (data['two_factor_required'] == true) {
      return SignInNeedsCode(
        challenge: data['challenge_token'] as String,
        method: data['two_factor_method'] as String,
      );
    }
    return SignInDone(await _open(data['tokens'] as Json, remember));
  }

  Future<Json> completeTwoFactor(String challenge, String code, {required bool remember}) async => _open(
        await _post('/auth/login/2fa', {'challenge_token': challenge, 'code': code, ...device}),
        remember,
      );

  Future<Json> firebasePhoneLogin(String idToken, {String? fullName, bool remember = true}) async => _open(
        await _post('/auth/firebase-phone', {
          'account_type': accountType,
          'id_token': idToken,
          if (fullName != null && fullName.trim().isNotEmpty) 'full_name': fullName.trim(),
          ...device,
        }),
        remember,
      );

  Future<Json> registerWithFirebase({
    required String idToken,
    required String fullName,
    String? email,
    String? password,
    required bool acceptTerms,
  }) async => _open(
        await _post('/auth/register-firebase', {
          'account_type': accountType,
          'id_token': idToken,
          'full_name': fullName.trim(),
          'email': (email ?? '').trim().isEmpty ? null : email!.trim(),
          'password': (password ?? '').trim().isEmpty ? null : password,
          'accept_terms': acceptTerms,
          ...device,
        }),
        true,
      );

  Future<OtpInfo> register({
    required String fullName,
    required String password,
    required bool acceptTerms,
    String? phone,
    String? email,
  }) async =>
      OtpInfo.fromJson(await _post('/auth/register', {
        'account_type': accountType,
        'full_name': fullName.trim(),
        'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
        'email': (email ?? '').trim().isEmpty ? null : email!.trim(),
        'password': password,
        'accept_terms': acceptTerms,
      }));

  /// Confirms a new account and signs it in.
  Future<Json> verify(String identifier, String code) async =>
      _open(await _post('/auth/verify', {..._identity(identifier), 'code': code, ...device}), true);

  Future<void> resendCode(String identifier) => _post('/auth/resend-otp', _identity(identifier));

  Future<void> forgotPassword(String identifier) => _post('/auth/forgot-password', _identity(identifier));

  Future<void> resetPassword(String identifier, String code, String password) =>
      _post('/auth/reset-password', {..._identity(identifier), 'code': code, 'new_password': password});

  /// The signed-in user of a remembered session, or null.
  Future<Json?> restore() async => (await _api.restore())?['user'] as Json?;

  Future<void> logout({bool everywhere = false}) async {
    try {
      await _api.request('POST', everywhere ? '/auth/logout-all' : '/auth/logout');
    } finally {
      await _api.clearSession();
    }
  }
}
