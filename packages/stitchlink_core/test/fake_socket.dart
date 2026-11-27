import 'dart:async';
import 'dart:convert';

import 'package:stitchlink_core/stitchlink_core.dart';

class FakeSocket implements RealtimeSocket {
  final server = StreamController<Object?>();
  final sent = <Map<String, dynamic>>[];
  bool closed = false;

  @override
  Stream<Object?> get messages => server.stream;

  @override
  void send(String data) => sent.add(jsonDecode(data) as Map<String, dynamic>);

  @override
  void close() => closed = true;

  void emit(String event) => server.add(jsonEncode({'event': event, 'data': null}));
}
