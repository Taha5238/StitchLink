/// Opens every rider screen on a normal and a small phone against a running backend and reports
/// loading errors, exceptions and layout overflows. Skipped without LIVE_API.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider_app/app/router.dart';
import 'package:rider_app/app/spec.dart';
import 'package:rider_app/domain/rider_api.dart';
import 'package:rider_app/features/tasks/scanner.dart';
import 'package:rider_app/main.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_features/testing.dart';

const _staticRoutes = [
  '/home',
  '/tasks',
  '/requests',
  '/earnings',
  '/schedule',
  '/profile',
  '/profile/account',
  '/profile/edit/personal',
  '/profile/edit/photo',
  '/profile/edit/vehicle',
  '/profile/edit/documents',
  '/profile/edit/identity',
  '/profile/edit/emergency',
  '/schedule/online',
  '/schedule/week',
  '/schedule/hours',
  '/schedule/break',
  '/performance',
  '/summary',
  '/earnings/report/daily',
  '/earnings/report/weekly',
  '/earnings/report/monthly',
  '/earnings/transactions',
  '/earnings/payouts',
  '/earnings/methods',
  '/earnings/withdraw',
  '/chats',
  '/notifications',
  '/notifications/preferences',
  '/help',
  '/help/faq',
  '/help/new-ticket',
  '/help/tickets',
  '/settings',
  '/settings/profile',
  '/settings/security',
  '/settings/password',
  '/settings/two-factor',
  '/settings/activity',
  '/settings/language',
  '/settings/theme',
  '/settings/account',
  '/settings/about',
  '/legal/terms',
  '/legal/privacy',
];

Future<List<String>> _recordRoutes(LiveApp app) async {
  final routes = <String>[];
  for (final scope in ['requests', 'active', 'history']) {
    for (final task in (await app.data.page(Queries.tasks(scope))).items.take(2)) {
      final base = '/tasks/${task['id']}';
      routes.addAll([base, '$base/navigate', '$base/problem', '$base/complete', '$base/contact']);
      routes.add('/earnings/tasks/${task['id']}');
    }
  }
  for (final n in (await app.data.page(SharedQueries.notifications())).items.take(1)) {
    routes.add('/notifications/${n['id']}');
  }
  for (final t in (await app.data.page(SharedQueries.tickets())).items.take(1)) {
    routes.add('/help/tickets/${t['id']}');
  }
  return routes;
}

void main() {
  final binding = initLiveBinding();

  for (final (name, size, scale) in const [
    ('phone', Size(390, 844), 1.0),
    ('small phone with large text', Size(320, 640), 1.3),
  ]) {
    testWidgets(
      'every screen opens on a $name',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await LiveApp.run(
          tester,
          binding,
          app: const RiderApp(useGoogleFonts: false),
          router: routerProvider,
          spec: riderSpec,
          overrides: [scannerProvider.overrideWithValue((_) => const SizedBox(height: 40))],
          size: size,
          body: (app) async {
            final routes = [..._staticRoutes, ...await _recordRoutes(app)];
            for (final route in routes) {
              await app.open(route);
            }
            debugPrint('checked ${routes.length} routes on a $name');
          },
        );
      },
      skip: liveApi.isEmpty,
      timeout: const Timeout(Duration(minutes: 9)),
    );
  }
}
