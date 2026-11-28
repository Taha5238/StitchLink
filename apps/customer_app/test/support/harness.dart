/// A signed-in app over fake data, for flows a live run cannot reach on demand.
library;

import 'dart:typed_data';

import 'package:customer_app/app/app.dart';
import 'package:customer_app/app/router.dart';
import 'package:customer_app/domain/entities.dart';
import 'package:customer_app/domain/repositories.dart';
import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';
import 'package:stitchlink_mobile_kit/testing.dart';

const user = CustomerUser(id: 'u1', fullName: 'Ayesha Khan');

class SignedInAuth implements AuthRepository {
  bool loggedOut = false;

  @override
  Future<CustomerUser?> restore() async => user;

  @override
  Future<void> logout() async => loggedOut = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SeenLaunch implements LaunchStore {
  @override
  Future<bool> seenOnboarding() async => true;

  @override
  Future<void> markOnboardingSeen() async {}
}

class FakeDevice implements DeviceActions {
  final calls = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add('${invocation.memberName}');
    return Future<void>.value();
  }
}

class TestApp {
  TestApp(this.tester, this.data, this.auth, this.container);

  final WidgetTester tester;
  final FakeData data;
  final SignedInAuth auth;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);

  static Future<TestApp> start(WidgetTester tester, Map<String, Object?> responses) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = FakeData({
      '/me/profile': {'full_name': 'Ayesha Khan', 'theme': 'light'},
      '/notifications/counts': {'unread': 0, 'total': 0, 'by_category': <String, int>{}},
      '/customers/me/addresses': <Object>[],
      '/services/garments': <Object>[],
      '/orders': <Object>[],
      ...responses,
    });
    final auth = SignedInAuth();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          launchStoreProvider.overrideWithValue(SeenLaunch()),
          dataRepositoryProvider.overrideWithValue(data),
          deviceProvider.overrideWithValue(FakeDevice()),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          imagePickerProvider.overrideWithValue(
            (context, {bool cameraFirst = false}) async => (bytes: Uint8List(8), name: 'photo.jpg'),
          ),
        ],
        child: const CustomerApp(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(CustomerApp)));
    return TestApp(tester, data, auth, container);
  }

  Future<void> open(String route) async {
    router.push(route);
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> press(String text) => tap(find.text(text).last);

  Future<void> type(String label, String text) async {
    final field = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, text);
    await tester.pumpAndSettle();
  }
}
