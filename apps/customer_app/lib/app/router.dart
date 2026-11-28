import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../features/account/account_pages.dart';
import '../features/account/address_pages.dart';
import '../features/account/support_pages.dart';
import '../features/auth/auth_pages.dart';
import '../features/auth/intro_pages.dart';
import '../features/booking/booking_pages.dart';
import '../features/chat/chat_pages.dart';
import '../features/home/home_pages.dart';
import '../features/measurements/ai_measurement_page.dart';
import '../features/measurements/measurement_pages.dart';
import '../features/notifications/notification_pages.dart';
import '../features/orders/delivery_pages.dart';
import '../features/orders/fitting_pages.dart';
import '../features/orders/order_pages.dart';
import '../features/setup/setup_pages.dart';
import '../features/studio/studio_pages.dart';
import '../features/studio/tryon_pages.dart';
import '../features/tailor/tailor_pages.dart';
import '../presentation/view_models.dart';

const _signedOutPaths = {'/welcome', '/login', '/register', '/forgot-password', '/reset-password'};
const _entryPaths = {'/', '/onboarding', '/verify', ..._signedOutPaths};

/// Where a request for [path] must go for the given session; null keeps it.
String? guard(SessionState session, String path) {
  if (path.startsWith('/legal/')) return null;
  String? only(String target) => path == target ? null : target;
  return switch (session) {
    Starting() => only('/'),
    Onboarding() => only('/onboarding'),
    SignedOut() => _signedOutPaths.contains(path) ? null : '/welcome',
    Verifying() || SecondFactor() => only('/verify'),
    SignedIn(:final isNew) => _entryPaths.contains(path) ? (isNew ? '/setup/profile' : '/home') : null,
  };
}

GoRoute _route(String path, Widget Function(GoRouterState state) page, [List<RouteBase> routes = const []]) => GoRoute(
  path: path,
  // A different order or id in the same route is a different screen.
  pageBuilder: (context, state) => MaterialPage(key: ValueKey(state.uri.toString()), child: page(state)),
  routes: routes,
);

List<RouteBase> _routes() {
  String id(GoRouterState s, [String name = 'id']) => s.pathParameters[name]!;
  String? q(GoRouterState s, String name) => s.uri.queryParameters[name];
  return [
    _route('/', (_) => const SplashPage()),
    _route('/onboarding', (_) => const OnboardingPage()),
    _route('/welcome', (_) => const WelcomePage()),
    _route('/login', (_) => const LoginPage()),
    _route('/register', (_) => const RegisterPage()),
    _route('/verify', (_) => const VerifyPage()),
    _route('/forgot-password', (_) => const ForgotPasswordPage()),
    _route('/reset-password', (s) => ResetPasswordPage(identifier: q(s, 'id') ?? '')),
    _route('/legal/:slug', (s) => LegalPage(id(s, 'slug'))),

    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => HomeShell(shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/home', builder: (_, _) => const HomePage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/explore', builder: (_, _) => const SearchPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/orders', builder: (_, _) => const OrdersPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/studio', builder: (_, _) => const StudioPage())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfilePage())],
        ),
      ],
    ),

    // setup and profile
    _route('/setup/profile', (_) => const ProfileFormPage(setup: true)),
    _route('/setup/location', (_) => const LocationPage()),
    _route('/setup/address', (_) => const AddressFormPage(setup: true)),
    _route('/profile/edit', (_) => const ProfileFormPage()),
    _route('/addresses', (_) => const AddressBookPage()),
    _route('/addresses/new', (_) => const AddressFormPage()),
    _route('/addresses/:id', (s) => AddressFormPage(addressId: id(s))),

    // discovery and booking
    _route(
      '/search/results',
      (s) => SearchResultsPage(query: q(s, 'q'), garmentId: q(s, 'garment'), garmentName: q(s, 'name')),
    ),
    _route('/tailors/:id', (s) => TailorPage(id(s))),
    _route('/book/stitching', (_) => const BookingIntroPage('stitching')),
    _route('/book/alteration', (_) => const BookingIntroPage('alteration')),
    _route('/book/service', (s) => BookServicePage(workshopId: q(s, 'workshop'))),
    _route('/book/flow', (_) => const BookingFlowPage()),
    _route('/book/price', (_) => const PriceDetailsPage()),

    // orders
    _route('/orders/:id', (s) => OrderDetailsPage(id(s))),
    _route('/orders/:id/placed', (s) => OrderPlacedPage(id(s))),
    _route('/orders/:id/assignment', (s) => AssignmentPage(id(s))),
    _route('/orders/:id/timeline', (s) => TimelinePage(id(s))),
    _route('/orders/:id/tailor/:workshop', (s) => TailorPage(id(s, 'workshop'), orderId: id(s))),
    _route('/orders/:id/cancel', (s) => CancelOrderPage(id(s))),
    _route('/orders/:id/issue', (s) => ReportIssuePage(id(s))),
    _route('/orders/:id/receipt', (s) => ReceiptPage(id(s))),
    _route('/orders/:id/support', (s) => OrderSupportPage(id(s))),
    _route('/orders/:id/review', (s) => ReviewPage(id(s))),
    _route('/orders/:id/tracking', (s) => TrackingPage(id(s))),
    _route('/orders/:id/delivery', (s) => DeliveryDetailsPage(id(s))),
    _route('/orders/:id/rider/:task', (s) => RiderPage(id(s), id(s, 'task'))),
    _route('/orders/:id/reschedule/:task', (s) => ReschedulePage(id(s), id(s, 'task'))),
    _route('/orders/:id/confirm-delivery', (s) => ConfirmDeliveryPage(id(s))),
    _route('/orders/:id/fittings', (s) => FittingsPage(id(s))),
    _route('/orders/:id/fittings/new', (s) => BookFittingPage(id(s))),
    _route('/orders/:id/fittings/:fitting/feedback', (s) => FittingFeedbackPage(id(s), id(s, 'fitting'))),
    _route('/orders/:id/revisions', (s) => RevisionsPage(id(s))),
    _route('/orders/:id/revisions/new', (s) => NewRevisionPage(id(s))),
    _route('/chats', (_) => const ChatListPage()),
    _route('/chats/:id', (s) => ChatPage(id(s))),

    // measurements
    _route('/measurements', (_) => const MeasurementCenterPage()),
    _route('/measurements/profiles', (_) => const MeasurementProfilesPage()),
    _route('/measurements/new', (s) => CreateProfilePage(garmentId: q(s, 'garment'))),
    _route(
      '/measurements/enter',
      (s) => MeasurementEntryPage(garmentId: q(s, 'garment'), name: q(s, 'name'), unit: q(s, 'unit') ?? 'in'),
    ),
    _route('/measurements/guide', (_) => const MeasurementGuidePage()),
    _route('/measurements/ai', (s) => AiMeasurementPage(garmentId: q(s, 'garment'))),
    _route('/measurements/:id', (s) => ProfileDetailsPage(id(s))),
    _route('/measurements/:id/edit', (s) => MeasurementEntryPage(profileId: id(s))),

    // AI studio and try-on
    _route('/studio/chat', (s) => DesignChatPage(conversationId: q(s, 'id'), prompt: q(s, 'prompt'))),
    _route('/studio/prompts', (_) => const PromptsPage()),
    _route('/studio/history', (_) => const ConversationHistoryPage()),
    _route('/studio/designs', (_) => const DesignsPage()),
    _route('/studio/designs/:id', (s) => DesignDetailsPage(id(s))),
    _route('/tryon', (_) => const TryOnPage()),
    _route('/tryon/looks', (_) => const SavedLooksPage()),
    _route('/tryon/jobs/:id', (s) => TryOnJobPage(id(s))),

    // notifications, account and support
    _route('/notifications', (s) => NotificationsPage(group: q(s, 'group'))),
    _route('/notifications/categories', (_) => const NotificationCategoriesPage()),
    _route('/notifications/preferences', (_) => const NotificationPreferencesPage()),
    _route('/notifications/permission', (_) => const PushPermissionPage()),
    _route('/notifications/:id', (s) => NotificationDetailsPage(id(s))),
    _route('/saved-designs', (_) => const SavedDesignsPage()),
    _route('/favorites', (_) => const FavoritesPage()),
    _route('/help', (_) => const HelpPage()),
    _route('/help/faq', (_) => const FaqPage()),
    _route('/help/contact', (s) => ContactSupportPage(orderId: q(s, 'order'))),
    _route('/help/new-ticket', (s) => NewTicketPage(orderId: q(s, 'order'))),
    _route('/help/tickets', (_) => const TicketsPage()),
    _route('/help/tickets/:id', (s) => TicketPage(id(s))),
    _route('/settings', (_) => const SettingsPage()),
    _route('/settings/privacy', (_) => const PrivacyPage()),
    _route('/settings/security', (_) => const SecurityPage()),
    _route('/settings/password', (_) => const ChangePasswordPage()),
    _route('/settings/language', (_) => const LanguagePage()),
    _route('/settings/theme', (_) => const ThemePage()),
    _route('/about', (_) => const AboutPage()),
  ];
}

final routerProvider = Provider<GoRouter>((ref) {
  final changes = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => changes.value++);
  final router = GoRouter(
    refreshListenable: changes,
    redirect: (context, state) => guard(ref.read(sessionProvider), state.uri.path),
    routes: _routes(),
    errorBuilder: (context, _) => Scaffold(
      body: SlMessageState(
        title: 'Page not found',
        message: 'The screen you asked for does not exist.',
        actionLabel: 'Go back',
        onAction: () => context.go('/home'),
      ),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    changes.dispose();
  });
  return router;
});
