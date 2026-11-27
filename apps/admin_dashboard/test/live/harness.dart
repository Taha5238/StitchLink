/// Shared set-up for the suites that run the real app against a running backend.
///
/// flutter test test/live --dart-define=LIVE_API=http://localhost:8010/api/v1
///   --dart-define=LIVE_EMAIL=... --dart-define=LIVE_PASSWORD=...
library;

import 'dart:io';

import 'package:admin_dashboard/app/app.dart';
import 'package:admin_dashboard/app/router.dart';
import 'package:admin_dashboard/core/token_store.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

const liveApi = String.fromEnvironment('LIVE_API');
const _email = String.fromEnvironment('LIVE_EMAIL');
const _password = String.fromEnvironment('LIVE_PASSWORD');

LiveTestWidgetsFlutterBinding initLiveBinding() {
  final binding = LiveTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  return binding;
}

/// The signed-in app plus every problem noticed while driving it.
class LiveApp {
  LiveApp(this.tester);

  final WidgetTester tester;
  final problems = <String>{};
  String current = 'startup';
  late final ProviderContainer container;
  GoRouter get router => container.read(routerProvider);

  /// Waits until nothing is loading.
  Future<void> settle() async {
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(SlSkeleton).evaluate().isEmpty && find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> open(String route) async {
    current = route;
    router.go(route);
    await settle();
    for (final state in tester.widgetList<SlMessageState>(find.byType(SlMessageState))) {
      if (state.title == 'Something Went Wrong' || state.title == 'No Internet Connection') {
        problems.add('$route: shows "${state.title}" – ${state.message}');
      }
    }
    if (find.byType(SlSkeleton).evaluate().isNotEmpty) problems.add('$route: still loading after 10 s');
    if (find.text('Page not found').evaluate().isNotEmpty) problems.add('$route: not found');
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder, warnIfMissed: false);
    await settle();
  }

  /// Starts the app, signs in, runs [body] and fails with the collected problems.
  static Future<void> run(
    WidgetTester tester,
    LiveTestWidgetsFlutterBinding binding,
    Size size,
    Future<void> Function(LiveApp app) body,
  ) async {
    // The test framework blocks the network by default; these suites are meant to use it.
    HttpOverrides.global = null;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    // The live binding lays out against its own surface, so both sizes are set.
    await binding.setSurfaceSize(size);
    addTearDown(() async {
      tester.view.reset();
      await binding.setSurfaceSize(null);
    });

    final app = LiveApp(tester);
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      // The full report names the widget that caused it.
      FlutterError.dumpErrorToConsole(details, forceReport: true);
      app.problems.add('${app.current}: ${details.exceptionAsString().split('\n').first}');
    };
    try {
      final store = MemoryTokenStore();
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [tokenStoreProvider.overrideWithValue(store), apiBaseUrlProvider.overrideWithValue(liveApi)],
          child: const AdminApp(useGoogleFonts: false),
        ),
      );
      await app.settle();
      app.container = ProviderScope.containerOf(tester.element(find.byType(AdminApp)));
      await app.container.read(sessionProvider.notifier).signIn(_email, _password, remember: false);
      await app.settle();
      expect(app.container.read(sessionProvider), isA<SignedIn>(), reason: 'live sign-in failed');
      try {
        await body(app);
      } catch (_) {
        debugPrint('stopped at "${app.current}" after: ${app.problems.join(' ;; ')}');
        rethrow;
      }
    } finally {
      FlutterError.onError = previous;
    }
    expect(app.problems, isEmpty, reason: app.problems.join('\n'));
  }
}
