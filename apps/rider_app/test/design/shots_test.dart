/// Screenshots of rider screens in the order of the design collages. Needs a running backend and
/// `--dart-define=SHOTS=<folder> --dart-define=BATCH=<name>`; skipped otherwise.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider_app/app/router.dart';
import 'package:rider_app/app/spec.dart';
import 'package:rider_app/domain/rider_api.dart';
import 'package:rider_app/features/tasks/scanner.dart';
import 'package:rider_app/main.dart';
import 'package:stitchlink_features/testing.dart';

import '../../../../tool/flutter_shots.dart';

const _batch = String.fromEnvironment('BATCH');

Future<List<(String, String)>> _routes(LiveApp app) async {
  if (_batch == 'trips') {
    final done = (await app.data.page(Queries.tasks('history'))).items.first['id'];
    return [
      ('21', '/home'),
      ('22', '/tasks'),
      ('23', '/requests'),
      ('24', '/tasks/$done'),
      ('27', '/tasks/$done/navigate'),
      ('29', '/tasks/$done/scan'),
      ('36', '/tasks/$done/contact'),
      ('38', '/tasks/$done/complete'),
      ('40', '/tasks/$done/problem'),
      ('41', '/earnings'),
    ];
  }
  return [
    ('43', '/earnings/report/weekly'),
    ('47', '/earnings/withdraw'),
    ('49', '/performance'),
    ('50', '/summary'),
    ('51', '/schedule'),
    ('53', '/schedule/week'),
    ('55', '/schedule/break'),
    ('56', '/profile'),
    ('58', '/profile/edit/vehicle'),
    ('71', '/settings'),
  ];
}

void main() {
  final binding = initLiveBinding();

  testWidgets(
    'screenshots',
    (tester) async {
      await loadShotFonts();
      await LiveApp.run(
        tester,
        binding,
        app: const RiderApp(useGoogleFonts: false),
        router: routerProvider,
        spec: riderSpec,
        // There is no camera here.
        overrides: [scannerProvider.overrideWithValue((_) => const SizedBox(height: 200))],
        body: (app) async {
          for (final (name, route) in await _routes(app)) {
            app.router.go('/home');
            await app.settle();
            app.router.go(route);
            await app.settle();
            // A waiting request announces itself over whatever page is open.
            if (find.text('Later').evaluate().isNotEmpty) {
              await tester.tap(find.text('Later'));
              await app.settle();
            }
            await tester.pump(const Duration(milliseconds: 600));
            await shot(tester, '$_batch/$name');
          }
        },
      );
    },
    skip: liveApi.isEmpty || shotsFolder.isEmpty,
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
