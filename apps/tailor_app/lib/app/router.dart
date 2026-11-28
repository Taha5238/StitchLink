import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_features/stitchlink_features.dart';

import '../features/earnings/earnings_pages.dart';
import '../features/growth/growth_pages.dart';
import '../features/home/home_pages.dart';
import '../features/measurements/measurement_pages.dart';
import '../features/orders/order_pages.dart';
import '../features/production/production_pages.dart';
import '../features/registration/registration_pages.dart';
import '../features/workshop/workshop_pages.dart';
import 'gate.dart';

const notificationCategories = {
  'orders': 'Orders',
  'assignments': 'Requests',
  'deadlines': 'Deadlines',
  'payments': 'Payments',
  'fittings': 'Fittings',
  'revisions': 'Revisions',
};

List<RouteBase> _routes() {
  String id(GoRouterState s) => s.pathParameters['id']!;
  return [
    ...sharedRoutes(
      notificationCategories: notificationCategories,
      orderRoute: (data) => data['order_id'] == null ? '/orders' : '/orders/${data['order_id']}',
    ),
    ...walletRoutes(),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => HomeShell(shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/home', builder: (_, _) => const HomePage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/orders', builder: (_, _) => const OrdersPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/production', builder: (_, _) => const ProductionPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/earnings', builder: (_, _) => const EarningsPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileTab())],
        ),
      ],
    ),

    // registration
    page('/loading', (_) => const LoadingPage()),
    page('/registration', (_) => const RegistrationPage()),
    page('/pending', (_) => const PendingPage()),

    // orders
    page('/requests', (_) => const RequestsPage()),
    page('/requests/:id', (s) => RequestDetailsPage(id(s))),
    page('/orders/:id', (s) => OrderDetailsPage(id(s))),
    page('/orders/:id/accepted', (s) => AcceptedPage(id(s))),
    page('/orders/:id/images', (s) => GarmentImagesPage(id(s))),
    page('/orders/:id/measurements', (s) => OrderMeasurementsPage(id(s))),
    page('/orders/:id/instructions', (s) => InstructionsPage(id(s))),
    page('/orders/:id/timeline', (s) => TimelinePage(id(s))),
    page('/orders/:id/clarification', (s) => ClarificationPage(id(s))),
    page('/orders/:id/history', (s) => CommunicationHistoryPage(id(s))),
    page('/orders/:id/extension', (s) => ExtensionPage(id(s))),

    // production
    page('/orders/:id/start', (s) => StartWorkPage(id(s))),
    page('/orders/:id/progress', (s) => ProgressPage(id(s))),
    page('/orders/:id/quality', (s) => QualityPage(id(s))),
    page('/orders/:id/finishing', (s) => FinishingPage(id(s))),
    page('/orders/:id/ready', (s) => ReadyPage(id(s))),
    page('/orders/:id/completed', (s) => CompletedPage(id(s))),
    page('/orders/:id/fittings', (s) => FittingsPage(id(s))),

    // measurements
    page('/measurements', (_) => const MeasurementsPage()),
    page('/measurements/:id', (s) => MeasurementProfilePage(id(s))),
    page('/measurements/:id/edit', (s) => EditMeasurementPage(id(s))),

    // workshop
    page('/workshop', (_) => const WorkshopPage()),
    page('/workshop/profile', (_) => const WorkshopProfilePage()),
    page('/workshop/edit/:part', (s) => WorkshopEditPage(s.pathParameters['part']!)),
    page('/workshop/hours', (_) => const WorkshopEditPage('hours')),
    page('/workshop/calendar', (_) => const CalendarPage()),
    page('/workshop/acceptance', (_) => const AcceptancePage()),
    page('/workshop/closure', (_) => const ClosurePage()),
    page('/workshop/holidays', (_) => const HolidaysPage()),
    page('/workshop/capacity', (_) => const CapacityPage()),
    page('/workshop/updated', (_) => const AvailabilityUpdatedPage()),
    page('/portfolio', (_) => const WorkshopEditPage('portfolio')),

    // money and growth
    page('/earnings/orders/:id', (s) => OrderEarningPage(id(s))),
    page('/ratings', (_) => const RatingsPage()),
    page('/ratings/reviews', (_) => const ReviewsPage()),
    page('/ratings/feedback', (_) => const FeedbackPage()),
    page('/ratings/reviews/:id', (s) => ReviewPage(id(s))),
    page('/ratings/reviews/:id/respond', (s) => RespondPage(id(s))),
    page('/analytics', (_) => const AnalyticsPage()),
    page('/analytics/completion', (_) => const CompletionPage()),
    page('/analytics/retention', (_) => const RetentionPage()),
    page('/analytics/insights', (_) => const InsightsPage()),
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
