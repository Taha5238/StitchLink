import 'dart:typed_data';

import 'entities.dart';

abstract interface class AuthRepository {
  Future<LoginOutcome> login(String identifier, String password, {required bool remember});
  Future<SessionUser> completeTwoFactor(String challenge, String code, {required bool remember});
  Future<SessionUser> firebasePhoneLogin(
    String idToken, {
    String? adminEmail,
    String? adminPassword,
    bool remember = true,
  });
  Future<void> verifyPhoneFirebase(String idToken);
  Future<SessionUser?> restore();
  Future<SessionUser> currentUser();
  Future<void> logout({bool everywhere = false});
}

abstract interface class AdminRepository {
  /// The `data` object or list of a response.
  Future<Object?> read(Query query);
  Future<PageResult> page(Query query);
  Future<Object?> execute(Command command);
  Future<Uint8List> download(Query query);
  Future<String> upload(String purpose, Uint8List bytes, String filename);
}
