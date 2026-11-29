import 'package:stitchlink_core/stitchlink_core.dart';

import 'dart:typed_data';

import '../domain/entities.dart';
import '../domain/repositories.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api);

  final ApiClient _api;
  static const _device = {'device_name': 'Admin dashboard', 'platform': 'web'};

  Future<SessionUser> _open(Json tokens, bool remember) async {
    await _api.setSession(tokens['access_token'] as String, tokens['refresh_token'] as String, remember: remember);
    return SessionUser.fromJson(tokens['user'] as Json);
  }

  @override
  Future<LoginOutcome> login(String identifier, String password, {required bool remember}) async {
    final response = await _api.request(
      'POST',
      '/auth/login',
      body: {'account_type': 'admin', 'identifier': identifier, 'password': password, ..._device},
    );
    final data = response['data'] as Json;
    if (data['two_factor_required'] == true) {
      return LoginOutcome.needsCode(
        challenge: data['challenge_token'] as String,
        method: data['two_factor_method'] as String,
      );
    }
    return LoginOutcome.signedIn(await _open(data['tokens'] as Json, remember));
  }

  @override
  Future<SessionUser> completeTwoFactor(String challenge, String code, {required bool remember}) async {
    final response = await _api.request(
      'POST',
      '/auth/login/2fa',
      body: {'challenge_token': challenge, 'code': code, ..._device},
    );
    return _open(response['data'] as Json, remember);
  }

  @override
  Future<SessionUser> firebasePhoneLogin(
    String idToken, {
    String? adminEmail,
    String? adminPassword,
    bool remember = true,
  }) async {
    final response = await _api.request(
      'POST',
      '/auth/firebase-phone',
      body: {
        'account_type': 'admin',
        'id_token': idToken,
        if (adminEmail != null && adminEmail.trim().isNotEmpty) 'admin_email': adminEmail.trim(),
        if (adminPassword != null && adminPassword.isNotEmpty) 'admin_password': adminPassword,
        ..._device,
      },
    );
    final data = response['data'] as Json;
    return _open(data, remember);
  }

  @override
  Future<void> verifyPhoneFirebase(String idToken) async {
    await _api.request(
      'POST',
      '/auth/verify-phone-firebase',
      body: {'id_token': idToken},
    );
  }

  @override
  Future<SessionUser?> restore() async {
    final tokens = await _api.restore();
    return tokens == null ? null : SessionUser.fromJson(tokens['user'] as Json);
  }

  @override
  Future<SessionUser> currentUser() async {
    final response = await _api.request('GET', '/auth/me');
    return SessionUser.fromJson(response['data'] as Json);
  }

  @override
  Future<void> logout({bool everywhere = false}) async {
    try {
      await _api.request('POST', everywhere ? '/auth/logout-all' : '/auth/logout');
    } finally {
      await _api.clearSession();
    }
  }
}

class ApiAdminRepository implements AdminRepository {
  ApiAdminRepository(this._api);

  final ApiClient _api;

  @override
  Future<Object?> read(Query query) async => (await _api.request('GET', query.path, query: query.params))['data'];

  @override
  Future<PageResult> page(Query query) async {
    final response = await _api.request('GET', query.path, query: query.params);
    final items = [for (final row in response['data'] as List) Map<String, dynamic>.unmodifiable(row as Map)];
    final meta = response['meta'] as Json?;
    return PageResult(
      items: items,
      page: meta?['page'] as int? ?? 1,
      pageSize: meta?['page_size'] as int? ?? items.length,
      total: meta?['total'] as int? ?? items.length,
      pages: meta?['pages'] as int? ?? 1,
    );
  }

  @override
  Future<Object?> execute(Command command) async {
    final response = await _api.request(command.method, command.path, body: command.body, query: command.query);
    return response['data'];
  }

  @override
  Future<Uint8List> download(Query query) => _api.bytes(query.path, query: query.params);

  @override
  Future<String> upload(String purpose, Uint8List bytes, String filename) => _api.upload(purpose, bytes, filename);
}
