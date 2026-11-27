import 'package:stitchlink_core/stitchlink_core.dart';

import 'entities.dart';

sealed class LoginOutcome {
  const LoginOutcome();
}

class LoggedIn extends LoginOutcome {
  const LoggedIn(this.user);

  final CustomerUser user;
}

class SecondFactorRequired extends LoginOutcome {
  const SecondFactorRequired({required this.challenge, required this.method});

  final String challenge;
  final String method;
}

abstract interface class AuthRepository {
  Future<LoginOutcome> login(String identifier, String password, {required bool remember});
  Future<CustomerUser> completeTwoFactor(String challenge, String code, {required bool remember});
  Future<OtpInfo> register({
    required String fullName,
    required String password,
    required bool acceptTerms,
    String? phone,
    String? email,
  });
  Future<CustomerUser> verify(String identifier, String code);
  Future<void> resendCode(String identifier);
  Future<void> forgotPassword(String identifier);
  Future<void> resetPassword(String identifier, String code, String password);
  Future<CustomerUser?> restore();
  Future<void> logout();
}

abstract interface class ContentRepository {
  Future<ContentPage> page(String slug);
}

/// Small per-device flags.
abstract interface class LaunchStore {
  Future<bool> seenOnboarding();
  Future<void> markOnboardingSeen();
}
