/// Shared set-up for the suites that run the real app against a running backend.
///
/// flutter test test/live --dart-define=LIVE_API=http://localhost:8010/api/v1
///   --dart-define=LIVE_PHONE=... --dart-define=LIVE_PASSWORD=...
library;

import 'dart:io';
import 'dart:ui';

import 'package:customer_app/app/app.dart';
import 'package:customer_app/app/router.dart';
import 'package:customer_app/domain/repositories.dart';
import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

const liveApi = String.fromEnvironment('LIVE_API');
const _phone = String.fromEnvironment('LIVE_PHONE');
const _password = String.fromEnvironment('LIVE_PASSWORD');

LiveTestWidgetsFlutterBinding initLiveBinding() {
  final binding = LiveTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  return binding;
}

class _Launch implements LaunchStore {
  @override
  Future<bool> seenOnboarding() async => true;

  @override
  Future<void> markOnboardingSeen() async {}
}

class _History implements SearchHistory {
  List<String> terms = [];

  @override
  Future<List<String>> read() async => terms;

  @override
  Future<void> write(List<String> value) async => terms = value;
}

/// A real PNG standing in for a camera picture.
Future<PickedImage> _photo() async {
  final recorder = PictureRecorder();
  Canvas(recorder)
    ..drawColor(const Color(0xFF7A0D2C), BlendMode.src)
    ..drawCircle(const Offset(320, 320), 200, Paint()..color = const Color(0xFFFFF8F4));
  final image = await recorder.endRecording().toImage(640, 640);
  final data = await image.toByteData(format: ImageByteFormat.png);
  return (bytes: data!.buffer.asUint8List(), name: 'live.png');
}

/// Shared by the tests of one run, so the server's sign-in rate limit is not exhausted.
final _tokens = MemoryTokenStore();

/// The signed-in app plus every problem noticed while driving it.
class LiveApp {
  LiveApp(this.tester);

  final WidgetTester tester;
  final problems = <String>{};
  String current = 'startup';
  late final ProviderContainer container;
  GoRouter get router => container.read(routerProvider);
  DataRepository get data => container.read(dataRepositoryProvider);

  /// Waits until nothing has been loading for a moment: a request may start a little after a tap.
  Future<void> settle() async {
    var quiet = 0;
    for (var i = 0; i < 100 && quiet < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final loading =
          find.byType(SlSkeleton).evaluate().isNotEmpty || find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      quiet = loading ? 0 : quiet + 1;
    }
  }

  /// A passing message must not cover the next button.
  Future<void> dismissMessages() async {
    for (final messenger in tester.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))) {
      messenger.removeCurrentSnackBar();
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  void check() {
    for (final state in tester.widgetList<SlMessageState>(find.byType(SlMessageState))) {
      if (state.title == 'Something Went Wrong' || state.title == 'No Internet Connection') {
        problems.add('$current: shows "${state.title}" – ${state.message}');
      }
    }
    if (find.byType(SlSkeleton).evaluate().isNotEmpty) {
      problems.add('$current: still loading after 10 s (${screenText()})');
    }
    if (find.text('Page not found').evaluate().isNotEmpty) problems.add('$current: not found');
  }

  /// Opens [route] and scrolls to its end so that lower content is laid out too.
  Future<void> open(String route) async {
    current = route;
    router.go(route);
    await settle();
    check();
    final list = find.byType(Scrollable);
    for (var i = 0; i < 6 && list.evaluate().isNotEmpty; i++) {
      await tester.drag(list.first, const Offset(0, -500), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 6 && list.evaluate().isNotEmpty; i++) {
      await tester.drag(list.first, const Offset(0, 500), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle();
    check();
  }

  /// Taps the last widget showing [text], scrolling it into view first.
  Future<void> press(String text) async {
    current = '$current > $text';
    await dismissMessages();
    final finder = find.text(text);
    for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (finder.evaluate().isEmpty) debugPrint('ONSCREEN ${screenText()}');
    expect(finder, findsWidgets, reason: current);
    await tester.ensureVisible(finder.last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(finder.last, warnIfMissed: false);
    await settle();
    check();
  }

  /// What the visitor can read right now, for failure reports.
  String screenText() => [for (final t in tester.widgetList<Text>(find.byType(Text))) ?t.data].join(' | ');

  Future<void> tap(Finder finder) async {
    await dismissMessages();
    await tester.ensureVisible(finder);
    await tester.tap(finder, warnIfMissed: false);
    await settle();
    check();
  }

  Future<void> type(String label, String text) async {
    final field = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);
    for (var i = 0; i < 20 && field.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, text);
    await tester.pump(const Duration(milliseconds: 100));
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
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            apiBaseUrlProvider.overrideWithValue(liveApi),
            tokenStoreProvider.overrideWithValue(_tokens),
            signedInProvider.overrideWith((ref) => ref.watch(sessionProvider) is SignedIn),
            launchStoreProvider.overrideWithValue(_Launch()),
            searchHistoryProvider.overrideWithValue(_History()),
            imagePickerProvider.overrideWithValue((context, {bool cameraFirst = false}) => _photo()),
          ],
          child: const CustomerApp(useGoogleFonts: false),
        ),
      );
      await app.settle();
      app.container = ProviderScope.containerOf(tester.element(find.byType(CustomerApp)));
      if (app.container.read(sessionProvider) is! SignedIn) {
        await app.container.read(sessionProvider.notifier).signIn(_phone, _password, remember: true);
        await app.settle();
      }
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
