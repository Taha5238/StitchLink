/// Drives a provider app against a running development backend.
///
/// flutter test test/live --dart-define=LIVE_API=http://localhost:8010/api/v1
///   --dart-define=LIVE_PHONE=... --dart-define=LIVE_PASSWORD=...
library;

import 'dart:io';
import 'dart:ui' show ImageByteFormat, PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'stitchlink_features.dart';

const liveApi = String.fromEnvironment('LIVE_API');
const livePhone = String.fromEnvironment('LIVE_PHONE');
const livePassword = String.fromEnvironment('LIVE_PASSWORD');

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
final _tokens = <String, MemoryTokenStore>{};

/// The app plus every problem noticed while driving it.
class LiveApp {
  LiveApp(this.tester, this._router);

  final WidgetTester tester;
  final ProviderListenable<GoRouter> _router;
  final problems = <String>{};
  String current = 'startup';
  late final ProviderContainer container;
  GoRouter get router => container.read(_router);
  DataRepository get data => container.read(dataRepositoryProvider);

  /// Waits until nothing has been loading for a moment: a request may start a little after a tap.
  Future<void> settle() async {
    var quiet = 0;
    for (var i = 0; i < 100 && quiet < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      // A ring with a value is a chart, not a spinner.
      final loading =
          find.byType(SlSkeleton).evaluate().isNotEmpty ||
          find.byWidgetPredicate((w) => w is CircularProgressIndicator && w.value == null).evaluate().isNotEmpty;
      quiet = loading ? 0 : quiet + 1;
    }
  }

  /// What the visitor can read right now, for failure reports.
  String screenText() => [for (final t in tester.widgetList<Text>(find.byType(Text))) ?t.data].join(' | ');

  void check() {
    for (final state in tester.widgetList<SlMessageState>(find.byType(SlMessageState))) {
      if (state.title == 'Something Went Wrong' || state.title == 'No Internet Connection') {
        problems.add('$current: shows "${state.title}" – ${state.message}');
      }
    }
    if (find.byType(SlSkeleton).evaluate().isNotEmpty) problems.add('$current: still loading (${screenText()})');
    if (find.text('Page not found').evaluate().isNotEmpty) problems.add('$current: not found');
  }

  Future<void> _scroll(double dy, [int times = 1]) async {
    final list = find.byType(Scrollable);
    for (var i = 0; i < times && list.evaluate().isNotEmpty; i++) {
      await tester.drag(list.first, Offset(0, dy), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Opens [route] and scrolls to its end so that lower content is laid out too.
  Future<void> open(String route) async {
    current = route;
    router.go(route);
    await settle();
    check();
    await _scroll(-500, 6);
    await settle();
    check();
    await _scroll(500, 6);
    await settle();
  }

  /// A passing message must not cover the next button.
  Future<void> dismissMessages() async {
    for (final messenger in tester.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))) {
      messenger.removeCurrentSnackBar();
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<Finder> _reveal(Finder finder) async {
    for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
      await _scroll(-300);
    }
    if (finder.evaluate().isEmpty) debugPrint('ONSCREEN ${screenText()}');
    expect(finder, findsWidgets, reason: current);
    return finder;
  }

  /// Taps the last widget showing [text], scrolling to it first.
  Future<void> press(String text) async {
    current = '$current > $text';
    await dismissMessages();
    final finder = await _reveal(find.text(text));
    await tester.ensureVisible(finder.last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(finder.last, warnIfMissed: false);
    await settle();
    check();
  }

  Future<void> tap(Finder finder) async {
    await dismissMessages();
    await _reveal(finder);
    await tester.ensureVisible(finder.first);
    await tester.tap(finder.first, warnIfMissed: false);
    await settle();
    check();
  }

  Future<void> type(String label, String text) async {
    final field = await _reveal(find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label));
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, text);
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Starts [app], optionally signs in as [phone], runs [body] and fails with the collected problems.
  static Future<void> run(
    WidgetTester tester,
    LiveTestWidgetsFlutterBinding binding, {
    required Widget app,
    required ProviderListenable<GoRouter> router,
    required AppSpec spec,
    required Future<void> Function(LiveApp app) body,
    Size size = const Size(390, 844),
    String? phone = livePhone,

    /// Stand-ins for plugins that have no implementation on a test machine.
    List<Override> overrides = const [],
  }) async {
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

    final live = LiveApp(tester, router);
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      // The full report names the widget that caused it.
      FlutterError.dumpErrorToConsole(details, forceReport: true);
      live.problems.add('${live.current}: ${details.exceptionAsString().split('\n').first}');
    };
    try {
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appSpecProvider.overrideWithValue(spec),
            apiBaseUrlProvider.overrideWithValue(liveApi),
            tokenStoreProvider.overrideWithValue(_tokens.putIfAbsent(phone ?? 'new', MemoryTokenStore.new)),
            signedInProvider.overrideWith((ref) => ref.watch(sessionProvider) is SignedIn),
            launchStoreProvider.overrideWithValue(_Launch()),
            imagePickerProvider.overrideWithValue((context, {bool cameraFirst = false}) => _photo()),
            ...overrides,
          ],
          child: app,
        ),
      );
      await live.settle();
      live.container = ProviderScope.containerOf(tester.element(find.byWidget(app)));
      if (phone != null) {
        if (live.container.read(sessionProvider) is! SignedIn) {
          await live.container.read(sessionProvider.notifier).signIn(phone, livePassword, remember: true);
          await live.settle();
        }
        expect(live.container.read(sessionProvider), isA<SignedIn>(), reason: 'live sign-in failed');
      }
      try {
        await body(live);
      } catch (_) {
        debugPrint('stopped at "${live.current}" after: ${live.problems.join(' ;; ')}');
        rethrow;
      }
    } finally {
      FlutterError.onError = previous;
    }
    expect(live.problems, isEmpty, reason: live.problems.join('\n'));
  }
}
