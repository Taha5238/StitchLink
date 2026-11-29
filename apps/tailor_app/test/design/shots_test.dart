/// Screenshots of tailor screens in the order of the design collages. Needs a running backend and
/// `--dart-define=SHOTS=<folder> --dart-define=BATCH=<name>`; skipped otherwise.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_features/testing.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:tailor_app/app/router.dart';
import 'package:tailor_app/app/spec.dart';
import 'package:tailor_app/domain/tailor_api.dart';
import 'package:tailor_app/main.dart';

import '../../../../tool/flutter_shots.dart';

const _batch = String.fromEnvironment('BATCH');

Future<List<(String, String)>> _routes(LiveApp app) async {
  if (_batch == 'orders') {
    final requests = asRows(await app.data.read(Queries.requests()));
    final orders = (await app.data.page(Queries.orders())).items;
    JsonMap inStatus(String status) => orders.firstWhere((o) => o['status'] == status, orElse: () => orders.first);
    final active = inStatus('in_production')['id'];
    return [
      ('21', '/home'),
      ('22', '/requests'),
      if (requests.isNotEmpty) ('23', '/requests/${requests.first['id']}'),
      ('25', '/orders'),
      ('26', '/orders/$active'),
      ('28', '/orders/$active/measurements'),
      ('29', '/orders/$active/instructions'),
      ('31', '/production'),
      ('32', '/orders/$active/start'),
      ('33', '/orders/$active/progress'),
    ];
  }
  if (_batch == 'workshop') {
    final profile = asRows(await app.data.read(Queries.measurementProfiles())).first['id'];
    return [
      ('41', '/measurements'),
      ('42', '/measurements/$profile'),
      ('51', '/workshop'),
      ('52', '/workshop/profile'),
      ('54', '/workshop/hours'),
      ('55', '/workshop/calendar'),
      ('56', '/workshop/acceptance'),
      ('57', '/workshop/closure'),
      ('59', '/workshop/capacity'),
      ('15', '/workshop/edit/specializations'),
    ];
  }
  return [
    ('61', '/earnings'),
    ('63', '/earnings/report/weekly'),
    ('65', '/earnings/transactions'),
    ('68', '/earnings/payouts'),
    ('70', '/earnings/withdraw'),
    ('71', '/ratings'),
    ('72', '/ratings/reviews'),
    ('76', '/analytics'),
    ('77', '/analytics/completion'),
    ('80', '/analytics/insights'),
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
        app: const TailorApp(useGoogleFonts: false),
        router: routerProvider,
        spec: tailorSpec,
        body: (app) async {
          for (final (name, route) in await _routes(app)) {
            app.router.go('/home');
            await app.settle();
            app.router.go(route);
            await app.settle();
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
