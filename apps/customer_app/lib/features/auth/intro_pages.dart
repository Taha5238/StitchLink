/// Splash, onboarding and welcome (01–06).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../../presentation/view_models.dart';
import '../states/states.dart';

/// 01.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    const white = SlColors.onPrimary;
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [SlColors.primary, SlColors.primaryDark],
          ),
        ),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SlLogo(height: 56, color: white, stacked: true),
              SizedBox(height: SlSpace.md),
              Text(
                'Your Tailor, Your Style,\nYour Perfect Fit.',
                textAlign: TextAlign.center,
                style: TextStyle(color: white, fontSize: 16),
              ),
              SizedBox(height: SlSpace.xxxl),
              CircularProgressIndicator(color: white),
            ],
          ),
        ),
      ),
    );
  }
}

/// 02–05.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  static const slides = [
    (
      Icons.checkroom,
      'Your Perfect Fit\nStarts Here.',
      'Get custom-stitched outfits, alterations, and a fit that\'s made just for you.',
    ),
    (
      Icons.straighten,
      'Your Measurements,\nAlways With You.',
      'Save, manage, and reuse your measurements anytime for a perfect fit.',
    ),
    (
      Icons.auto_awesome,
      'Preview Before\nYou Stitch.',
      'Try your outfits virtually with AI and see how they look on you.',
    ),
    (
      Icons.content_cut,
      'Find Your\nPerfect Tailor.',
      'Discover verified tailors, check reviews, and get doorstep pickup & delivery.',
    ),
  ];

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() => ref.read(sessionProvider.notifier).finishOnboarding();

  void _next() {
    if (_index == OnboardingPage.slides.length - 1) return _finish();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_index + 1);
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final last = _index == OnboardingPage.slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _finish, child: const Text('Skip')),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  for (final (icon, title, body) in OnboardingPage.slides)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: SlSpace.xxl),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 88,
                              backgroundColor: SlColors.blush,
                              child: Icon(icon, size: 80, color: SlColors.primary),
                            ),
                            const SizedBox(height: SlSpace.xxl),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: theme.headlineSmall?.copyWith(color: SlColors.primaryDark),
                            ),
                            const SizedBox(height: SlSpace.sm),
                            Text(body, textAlign: TextAlign.center, style: theme.bodyMedium),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SlPageDots(count: OnboardingPage.slides.length, index: _index),
            Padding(
              padding: const EdgeInsets.all(SlSpace.xl),
              child: SlSubmitButton(
                last ? 'Get Started' : 'Next',
                icon: last ? null : Icons.arrow_forward,
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 06.
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  @override
  void initState() {
    super.initState();
    // 147: an ended session is announced once.
    final session = ref.read(sessionProvider);
    if (session is SignedOut && session.notice == sessionExpiredNotice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showSessionExpired(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final notice = session is SignedOut ? session.notice : null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SlSpace.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SlLogo(height: 44, stacked: true),
                  const SizedBox(height: SlSpace.xl),
                  Text('Welcome to\nStitchLink', style: theme.headlineMedium?.copyWith(color: SlColors.primaryDark)),
                  const SizedBox(height: SlSpace.sm),
                  const Text('Your one-stop platform for custom stitching, alterations, AI measurements and more.'),
                  if (notice != null) ...[
                    const SizedBox(height: SlSpace.sm),
                    Text(notice, style: const TextStyle(color: SlColors.warning)),
                  ],
                  const SizedBox(height: SlSpace.xxl),
                  SlSubmitButton('Sign In', onPressed: () => context.push('/login')),
                  const SizedBox(height: SlSpace.sm),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => context.push('/register'),
                      child: const Text('Create Account'),
                    ),
                  ),
                  const SizedBox(height: SlSpace.lg),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('By continuing, you agree to our', style: theme.bodySmall),
                        TextButton(
                          onPressed: () => context.push('/legal/terms'),
                          child: const Text('Terms & Conditions'),
                        ),
                        Text('and', style: theme.bodySmall),
                        TextButton(
                          onPressed: () => context.push('/legal/privacy'),
                          child: const Text('Privacy Policy'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
