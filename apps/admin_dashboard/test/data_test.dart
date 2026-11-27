import 'dart:convert';
import 'dart:typed_data';

import 'package:admin_dashboard/core/api_client.dart';
import 'package:admin_dashboard/core/api_exception.dart';
import 'package:admin_dashboard/core/token_store.dart';
import 'package:admin_dashboard/data/repositories_impl.dart';
import 'package:admin_dashboard/domain/admin_api.dart';
import 'package:admin_dashboard/domain/entities.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers requests from [handler] without any network.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);

  final (int, Object) Function(RequestOptions options) handler;
  final seen = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancel) async {
    seen.add(options);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(ApiClient, _Adapter, MemoryTokenStore) _client((int, Object) Function(RequestOptions) handler) {
  final adapter = _Adapter(handler);
  final store = MemoryTokenStore();
  final api = ApiClient(baseUrl: 'http://api.test', store: store, dio: Dio()..httpClientAdapter = adapter);
  return (api, adapter, store);
}

const _expired = {
  'error': {'code': 'token_expired', 'message': 'Expired', 'details': null},
};

void main() {
  test('parallel requests with an expired token refresh only once', () async {
    final (api, adapter, store) = _client((options) {
      if (options.path == '/auth/refresh') {
        return (
          200,
          {
            'data': {'access_token': 'new', 'refresh_token': 'r2'},
          },
        );
      }
      return options.headers['Authorization'] == 'Bearer new' ? (200, {'data': 'ok'}) : (401, _expired);
    });
    await api.setSession('old', 'r1', remember: true);
    final results = await Future.wait([api.request('GET', '/a'), api.request('GET', '/b')]);
    expect(results.map((r) => r['data']), ['ok', 'ok']);
    expect(adapter.seen.where((o) => o.path == '/auth/refresh'), hasLength(1));
    expect(store.token, 'r2');
  });

  test('a rejected refresh ends the session', () async {
    var ended = false;
    final (api, _, store) = _client((_) => (401, _expired));
    await api.setSession('old', 'r1', remember: true);
    api.onSessionExpired = () => ended = true;
    await expectLater(api.request('GET', '/a'), throwsA(isA<ApiException>()));
    expect(ended, isTrue);
    expect(store.token, isNull);
  });

  test('the refresh token is not stored without "remember me"', () async {
    final (api, _, store) = _client((_) => (200, {'data': 1}));
    await api.setSession('a', 'r', remember: false);
    expect(store.token, isNull);
  });

  test('server errors become typed exceptions and blank parameters are dropped', () async {
    final (api, adapter, _) = _client(
      (_) => (
        409,
        {
          'error': {'code': 'conflict', 'message': 'Already assigned', 'details': null},
        },
      ),
    );
    await expectLater(
      api.request('GET', '/x', query: {'q': '', 'status': null, 'page': 2}),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'conflict').having((e) => e.status, 'status', 409)),
    );
    expect(adapter.seen.single.queryParameters, {'page': 2});
  });

  test('the repository parses a page envelope', () async {
    final (api, adapter, _) = _client(
      (_) => (
        200,
        {
          'data': [
            {'id': '1'},
          ],
          'meta': {'page': 2, 'page_size': 1, 'total': 5, 'pages': 5},
        },
      ),
    );
    final page = await ApiAdminRepository(api).page(Queries.orders({'page': 2}));
    expect(
      page,
      const PageResult(
        items: [
          {'id': '1'},
        ],
        page: 2,
        pageSize: 1,
        total: 5,
        pages: 5,
      ),
    );
    expect(adapter.seen.single.path, '/admin/orders');
  });

  test('sign in asks for a code when the account needs one', () async {
    final (api, _, _) = _client(
      (_) => (
        200,
        {
          'data': {'two_factor_required': true, 'challenge_token': 'c1', 'two_factor_method': 'sms'},
        },
      ),
    );
    final outcome = await ApiAuthRepository(api).login('a@b.c', 'x', remember: false);
    expect(outcome, const LoginOutcome.needsCode(challenge: 'c1', method: 'sms'));
  });
}
