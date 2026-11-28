import 'package:flutter/foundation.dart';
import 'package:stitchlink_core/stitchlink_core.dart';

/// Identity of a read request, used to cache and refresh it. Parameter values are strings,
/// numbers, booleans or lists of those, compared by content.
@immutable
class Query {
  const Query(this.path, [this.params = const {}]);

  final String path;
  final Map<String, Object?> params;

  Query withParams(Map<String, Object?> extra) => Query(path, {...params, ...extra});

  static bool _same(Object? a, Object? b) => a is List && b is List ? listEquals(a, b) : a == b;

  static int _hash(Object? value) => value is List ? Object.hashAll(value) : value.hashCode;

  @override
  bool operator ==(Object other) =>
      other is Query &&
      other.path == path &&
      other.params.length == params.length &&
      params.entries.every((e) => other.params.containsKey(e.key) && _same(other.params[e.key], e.value));

  @override
  int get hashCode =>
      Object.hash(path, Object.hashAllUnordered(params.entries.map((e) => Object.hash(e.key, _hash(e.value)))));

  @override
  String toString() => params.isEmpty ? path : '$path $params';
}

/// A state changing request, built only in an app's domain layer.
@immutable
class Command {
  const Command(this.method, this.path, {this.body, this.params, this.idempotencyKey});

  final String method;
  final String path;
  final Object? body;
  final Map<String, Object?>? params;

  /// Lets the server recognise a repeated submission of the same intent.
  final String? idempotencyKey;
}

/// One page of a list.
@immutable
class PageResult {
  const PageResult({required this.items, this.page = 1, this.pages = 1, this.total = 0});

  final List<Map<String, dynamic>> items;
  final int page;
  final int pages;
  final int total;

  bool get hasMore => page < pages;
}

/// Read-only JSON objects in, commands out.
abstract interface class DataRepository {
  /// The `data` object or list of a response.
  Future<Object?> read(Query query);
  Future<PageResult> page(Query query);
  Future<Object?> execute(Command command);
  Future<Uint8List> download(Query query);

  /// Returns the id of the stored file.
  Future<String> upload(String purpose, Uint8List bytes, String filename);
}

class ApiDataRepository implements DataRepository {
  ApiDataRepository(this._api);

  final ApiClient _api;

  @override
  Future<Object?> read(Query query) async => (await _api.request('GET', query.path, query: query.params))['data'];

  @override
  Future<PageResult> page(Query query) async {
    final response = await _api.request('GET', query.path, query: query.params);
    final items = [for (final row in response['data'] as List) (row as Map).cast<String, dynamic>()];
    final meta = response['meta'] as Json?;
    return PageResult(
      items: items,
      page: meta?['page'] as int? ?? 1,
      pages: meta?['pages'] as int? ?? 1,
      total: meta?['total'] as int? ?? items.length,
    );
  }

  @override
  Future<Object?> execute(Command command) async => (await _api.request(
    command.method,
    command.path,
    body: command.body,
    query: command.params,
    headers: {'Idempotency-Key': ?command.idempotencyKey},
  ))['data'];

  @override
  Future<Uint8List> download(Query query) => _api.bytes(query.path, query: query.params);

  @override
  Future<String> upload(String purpose, Uint8List bytes, String filename) => _api.upload(purpose, bytes, filename);
}
