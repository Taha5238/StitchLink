/// Screenshots of customer screens in the order of the design collages. Needs a running backend and
/// `--dart-define=SHOTS=<folder> --dart-define=BATCH=<name>`; skipped otherwise.
library;

import 'package:customer_app/app/app.dart';
import 'package:customer_app/app/router.dart';
import 'package:customer_app/domain/customer_api.dart';
import 'package:customer_app/domain/entities.dart';
import 'package:customer_app/domain/repositories.dart';
import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../../../tool/flutter_shots.dart';
import '../live/harness.dart';
import '../support/harness.dart' show SignedInAuth;

const _batch = String.fromEnvironment('BATCH');

class _Visitor extends SignedInAuth {
  @override
  Future<CustomerUser?> restore() async => null;
}

class _FirstLaunch implements LaunchStore {
  @override
  Future<bool> seenOnboarding() async => false;

  @override
  Future<void> markOnboardingSeen() async {}
}

typedef _Step = (String name, String route, Future<void> Function(LiveApp app)? then);

Future<String> _first(LiveApp app, Query query) async => '${asRows(await app.data.read(query)).first['id']}';

Future<List<_Step>> _steps(LiveApp app, String batch) async {
  _Step s(String name, String route, [Future<void> Function(LiveApp)? then]) => (name, route, then);
  switch (batch) {
    case 'home':
      final shop = await _first(app, Queries.workshops({}));
      return [
        s('11', '/setup/profile'),
        s('12', '/setup/location'),
        s('13', '/setup/address'),
        s('15', '/home'),
        s('16', '/explore'),
        s('17', '/search/results'),
        s('18', '/search/results', (a) => a.tap(find.byTooltip('Filter tailors'))),
        s('19', '/tailors/$shop'),
        s('20', '/book/service'),
      ];
    case 'booking':
      return [
        s('39', '/book/stitching'),
        s('40', '/book/stitching', (a) => a.press('Start New Stitching')),
        s('59', '/book/alteration'),
        s('21', '/measurements'),
        s('22', '/measurements/profiles'),
        s('29', '/measurements/ai'),
        s('69', '/studio'),
        s('75', '/tryon'),
        s('85', '/orders'),
        s('121', '/profile'),
      ];
    case 'orders':
      final orders = (await app.data.page(Queries.orders())).items;
      final id = '${orders.first['id']}';
      return [
        s('86', '/orders/$id'),
        s('87', '/orders/$id/timeline'),
        s('89', '/orders/$id/cancel'),
        s('92', '/orders/$id/receipt'),
        s('93', '/orders/$id/support'),
        s('105', '/addresses'),
        s('115', '/notifications'),
        s('125', '/help'),
        s('130', '/settings'),
        s('137', '/about'),
      ];
    default:
      return const [];
  }
}

void main() {
  final binding = initLiveBinding();
  const skip = liveApi == '' || shotsFolder == '';

  testWidgets('signed out screenshots', (tester) async {
    await loadShotFonts();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    await binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(_Visitor()),
          launchStoreProvider.overrideWithValue(_FirstLaunch()),
        ],
        child: const CustomerApp(useGoogleFonts: false),
      ),
    );
    final container = ProviderScope.containerOf(tester.element(find.byType(CustomerApp)));
    Future<void> take(String name) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await shot(tester, 'auth/$name');
    }

    await take('02');
    for (final name in ['03', '04', '05']) {
      await tester.tap(find.text('Next'));
      await take(name);
    }
    await tester.tap(find.text('Skip'));
    await take('06');
    for (final (name, route) in [('07', '/register'), ('08', '/login'), ('10', '/reset-password?id=a@b.com')]) {
      container.read(routerProvider).go(route);
      await take(name);
    }
  }, skip: shotsFolder == '' || _batch != 'auth');

  testWidgets(
    'screenshots',
    (tester) async {
      await loadShotFonts();
      await LiveApp.run(tester, binding, const Size(390, 844), (app) async {
        for (final (name, route, then) in await _steps(app, _batch)) {
          app.router.go('/home');
          await app.settle();
          app.router.go(route);
          await app.settle();
          await then?.call(app);
          await app.settle();
          // Network pictures finish a moment after the page.
          await tester.pump(const Duration(milliseconds: 600));
          await shot(tester, '$_batch/$name');
        }
      });
    },
    skip: skip || _batch == 'auth',
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
