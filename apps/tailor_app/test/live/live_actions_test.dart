/// Performs the tailor's main tasks through the UI against a running backend, then checks the result
/// through the API. Creates records named "Live ..." in the development database.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_features/testing.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:tailor_app/app/router.dart';
import 'package:tailor_app/app/spec.dart';
import 'package:tailor_app/domain/tailor_api.dart';
import 'package:tailor_app/main.dart';

/// The development server writes one-time codes to its log instead of sending them.
const _serverLog = String.fromEnvironment('LIVE_LOG');

Future<List<JsonMap>> _rows(LiveApp app, Query query) async => asRows(await app.data.read(query));

Future<JsonMap> _one(LiveApp app, Query query) async => asMap(await app.data.read(query));

Future<JsonMap?> _orderIn(LiveApp app, String status) async {
  final rows = (await app.data.page(Queries.orders().withParams({'status': status, 'page_size': 50}))).items;
  return rows.isEmpty ? null : _one(app, Queries.order('${rows.first['id']}'));
}

String _codeFor(String phone) {
  final lines = File(_serverLog).readAsLinesSync().where((l) => l.contains('to=$phone'));
  return RegExp(r'\b(\d{6})\b').firstMatch(lines.last.split('body=').last)!.group(1)!;
}

void main() {
  final binding = initLiveBinding();

  void live(String name, Future<void> Function(LiveApp app) body, {String? phone = livePhone}) => testWidgets(
    name,
    (tester) => LiveApp.run(
      tester,
      binding,
      app: const TailorApp(useGoogleFonts: false),
      router: routerProvider,
      spec: tailorSpec,
      phone: phone,
      body: body,
    ),
    skip: liveApi.isEmpty,
    timeout: const Timeout(Duration(minutes: 6)),
  );

  live('a new tailor registers, sets up a workshop and submits it for verification', phone: null, (app) async {
    final suffix = DateTime.now().millisecondsSinceEpoch % 10000000;
    final phone = '+92333${suffix.toString().padLeft(7, '0')}';
    await app.press('Create Account');
    await app.type('Full Name', 'Live Tailor');
    await app.type('Mobile Number', phone);
    await app.type('Password', livePassword);
    await app.type('Confirm Password', livePassword);
    await app.tap(find.byType(Checkbox));
    await app.press('Create Account');
    await app.tester.enterText(find.byType(TextField).last, _codeFor(phone));
    await app.settle();

    await app.press('Get Started');
    await app.press('Male');
    await app.press('Next');
    await app.type('Workshop Name', 'Live Workshop $suffix');
    await app.type('Experience (Years)', '6');
    await app.press('Next');
    await app.type('Address', 'Shop 12, Main Market');
    await app.type('City', 'Lahore');
    await app.type('Area / Locality', 'Johar Town');
    await app.press('Next');
    await app.press("Men's Wear");
    await app.press('Next');
    await app.press('Shirt Stitching');
    await app.press('Save Service');
    await app.press('Next');
    await app.press('Next');
    await app.press('Add More');
    await app.press('Next');
    await app.press('CNIC (Front Side)');
    await app.press('CNIC (Back Side)');
    await app.press('Next');
    await app.press('Submit for Verification');
    expect(find.text('Verification Pending'), findsWidgets);
    final record = await _one(app, Queries.me());
    expect(record['verification_status'], 'submitted');
    expect(record.child('workshop').rows('services'), hasLength(1));
  });

  live('workshop settings, capacity, calendar, closure and portfolio', (app) async {
    final before = (await _one(app, Queries.me())).child('workshop');
    await app.open('/workshop/acceptance');
    await app.tap(find.byTooltip('Increase Maximum Orders per Day'));
    await app.press('Save Settings');
    var shop = (await _one(app, Queries.me())).child('workshop');
    expect(shop['max_orders_per_day'], before.number('max_orders_per_day') + 1);

    await app.open('/workshop/capacity');
    await app.tap(find.byTooltip('Increase Weekly Order Capacity'));
    await app.press('Save Capacity');
    expect(find.text('Availability Updated!'), findsOneWidget);

    await app.open('/workshop/calendar');
    await app.tap(find.byTooltip('Next month'));
    await app.press('15');
    await app.press('Closed');
    await app.press('Update Availability');
    expect(find.text('Availability Updated!'), findsOneWidget);

    await app.open('/workshop/holidays');
    await app.press('Add Holiday / Leave');
    await app.type('Title', 'Live Holiday');
    await app.press('From Date');
    await app.press('OK');
    await app.press('To Date');
    await app.press('OK');
    await app.press('Save');
    expect((await _rows(app, Queries.closures())).where((c) => c['title'] == 'Live Holiday'), isNotEmpty);
    await app.tap(find.byTooltip('Remove Live Holiday'));
    await app.press('Remove');
    expect((await _rows(app, Queries.closures())).where((c) => c['title'] == 'Live Holiday'), isEmpty);

    final photos = (await _rows(app, Queries.portfolio())).length;
    await app.open('/portfolio');
    await app.press('Add More');
    expect(await _rows(app, Queries.portfolio()), hasLength(photos + 1));
    await app.tap(find.byTooltip('Remove photo').last);
    await app.press('Remove');
    expect(await _rows(app, Queries.portfolio()), hasLength(photos));

    await app.open('/workshop/hours');
    await app.press('Save Working Hours');
    expect(find.text('Availability Updated!'), findsOneWidget);
    await app.open('/workshop/edit/information');
    await app.type('About your workshop', 'Live description of the workshop.');
    await app.press('Save Changes');
    shop = (await _one(app, Queries.me())).child('workshop');
    expect(shop['description'], 'Live description of the workshop.');
  });

  live('accepting a request', (app) async {
    final requests = await _rows(app, Queries.requests());
    if (requests.isEmpty) {
      markTestSkipped('No open request for this workshop');
      return;
    }
    final id = '${requests.first['id']}';
    await app.open('/requests/$id');
    await app.press('Accept');
    await app.press('Accept Order');
    expect(find.text('Order Accepted!'), findsOneWidget);
    expect((await _one(app, Queries.order(id)))['accepted_at'], isNotNull);
  });

  live('progress, quality inspection and ready for pickup', (app) async {
    final order = await _orderIn(app, 'in_production');
    expect(order, isNotNull, reason: 'run backend/scripts/scenario.py first');
    final id = '${order!['id']}';
    await app.open('/orders/$id/clarification');
    await app.type('Your question', 'Live question about the sleeve length');
    await app.press('Send Request');
    expect(await _rows(app, Queries.clarifications(id)), isNotEmpty);
    await app.open('/orders/$id/history');
    await app.press('Open Chat');
    await app.type('Message', 'Live message from the tailor');
    await app.tap(find.byTooltip('Send'));
    expect(find.text('Live message from the tailor'), findsWidgets);

    await app.open('/orders/$id/progress');
    await app.press('Update Progress');
    await app.press('Finishing');
    await app.press('Continue');
    await app.press('Add Photo');
    await app.type('Production Notes', 'Live: finishing the collar');
    await app.press('Save Update');
    expect((await _one(app, Queries.production(id)))['stage'], 'finishing');

    await app.open('/orders/$id/quality');
    for (final item in await _rows(app, Queries.checklist())) {
      await app.press('${item['label']}');
    }
    await app.press('Confirm Quality');
    expect(find.text('Work Completed'), findsOneWidget);
    await app.press('Continue to Ready for Pickup');
    await app.press('Yes, Mark Ready');
    expect((await _one(app, Queries.order(id)))['status'], 'ready');
  });

  live('measurement update and confirmation', (app) async {
    final profiles = await _rows(app, Queries.measurementProfiles());
    expect(profiles, isNotEmpty);
    final id = '${profiles.first['id']}';
    final versions = (await _one(app, Queries.measurementProfile(id))).rows('versions').length;
    await app.open('/measurements/$id');
    await app.press('Update Measurements');
    await app.type('Measurement Notes', 'Live: one inch extra at the waist');
    await app.press('Save Measurements');
    final after = await _one(app, Queries.measurementProfile(id));
    expect(after.rows('versions'), hasLength(versions + 1));
  });

  live('payment method, review response, ticket and profile', (app) async {
    await app.open('/earnings/methods');
    await app.press('Add New Payment Method');
    await app.type('Bank Name', 'Live Bank');
    await app.type('Account Title', 'Live Account');
    await app.type('Account Number', '0011223344556');
    await app.press('Save');
    var methods = await _rows(app, WalletQueries.methods());
    final added = methods.where((m) => m['bank_name'] == 'Live Bank');
    expect(added, isNotEmpty);
    expect(added.first.values.join(), isNot(contains('0011223344556')));
    await app.tap(find.byTooltip('Remove payment method').last);
    await app.press('Remove');

    final reviews = (await app.data.page(Queries.reviews())).items;
    if (reviews.isNotEmpty) {
      final id = '${reviews.first['id']}';
      await app.open('/ratings/reviews/$id/respond');
      await app.type('Your Response', 'Live: thank you for your order');
      await app.press('Post Response');
      expect((await _one(app, Queries.review(id)))['response'], 'Live: thank you for your order');
    } else {
      debugPrint('checked: no review to answer');
    }

    await app.open('/help/new-ticket');
    await app.type('Subject', 'Live tailor ticket');
    await app.type('Describe the problem', 'Checking that tailors can ask for help.');
    await app.press('Submit');
    expect(find.text('Ticket Details'), findsOneWidget);

    await app.open('/settings/profile');
    await app.press('Male');
    await app.press('Save Changes');
    await app.open('/notifications/preferences');
    await app.tap(find.widgetWithText(SwitchListTile, 'Push Notifications'));
    await app.tap(find.widgetWithText(SwitchListTile, 'Push Notifications'));
  });
}
