import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../features/auth/auth_pages.dart';
import '../features/auth/intro_pages.dart';
import '../presentation/view_models.dart';
import 'home_placeholder.dart';

const _signedOutPaths = {'/welcome', '/login', '/register', '/forgot-password', '/reset-password'};

/// Where a request for [path] must go for the given session; null keeps it.
String? guard(SessionState session, String path) {
  if (path.startsWith('/legal/')) return null;
  String? only(String target) => path == target ? null : target;
  return switch (session) {
    Starting() => only('/'),
    Onboarding() => only('/onboarding'),
    SignedOut() => _signedOutPaths.contains(path) ? null : '/welcome',
    Verifying() || SecondFactor() => only('/verify'),
    SignedIn() => only('/home'),
  };
}

final routerProvider = Provider<GoRouter>((ref) {
  final changes = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => changes.value++);
  final router = GoRouter(
    refreshListenable: changes,
    redirect: (context, state) => guard(ref.read(sessionProvider), state.uri.path),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SplashPage()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingPage()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomePage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(path: '/verify', builder: (_, _) => const VerifyPage()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordPage()),
      GoRoute(
        path: '/reset-password',
        builder: (_, state) => ResetPasswordPage(identifier: state.uri.queryParameters['id'] ?? ''),
      ),
      GoRoute(path: '/legal/:slug', builder: (_, state) => LegalPage(state.pathParameters['slug']!)),
      GoRoute(path: '/home', builder: (_, _) => const HomePlaceholder()),
    ],
    errorBuilder: (context, _) => Scaffold(
      body: SlMessageState(
        title: 'Page not found',
        message: 'The screen you asked for does not exist.',
        actionLabel: 'Go back',
        onAction: () => context.go('/'),
      ),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    changes.dispose();
  });
  return router;
});
