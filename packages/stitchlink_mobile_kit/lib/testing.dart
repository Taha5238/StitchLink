/// In-memory stand-ins for widget tests.
library;

import 'dart:typed_data';

import 'src/data.dart';
import 'src/json.dart';

/// Answers reads from [responses] (keyed by path) and records every command.
class FakeData implements DataRepository {
  FakeData([Map<String, Object?>? responses]) : responses = {...?responses};

  final Map<String, Object?> responses;
  final commands = <Command>[];
  final reads = <Query>[];
  final uploads = <String>[];

  /// Returned by `execute`, keyed by `METHOD path`.
  final results = <String, Object?>{};

  /// Thrown instead of answering, keyed by `METHOD path`.
  final failures = <String, Object>{};

  List<String> get calls => [for (final c in commands) '${c.method} ${c.path}'];

  Command command(String call) => commands.lastWhere((c) => '${c.method} ${c.path}' == call);

  Object? _answer(Query query) {
    reads.add(query);
    final failure = failures['GET ${query.path}'];
    if (failure != null) throw failure;
    if (!responses.containsKey(query.path)) throw StateError('No fake response for ${query.path}');
    return responses[query.path];
  }

  @override
  Future<Object?> read(Query query) async => _answer(query);

  @override
  Future<PageResult> page(Query query) async {
    final items = asRows(_answer(query));
    return PageResult(items: items, total: items.length);
  }

  @override
  Future<Object?> execute(Command command) async {
    commands.add(command);
    final call = '${command.method} ${command.path}';
    final failure = failures[call];
    if (failure != null) throw failure;
    return results[call];
  }

  @override
  Future<Uint8List> download(Query query) async => Uint8List(0);

  @override
  Future<String> upload(String purpose, Uint8List bytes, String filename) async {
    uploads.add(purpose);
    return 'file-${uploads.length}';
  }
}
