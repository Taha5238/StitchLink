/// Performs the rider's main tasks through the UI against a running backend. The first test is the
/// whole life of an order across the customer, tailor and rider roles.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider_app/app/router.dart';
import 'package:rider_app/app/spec.dart';
import 'package:rider_app/domain/rider_api.dart';
import 'package:rider_app/features/tasks/scanner.dart';
import 'package:rider_app/main.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_features/testing.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'others.dart';

/// The development server writes one-time codes to its log instead of sending them.
const _serverLog = String.fromEnvironment('LIVE_LOG');

Future<List<JsonMap>> _rows(LiveApp app, Query query) async => asRows(await app.data.read(query));

Future<JsonMap> _one(LiveApp app, Query query) async => asMap(await app.data.read(query));

/// The rider's open trip for an order, waiting for the server to create it.
Future<JsonMap> _trip(LiveApp app, String orderId) async {
  for (final scope in ['requests', 'active']) {
    final found = (await _rows(app, Queries.tasks(scope))).where((t) => t['order_id'] == orderId);
    if (found.isNotEmpty) return found.first;
  }
  throw StateError('No trip was offered to this rider for $orderId.');
}

String _codeFor(String phone) {
  final lines = File(_serverLog).readAsLinesSync().where((l) => l.contains('to=$phone'));
  return RegExp(r'\b(\d{4,6})\b').firstMatch(lines.last.split('body=').last)!.group(1)!;
}

void main() {
  final binding = initLiveBinding();

  void live(String name, Future<void> Function(LiveApp app) body, {String? phone = livePhone}) => testWidgets(
    name,
    (tester) => LiveApp.run(
      tester,
      binding,
      app: const RiderApp(useGoogleFonts: false),
      router: routerProvider,
      spec: riderSpec,
      // There is no camera here; parcel codes are typed.
      overrides: [scannerProvider.overrideWithValue((_) => const SizedBox(height: 40))],
      phone: phone,
      body: body,
    ),
    skip: liveApi.isEmpty,
    timeout: const Timeout(Duration(minutes: 6)),
  );

  live('order to delivery: pickup, production and delivery with code and cash', (app) async {
    final other = await Actor.signIn('rider', otherRiderPhone);
    await other('PUT', '/riders/me/online', {'online': false});
    addTearDown(() => other('PUT', '/riders/me/online', {'online': true}));
    await app.data.execute(Commands.setOnline(true));
    await app.data.execute(Commands.shareLocation(31.505, 74.345));
    final trip = await Trip.create();

    // pickup: customer to workshop
    var task = await _trip(app, trip.orderId);
    var id = '${task['id']}';
    expect(task.at('origin.phone'), isNull, reason: 'contact details must wait for acceptance');
    await app.open('/tasks/$id');
    await app.press('Respond to Request');
    await app.press('Accept Request');
    await app.press('Start Pickup');
    await app.press('Confirm Arrival');
    await app.press('Scan Order QR Code');
    await app.type('Parcel code', 'WRONG-CODE');
    await app.press('Confirm Code');
    expect((await _one(app, Queries.task(id)))['status'], 'arrived_at_origin');
    final pickupCode = (await trip.order(trip.customer))['pickup_qr_code'] as String;
    await app.type('Parcel code', pickupCode);
    await app.press('Confirm Code');
    await app.press('Head to Workshop');
    await app.press('Confirm Arrival');
    await app.press('Complete Drop-off');
    await app.press('Confirm Drop-off');
    expect(find.text('Pickup Successful!'), findsOneWidget);

    await trip.finishProduction();

    // delivery: workshop to customer
    task = await _trip(app, trip.orderId);
    id = '${task['id']}';
    expect(task['kind'], 'delivery');
    await app.open('/tasks/$id');
    await app.press('Respond to Request');
    await app.press('Accept Request');
    await app.press('Start Delivery');
    await app.press('Confirm Arrival');
    await app.press('Verify Picked Order');
    final deliveryCode = (await trip.order(trip.tailor))['pickup_qr_code'] as String;
    await app.type('Parcel code', deliveryCode);
    await app.press('Confirm Code');
    await app.press('Head to Customer');
    await app.press('Confirm Arrival');
    await app.open('/tasks/$id/contact');
    await app.open('/tasks/$id');
    await app.press('Enter Delivery OTP');
    final otp = '${(await trip.order(trip.customer))['delivery_otp']}';
    final wrong = otp == '0000' ? '1111' : '0000';
    await app.tester.enterText(find.byType(TextField).first, wrong);
    await app.press('Verify OTP');
    expect(find.text('Confirm that you collected the cash.'), findsOneWidget);
    await app.tap(find.byType(Checkbox));
    await app.press('Verify OTP');
    expect((await _one(app, Queries.task(id)))['status'], 'arrived_at_destination');
    await app.tester.enterText(find.byType(TextField).first, otp);
    await app.press('Verify OTP');
    expect(find.text('Delivery Successful!'), findsOneWidget);
    expect((await trip.order(trip.customer))['status'], 'delivered');

    // settlement and review by the customer
    await app.press('Payment Details');
    expect(find.text('Total Earnings'), findsOneWidget);
    await trip.customer('POST', '/orders/${trip.orderId}/confirm-delivery');
    await trip.customer('POST', '/reviews', {'order_id': trip.orderId, 'target': 'rider', 'rating': 5});
    expect((await trip.order(trip.customer))['status'], 'completed');
    final earning = await _one(app, Queries.taskEarning(id));
    expect(earning.number('total'), greaterThan(0));
    await app.open('/performance');
  });

  live('a new rider registers, completes the setup and submits it', phone: null, (app) async {
    final suffix = DateTime.now().millisecondsSinceEpoch % 10000000;
    final phone = '+92334${suffix.toString().padLeft(7, '0')}';
    await app.press('Create Account');
    await app.type('Full Name', 'Live Rider');
    await app.type('Mobile Number', phone);
    await app.type('Password', livePassword);
    await app.type('Confirm Password', livePassword);
    await app.tap(find.byType(Checkbox));
    await app.press('Create Account');
    await app.tester.enterText(find.byType(TextField).last, _codeFor(phone));
    await app.settle();

    await app.press('Start Setup');
    await app.press('Choose from Gallery');
    await app.press('Next');
    await app.press('Date of Birth');
    await app.press('OK');
    await app.press('Male');
    await app.type('City', 'Lahore');
    await app.press('Next');
    await app.type('Vehicle Brand', 'Honda');
    await app.type('Vehicle Model', 'CG 125');
    await app.type('Manufacturing Year', '2022');
    await app.type('Vehicle Color', 'Red');
    await app.type('Registration Number', 'LIV-$suffix');
    await app.press('Next');
    await app.type('CNIC Number', '35202-${suffix.toString().padLeft(7, '0')}-1');
    await app.press('CNIC Expiry Date');
    await app.press('OK');
    await app.press('Next');
    await app.press('CNIC (Front Side)');
    await app.press('CNIC (Back Side)');
    await app.press('Vehicle Registration Book / Card');
    await app.press('Next');
    await app.type('Contact Name', 'Ahmad Raza');
    await app.type('Mobile Number', '+923011234567');
    await app.press('Next');
    await app.press('Submit for Verification');
    expect(find.text('Registration Submitted!'), findsOneWidget);
    final rider = await _one(app, Queries.me());
    expect(rider['verification_status'], 'submitted');
    expect(rider['cnic_masked'], isNot(contains(suffix.toString().padLeft(7, '0'))));
  });

  live('availability, schedule, hours, break and profile', (app) async {
    await app.data.execute(Commands.setOnline(false));
    await app.open('/schedule');
    await app.tap(find.byType(SwitchListTile));
    if (find.text('Go Online Anyway').evaluate().isNotEmpty) await app.press('Go Online Anyway');
    expect((await _one(app, Queries.availability()))['is_online'], isTrue);
    await app.tap(find.byType(SwitchListTile));
    await app.press('Go Offline');
    expect((await _one(app, Queries.availability()))['is_online'], isFalse);

    await app.open('/schedule/online');
    await app.press('Save Changes');
    await app.open('/schedule/week');
    await app.press('Save Schedule');
    await app.open('/schedule/hours');
    await app.press('Every Day');
    await app.press('Save Hours');
    expect((await _one(app, Queries.me())).rows('schedule').where((d) => d['enabled'] == true), hasLength(7));
    await app.open('/schedule/break');
    if (find.text('Break Start').evaluate().isEmpty) await app.tap(find.byType(SwitchListTile));
    await app.press('Save Break Time');
    expect((await _one(app, Queries.me()))['break_enabled'], isTrue);
    await app.open('/schedule/break');
    await app.tap(find.byType(SwitchListTile));
    await app.press('Save Break Time');

    await app.open('/profile/edit/vehicle');
    await app.type('Vehicle Color', 'Black');
    await app.press('Update Vehicle');
    expect((await _one(app, Queries.me())).at('vehicle.color'), 'Black');
    await app.open('/profile/edit/emergency');
    await app.press('Save Changes');
    await app.data.execute(Commands.setOnline(true));
  });

  live('bank account and support ticket', (app) async {
    await app.open('/earnings/methods');
    await app.press('Add New Payment Method');
    await app.type('Bank Name', 'Live Rider Bank');
    await app.type('Account Title', 'Muhammad Ali');
    await app.type('Account Number', '0274010512345678');
    await app.press('Save');
    expect((await _rows(app, WalletQueries.methods())).where((m) => m['bank_name'] == 'Live Rider Bank'), isNotEmpty);
    await app.tap(find.byTooltip('Remove payment method').last);
    await app.press('Remove');

    await app.open('/help/new-ticket');
    await app.type('Subject', 'Live rider ticket');
    await app.type('Describe the problem', 'Checking that riders can ask for help.');
    await app.press('Submit');
    expect(find.text('Ticket Details'), findsOneWidget);
  });
}
