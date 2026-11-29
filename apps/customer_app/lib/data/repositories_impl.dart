import 'dart:typed_data';

import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:url_launcher/url_launcher.dart';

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
  Future<CustomerUser> registerWithFirebase({
    required String idToken,
    required String fullName,
    String? email,
    String? password,
    required bool acceptTerms,
  }) async =>
      CustomerUser.fromJson(
        await _auth.registerWithFirebase(
          idToken: idToken,
          fullName: fullName,
          email: email,
          password: password,
          acceptTerms: acceptTerms,
        ),
      );

  @override
  Future<CustomerUser> firebasePhoneLogin(String idToken, {String? fullName, bool remember = true}) async =>
      CustomerUser.fromJson(
        await _auth.firebasePhoneLogin(idToken, fullName: fullName, remember: remember),
      );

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

class PluginDeviceActions implements DeviceActions {
  @override
  Future<(double, double)> position() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const DeviceException('Location is turned off on this device.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw const DeviceException('Location permission was not granted.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      return (position.latitude, position.longitude);
    } on DeviceException {
      rethrow;
    } catch (_) {
      throw const DeviceException('Your location could not be read.');
    }
  }

  Future<void> _launch(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw const DeviceException('This device cannot open that.');
    }
  }

  @override
  Future<void> call(String phone) => _launch(Uri(scheme: 'tel', path: phone));

  @override
  Future<void> open(String url) => _launch(Uri.parse(url));

  @override
  Future<void> shareFile(Uint8List bytes, String filename, String mimeType) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mimeType)],
        fileNameOverrides: [filename],
      ),
    );
  }

  @override
  Future<void> shareText(String text) async => SharePlus.instance.share(ShareParams(text: text));
}

class PrefsSearchHistory implements SearchHistory {
  static const _key = 'recent_searches';

  @override
  Future<List<String>> read() async => await SharedPreferencesAsync().getStringList(_key) ?? [];

  @override
  Future<void> write(List<String> terms) => SharedPreferencesAsync().setStringList(_key, terms);
}
