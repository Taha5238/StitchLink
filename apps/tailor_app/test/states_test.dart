/// Sign-in routing, confirmations, failure states and actions that need data the live suite cannot
/// create on demand.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:stitchlink_mobile_kit/testing.dart';
import 'package:tailor_app/app/gate.dart';
import 'package:tailor_app/app/router.dart';
import 'package:tailor_app/app/spec.dart';
import 'package:tailor_app/features/orders/order_pages.dart';
import 'package:tailor_app/main.dart';

const _user = AccountUser(id: 'u1', fullName: 'Ahmed Raza');

class _Session extends SessionViewModel {
  _Session(this.initial);

  final SessionState initial;

  @override
  SessionState build() => initial;

  @override
  Future<void> ended(String notice) async => state = SignedOut(notice: notice);

  @override
  Future<void> signOut() async => state = const SignedOut();
}

Map<String, Object?> _tailor(String status, {String? reason}) => {
  'verification_status': status,
  'rejection_reason': reason,
  'code': 'TR-1',
  'experience_years': 8,
  'portfolio_count': 0,
  'missing': <String>[],
  'documents': <Object>[],
  'user': {'full_name': 'Ahmed Raza'},
  'workshop': {'name': 'Raza Tailors', 'accepting_orders': true, 'max_orders_per_day': 5, 'min_order_value': '0'},
};

const _order = {
  'id': 'o1',
  'code': 'SL-1',
  'title': 'Shirt',
  'customer_name': 'Ayesha Khan',
  'status': 'assigned',
  'order_type': 'stitching',
  'total': '2500.00',
  'accepted_at': '2030-01-01T00:00:00Z',
  'due_date': '2030-01-10',
  'delivery_method': 'self',
  'payment_method': 'cash_on_delivery',
  'payment_status': 'unpaid',
  'items': <Object>[],
  'images': <Object>[],
};

class _App {
  _App(this.tester, this.data, this.container);

  final WidgetTester tester;
  final FakeData data;
  final ProviderContainer container;
  GoRouter get router => container.read(routerProvider);

  static Future<_App> start(
    WidgetTester tester, {
    String status = 'approved',
    SessionState session = const SignedIn(_user),
    Map<String, Object?> responses = const {},
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = FakeData({
      '/tailors/me': _tailor(status),
      '/notifications/counts': {'unread': 0},
      '/me/profile': {'full_name': 'Ahmed Raza', 'theme': 'light'},
      '/analytics/tailor/dashboard': {
        'active_orders': 1,
        'new_requests': 0,
        'due_today': 0,
        'earnings': <String, Object>{},
      },
      '/orders': <Object>[],
      ...responses,
    });
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appSpecProvider.overrideWithValue(tailorSpec),
          sessionProvider.overrideWith(() => _Session(session)),
          dataRepositoryProvider.overrideWithValue(data),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          signedInProvider.overrideWith((ref) => ref.watch(sessionProvider) is SignedIn),
          realtimeProvider.overrideWithValue(null),
          imagePickerProvider.overrideWithValue(
            (context, {bool cameraFirst = false}) async => (bytes: Uint8List(8), name: 'photo.jpg'),
          ),
        ],
        child: const TailorApp(useGoogleFonts: false),
      ),
    );
    // The splash screen spins while the session is starting, so it never settles.
    session is Starting ? await tester.pump() : await tester.pumpAndSettle();
    return _App(tester, data, ProviderScope.containerOf(tester.element(find.byType(TailorApp))));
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

  Future<void> type(String label, String text) async {
    final field = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, text);
    await tester.pumpAndSettle();
  }
}

void main() {
  test('an unverified workshop is held in registration', () {
    expect(verificationGate(null, '/home'), '/loading');
    expect(verificationGate('draft', '/orders/o1'), '/registration');
    expect(verificationGate('draft', '/help/faq'), isNull);
    expect(verificationGate('submitted', '/home'), '/pending');
    expect(verificationGate('rejected', '/registration'), isNull);
    expect(verificationGate('approved', '/pending'), '/home');
    expect(verificationGate('approved', '/workshop'), isNull);
  });

  test('due dates count whole days', () {
    final today = DateTime(2030, 1, 10, 23);
    expect(daysLeft('2030-01-12', today), 2);
    expect(daysLeft('2030-01-09', today), -1);
  });

  testWidgets('splash, onboarding and sign-in follow the session', (tester) async {
    await _App.start(tester, session: const Starting());
    expect(find.textContaining('Your Workshop'), findsOneWidget);
  });

  testWidgets('the introduction ends on the sign-in screen', (tester) async {
    final app = await _App.start(tester, session: const Onboarding());
    expect(find.textContaining('Receive Orders'), findsOneWidget);
    await app.press('Next');
    await app.press('Next');
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('registration, code and password reset screens render', (tester) async {
    final app = await _App.start(tester, session: const SignedOut());
    expect(find.text('Welcome Back'), findsOneWidget);
    await app.press('Create Account');
    expect(find.text('Create Tailor Account'), findsOneWidget);
    app.router.go('/forgot-password');
    await tester.pumpAndSettle();
    await app.press('Send Code');
    expect(find.text('Enter your email or mobile number.'), findsOneWidget);
    app.router.go('/reset-password?id=a');
    await tester.pumpAndSettle();
    expect(find.text('Update Password'), findsOneWidget);
  });

  testWidgets('a new account is asked for its code', (tester) async {
    await _App.start(
      tester,
      session: const Verifying('0300', OtpInfo(destination: '+920000000000', length: 6, resendIn: 0)),
    );
    expect(find.text('Verify Your Number'), findsOneWidget);
  });

  testWidgets('a rejected application shows the reason', (tester) async {
    await _App.start(
      tester,
      status: 'rejected',
      responses: {'/tailors/me': _tailor('rejected', reason: 'CNIC photo is unreadable.')},
    );
    expect(find.text('Application Not Approved'), findsOneWidget);
    expect(find.text('CNIC photo is unreadable.'), findsOneWidget);
    expect(find.text('Update & Resubmit'), findsOneWidget);
  });

  testWidgets('an ended session says so', (tester) async {
    await _App.start(tester, session: const SignedOut(notice: sessionExpiredNotice));
    expect(find.text('Session Expired'), findsOneWidget);
  });

  testWidgets('rejecting a request sends the chosen reason', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/orders/o1': {..._order, 'status': 'awaiting_acceptance', 'accepted_at': null},
      },
    );
    await app.open('/requests/o1');
    await app.press('Reject');
    await app.press('Too much work right now');
    expect(app.data.command('POST /assignments/orders/o1/reject').body, {'reason': 'Too much work right now'});
  });

  testWidgets('cancelling an accepted order is confirmed first', (tester) async {
    final app = await _App.start(tester, responses: {'/orders/o1': _order});
    await app.open('/orders/o1');
    await app.tap(find.byTooltip('Order options'));
    await app.press('Cancel Accepted Order');
    await app.press('Cannot meet the deadline');
    await app.press('Keep Order');
    expect(app.data.calls, isEmpty);
    await app.tap(find.byTooltip('Order options'));
    await app.press('Cancel Accepted Order');
    await app.press('Cannot meet the deadline');
    await app.press('Yes, Cancel');
    expect(app.data.calls, ['POST /assignments/orders/o1/withdraw']);
  });

  testWidgets('a cash order collected at the shop records the payment', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/orders/o1': {..._order, 'status': 'ready'},
      },
    );
    await app.open('/orders/o1');
    await app.press('Hand Over to Customer');
    await app.press('Yes, Handed Over');
    expect(app.data.command('POST /orders/o1/hand-over').body, {'cash_received': true});
  });

  testWidgets('starting work and a completed order each have their screen', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/orders/o1': {..._order, 'status': 'at_workshop'},
      },
    );
    await app.open('/orders/o1/start');
    await app.press('Yes, Start Work');
    expect(app.data.calls, contains('POST /production/orders/o1/start'));
  });

  testWidgets('a completed order is summarised', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/orders/o1': {..._order, 'status': 'completed'},
      },
    );
    await app.open('/orders/o1/completed');
    expect(find.text('Order Completed!'), findsOneWidget);
  });

  testWidgets('revisions move through their steps', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/orders/o1/fittings': <Object>[],
        '/orders/o1/revisions': [
          {
            'id': 'r1',
            'status': 'requested',
            'changes': ['sleeves'],
            'details': 'Shorter',
            'photo_ids': <String>[],
          },
        ],
      },
    );
    await app.open('/orders/o1/fittings');
    await app.press('Approve');
    expect(app.data.command('POST /orders/o1/revisions/r1').body, {'action': 'approve'});
    await app.press('Decline');
    await app.type('Reason', 'Already as measured');
    await app.press('Send');
    expect(app.data.command('POST /orders/o1/revisions/r1').body, containsPair('note', 'Already as measured'));
  });

  testWidgets('an extension needs a date and a reason', (tester) async {
    final app = await _App.start(tester, responses: {'/orders/o1': _order});
    await app.open('/orders/o1/extension');
    await app.press('Send Request');
    expect(app.data.calls, isEmpty);
    await app.press('New due date');
    await app.press('OK');
    await app.type('Reason', 'Fabric arrived late');
    await app.press('Send Request');
    expect(app.data.calls, ['POST /deadlines/extensions']);
  });

  testWidgets('pausing new requests is confirmed', (tester) async {
    final app = await _App.start(tester);
    await app.open('/workshop/acceptance');
    await app.press('Receive New Order Requests');
    expect(find.text('Pause New Order Requests?'), findsOneWidget);
    await app.press('Pause Requests');
    await app.press('Save Settings');
    expect(app.data.command('PATCH /workshops/me/settings').body, containsPair('accepting_orders', false));
  });

  testWidgets('working hours are saved day by day', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/tailors/me': {
          ..._tailor('approved'),
          'workshop': {
            'hours': [
              {'weekday': 0, 'is_open': true, 'opens': '09:00:00', 'closes': '17:00:00'},
              {'weekday': 5, 'is_open': true, 'opens': '12:00:00', 'closes': '15:00:00'},
            ],
          },
        },
      },
    );
    await app.open('/workshop/hours');
    await app.tap(find.byType(Switch).first);
    await app.press('Save Working Hours');
    final days = (app.data.command('PUT /workshops/me/hours').body! as Map)['days'] as List;
    expect(days.first, {'weekday': 0, 'is_open': false});
    expect(days[5], {'weekday': 5, 'is_open': true, 'opens': '12:00:00', 'closes': '15:00:00'});
  });

  testWidgets('a withdrawal is confirmed and sent once', (tester) async {
    final app = await _App.start(
      tester,
      responses: {
        '/wallet/overview': {'available': '9000.00'},
        '/wallet/methods': [
          {'id': 'm1', 'type': 'bank', 'bank_name': 'Bank', 'account_last4': '1234', 'is_primary': true},
        ],
      },
    );
    await app.open('/earnings/withdraw');
    await app.type('Withdrawal Amount (PKR)', '5000');
    await app.press('Request Withdrawal');
    await app.tap(find.widgetWithText(FilledButton, 'Request Withdrawal').last);
    final command = app.data.command('POST /wallet/withdrawals');
    expect(command.body, {'amount': 5000, 'payout_method_id': 'm1'});
    expect(command.idempotencyKey, isNotEmpty);
  });

  testWidgets('logout, deactivation and deletion are confirmed', (tester) async {
    final app = await _App.start(tester);
    await app.open('/settings/account');
    await app.press('Deactivate Account');
    expect(find.text('Deactivate Account?'), findsOneWidget);
    await app.press('Cancel');
    await app.press('Delete My Account');
    await app.type('Password', 'Secret-Pass-1');
    await app.press('Delete Account');
    expect(app.data.calls, ['POST /me/delete']);
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('logging out asks first', (tester) async {
    final app = await _App.start(tester);
    await app.open('/settings');
    await app.press('Log Out');
    expect(find.text('Logout from StitchLink?'), findsOneWidget);
    await app.press('Logout');
    expect(find.text('Welcome Back'), findsOneWidget);
  });

  testWidgets('no connection, no requests and server errors have their states', (tester) async {
    final app = await _App.start(tester, responses: {'/assignments/requests': <Object>[]});
    app.data.failures['GET /assignments/requests'] = const ApiException('Offline.', code: 'network');
    await app.open('/requests');
    expect(find.text('No Internet Connection'), findsOneWidget);
    app.data.failures['GET /assignments/requests'] = const ApiException('Broken.');
    await app.press('Try Again');
    expect(find.text('Something Went Wrong'), findsOneWidget);
    app.data.failures.clear();
    await app.press('Try Again');
    expect(find.text('No Orders'), findsOneWidget);
  });
}
