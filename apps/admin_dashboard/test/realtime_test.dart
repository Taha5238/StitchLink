import 'package:admin_dashboard/core/realtime.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late List<FakeSocket> sockets;
  late List<String> events;

  RealtimeClient client({Future<String?> Function()? token}) => RealtimeClient(
    url: Uri.parse('ws://api.test/ws'),
    token: token ?? () async => 'access',
    open: (_) {
      final socket = FakeSocket();
      sockets.add(socket);
      return socket;
    },
    onEvent: events.add,
    retry: const Duration(milliseconds: 5),
  );

  setUp(() {
    sockets = [];
    events = [];
  });

  Future<void> pause([int ms = 1]) => Future<void>.delayed(Duration(milliseconds: ms));

  test('builds the socket address from the API address', () {
    expect('${RealtimeClient.socketUrl('http://localhost:8010/api/v1')}', 'ws://localhost:8010/api/v1/ws');
    expect('${RealtimeClient.socketUrl('https://api.example.com/api/v1')}', 'wss://api.example.com/api/v1/ws');
  });

  test('authenticates in the first frame, never in the address', () async {
    final realtime = client()..start();
    addTearDown(realtime.dispose);
    await pause();
    expect(sockets.single.sent.single, {'type': 'auth', 'token': 'access'});
  });

  test('reports data events only and restores subscriptions after reconnecting', () async {
    final realtime = client()..watch('order-1');
    addTearDown(realtime.dispose);
    await realtime.start();
    sockets.single
      ..emit('ready')
      ..emit('pong')
      ..emit('order.updated');
    await pause();
    expect(events, ['order.updated']);
    expect(sockets.single.sent.last, {'type': 'subscribe', 'order_id': 'order-1'});

    await sockets.single.server.close();
    await pause(30);
    expect(sockets, hasLength(2));
    sockets.last.emit('ready');
    await pause();
    expect(sockets.last.sent.last, {'type': 'subscribe', 'order_id': 'order-1'});
  });

  test('unsubscribes only when the last screen stops watching', () async {
    final realtime = client();
    addTearDown(realtime.dispose);
    await realtime.start();
    sockets.single.emit('ready');
    await pause();
    realtime
      ..watch('o')
      ..watch('o')
      ..unwatch('o');
    expect(sockets.single.sent.where((f) => f['type'] == 'unsubscribe'), isEmpty);
    realtime.unwatch('o');
    expect(sockets.single.sent.last, {'type': 'unsubscribe', 'order_id': 'o'});
  });

  test('stays closed when signed out and after disposal', () async {
    final signedOut = client(token: () async => null);
    await signedOut.start();
    expect(sockets, isEmpty);

    final realtime = client();
    await realtime.start();
    realtime.dispose();
    await pause(20);
    expect(sockets.single.closed, isTrue);
    expect(sockets, hasLength(1));
  });
}
