import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'api_exception.dart';
import 'token_store.dart';

typedef Json = Map<String, dynamic>;

/// Centralised HTTP access: auth header, token rotation and error mapping.
class ApiClient {
  ApiClient({required String baseUrl, required this.store, Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = baseUrl
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 60)
      ..validateStatus = (_) => true;
  }

  final Dio _dio;
  final TokenStore store;
  String? _accessToken;
  String? _refreshToken;
  bool _persist = false;
  Future<bool>? _refreshing;

  /// Called once the session can no longer be renewed.
  void Function()? onSessionExpired;

  Future<void> setSession(String access, String refresh, {bool? remember}) async {
    _accessToken = access;
    _refreshToken = refresh;
    _persist = remember ?? _persist;
    if (_persist) await store.writeRefreshToken(refresh);
  }

  Future<void> clearSession() async {
    _accessToken = _refreshToken = null;
    await store.clear();
  }

  /// Renews a remembered session. Returns the token response, or null.
  Future<Json?> restore() async {
    final saved = await store.readRefreshToken();
    if (saved == null) return null;
    _refreshToken = saved;
    _persist = true;
    return await _refresh() ? _lastTokens : null;
  }

  Json? _lastTokens;

  Future<bool> _refresh() {
    // Concurrent 401s share one refresh: the server revokes sessions that reuse a rotated token.
    return _refreshing ??= () async {
      try {
        final token = _refreshToken;
        if (token == null) return false;
        final response = await _dio.post<dynamic>('/auth/refresh', data: {'refresh_token': token});
        if (response.statusCode != 200) {
          await clearSession();
          return false;
        }
        final data = (response.data as Map)['data'] as Json;
        _lastTokens = data;
        await setSession(data['access_token'] as String, data['refresh_token'] as String);
        return true;
      } on DioException {
        return false;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Future<Response<dynamic>> _send(
    String method,
    String path, {
    Json? query,
    Object? body,
    ResponseType type = ResponseType.json,
    Json? headers,
    bool retried = false,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _dio.request<dynamic>(
        path,
        data: body is FormData Function() ? body() : body,
        queryParameters: query == null ? null : {...query}
          ?..removeWhere((_, v) => v == null || v == ''),
        options: Options(
          method: method,
          responseType: type,
          headers: {...?headers, if (_accessToken != null) 'Authorization': 'Bearer $_accessToken'},
        ),
      );
    } on DioException {
      throw const ApiException('Cannot reach the StitchLink server. Check your connection.', code: 'network');
    }
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300) return response;
    final error = _error(response, status);
    if (status == 401 && !path.startsWith('/auth/login') && _accessToken != null) {
      if (error.code == 'token_expired' && !retried && await _refresh()) {
        return _send(method, path, query: query, body: body, type: type, headers: headers, retried: true);
      }
      await clearSession();
      onSessionExpired?.call();
    }
    throw error;
  }

  ApiException _error(Response<dynamic> response, int status) {
    Object? data = response.data;
    if (data is List<int>) {
      try {
        data = jsonDecode(utf8.decode(data));
      } on FormatException {
        data = null;
      }
    }
    final error = data is Map ? data['error'] : null;
    if (error is Map) {
      return ApiException('${error['message']}', code: '${error['code']}', status: status, details: error['details']);
    }
    return ApiException('The server returned an unexpected response ($status).', status: status);
  }

  /// A valid access token for the realtime socket; the request renews an expired one first.
  Future<String?> currentAccessToken() async {
    if (_accessToken == null) return null;
    await request('GET', '/auth/me');
    return _accessToken;
  }

  /// The full envelope: `{"data": ...}` and, for lists, `"meta"`.
  Future<Json> request(String method, String path, {Json? query, Object? body, Json? headers}) async {
    final response = await _send(method, path, query: query, body: body, headers: headers);
    final data = response.data;
    if (data is Map<String, dynamic>) return data;
    throw const ApiException('The server returned an unexpected response.');
  }

  Future<Uint8List> bytes(String path, {Json? query}) async {
    final response = await _send('GET', path, query: query, type: ResponseType.bytes);
    return Uint8List.fromList(response.data as List<int>);
  }

  Future<String> upload(String purpose, Uint8List data, String filename) async {
    // FormData can be sent only once, so a retry needs a fresh instance.
    FormData form() =>
        FormData.fromMap({'purpose': purpose, 'file': MultipartFile.fromBytes(data, filename: filename)});
    final response = await _send('POST', '/files', body: form);
    return ((response.data as Map)['data'] as Map)['id'] as String;
  }
}
