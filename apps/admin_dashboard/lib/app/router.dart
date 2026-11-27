import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../features/ai_pages.dart';
import '../features/assignment_pages.dart';
import '../features/auth_pages.dart';
import '../features/deadline_pages.dart';
import '../features/notification_pages.dart';
import '../features/operations_pages.dart';
import '../features/order_pages.dart';
import '../features/people_pages.dart';
import '../features/profile_pages.dart';
import '../features/report_pages.dart';
import '../features/security_pages.dart';
import '../features/settings_pages.dart';
import '../features/support_pages.dart';
import '../presentation/view_models.dart';
import 'navigation.dart';
import 'shell.dart';

const _public = {'/login', '/forgot-password', '/reset-password'};

/// Where a request for [location] must go for the given session; null keeps it.
String? guard(SessionState session, Uri location) {
  final path = location.path;
  final from = location.queryParameters['from'];
  String withFrom(String target) {
    final keep = from ?? (_public.contains(path) || path == '/splash' || path == '/' ? null : '$location');
    return keep == null ? target : Uri(path: target, queryParameters: {'from': keep}).toString();
  }

  switch (session) {
    case Restoring():
      return path == '/splash' ? null : withFrom('/splash');
    case SignedOut() || AwaitingCode():
      return _public.contains(path) ? null : withFrom('/login');
    case SignedIn(:final user):
      if (_public.contains(path) || path == '/splash' || path == '/') {
        // Only same-app paths are followed after sign-in.
        final target = from != null && from.startsWith('/') && !from.startsWith('//') ? from : homeFor(user);
        return target;
      }
      final needed = permissionFor(path);
      if (needed != null && !user.can(needed)) {
        return path == '/dashboard' ? homeFor(user) : '/forbidden';
      }
      return null;
  }
}

class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SlLogo(height: 48, caption: 'Admin Panel', stacked: true),
          SizedBox(height: SlSpace.xl),
          CircularProgressIndicator(),
        ],
      ),
    ),
  );
}

Widget _message(BuildContext context, String title, String message) => Center(
  child: SlMessageState(
    title: title,
    message: message,
    icon: Icons.block,
    actionLabel: 'Go to home',
    onAction: () => context.go('/'),
  ),
);

/// One dashboard screen; [children] only group paths under a common prefix.
class _Screen {
  const _Screen(this.path, this.build, this.children);

  final String path;
  final Widget Function(GoRouterState state) build;
  final List<_Screen> children;
}

_Screen _page(String path, Widget Function(GoRouterState state) build, [List<_Screen> children = const []]) =>
    _Screen(path, build, children);

/// Routes are registered flat, so opening a screen never builds (and loads) its parent underneath it.
List<GoRoute> _flatten(Iterable<_Screen> screens, [String base = '']) => [
  for (final screen in screens) ...[
    GoRoute(
      path: base.isEmpty ? screen.path : '$base/${screen.path}',
      pageBuilder: (context, state) => NoTransitionPage(
        // Also keyed by location, so page state resets when only a path parameter changes.
        key: ValueKey('${state.pageKey.value}|${state.uri}'),
        child: screen.build(state),
      ),
    ),
    ..._flatten(screen.children, base.isEmpty ? screen.path : '$base/${screen.path}'),
  ],
];

List<_Screen> _people(People kind) => [
  _page('/${kind.name}', (_) => PeopleDashboardPage(kind), [
    _page('list', (_) => PeopleListPage(kind)),
    if (kind != People.customers) _page('requests', (_) => RegistrationRequestsPage(kind)),
    _page(':id', (s) => PersonProfilePage(kind, s.pathParameters['id']!, initialTab: s.uri.queryParameters['tab'])),
  ]),
];

final _screens = <_Screen>[
  _page('/dashboard', (_) => const DashboardPage()),
  ..._people(People.customers),
  ..._people(People.tailors),
  ..._people(People.riders),
  _page('/orders', (_) => const OrdersDashboardPage(), [
    _page('list', (_) => const OrderListPage()),
    _page('cancellations', (_) => const CancellationsPage()),
    _page('issues', (_) => const IssuesPage()),
    _page(':id', (s) => OrderDetailPage(s.pathParameters['id']!)),
  ]),
  _page('/assignments', (_) => const AssignmentDashboardPage(), [
    _page('unassigned', (_) => const UnassignedOrdersPage()),
    _page('riders', (_) => const RiderAssignmentPage()),
    _page('config', (_) => const AssignmentConfigPage()),
    _page('history', (_) => const AssignmentHistoryPage()),
    _page('orders/:id', (s) => AssignOrderPage(s.pathParameters['id']!)),
  ]),
  _page('/operations', (_) => const OperationsDashboardPage(), [
    _page('pickups', (_) => const OperationsDashboardPage(kind: 'pickup'), [
      _page('list', (_) => const TaskListPage(kind: 'pickup')),
    ]),
    _page('deliveries', (_) => const OperationsDashboardPage(kind: 'delivery'), [
      _page('list', (_) => const TaskListPage(kind: 'delivery')),
    ]),
    _page('live', (_) => const LiveMapPage()),
    _page('failed', (_) => const TaskListPage(failedOnly: true)),
    _page('tasks/:id', (s) => TaskDetailPage(s.pathParameters['id']!)),
  ]),
  _page('/deadlines', (_) => const DeadlineDashboardPage(), [
    _page('approaching', (_) => const RiskOrdersPage('approaching')),
    _page('at-risk', (_) => const RiskOrdersPage('at_risk')),
    _page('delayed', (_) => const RiskOrdersPage('delayed')),
    _page('urgent', (_) => const RiskOrdersPage('urgent')),
    _page('orders/:id', (s) => DeadlineDetailPage(s.pathParameters['id']!)),
    _page('escalations', (_) => const EscalationsPage()),
    _page('extensions', (_) => const ExtensionsPage()),
    _page('workload', (_) => const WorkloadPage()),
    _page('alerts', (_) => const DeadlineSettingsPage()),
  ]),
  _page('/reports', (_) => const AnalyticsPage(), [
    _page('builder', (_) => const ReportBuilderPage()),
    _page('run/:key', (s) => ReportPage(s.pathParameters['key']!, filters: s.uri.queryParameters)),
    // Fixed paths used by the report tabs; each is a server report key.
    for (final key in const ['orders', 'customers', 'tailors', 'riders', 'operations', 'financial', 'commission'])
      _page(key, (_) => ReportPage(key)),
  ]),
  _page('/finance', (_) => const WithdrawalsPage(), [
    _page('refunds', (_) => const FinanceListPage(FinanceList.refunds)),
    _page('commissions', (_) => const FinanceListPage(FinanceList.commissions)),
    _page('payments', (_) => const FinanceListPage(FinanceList.payments)),
  ]),
  _page('/ai', (_) => const AiOverviewPage(AiView.overview), [
    _page('recommendations', (_) => const RecommendationAnalyticsPage(assignment: false)),
    _page('assignment', (_) => const RecommendationAnalyticsPage(assignment: true)),
    _page('risk', (_) => const RiskAnalyticsPage()),
    _page('usage', (_) => const AiOverviewPage(AiView.usage)),
    _page('responses', (_) => const AiOverviewPage(AiView.responses)),
    _page('failures', (_) => const AiOverviewPage(AiView.failures)),
    _page('requests', (_) => const AiRequestsPage()),
    _page('config', (_) => const AiConfigPage()),
    _page('alerts', (_) => const AiAlertsPage()),
  ]),
  _page('/notifications', (_) => const NotificationDashboardPage(), [
    _page('templates/:audience', (s) => TemplatesPage(s.pathParameters['audience']!)),
    _page('email', (_) => const TemplatePreviewPage(sms: false)),
    _page('sms', (_) => const TemplatePreviewPage(sms: true)),
    _page('campaigns', (_) => const CampaignsPage()),
    _page('broadcast', (_) => const BroadcastPage()),
    _page('deliveries', (_) => const DeliveryLogsPage()),
    _page('providers', (_) => const ProvidersPage()),
  ]),
  _page('/settings', (_) => const SettingsDashboardPage(), [
    _page('business', (_) => const BusinessSettingsPage()),
    _page('categories', (_) => const CategoriesPage()),
    _page('services', (_) => const ServicesPage()),
    _page('options', (_) => const CatalogOptionsPage()),
    _page('pricing', (_) => const PricingSettingsPage()),
    _page('commission', (_) => const CommissionSettingsPage()),
    _page('payments', (_) => const TaxPaymentSettingsPage()),
    _page('locations', (_) => const LocationsPage()),
    _page('hours', (_) => const HoursSettingsPage()),
    _page('app', (_) => const AppSettingsPage()),
  ]),
  _page('/users', (_) => const AdminUsersPage(), [_page('roles', (_) => const RolesPage())]),
  _page('/security', (_) => const SecurityDashboardPage(), [
    _page('audit', (_) => const AuditLogsPage()),
    _page('logins', (_) => const LoginHistoryPage()),
    _page('sessions', (_) => const SessionsPage()),
    _page('api-keys', (_) => const ApiKeysPage()),
    _page('webhooks', (_) => const WebhooksPage()),
    _page('backups', (_) => const BackupsPage()),
    _page('health', (_) => const HealthPage()),
    _page('policy', (_) => const SecurityPolicyPage()),
  ]),
  _page('/support', (_) => const TicketsPage(), [_page(':id', (s) => TicketPage(s.pathParameters['id']!))]),
  _page('/help', (_) => const HelpCenterPage(), [
    _page('faqs', (_) => const FaqAdminPage()),
    _page('pages', (_) => const ContentAdminPage()),
    _page('read/:slug', (s) => ContentPageView(s.pathParameters['slug']!)),
  ]),
  _page('/profile', (_) => const ProfilePage(), [
    _page('security', (_) => const ProfileSecurityPage()),
    _page('notifications', (_) => const NotificationPreferencesPage()),
    _page('language', (_) => const LanguagePage()),
    _page('appearance', (_) => const AppearancePage()),
  ]),
  _page('/inbox', (_) => const InboxPage()),
  _page('/search', (s) => SearchPage(s.uri.queryParameters['q'] ?? '')),
  _page('/activity', (_) => const ActivityPage()),
];

final routerProvider = Provider<GoRouter>((ref) {
  final changes = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => changes.value++);
  final router = GoRouter(
    refreshListenable: changes,
    redirect: (context, state) => guard(ref.read(sessionProvider), state.uri),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const _SplashPage()),
      GoRoute(path: '/splash', builder: (_, _) => const _SplashPage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordPage()),
      GoRoute(
        path: '/reset-password',
        builder: (_, state) => ResetPasswordPage(email: state.uri.queryParameters['email'] ?? ''),
      ),
      ShellRoute(
        builder: (_, _, child) => AdminShell(child: child),
        routes: [
          ..._flatten(_screens),
          GoRoute(
            path: '/forbidden',
            builder: (context, _) =>
                _message(context, 'Access denied', 'Your role does not include permission for this page.'),
          ),
        ],
      ),
    ],
    errorBuilder: (context, _) =>
        Scaffold(body: _message(context, 'Page not found', 'The address does not match any screen.')),
  );
  ref.onDispose(() {
    router.dispose();
    changes.dispose();
  });
  return router;
});
