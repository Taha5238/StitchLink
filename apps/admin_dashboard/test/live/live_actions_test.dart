/// Submits the dashboard's forms against a running backend, so every request body the UI sends is
/// accepted by the server. It writes to that database: use a development one. See harness.dart.
library;

import 'dart:convert';

import 'package:admin_dashboard/domain/admin_api.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import 'harness.dart';

/// Unique per run, so repeated runs never collide.
final _stamp = DateTime.now().millisecondsSinceEpoch.toString().substring(5);

extension on LiveApp {
  Finder get dialog => find.byType(AlertDialog).last;

  Finder inDialog(Finder finder) => find.descendant(of: dialog, matching: finder);

  Future<void> choose(Finder dropdown, String? option) async {
    final button = tester.widget<DropdownButton<String>>(dropdown);
    final wanted = option ?? ((button.items!.first.child as Text).data)!;
    await tester.ensureVisible(dropdown);
    await tap(dropdown);
    await tap(find.text(wanted).last);
  }

  /// Fills the open dialog. Keys are the start of a field label; other selects take their first option.
  Future<void> fill(Map<String, String> values) async {
    for (final entry in values.entries) {
      final field = inDialog(
        find.byWidgetPredicate((w) => w is TextField && (w.decoration?.labelText?.startsWith(entry.key) ?? false)),
      );
      if (field.evaluate().isNotEmpty) {
        await tester.ensureVisible(field);
        await tester.enterText(field, entry.value);
        await tester.pump();
        continue;
      }
      final select = find.descendant(
        of: inDialog(
          find.byWidgetPredicate(
            (w) => w is DropdownButtonFormField<String> && (w.decoration.labelText?.startsWith(entry.key) ?? false),
          ),
        ),
        matching: find.byType(DropdownButton<String>),
      );
      if (select.evaluate().isEmpty) {
        problems.add('$current: no field "${entry.key}"');
        continue;
      }
      await choose(select, entry.value);
    }
    final selects = inDialog(find.byType(DropdownButton<String>));
    for (var i = 0; i < selects.evaluate().length; i++) {
      if (tester.widget<DropdownButton<String>>(selects.at(i)).value == null) await choose(selects.at(i), null);
    }
    final groups = inDialog(find.byType(FormField<Set<String>>));
    for (var i = 0; i < groups.evaluate().length; i++) {
      final chips = find.descendant(of: groups.at(i), matching: find.byType(FilterChip));
      final any = tester.widgetList<FilterChip>(chips).any((c) => c.selected);
      if (!any) {
        await tester.ensureVisible(chips.first);
        await tap(chips.first);
      }
    }
  }

  /// Presses the dialog's primary button and expects the dialog to close.
  Future<bool> submit(String label) async {
    final before = find.byType(AlertDialog).evaluate().length;
    final button = inDialog(find.widgetWithText(FilledButton, label));
    if (button.evaluate().isEmpty) {
      problems.add('$current: no "$label" button');
      await closeDialogs();
      return false;
    }
    await tap(button);
    if (find.byType(AlertDialog).evaluate().length < before) return true;
    // A one-time secret replaces the form.
    if (inDialog(find.text('Done')).evaluate().isNotEmpty) return true;
    final shown = tester
        .widgetList<Text>(inDialog(find.byType(Text)))
        .where((t) => t.style?.color == SlColors.error)
        .map((t) => t.data);
    final fields = tester
        .widgetList<TextField>(inDialog(find.byType(TextField)))
        .map((f) => f.decoration?.errorText)
        .whereType<String>();
    problems.add('$current: rejected – ${[...shown, ...fields].join(' | ')}');
    await closeDialogs();
    return false;
  }

  Future<void> closeDialogs() async {
    while (find.byType(AlertDialog).evaluate().isNotEmpty) {
      var close = inDialog(find.text('Cancel'));
      if (close.evaluate().isEmpty) close = inDialog(find.text('Close'));
      if (close.evaluate().isEmpty) close = inDialog(find.text('Done'));
      if (close.evaluate().isEmpty) return;
      await tap(close.first);
    }
  }

  /// An error message shown after an action is a failure.
  void checkSnack(String what) {
    for (final bar in tester.widgetList<SnackBar>(find.byType(SnackBar))) {
      if (bar.backgroundColor == SlColors.error) problems.add('$what: ${(bar.content as Text).data}');
    }
  }

  Future<void> clearSnack() async {
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).removeCurrentSnackBar();
    await tester.pump();
  }

  Future<void> form(
    String route,
    String opener,
    Map<String, String> values, {
    String button = 'Save',
    String? after,
  }) async {
    await open(route);
    current = '$route → $opener';
    final trigger = find.text(opener);
    if (trigger.evaluate().isEmpty) {
      problems.add('$current: button missing');
      return;
    }
    await tap(trigger.first);
    await fill(values);
    if (await submit(button) && after != null && find.byType(AlertDialog).evaluate().isNotEmpty) {
      await tap(inDialog(find.text(after)));
    }
    checkSnack(current);
    await clearSnack();
  }

  Future<void> rowAction(String label) async {
    final menu = find.byTooltip('Actions');
    if (menu.evaluate().isEmpty) {
      problems.add('$current: no rows to act on');
      return;
    }
    await tester.ensureVisible(menu.first);
    await tap(menu.first);
    await tap(find.text(label).last);
  }

  /// Saving an unchanged edit form must always be accepted.
  Future<void> resaveFirstRow(String route, {String? chip, String action = 'Edit'}) async {
    await open(route);
    if (chip != null) await tap(find.widgetWithText(ChoiceChip, chip));
    current = '$route ${chip ?? ''} → $action';
    await rowAction(action);
    if (find.byType(AlertDialog).evaluate().isEmpty) return;
    await submit('Save');
    await clearSnack();
  }

  Future<void> resaveCards(String route) async {
    await open(route);
    final count = find.text('Edit').evaluate().length;
    if (count == 0) problems.add('$route: no edit buttons');
    for (var i = 0; i < count; i++) {
      current = '$route → Edit #${i + 1}';
      await tester.ensureVisible(find.text('Edit').at(i));
      await tap(find.text('Edit').at(i));
      await submit('Save');
      await clearSnack();
    }
  }

  Future<void> search(String text) async {
    await tester.enterText(find.widgetWithIcon(TextFormField, Icons.search).first, text);
    await tester.pump(const Duration(milliseconds: 500));
    await settle();
  }

  Future<void> deleteFound(String route, String term, {String? chip, String action = 'Delete'}) async {
    await open(route);
    if (chip != null) await tap(find.widgetWithText(ChoiceChip, chip));
    current = '$route delete "$term"';
    await search(term);
    await rowAction(action);
    if (find.byType(AlertDialog).evaluate().isNotEmpty) await submit(action);
    checkSnack(current);
    await clearSnack();
  }
}

void main() {
  final binding = initLiveBinding();
  const desktop = Size(1440, 3000);
  void live(String name, Future<void> Function(LiveApp app) body) => testWidgets(
    name,
    (tester) => LiveApp.run(tester, binding, desktop, body),
    skip: liveApi.isEmpty,
    timeout: const Timeout(Duration(minutes: 8)),
  );

  live('settings forms are accepted', (app) async {
    for (final route in [
      '/settings/business',
      '/settings/pricing',
      '/settings/commission',
      '/settings/payments',
      '/settings/app',
      '/notifications/providers',
      '/deadlines/alerts',
      '/ai/config',
      '/security/policy',
    ]) {
      await app.resaveCards(route);
    }
    await app.open('/assignments/config');
    app.current = 'assignment config';
    final save = find.textContaining('Save');
    if (save.evaluate().isNotEmpty) {
      await app.tap(save.first);
      if (find.byType(AlertDialog).evaluate().isNotEmpty) await app.submit('Save');
      app.checkSnack(app.current);
    }
    await app.open('/settings/hours');
    app.current = 'working hours toggle';
    await app.tap(find.byType(Switch).first);
    await app.tap(find.byType(Switch).first);
    app.checkSnack(app.current);
  });

  live('catalogue and configuration records can be created, edited and deleted', (app) async {
    await app.form('/settings/categories', 'Add Category', {'Name': 'Live $_stamp', 'Slug': 'live-$_stamp'});
    await app.resaveFirstRow('/settings/categories');
    await app.deleteFound('/settings/categories', 'Live $_stamp');

    await app.form('/settings/services', 'Add Service', {
      'Service name': 'Live Service $_stamp',
      'Base price': '1500',
      'Minimum days': '2',
      'Maximum days': '5',
    });
    await app.resaveFirstRow('/settings/services');
    await app.deleteFound('/settings/services', 'Live Service $_stamp');

    await app.open('/settings/options');
    await app.tap(find.widgetWithText(ChoiceChip, 'Fabrics'));
    app.current = 'add fabric';
    await app.tap(find.text('Add Fabric'));
    await app.fill({'Name': 'Live Fabric $_stamp', 'Price per metre': '900'});
    await app.submit('Save');
    await app.deleteFound('/settings/options', 'Live Fabric $_stamp', chip: 'Fabrics');

    await app.open('/settings/options');
    await app.tap(find.widgetWithText(ChoiceChip, 'Coupons'));
    app.current = 'add coupon';
    await app.tap(find.text('Add Coupon'));
    await app.fill({'Code': 'LIVE$_stamp', 'Value': '5'});
    await app.submit('Save');
    await app.resaveFirstRow('/settings/options', chip: 'Coupons');
    await app.deleteFound('/settings/options', 'LIVE$_stamp', chip: 'Coupons');

    await app.open('/settings/options');
    await app.tap(find.widgetWithText(ChoiceChip, 'Design Options'));
    app.current = 'add option';
    await app.tap(find.text('Add Option'));
    await app.fill({'Group': 'extras', 'Name': 'Live Option $_stamp'});
    await app.submit('Save');
    await app.resaveFirstRow('/settings/options');
    await app.deleteFound('/settings/options', 'Live Option $_stamp', chip: 'Design Options');
    await app.resaveFirstRow('/settings/options', chip: 'Urgency Charges');

    await app.form('/settings/locations', 'Add Location', {'City': 'Lahore', 'Area': 'Live Area $_stamp'});
    await app.resaveFirstRow('/settings/locations');
    await app.deleteFound('/settings/locations', 'Live Area $_stamp');

    await app.form('/settings/hours', 'Add Holiday', {'Date': '2027-03-23', 'Title': 'Live Holiday $_stamp'});
    await app.resaveFirstRow('/settings/hours');
    await app.deleteFound('/settings/hours', 'Live Holiday $_stamp');

    await app.form('/notifications/templates/customer', 'Add Template', {
      'Template name': 'Live Template $_stamp',
      'Event code': 'live.t$_stamp'.replaceAll(RegExp(r'\d'), 'x'),
      'Category': 'General',
      'Title': 'Order {order_code}',
      'Message': 'Your order {order_code} was updated.',
    });
    await app.resaveFirstRow('/notifications/templates/customer');
    await app.deleteFound('/notifications/templates/customer', 'Live Template $_stamp');

    // One rule per alert type exists, so free a type before adding it again.
    await app.resaveFirstRow('/ai/alerts');
    final rules =
        (await app.container.read(adminRepositoryProvider).page(Queries.collection('/admin/ai/alert-rules'))).items;
    if (rules.isNotEmpty) {
      app.current = 'delete alert rule';
      await app.rowAction('Delete');
      await app.submit('Delete');
    }
    final left = (await app.container.read(adminRepositoryProvider).page(Queries.collection('/admin/ai/alert-rules')))
        .items
        .map((r) => r['alert_type'])
        .toSet();
    const types = {
      'failure_rate': 'High Failure Rate (%)',
      'latency': 'High Response Time (ms)',
      'error_spike': 'Model Error Spike (count)',
      'usage': 'API Usage Limit (% of monthly budget)',
    };
    final free = types.entries.firstWhere((e) => !left.contains(e.key));
    await app.form('/ai/alerts', 'Add Alert Rule', {'Alert type': free.value, 'Threshold': '25'});

    await app.form('/help/faqs', 'Add FAQ', {
      'Audience': 'Admins',
      'Question': 'Live question $_stamp?',
      'Answer': 'Live answer.',
    });
    await app.resaveFirstRow('/help/faqs');
    await app.deleteFound('/help/faqs', 'Live question $_stamp');

    await app.form('/help/pages', 'Add Page', {
      'Slug': 'live-$_stamp',
      'Title': 'Live Page $_stamp',
      'Content': 'Text.',
    });
    await app.resaveFirstRow('/help/pages');
    await app.deleteFound('/help/pages', 'Live Page $_stamp');

    await app.form('/security/webhooks', 'Add Webhook', {
      'Name': 'Live Hook $_stamp',
      'Endpoint URL': 'https://example.com/hook',
    }, after: 'Done');
    await app.resaveFirstRow('/security/webhooks');
    app.current = 'delete webhook';
    await app.rowAction('Delete');
    await app.submit('Delete');

    await app.form(
      '/security/api-keys',
      'Generate Key',
      {'Name': 'Live Key $_stamp'},
      button: 'Generate',
      after: 'Done',
    );
    await app.open('/security/api-keys');
    app.current = 'api key lifecycle';
    await app.rowAction('Disable');
    app.checkSnack(app.current);
    await app.rowAction('Revoke');
    await app.submit('Revoke');
  });

  live('people, roles, support and notifications actions work', (app) async {
    final digits = _stamp.padLeft(7, '0').substring(_stamp.length > 7 ? _stamp.length - 7 : 0);
    for (final (route, noun, prefix) in [
      ('/customers/list', 'Customer', '+92341'),
      ('/tailors/list', 'Tailor', '+92342'),
      ('/riders/list', 'Rider', '+92343'),
    ]) {
      await app.form(route, 'Add $noun', {
        'Full Name': 'Live $noun',
        'Phone Number': '$prefix$digits',
      }, button: 'Create');
      await app.resaveFirstRow(route);
    }

    await app.open('/customers/list');
    app.current = 'block customer';
    await app.search('+92341$digits');
    await app.rowAction('Block / Suspend');
    if (find.byType(AlertDialog).evaluate().isNotEmpty) {
      await app.fill({'Reason': 'Live test'});
      final label = app.tester
          .widget<Text>(find.descendant(of: app.inDialog(find.byType(FilledButton)), matching: find.byType(Text)))
          .data!;
      await app.submit(label);
    }

    await app.form('/users', 'Add New Admin', {
      'Full name': 'Live Admin',
      'Email': 'live$_stamp@example.com',
      'Temporary password': 'Live-Pass-$_stamp',
    });
    await app.resaveFirstRow('/users');

    await app.form('/users/roles', 'Create Role', {'Role name': 'Live Role $_stamp'});
    await app.open('/users/roles');
    app.current = 'role permissions';
    await app.tap(find.text('Live Role $_stamp'));
    await app.tap(find.widgetWithText(FilterChip, 'View').first);
    await app.tap(find.text('Save Permissions'));
    app.checkSnack(app.current);
    await app.clearSnack();
    final roles = (await app.container.read(adminRepositoryProvider).read(Queries.roles())) as List;
    final role = roles.cast<Map<String, dynamic>>().firstWhere((r) => r['name'] == 'Live Role $_stamp');
    if ((role['permissions'] as List).length != 1) app.problems.add('role permissions were not saved');
    await app.container.read(adminRepositoryProvider).execute(Commands.remove('/admin/roles', '${role['id']}'));

    await app.form('/support', 'Report an Issue', {
      'Category': 'Technical',
      'Subject': 'Live ticket $_stamp',
      'Description': 'Created by the live test.',
    }, button: 'Submit');
    await app.open('/support');
    app.current = 'ticket reply';
    await app.tap(find.text('Live ticket $_stamp').first);
    await app.tap(find.text('Assign to me'));
    app.checkSnack(app.current);
    await app.clearSnack();
    await app.tester.enterText(find.byType(TextField).last, 'Looking into it.');
    await app.tap(find.text('Send Reply'));
    app.checkSnack(app.current);
    if (find.text('Looking into it.').evaluate().isEmpty) app.problems.add('ticket reply not shown');

    await app.open('/notifications/broadcast');
    app.current = 'broadcast';
    final inputs = find.byType(TextFormField);
    await app.tester.enterText(inputs.at(inputs.evaluate().length - 3), 'Live campaign $_stamp');
    await app.tester.enterText(inputs.at(inputs.evaluate().length - 2), 'Hello');
    await app.tester.enterText(inputs.at(inputs.evaluate().length - 1), 'A message from the live test.');
    await app.tester.pump();
    await app.tap(find.text('Send Broadcast'));
    await app.submit('Send Now');
    app.checkSnack(app.current);

    await app.open('/profile');
    app.current = 'edit profile';
    await app.tap(find.text('Edit Profile'));
    await app.submit('Save');
    await app.open('/profile/notifications');
    app.current = 'preferences';
    final optional = find.byWidgetPredicate((w) => w is SwitchListTile && w.onChanged != null);
    await app.tap(optional.first);
    await app.tap(optional.first);
    app.checkSnack(app.current);
    await app.open('/profile/appearance');
    app.current = 'appearance';
    await app.tap(find.text('Dark'));
    await app.tap(find.text('Light'));
    app.checkSnack(app.current);
  });

  live('the realtime channel connects and delivers events', (app) async {
    final socket = WebSocketRealtimeSocket(RealtimeClient.socketUrl(liveApi));
    final frames = <String>[];
    final listening = socket.messages.listen((m) => frames.add('$m'));
    final token = await app.container.read(apiClientProvider).currentAccessToken();
    socket.send(jsonEncode({'type': 'auth', 'token': token}));
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!frames.any((f) => f.contains('"ready"'))) app.problems.add('realtime: no ready frame, got $frames');
    socket.send(jsonEncode({'type': 'ping'}));
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!frames.any((f) => f.contains('"pong"'))) app.problems.add('realtime: no pong');
    await listening.cancel();
    socket.close();
  });

  live('operational actions work', (app) async {
    await app.open('/deadlines');
    app.current = 'risk scan';
    await app.tap(find.text('Run risk scan now'));
    app.checkSnack(app.current);
    await app.clearSnack();

    await app.open('/assignments/riders');
    app.current = 'rider assignment';
    final tasks = (await app.container.read(adminRepositoryProvider).page(Queries.tasks())).items;
    if (tasks.isEmpty) {
      app.problems.add('no rider task exists; accept an order first');
    } else {
      await app.open('/operations/tasks/${tasks.first['id']}');
    }
  });
}
