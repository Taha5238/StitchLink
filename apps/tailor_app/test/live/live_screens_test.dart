/// Opens every tailor screen on a normal and a small phone against a running backend and reports
/// loading errors, exceptions and layout overflows. Skipped without LIVE_API.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_features/testing.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:tailor_app/app/router.dart';
import 'package:tailor_app/app/spec.dart';
import 'package:tailor_app/domain/tailor_api.dart';
import 'package:tailor_app/main.dart';

const _staticRoutes = [
  '/home',
  '/orders',
  '/production',
  '/earnings',
  '/profile',
  '/requests',
  '/measurements',
  '/workshop',
  '/workshop/profile',
  '/workshop/edit/information',
  '/workshop/edit/address',
  '/workshop/edit/specializations',
  '/workshop/edit/services',
  '/workshop/hours',
  '/workshop/calendar',
  '/workshop/acceptance',
  '/workshop/closure',
  '/workshop/holidays',
  '/workshop/capacity',
  '/workshop/updated',
  '/portfolio',
  '/earnings/report/daily',
  '/earnings/report/weekly',
  '/earnings/report/monthly',
  '/earnings/transactions',
  '/earnings/payouts',
  '/earnings/methods',
  '/earnings/withdraw',
  '/ratings',
  '/ratings/reviews',
  '/ratings/feedback',
  '/analytics',
  '/analytics/completion',
  '/analytics/retention',
  '/analytics/insights',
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
  '/settings/language',
  '/settings/theme',
  '/settings/account',
  '/settings/about',
  '/legal/terms',
  '/legal/privacy',
];

/// Routes that need the id of a record the signed-in tailor can see.
Future<List<String>> _recordRoutes(LiveApp app) async {
  final routes = <String>[];
  Future<List<JsonMap>> rows(Query query) async => asRows(await app.data.read(query));

  for (final r in (await rows(Queries.requests())).take(1)) {
    routes.add('/requests/${r['id']}');
  }
  final orders = (await app.data.page(Queries.orders())).items;
  final seen = <Object?>{};
  // One order of each status shows every state of the order screens.
  for (final order in orders.where((o) => seen.add(o['status'])).take(4)) {
    final base = '/orders/${order['id']}';
    routes.add(base);
    for (final page in [
      'accepted',
      'images',
      'measurements',
      'instructions',
      'timeline',
      'clarification',
      'history',
      'extension',
      'start',
      'progress',
      'quality',
      'finishing',
      'ready',
      'completed',
      // A request that has not been accepted has no fittings.
      if (order['status'] != 'awaiting_acceptance') 'fittings',
    ]) {
      routes.add('$base/$page');
    }
    routes.add('/earnings/orders/${order['id']}');
  }
  for (final p in (await rows(Queries.measurementProfiles())).take(1)) {
    routes.addAll(['/measurements/${p['id']}', '/measurements/${p['id']}/edit']);
  }
  for (final r in (await app.data.page(Queries.reviews())).items.take(1)) {
    routes.addAll(['/ratings/reviews/${r['id']}', '/ratings/reviews/${r['id']}/respond']);
  }
  for (final n in (await app.data.page(SharedQueries.notifications())).items.take(1)) {
    routes.add('/notifications/${n['id']}');
  }
  for (final t in (await app.data.page(SharedQueries.tickets())).items.take(1)) {
    routes.add('/help/tickets/${t['id']}');
  }
  for (final c in (await rows(SharedQueries.chats())).take(1)) {
    routes.add('/chats/${c['id']}');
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
          app: const TailorApp(useGoogleFonts: false),
          router: routerProvider,
          spec: tailorSpec,
          size: size,
          body: (app) async {
            final routes = [..._staticRoutes, ...await _recordRoutes(app)];
            final clock = Stopwatch();
            for (final route in routes) {
              clock
                ..reset()
                ..start();
              await app.open(route);
              if (clock.elapsed.inSeconds > 6) debugPrint('checked slowly: $route ${clock.elapsed.inSeconds}s');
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
