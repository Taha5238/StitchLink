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
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3B0512), Color(0xFF5A0820), Color(0xFF7A0D2C), Color(0xFF880D2E), Color(0xFF5A0820)],
            stops: [0.0, 0.25, 0.55, 0.8, 1.0],
          ),
        ),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SlLogo(height: 64, color: white, stacked: true),
              SizedBox(height: SlSpace.lg),
              Text(
                'Your Tailor, Your Style,\nYour Perfect Fit.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: white,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                  height: 1.4,
                ),
              ),
              SizedBox(height: SlSpace.xxxl),
              CircularProgressIndicator(color: white, strokeWidth: 2.5),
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
      SlArtwork.mannequin,
      'Your Perfect Fit\nStarts Here.',
      'Get custom-stitched outfits, alterations, and a fit that\'s made just for you.',
    ),
    (
      SlArtwork.tape,
      'Your Measurements,\nAlways With You.',
      'Save, manage, and reuse your measurements anytime for a perfect fit.',
    ),
    (
      SlArtwork.fabricRolls,
      'Preview Before\nYou Stitch.',
      'Try your outfits virtually with AI and see how they look on you.',
    ),
    (
      SlArtwork.sewingMachine,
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
                  for (final (art, title, body) in OnboardingPage.slides)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: SlSpace.xxl),
                        child: Column(
                          children: [
                            SlArt(art, height: 240),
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
      body: Container(
        decoration: const BoxDecoration(gradient: SlGradients.background),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SlSpace.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Flexible(child: SlLogo(height: 48, stacked: true)),
                        SlArt(SlArtwork.mannequin, height: 180),
                      ],
                    ),
                    const SizedBox(height: SlSpace.xl),
                    Text('Welcome to\nStitchLink', style: theme.headlineMedium?.copyWith(color: SlColors.primaryDark, fontWeight: FontWeight.bold)),
                    const SizedBox(height: SlSpace.sm),
                    const Text('Your one-stop platform for custom stitching, alterations, AI measurements and more.'),
                    if (notice != null) ...[
                      const SizedBox(height: SlSpace.sm),
                      Text(notice, style: const TextStyle(color: SlColors.warning)),
                    ],
                    const SizedBox(height: SlSpace.xxl),
                    SlSubmitButton('Sign In', onPressed: () => context.push('/login')),
                    const SizedBox(height: SlSpace.sm),
                    SlSecondaryButton('Create Account', onPressed: () => context.push('/register')),
                    const SizedBox(height: SlSpace.lg),
                    SizedBox(
                      width: double.infinity,
                      child: SlLegalLine(
                        lead: 'By continuing, you agree to our',
                        onTerms: () => context.push('/legal/terms'),
                        onPrivacy: () => context.push('/legal/privacy'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
