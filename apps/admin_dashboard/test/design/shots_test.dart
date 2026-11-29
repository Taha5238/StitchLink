/// Screenshots of admin screens for comparing with the design collages. Needs a running backend and
/// `--dart-define=SHOTS=<folder> --dart-define=BATCH=<name>`; skipped otherwise.
library;

import 'package:admin_dashboard/domain/admin_api.dart';
import 'package:admin_dashboard/domain/entities.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../tool/flutter_shots.dart';
import '../live/harness.dart';

const _batch = String.fromEnvironment('BATCH');

Future<List<(String, String)>> _routes(LiveApp app) async {
  if (_batch == 'detail') {
    final repository = app.container.read(adminRepositoryProvider);
    Future<String> first(Query query) async => '${(await repository.page(query)).items.first['id']}';
    final order = await first(Queries.orders());
    final customer = await first(Queries.people('customers'));
    final tailor = await first(Queries.people('tailors'));
    return [
      ('order', '/orders/$order'),
      ('assign', '/assignments/orders/$order'),
      ('customer', '/customers/$customer?tab=overview'),
      ('tailor', '/tailors/$tailor?tab=overview'),
    ];
  }
  if (_batch == 'more') {
    return [
      ('reports', '/reports'),
      ('finance', '/finance'),
      ('ai', '/ai'),
      ('settings', '/settings'),
      ('notifications', '/notifications'),
      ('security', '/security'),
    ];
  }
  return [
    ('dashboard', '/dashboard'),
    ('customers', '/customers/list'),
    ('tailors', '/tailors/list'),
    ('orders', '/orders/list'),
    ('assignments', '/assignments'),
    ('deadlines', '/deadlines'),
  ];
}

void main() {
  final binding = initLiveBinding();

  testWidgets(
    'screenshots',
    (tester) async {
      await loadShotFonts();
      await LiveApp.run(tester, binding, const Size(1440, 900), (app) async {
        for (final (name, route) in await _routes(app)) {
          await app.open(route);
          await tester.pump(const Duration(milliseconds: 600));
          await shot(tester, '$_batch/$name');
        }
      });
    },
    skip: liveApi.isEmpty || shotsFolder.isEmpty,
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
