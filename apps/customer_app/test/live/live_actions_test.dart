/// Performs the customer's main tasks through the UI against a running backend, then checks the
/// result through the API. Creates records named "Live ..." in the development database.
library;

import 'package:customer_app/domain/customer_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'harness.dart';

const _phone = Size(390, 844);

Future<List<JsonMap>> _rows(LiveApp app, Query query) async => asRows(await app.data.read(query));

Future<List<JsonMap>> _page(LiveApp app, Query query) async => (await app.data.page(query)).items;

/// Presses Continue on each booking step after [step] has made its choices.
Future<void> _continue(LiveApp app, [Future<void> Function()? step]) async {
  await step?.call();
  await app.press('Continue');
}

Future<void> _pickupSlot(LiveApp app) async {
  await app.press('Pickup Date');
  await app.press('OK');
  await app.press('11:00 AM – 1:00 PM');
}

Future<void> _place(LiveApp app) async {
  await app.press('Confirm Order');
  await app.press('Confirm & Place Order');
}

Finder _tooltip(String text) => find.byTooltip(text);

void main() {
  final binding = initLiveBinding();

  void live(String name, Future<void> Function(LiveApp app) body) => testWidgets(
    name,
    (tester) => LiveApp.run(tester, binding, _phone, body),
    skip: liveApi.isEmpty,
    timeout: const Timeout(Duration(minutes: 5)),
  );

  live('address book add, edit and delete', (app) async {
    await app.open('/addresses');
    await app.press('Add New Address');
    await app.type('City', 'Lahore');
    await app.type('Area / Locality', 'Model Town');
    await app.type('House / Building / Street', 'Live House 7');
    await app.type('Address Label', 'Live Office');
    await app.press('Save Address');
    var saved = (await _rows(app, Queries.addresses())).where((a) => a['title'] == 'Live Office').toList();
    expect(saved, isNotEmpty, reason: 'address not saved');
    await app.open('/addresses/${saved.first['id']}');
    await app.type('Address Label', 'Live Office 2');
    await app.press('Update Address');
    saved = (await _rows(app, Queries.addresses())).where((a) => a['title'] == 'Live Office 2').toList();
    expect(saved, isNotEmpty, reason: 'address not updated');
    await app.open('/addresses/${saved.first['id']}');
    await app.tap(_tooltip('Delete address'));
    await app.press('Delete');
    expect((await _rows(app, Queries.addresses())).where((a) => a['title'] == 'Live Office 2'), isEmpty);
  });

  live('stitching order from category to cancellation', (app) async {
    final before = {for (final o in await _page(app, Queries.orders())) o['id']};
    await app.open('/book/stitching');
    await app.press('Start New Stitching');
    await _continue(app, () => app.press('Shirt'));
    await _continue(app, () => app.press('Formal Shirt'));
    await _continue(app);
    await _continue(app, () => app.press('Mandarin'));
    await app.press('Use This Design');
    await _continue(app, () => app.press('My Fit'));
    await _continue(app, () => app.type('Special instructions', 'Live order: matching thread'));
    await _continue(app);
    await _continue(app);
    await _continue(app);
    await _continue(app);
    await _continue(app, () => _pickupSlot(app));
    await _place(app);
    expect(find.text('Order Placed Successfully!'), findsOneWidget);
    final created = (await _page(app, Queries.orders())).where((o) => !before.contains(o['id'])).toList();
    expect(created, hasLength(1));
    final id = created.single['id'];
    await app.press('View My Order');
    expect(find.text('Order Details'), findsOneWidget);
    await app.open('/orders/$id/cancel');
    await app.press('Request Cancellation');
    await app.press('Yes, Cancel Order');
    final after = asMap(await app.data.read(Queries.order('$id')));
    expect(
      after['status'] == 'cancelled' || after['cancellation_pending'] == true,
      isTrue,
      reason: '${after['status']}',
    );
  });

  live('alteration order with photos and self drop-off', (app) async {
    final before = {for (final o in await _page(app, Queries.orders())) o['id']};
    await app.open('/book/alteration');
    await app.press('Start Alteration');
    await _continue(app, () => app.press('Shirt'));
    await _continue(app, () => app.tap(find.text('Add').first));
    await _continue(app, () => app.press('Shorten Length'));
    await _continue(app, () => app.type('Changes you need', 'Shorten the length by two inches'));
    await _continue(app, () => app.press('Self Drop-off'));
    await _continue(app);
    await _continue(app);
    await _place(app);
    expect(find.text('Alteration Order Placed Successfully!'), findsOneWidget);
    final created = (await _page(app, Queries.orders())).where((o) => !before.contains(o['id']));
    expect(created.single['order_type'], 'alteration');
  });

  live('measurement profile create, edit, compare and delete', (app) async {
    const name = 'Live Fit';
    await app.open('/measurements/new');
    await app.type('Profile Name', name);
    await app.tap(find.byType(DropdownButtonFormField<String>));
    await app.press('Shirt');
    await app.press('Continue');
    for (final MapEntry(:key, :value) in const {
      'Neck': '15',
      'Shoulder': '17.5',
      'Chest': '40',
      'Sleeve': '24',
      'Length': '30',
    }.entries) {
      await app.type(key, value);
    }
    await app.press('Next: Lower Body');
    await app.press('Review');
    await app.press('Save Profile');
    var profile = (await _rows(app, Queries.measurementProfiles())).firstWhere((p) => p['name'] == name);
    final id = '${profile['id']}';
    await app.open('/measurements/$id/edit');
    await app.tester.enterText(find.byType(TextField).first, '15.5');
    await app.press('Next: Lower Body');
    await app.press('Review');
    await app.press('Save Changes');
    profile = asMap(await app.data.read(Queries.measurementProfile(id)));
    expect(profile.rows('versions'), hasLength(2));
    await app.open('/measurements/$id');
    await app.press('History');
    await app.press('Compare Versions');
    expect(find.textContaining('→'), findsWidgets);
    await app.tester.tapAt(const Offset(10, 10));
    await app.settle();
    await app.tap(_tooltip('Profile options'));
    await app.press('Delete profile');
    await app.press('Delete Profile');
    expect((await _rows(app, Queries.measurementProfiles())).where((p) => p['id'] == id), isEmpty);
  });

  live('search, filter, favourite and tailor profile', (app) async {
    await app.open('/explore');
    await app.type('Search tailors, services, designs', 'Classic');
    await app.tap(_tooltip('Search'));
    expect(find.textContaining('Found'), findsOneWidget);
    await app.tap(_tooltip('Filter tailors'));
    await app.press('4.0+');
    await app.press("Men's Wear");
    await app.press('Apply Filters');
    await app.open('/search/results');
    final shop = (await _page(app, Queries.workshops({}))).first;
    final id = '${shop['id']}';
    await app.data.execute(Commands.favorite(id, false));
    await app.open('/tailors/$id');
    await app.tap(_tooltip('Add to favourites').first);
    expect((await _rows(app, Queries.favorites())).any((w) => w['id'] == id), isTrue);
    for (final tab in ['Portfolio', 'Reviews', 'Info', 'Overview']) {
      await app.press(tab);
    }
    await app.open('/favorites');
    await app.tap(_tooltip('Remove from favourites').first);
    expect((await _rows(app, Queries.favorites())).any((w) => w['id'] == id), isFalse);
  });

  live('profile, notification preferences, quiet theme and support ticket', (app) async {
    await app.open('/profile/edit');
    await app.press('Female');
    await app.press('Save Changes');
    expect(asMap(await app.data.read(Queries.profile()))['gender'], 'female');

    await app.open('/notifications/preferences');
    await app.tap(find.widgetWithText(SwitchListTile, 'Offers & Promotions'));
    await app.tap(find.widgetWithText(SwitchListTile, 'Push Notifications'));
    await app.tap(find.widgetWithText(SwitchListTile, 'Push Notifications'));

    await app.open('/settings/theme');
    await app.press('Dark');
    await app.press('Apply Theme');
    expect(asMap(await app.data.read(Queries.profile()))['theme'], 'dark');
    await app.open('/home');
    await app.open('/orders');
    await app.open('/settings/theme');
    await app.press('Light');
    await app.press('Apply Theme');

    await app.open('/help/new-ticket');
    await app.type('Subject', 'Live ticket from the app');
    await app.type('Describe the problem', 'Checking that tickets can be created.');
    await app.press('Submit');
    expect(find.text('Ticket Details'), findsOneWidget);
    await app.type('Type a message', 'Live reply');
    await app.tap(_tooltip('Send'));
    expect(find.text('Live reply'), findsWidgets);

    await app.open('/help/faq');
    await app.open('/notifications');
    await app.tap(_tooltip('Notification options'));
    await app.press('Mark all as read');
    expect(asMap(await app.data.read(Queries.notificationCounts()))['unread'], 0);
  });

  live('AI chat, saved design and virtual try-on', (app) async {
    await app.open('/studio/chat');
    await app.type('Type your message', 'I need a formal shirt design for a wedding');
    await app.tap(_tooltip('Send'));
    final designs = await _rows(app, Queries.designs());
    expect(designs, isNotEmpty, reason: 'the assistant returned no designs');
    await app.open('/studio/designs/${designs.first['id']}');
    await app.press('Save to Collection');
    await app.open('/saved-designs');
    await app.tap(_tooltip('Remove saved design').first);
    await app.open('/studio/history');

    await app.open('/tryon');
    await app.press('Try Virtual Outfit');
    await app.tap(find.byType(Checkbox));
    await app.press('Upload Photo');
    await app.press('Continue');
    await app.press('Use My Own Garment Photo');
    for (var i = 0; i < 20 && find.text('Save Look').evaluate().isEmpty; i++) {
      await app.tester.pump(const Duration(seconds: 1));
    }
    await app.press('Save Look');
    await app.press('Before & After');
    expect(find.text('After'), findsOneWidget);
    await app.tap(_tooltip('Delete look'));
    await app.press('Delete');
  });

  live('AI measurement ends in a result or a clear failure', (app) async {
    await app.open('/measurements/ai');
    await app.press('Start Measurement');
    await app.tap(find.byType(DropdownButtonFormField<String>));
    await app.press('Shirt');
    await app.type('Your Height', '170');
    await app.press('Continue');
    await app.press('Allow Camera Access');
    await app.press('Take or Choose Photo');
    await app.press('Take or Choose Photo');
    await app.press('Continue');
    bool done() =>
        find.text('Retake Photos').evaluate().isNotEmpty || find.text('Use These Measurements').evaluate().isNotEmpty;
    for (var i = 0; i < 30 && !done(); i++) {
      await app.tester.pump(const Duration(seconds: 1));
    }
    expect(done(), isTrue);
    debugPrint('AI measurement outcome: ${find.text('Retake Photos').evaluate().isNotEmpty ? 'failed' : 'succeeded'}');
  });

  // The two tests below need orders made by `backend/scripts/scenario.py`.
  Future<JsonMap> orderIn(LiveApp app, String status) async {
    final rows = await _page(app, Queries.orders().withParams({'status': status, 'page_size': 50}));
    expect(rows, isNotEmpty, reason: 'run backend/scripts/scenario.py first (no $status order)');
    return asMap(await app.data.read(Queries.order('${rows.first['id']}')));
  }

  live('chat, fitting, revision and issue on an order being stitched', (app) async {
    final order = await orderIn(app, 'in_production');
    final base = '/orders/${order['id']}';
    await app.open('$base/tailor/${order['workshop_id']}');
    await app.press('Chat');
    await app.type('Message', 'Live message to the tailor');
    await app.tap(_tooltip('Send'));
    expect(find.text('Live message to the tailor'), findsWidgets);

    // The app sends the device's wall clock; this books 11:00 in the shop's timezone (UTC+5) so the
    // check does not depend on where the test machine is. The demo workshops are closed on Sundays.
    var day = DateTime.now().toUtc().add(const Duration(days: 2));
    if (day.weekday == DateTime.sunday) day = day.add(const Duration(days: 1));
    final startsAt = DateTime.utc(day.year, day.month, day.day, 6);
    await app.data.execute(Commands.bookFitting('${order['id']}', startsAt, 'shop'));
    await app.open('$base/fittings');
    expect(find.text('Reschedule Appointment'), findsOneWidget);
    var fittings = await _rows(app, Queries.fittings('${order['id']}'));
    expect(fittings.where((f) => f['status'] == 'scheduled'), hasLength(1));
    await app.press('Cancel Fitting');
    await app.type('Reason', 'Live test cancellation');
    await app.press('Cancel Fitting');
    fittings = await _rows(app, Queries.fittings('${order['id']}'));
    expect(fittings.where((f) => f['status'] == 'scheduled'), isEmpty);

    await app.open('$base/revisions/new');
    await app.press('Request Revision');
    await app.press('Continue');
    await app.press('Sleeve Adjustment');
    await app.type('Additional Details', 'Live revision: slightly shorter sleeves');
    await app.press('Submit Revision Request');
    expect(await _rows(app, Queries.revisions('${order['id']}')), isNotEmpty);
    expect(find.text('Revision Requested'), findsOneWidget);

    await app.open('$base/issue');
    await app.type('Describe the issue', 'Live issue report from the app');
    await app.press('Submit Issue');
    expect(await _rows(app, Queries.issues('${order['id']}')), isNotEmpty);
    await app.open('$base/tracking');
    await app.open('$base/timeline');
  });

  live('tracking, delivery confirmation and review of a delivered order', (app) async {
    final order = await orderIn(app, 'delivered');
    final id = '${order['id']}';
    await app.open('/orders/$id/tracking');
    final legs = await _rows(app, Queries.tracking(id));
    expect(legs, hasLength(2));
    await app.open('/orders/$id/rider/${legs.last.at('task.id')}');
    expect(find.text('Vehicle Number'), findsOneWidget);
    await app.open('/orders/$id/delivery');
    await app.open('/orders/$id/receipt');
    await app.open('/orders/$id/confirm-delivery');
    for (final check in [
      'Received the correct garment',
      'Stitching/alteration is as requested',
      'Garment is in good condition',
    ]) {
      await app.press(check);
    }
    await app.press('Confirm Delivery');
    expect(asMap(await app.data.read(Queries.order(id)))['status'], 'completed');
    await app.tap(_tooltip('5 stars').first);
    await app.type('Tell others about your experience (optional)', 'Live review: great work');
    await app.press('Submit Review');
    expect((await _page(app, Queries.myReviews())).where((r) => r['order_id'] == id), isNotEmpty);
  });
}
