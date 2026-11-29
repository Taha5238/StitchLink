/// The frame of a provider app: theme, routing and the sign-in guard.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import 'account_pages.dart';
import 'auth_pages.dart';
import 'chat_pages.dart';
import 'notification_pages.dart';
import 'session.dart';
import 'support_pages.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

const _signedOutPaths = {'/login', '/register', '/forgot-password', '/reset-password'};
const _entryPaths = {'/', '/onboarding', '/verify', ..._signedOutPaths};

/// Where a request for [path] must go; null keeps it. [signedIn] applies the app's own rules,
/// such as holding unverified providers in registration.
String? sessionGuard(SessionState session, String path, String? Function(String path) signedIn) {
  if (path.startsWith('/legal/')) return null;
  String? only(String target) => path == target ? null : target;
  return switch (session) {
    Starting() => only('/'),
    Onboarding() => only('/onboarding'),
    SignedOut() => _signedOutPaths.contains(path) ? null : '/login',
    Verifying() || SecondFactor() => only('/verify'),
    SignedIn() =>
      signedIn(_entryPaths.contains(path) ? '/home' : path) ?? (_entryPaths.contains(path) ? '/home' : null),
  };
}

/// A route keyed by its address, so a different record is a different screen.
GoRoute page(String path, Widget Function(GoRouterState state) build) => GoRoute(
  path: path,
  pageBuilder: (context, state) => MaterialPage(key: ValueKey(state.uri.toString()), child: build(state)),
);

/// Sign-in, notification, chat, support and settings routes.
List<RouteBase> sharedRoutes({
  required Map<String, String> notificationCategories,
  required String Function(JsonMap data) orderRoute,
}) {
  String id(GoRouterState s) => s.pathParameters['id']!;
  return [
    page('/', (_) => const SplashPage()),
    page('/onboarding', (_) => const OnboardingPage()),
    page('/login', (_) => const LoginPage()),
    page('/register', (_) => const RegisterPage()),
    page('/verify', (_) => const VerifyPage()),
    page('/forgot-password', (_) => const ForgotPasswordPage()),
    page('/reset-password', (s) => ResetPasswordPage(s.uri.queryParameters['id'] ?? '')),
    page('/legal/:slug', (s) => LegalPage(s.pathParameters['slug']!)),
    page('/notifications', (_) => NotificationsPage(categories: notificationCategories)),
    page('/notifications/preferences', (_) => NotificationPreferencesPage(categories: notificationCategories)),
    page('/notifications/:id', (s) => NotificationDetailsPage(id(s), orderRoute: orderRoute)),
    page('/chats', (_) => const ChatListPage()),
    page('/chats/:id', (s) => ChatPage(id(s))),
    page('/help', (_) => const HelpPage()),
    page('/help/faq', (_) => const FaqPage()),
    page('/help/new-ticket', (s) => NewTicketPage(orderId: s.uri.queryParameters['order'])),
    page('/help/tickets', (_) => const TicketsPage()),
    page('/help/tickets/:id', (s) => TicketPage(id(s))),
    page('/settings', (_) => const SettingsPage()),
    page('/settings/profile', (_) => const ProfileFormPage()),
    page('/settings/security', (_) => const SecurityPage()),
    page('/settings/password', (_) => const ChangePasswordPage()),
    page('/settings/two-factor', (_) => const TwoFactorPage()),
    page('/settings/activity', (_) => const LoginActivityPage()),
    page('/settings/language', (_) => const LanguagePage()),
    page('/settings/theme', (_) => const ThemePage()),
    page('/settings/account', (_) => const AccountActionsPage()),
    page('/settings/about', (_) => const AboutPage()),
  ];
}

/// The router's error page.
Widget notFound(BuildContext context) => Scaffold(
  body: SlMessageState(
    title: 'Page not found',
    message: 'The screen you asked for does not exist.',
    actionLabel: 'Go back',
    onAction: () => context.go('/home'),
  ),
);

class ProviderApp extends ConsumerWidget {
  const ProviderApp({super.key, required this.router, this.useGoogleFonts = true});

  final GoRouter router;

  /// Tests turn this off so they never fetch fonts.
  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: ref.watch(appSpecProvider).name,
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    themeMode: switch (ref.watch(themeProvider)) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    },
    routerConfig: router,
  );

  ThemeData _theme(Brightness brightness) =>
      buildStitchLinkTheme(useGoogleFonts: useGoogleFonts, brightness: brightness, switchColor: SlColors.success);
}
