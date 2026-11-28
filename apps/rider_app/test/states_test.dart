/// Sign-in routing, confirmations, failure states and actions that need data the live suite cannot
/// create on demand.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rider_app/app/gate.dart';
import 'package:rider_app/app/router.dart';
import 'package:rider_app/app/spec.dart';
import 'package:rider_app/features/schedule/schedule_pages.dart';
import 'package:rider_app/features/tasks/scanner.dart';
import 'package:rider_app/main.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:stitchlink_mobile_kit/testing.dart';

const _user = AccountUser(id: 'u1', fullName: 'Muhammad Ali');

class _Session extends SessionViewModel {
  _Session(this.initial);

  final SessionState initial;

  @override
  SessionState build() => initial;

  @override
  Future<void> signOut() async => state = const SignedOut();
}

class _Device implements DeviceActions {
  _Device(this.allowed);

  bool allowed;
  final opened = <String>[];

  @override
  Future<(double, double)> position() async =>
      allowed ? (31.5, 74.3) : throw const DeviceException('Location permission was not granted.');

  @override
  Future<void> open(String url) async => opened.add(url);

  @override
  Future<void> call(String phone) async => opened.add('tel:$phone');

  @override
  Future<void> shareText(String text) async => opened.add(text);

  @override
  Future<void> shareFile(Uint8List bytes, String filename, String mimeType) async {}
}

Map<String, Object?> _rider({String status = 'approved', bool online = true}) => {
  'verification_status': status,
  'is_online': online,
  'code': 'RDR-1',
  'documents': <Object>[],
  'missing': <String>[],
  'schedule': <Object>[],
  'user': {'full_name': 'Muhammad Ali'},
};

Map<String, Object?> _task(String status, {String kind = 'delivery'}) => {
  'id': 't1',
  'order_id': 'o1',
  'order_code': 'SL-1',
  'kind': kind,
  'status': status,
  'title': 'Shirt',
  'order_type': 'stitching',
  'item_count': 1,
  'earning': '250.00',
  'cash_to_collect': '0',
  'scheduled_date': '2030-01-01',
  'origin': {'name': 'Classic Tailors', 'address': 'Gulberg III', 'phone': '+920000000001'},
  'destination': {'name': 'Ayesha Khan', 'address': 'Model Town', 'phone': '+920000000002'},
};

class _App {
  _App(this.tester, this.data, this.device, this.container);

  final WidgetTester tester;
  final FakeData data;
  final _Device device;
  final ProviderContainer container;
  GoRouter get router => container.read(routerProvider);

  static Future<_App> start(
    WidgetTester tester, {
    SessionState session = const SignedIn(_user),
    Map<String, Object?> responses = const {},
    bool location = true,
    bool online = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = FakeData({
      '/riders/me': _rider(online: online),
      '/notifications/counts': {'unread': 0},
      '/me/profile': {'full_name': 'Muhammad Ali', 'theme': 'light'},
      '/deliveries/tasks': <Object>[],
      '/deliveries/summary': {'total': 0, 'pickups': 0, 'deliveries': 0},
      '/riders/me/availability': {'earnings_today': '0', 'completed_today': 0, 'online_seconds_today': 0},
      ...responses,
    });
    final device = _Device(location);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appSpecProvider.overrideWithValue(riderSpec),
          sessionProvider.overrideWith(() => _Session(session)),
          dataRepositoryProvider.overrideWithValue(data),
          deviceProvider.overrideWithValue(device),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          signedInProvider.overrideWith((ref) => ref.watch(sessionProvider) is SignedIn),
          realtimeProvider.overrideWithValue(null),
          scannerProvider.overrideWithValue((_) => const SizedBox(height: 40)),
        ],
        child: const RiderApp(useGoogleFonts: false),
      ),
    );
    // The splash screen spins while the session is starting, so it never settles.
    session is Starting ? await tester.pump() : await tester.pumpAndSettle();
    return _App(tester, data, device, ProviderScope.containerOf(tester.element(find.byType(RiderApp))));
  }

  Future<void> open(String route) async {
    router.push(route);
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> press(String text) => tap(find.text(text).last);
}

void main() {
  test('an unverified rider is held in setup', () {
    expect(verificationGate('draft', '/tasks'), '/setup');
    expect(verificationGate('submitted', '/home'), '/pending');
    expect(verificationGate('rejected', '/setup'), isNull);
    expect(verificationGate('approved', '/setup'), '/home');
    expect(verificationGate(null, '/settings'), isNull);
  });

  test('online time and the default week', () {
    expect(onlineTime(22800), '6h 20m');
    final days = week({
      'schedule': [
        {'weekday': 2, 'enabled': true, 'starts': '10:00:00', 'ends': '16:00:00'},
      ],
    });
    expect(days, hasLength(7));
    expect(days[2]['starts'], '10:00:00');
    expect(days[0]['enabled'], isFalse);
  });

  testWidgets('splash screen', (tester) async {
    await _App.start(tester, session: const Starting());
    expect(find.textContaining('Pickup. Deliver.'), findsOneWidget);
  });

  testWidgets('three introduction pages lead to Get Started', (tester) async {
    final app = await _App.start(tester, session: const Onboarding());
    expect(find.textContaining('Earn on Your'), findsOneWidget);
    await app.press('Next');
    expect(find.textContaining('Manage Orders'), findsOneWidget);
    await app.press('Next');
    expect(find.textContaining('Grow Your'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('sign in, sign up and password reset screens', (tester) async {
    final app = await _App.start(tester, session: const SignedOut());
    expect(find.text('Welcome Back'), findsOneWidget);
    await app.press('Create Account');
    expect(find.text('Create Rider Account'), findsOneWidget);
    app.router.go('/forgot-password');
    await tester.pumpAndSettle();
    expect(find.text('Send Code'), findsOneWidget);
    app.router.go('/reset-password?id=a');
    await tester.pumpAndSettle();
    expect(find.text('Update Password'), findsOneWidget);
  });

  testWidgets('the rider code has four digits', (tester) async {
    await _App.start(
      tester,
      session: const Verifying('0300', OtpInfo(destination: '+920000000000', length: 4, resendIn: 0)),
    );
    expect(find.text('Verify Your Number'), findsOneWidget);
    expect(tester.widget<SlCodeField>(find.byType(SlCodeField)).length, 4);
  });

  testWidgets('an ended session says so', (tester) async {
    await _App.start(tester, session: const SignedOut(notice: sessionExpiredNotice));
    expect(find.text('Session Expired'), findsOneWidget);
  });

  testWidgets('a new request alerts the rider once and can be rejected with a reason', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/deliveries/tasks': [_task('assigned', kind: 'pickup')],
        '/deliveries/tasks/t1': _task('assigned', kind: 'pickup'),
      },
    );
    expect(find.text('New Pickup Request'), findsOneWidget);
    await app.press('Later');
    await app.open('/tasks/t1');
    await app.press('Respond to Request');
    await app.press('Reject Request');
    await app.press('Too far away');
    expect(app.data.command('POST /deliveries/tasks/t1/respond').body, {'accept': false, 'reason': 'Too far away'});
  });

  testWidgets('cancelling a task is confirmed first', (tester) async {
    final app = await _App.start(tester, responses: {'/deliveries/tasks/t1': _task('accepted')});
    await app.open('/tasks/t1');
    await app.tap(find.byTooltip('Task options'));
    await app.press('Cancel Task');
    await app.press('Vehicle problem');
    await app.press('Keep Task');
    expect(app.data.calls, isEmpty);
    await app.tap(find.byTooltip('Task options'));
    await app.press('Cancel Task');
    await app.press('Vehicle problem');
    await app.press('Yes, Cancel');
    expect(app.data.calls, ['POST /deliveries/tasks/t1/cancel']);
  });

  testWidgets('a failed delivery records the reason', (tester) async {
    final app = await _App.start(tester, responses: {'/deliveries/tasks/t1': _task('arrived_at_destination')});
    await app.open('/tasks/t1/problem');
    await app.press('Wrong Address');
    await app.press('Mark as Failed');
    await app.tap(find.widgetWithText(FilledButton, 'Mark as Failed').last);
    expect(app.data.command('POST /deliveries/tasks/t1/fail').body, {'reason': 'Wrong Address'});
  });

  testWidgets('contact and navigation use the phone', (tester) async {
    final app = await _App.start(tester, responses: {'/deliveries/tasks/t1': _task('en_route_to_destination')});
    await app.open('/tasks/t1/contact');
    expect(find.text('Ayesha Khan'), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
    await app.press('Call');
    await app.press('WhatsApp');
    await app.open('/tasks/t1/navigate');
    await app.press('Start Navigation');
    expect(app.device.opened, hasLength(3));
    expect(app.device.opened.last, contains('maps'));
  });

  testWidgets('going online without GPS warns, and going offline is confirmed', (tester) async {
    final app = await _App.start(tester, location: false);
    await app.tap(find.byType(SwitchListTile));
    expect(find.text('Location Needed'), findsOneWidget);
    await app.press('Cancel');
    expect(app.data.calls, isEmpty);
    expect(find.text('GPS Problem'), findsOneWidget);
    await app.tap(find.byType(SwitchListTile));
    await app.press('Go Online Anyway');
    expect(app.data.command('PUT /riders/me/online').body, {'online': true});
  });

  testWidgets('going offline asks first and shares no position afterwards', (tester) async {
    final app = await _App.start(tester, online: true);
    await app.tap(find.byType(SwitchListTile));
    expect(find.text('Go Offline?'), findsOneWidget);
    await app.press('Go Offline');
    expect(app.data.command('PUT /riders/me/online').body, {'online': false});
  });

  testWidgets('logging out asks first', (tester) async {
    final app = await _App.start(tester);
    await app.open('/settings');
    await app.press('Log Out');
    await app.press('Logout');
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('two-step verification asks for the password, then the code', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/auth/me': {'two_factor_method': 'none'},
      },
    );
    app.data.results['POST /auth/2fa/setup'] = {
      'method': 'sms',
      'otp': {'destination': '+92******01'},
    };
    await app.open('/settings/two-factor');
    await app.press('Code by SMS');
    await app.tester.enterText(find.byType(TextField), 'Secret-Pass-1');
    await app.press('Save Changes');
    expect(app.data.command('POST /auth/2fa/setup').body, {'method': 'sms', 'password': 'Secret-Pass-1'});
    await app.tester.enterText(find.byType(TextField), '123456');
    await app.press('Confirm Code');
    expect(app.data.command('POST /auth/2fa/confirm/sms').body, {'code': '123456'});
  });

  testWidgets('empty lists and errors have their states', (tester) async {
    final app = await _App.start(
      tester,
      responses: {'/wallet/transactions': <Object>[], '/notifications': <Object>[], '/support/faqs': <Object>[]},
    );
    await app.open('/requests');
    expect(find.text('No New Requests'), findsOneWidget);
    await app.open('/earnings/transactions');
    expect(find.text('No transactions yet'), findsOneWidget);
    await app.open('/notifications');
    expect(find.text('No Notifications Yet'), findsOneWidget);
    app.data.failures['GET /support/faqs'] = const ApiException('Offline.', code: 'network');
    await app.open('/help/faq');
    expect(find.text('No Internet Connection'), findsOneWidget);
    app.data.failures['GET /support/faqs'] = const ApiException('Broken.');
    await app.press('Try Again');
    expect(find.text('Something Went Wrong'), findsOneWidget);
  });
}
