import 'dart:typed_data';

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
  Future<CustomerUser> registerWithFirebase({
    required String idToken,
    required String fullName,
    String? email,
    String? password,
    required bool acceptTerms,
  });
  Future<CustomerUser> firebasePhoneLogin(String idToken, {String? fullName, bool remember = true});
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

/// A device feature that is unavailable or was refused.
class DeviceException implements Exception {
  const DeviceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What the app asks of the phone.
abstract interface class DeviceActions {
  /// Latitude and longitude. Throws [DeviceException].
  Future<(double, double)> position();
  Future<void> call(String phone);
  Future<void> open(String url);
  Future<void> shareFile(Uint8List bytes, String filename, String mimeType);
  Future<void> shareText(String text);
}

abstract interface class SearchHistory {
  Future<List<String>> read();
  Future<void> write(List<String> terms);
}
