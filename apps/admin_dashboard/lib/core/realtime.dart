/// The realtime channel (`/api/v1/ws`). It only announces that something changed; data is always
/// re-read over HTTP.
library;

import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

abstract interface class RealtimeSocket {
  Stream<Object?> get messages;
  void send(String data);
  void close();
}

typedef SocketOpener = RealtimeSocket Function(Uri url);

class WebSocketRealtimeSocket implements RealtimeSocket {
  WebSocketRealtimeSocket(Uri url) : _channel = WebSocketChannel.connect(url);

  final WebSocketChannel _channel;

  @override
  Stream<Object?> get messages async* {
    await _channel.ready;
    yield* _channel.stream;
  }

  @override
  void send(String data) => _channel.sink.add(data);

  @override
  void close() => unawaited(_channel.sink.close());
}

/// Keeps one authenticated socket open and restores order subscriptions after reconnecting.
class RealtimeClient {
  RealtimeClient({
    required this.url,
    required this.token,
    required this.open,
    required this.onEvent,
    this.retry = const Duration(seconds: 3),
  });

  /// `http://host/api/v1` becomes `ws://host/api/v1/ws`.
  static Uri socketUrl(String apiBaseUrl) {
    final base = Uri.parse(apiBaseUrl);
    return base.replace(scheme: base.scheme == 'https' ? 'wss' : 'ws', path: '${base.path}/ws');
  }

  final Uri url;

  /// A currently valid access token, or null when signed out.
  final Future<String?> Function() token;
  final SocketOpener open;
  final void Function(String event) onEvent;
  final Duration retry;

  static const _housekeeping = {'ready', 'pong', 'subscribed', 'unsubscribed', 'error'};
  static const _maxRetry = Duration(minutes: 1);

  final _orders = <String, int>{};
  RealtimeSocket? _socket;
  StreamSubscription<Object?>? _subscription;
  Timer? _reconnect;
  Timer? _ping;
  int _failures = 0;
  bool _ready = false;
  bool _disposed = false;

  Future<void> start() async {
    if (_disposed) return;
    try {
      final access = await token();
      if (_disposed || access == null) return;
      final socket = _socket = open(url);
      _subscription = socket.messages.listen(
        _receive,
        onError: (Object _) => _lost(),
        onDone: _lost,
        cancelOnError: true,
      );
      socket.send(jsonEncode({'type': 'auth', 'token': access}));
    } catch (_) {
      // Offline or the server is restarting: try again later.
      _lost();
    }
  }

  /// Receive events about an order while at least one screen shows it.
  void watch(String orderId) {
    _orders.update(orderId, (n) => n + 1, ifAbsent: () => 1);
    if (_orders[orderId] == 1) _subscribe('subscribe', orderId);
  }

  void unwatch(String orderId) {
    final count = _orders[orderId];
    if (count == null) return;
    if (count > 1) {
      _orders[orderId] = count - 1;
    } else {
      _orders.remove(orderId);
      _subscribe('unsubscribe', orderId);
    }
  }

  void dispose() {
    _disposed = true;
    _reconnect?.cancel();
    _drop();
  }

  void _subscribe(String type, String orderId) {
    if (_ready) _socket?.send(jsonEncode({'type': type, 'order_id': orderId}));
  }

  void _receive(Object? message) {
    final Object? frame;
    try {
      frame = jsonDecode('$message');
    } on FormatException {
      return;
    }
    if (frame is! Map) return;
    final event = '${frame['event']}';
    if (event == 'ready') {
      _ready = true;
      _failures = 0;
      for (final id in _orders.keys) {
        _subscribe('subscribe', id);
      }
      _ping = Timer.periodic(const Duration(seconds: 30), (_) => _socket?.send(jsonEncode({'type': 'ping'})));
    } else if (!_housekeeping.contains(event)) {
      onEvent(event);
    }
  }

  void _drop() {
    _ready = false;
    _ping?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    _socket?.close();
    _socket = null;
  }

  void _lost() {
    _drop();
    if (_disposed) return;
    final wait = retry * (1 << _failures.clamp(0, 6));
    _failures++;
    _reconnect?.cancel();
    _reconnect = Timer(wait > _maxRetry ? _maxRetry : wait, start);
  }
}
