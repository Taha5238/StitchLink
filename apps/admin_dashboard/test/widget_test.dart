import 'package:admin_dashboard/app/app.dart';
import 'package:admin_dashboard/app/router.dart';
import 'package:admin_dashboard/core/api_exception.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeAdminRepository admin;

  setUp(() {
    auth = FakeAuthRepository();
    admin = FakeAdminRepository()
      ..reads['/notifications/counts'] = <String, dynamic>{'unread': 3}
      ..pages['/admin/orders'] = [
        {'id': 'o1', 'code': 'SL-1', 'status': 'pending', 'total': '1500.00'},
      ];
  });

  Future<ProviderContainer> start(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          adminRepositoryProvider.overrideWithValue(admin),
          socketOpenerProvider.overrideWithValue((_) => FakeSocket()),
        ],
        child: const AdminApp(useGoogleFonts: false),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(AdminApp)));
  }

  testWidgets('login validates input, shows server errors and opens the dashboard shell', (tester) async {
    await start(tester, const Size(1440, 900));
    expect(find.text('Welcome Back'), findsOneWidget);

    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Enter your email address'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'admin@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'wrong');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect email or password.'), findsOneWidget);

    admin.failure = const ApiException('offline', code: 'network');
    await tester.enterText(find.byType(TextFormField).last, FakeAuthRepository.password);
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('Admin Panel'), findsOneWidget);
    expect(find.text('Test Admin'), findsOneWidget);
  });

  testWidgets('sidebar shows only permitted modules and navigates', (tester) async {
    auth.saved = viewer;
    final container = await start(tester, const Size(1440, 900));
    expect(find.text('Orders'), findsWidgets);
    expect(find.text('Customers'), findsNothing);
    container.read(routerProvider).go('/security');
    await tester.pumpAndSettle();
    expect(find.text('Access denied'), findsOneWidget);
  });

  testWidgets('order list renders rows, then an error with retry', (tester) async {
    auth.saved = superAdmin;
    final container = await start(tester, const Size(1440, 900));
    admin.reads['/admin/analytics/dashboard'] = null;
    container.read(routerProvider).go('/orders/list');
    await tester.pumpAndSettle();
    expect(find.textContaining('SL-1'), findsOneWidget);

    admin.failure = const ApiException('Database is busy.');
    container.read(dataVersionProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(find.text('Database is busy.'), findsOneWidget);
  });

  testWidgets('phones get a drawer instead of the sidebar', (tester) async {
    auth.saved = viewer;
    await start(tester, const Size(390, 800));
    expect(find.byType(Drawer), findsNothing);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logout offers to end other sessions', (tester) async {
    auth.saved = viewer;
    await start(tester, const Size(1440, 900));
    await tester.tap(find.byTooltip('Account menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminate other sessions'));
    await tester.tap(find.widgetWithText(FilledButton, 'Logout'));
    await tester.pumpAndSettle();
    expect(auth.loggedOutEverywhere, isTrue);
    expect(find.text('Welcome Back'), findsOneWidget);
  });
}
