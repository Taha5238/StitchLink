import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_features/stitchlink_features.dart';

import '../features/earnings/earnings_pages.dart';
import '../features/home/home_pages.dart';
import '../features/schedule/schedule_pages.dart';
import '../features/setup/setup_pages.dart';
import '../features/tasks/task_pages.dart';
import 'gate.dart';

const notificationCategories = {
  'pickups': 'Pickups',
  'deliveries': 'Deliveries',
  'assignments': 'Requests',
  'reminders': 'Reminders',
  'payments': 'Payments',
};

List<RouteBase> _routes() {
  String id(GoRouterState s) => s.pathParameters['id']!;
  return [
    ...sharedRoutes(
      notificationCategories: notificationCategories,
      orderRoute: (data) => data['task_id'] == null ? '/tasks' : '/tasks/${data['task_id']}',
    ),
    ...walletRoutes(),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => HomeShell(shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/home', builder: (_, _) => const HomePage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/tasks', builder: (_, _) => const TasksPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/earnings', builder: (_, _) => const EarningsPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/schedule', builder: (_, _) => const SchedulePage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfilePage())],
        ),
      ],
    ),

    // setup
    page('/loading', (_) => const LoadingPage()),
    page('/setup', (_) => const SetupPage()),
    page('/pending', (_) => const PendingPage()),

    // trips
    page('/requests', (_) => const RequestsPage()),
    page('/tasks/:id', (s) => TaskPage(id(s))),
    page('/tasks/:id/navigate', (s) => NavigatePage(id(s))),
    page('/tasks/:id/scan', (s) => ScanPage(id(s))),
    page('/tasks/:id/complete', (s) => CompletePage(id(s))),
    page('/tasks/:id/contact', (s) => ContactPage(id(s))),
    page('/tasks/:id/problem', (s) => ProblemPage(id(s))),

    // money and performance
    page('/earnings/tasks/:id', (s) => TaskEarningPage(id(s))),
    page('/performance', (_) => const PerformancePage()),
    page('/summary', (_) => const SummaryPage()),

    // schedule and profile
    page('/schedule/online', (_) => const OnlinePage()),
    page('/schedule/week', (_) => const WeekPage()),
    page('/schedule/hours', (_) => const HoursPage()),
    page('/schedule/break', (_) => const BreakPage()),
    page('/profile/edit/:part', (s) => EditPage(s.pathParameters['part']!)),
    page('/profile/account', (_) => const AccountPage()),
  ];
}

final routerProvider = Provider<GoRouter>((ref) {
  final changes = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => changes.value++);
  ref.listen(verificationProvider, (_, _) => changes.value++);
  final router = GoRouter(
    refreshListenable: changes,
    redirect: (context, state) => sessionGuard(
      ref.read(sessionProvider),
      state.uri.path,
      (path) => verificationGate(ref.read(verificationProvider), path),
    ),
    routes: _routes(),
    errorBuilder: (context, _) => notFound(context),
  );
  ref.onDispose(() {
    router.dispose();
    changes.dispose();
  });
  return router;
});
