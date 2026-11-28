/// Opens every customer screen on a normal and a small phone against a running backend and
/// reports loading errors, exceptions and layout overflows. Skipped without LIVE_API (see harness.dart).
library;

import 'package:customer_app/domain/customer_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'harness.dart';

const _staticRoutes = [
  '/home',
  '/explore',
  '/orders',
  '/studio',
  '/profile',
  '/setup/profile',
  '/setup/location',
  '/setup/address',
  '/profile/edit',
  '/addresses',
  '/addresses/new',
  '/search/results',
  '/search/results?q=Classic',
  '/search/results?q=zzzz-no-match',
  '/book/stitching',
  '/book/alteration',
  '/book/service',
  '/chats',
  '/measurements',
  '/measurements/profiles',
  '/measurements/new',
  '/measurements/guide',
  '/measurements/ai',
  '/studio/chat',
  '/studio/prompts',
  '/studio/history',
  '/studio/designs',
  '/tryon',
  '/tryon/looks',
  '/notifications',
  '/notifications/categories',
  '/notifications/preferences',
  '/notifications/permission',
  '/saved-designs',
  '/favorites',
  '/help',
  '/help/faq',
  '/help/contact',
  '/help/new-ticket',
  '/help/tickets',
  '/settings',
  '/settings/privacy',
  '/settings/security',
  '/settings/password',
  '/settings/language',
  '/settings/theme',
  '/about',
  '/legal/terms',
  '/legal/privacy',
];

/// Routes that need the id of a record the signed-in customer can see.
Future<List<String>> _recordRoutes(LiveApp app) async {
  final routes = <String>[];
  Future<List<JsonMap>> rows(Query query) async => asRows(await app.data.read(query));

  for (final a in (await rows(Queries.addresses())).take(1)) {
    routes.add('/addresses/${a['id']}');
  }
  final shops = (await app.data.page(Queries.workshops({}))).items;
  for (final w in shops.take(1)) {
    routes.addAll(['/tailors/${w['id']}', '/book/service?workshop=${w['id']}']);
  }
  for (final order in (await app.data.page(Queries.orders())).items.take(3)) {
    final base = '/orders/${order['id']}';
    routes.add(base);
    for (final page in [
      'placed',
      'assignment',
      'timeline',
      'cancel',
      'issue',
      'receipt',
      'support',
      'review',
      'tracking',
      'delivery',
      'confirm-delivery',
      'fittings',
      'fittings/new',
      'revisions',
      'revisions/new',
    ]) {
      routes.add('$base/$page');
    }
    final detail = asMap(await app.data.read(Queries.order('${order['id']}')));
    if (detail['workshop_id'] != null) routes.add('$base/tailor/${detail['workshop_id']}');
    for (final leg in await rows(Queries.tracking('${order['id']}'))) {
      routes.addAll(['$base/rider/${leg.at('task.id')}', '$base/reschedule/${leg.at('task.id')}']);
    }
  }
  for (final p in (await rows(Queries.measurementProfiles())).take(2)) {
    routes.addAll(['/measurements/${p['id']}', '/measurements/${p['id']}/edit']);
  }
  final garments = await rows(Queries.garments());
  routes.add('/measurements/enter?garment=${garments.first['id']}&name=Test&unit=in');
  for (final n in (await app.data.page(Queries.notifications())).items.take(1)) {
    routes.add('/notifications/${n['id']}');
  }
  for (final t in (await app.data.page(Queries.tickets())).items.take(1)) {
    routes.add('/help/tickets/${t['id']}');
  }
  for (final d in (await rows(Queries.designs())).take(1)) {
    routes.add('/studio/designs/${d['id']}');
  }
  for (final c in (await app.data.page(Queries.conversations())).items.take(1)) {
    routes.add('/studio/chat?id=${c['id']}');
  }
  for (final j in (await app.data.page(Queries.tryOnJobs())).items.take(1)) {
    routes.add('/tryon/jobs/${j['id']}');
  }
  for (final c in (await rows(Queries.chats())).take(1)) {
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
        await LiveApp.run(tester, binding, size, (app) async {
          final routes = [..._staticRoutes, ...await _recordRoutes(app)];
          for (final route in routes) {
            await app.open(route);
          }
          debugPrint('checked ${routes.length} routes on a $name');
        });
      },
      skip: liveApi.isEmpty,
      timeout: const Timeout(Duration(minutes: 9)),
    );
  }
}
