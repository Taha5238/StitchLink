/// Splash, onboarding and sign-in screens in the shared visual language.
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'common.dart';
import 'session.dart';
import 'shared_api.dart';

class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const white = SlColors.onPrimary;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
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
              const SlLogo(height: 56, color: white, stacked: true),
              const SizedBox(height: SlSpace.md),
              Text(
                ref.watch(appSpecProvider).tagline,
                textAlign: TextAlign.center,
                style: const TextStyle(color: white, fontSize: 16),
              ),
              const SizedBox(height: SlSpace.xxxl),
              const CircularProgressIndicator(color: white),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final slides = ref.watch(appSpecProvider).slides;
    final last = _index == slides.length - 1;
    final (title, text) = slides[_index];
    final theme = Theme.of(context).textTheme;
    void finish() => ref.read(sessionProvider.notifier).finishOnboarding();
    return SlPage(
      actions: [TextButton(onPressed: finish, child: const Text('Skip'))],
      bottom: SlSubmitButton(
        last ? 'Get Started' : 'Next',
        icon: last ? null : Icons.arrow_forward,
        onPressed: last ? finish : () => setState(() => _index++),
      ),
      children: [
        const Gap(SlSpace.xxl),
        Center(
          child: SlArt(
            const [SlArtwork.sewingMachine, SlArtwork.tape, SlArtwork.fabricRolls, SlArtwork.thread][_index % 4],
            height: 220,
          ),
        ),
        const Gap(SlSpace.xxl),
        Text(title, textAlign: TextAlign.center, style: theme.headlineSmall),
        const Gap(SlSpace.xs),
        Text(text, textAlign: TextAlign.center),
        const Gap(SlSpace.xl),
        SlPageDots(count: slides.length, index: _index),
      ],
    );
  }
}

/// Shows the server's message under a form and blocks double submission.
mixin Submitting<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? error;

  Future<bool> submit(Future<void> Function() work) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
      return true;
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.fullMessage);
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget get errorText => error == null
      ? const SizedBox(height: SlSpace.sm)
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: SlSpace.sm),
          child: Semantics(
            liveRegion: true,
            child: Text(error!, style: const TextStyle(color: SlColors.error)),
          ),
        );
}

String formatE164Phone(String input) {
  final cleaned = input.trim();
  final digits = cleaned.replaceAll(RegExp(r'\D'), '');
  if (cleaned.startsWith('+')) return '+$digits';
  if (digits.startsWith('92') && digits.length >= 11) return '+$digits';
  if (digits.startsWith('0')) return '+92${digits.substring(1)}';
  return '+92$digits';
}

Future<String?> verifyFirebasePhone(BuildContext context, String rawPhone) async {
  final phone = formatE164Phone(rawPhone);
  if (kIsWeb) {
    final confirmationResult = await FirebaseAuth.instance.signInWithPhoneNumber(phone);
    if (!context.mounted) return null;
    final codeCtrl = TextEditingController();
    final code = await showDialog<String>(
      context: context, // ignore: use_build_context_synchronously
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Enter OTP sent to $phone'),
        content: TextField(
          controller: codeCtrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: '6-digit OTP code'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, codeCtrl.text.trim()),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    codeCtrl.dispose();
    if (code == null || code.isEmpty) return null;
    final cred = await confirmationResult.confirm(code);
    return await cred.user?.getIdToken();
  } else {
    final completer = Completer<String?>();
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        final user = (await FirebaseAuth.instance.signInWithCredential(credential)).user;
        completer.complete(await user?.getIdToken());
      },
      verificationFailed: (FirebaseAuthException e) {
        completer.completeError(e);
      },
      codeSent: (String vid, int? resendToken) async {
        if (!context.mounted) {
          completer.complete(null);
          return;
        }
        final codeCtrl = TextEditingController();
        final code = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: Text('Enter OTP sent to $phone'),
            content: TextField(
              controller: codeCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: '6-digit OTP'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              TextButton(
                onPressed: () => Navigator.pop(ctx, codeCtrl.text.trim()),
                child: const Text('Verify'),
              ),
            ],
          ),
        );
        codeCtrl.dispose();
        if (code == null || code.isEmpty) {
          completer.complete(null);
          return;
        }
        try {
          final credential = PhoneAuthProvider.credential(verificationId: vid, smsCode: code);
          final user = (await FirebaseAuth.instance.signInWithCredential(credential)).user;
          completer.complete(await user?.getIdToken());
        } catch (e) {
          completer.completeError(e);
        }
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return completer.future;
  }
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> with Submitting {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;

  @override
  void initState() {
    super.initState();
    // An ended session is announced once.
    final session = ref.read(sessionProvider);
    if (session is SignedOut && session.notice == sessionExpiredNotice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showSessionExpired(context);
      });
    }
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    await submit(
      () => ref.read(sessionProvider.notifier).signIn(_identifier.text, _password.text, remember: _remember),
    );
  }

  Future<void> _signInWithPhoneOtp(BuildContext context) async {
    final phoneCtrl = TextEditingController();
    final phone = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Phone OTP Sign In'),
        content: TextField(
          controller: phoneCtrl,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          decoration: const InputDecoration(
            labelText: 'Mobile Number (+92...)',
            prefixIcon: SlGlyph(Icons.phone_outlined),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, phoneCtrl.text.trim()),
            child: const Text('Send OTP'),
          ),
        ],
      ),
    );
    phoneCtrl.dispose();
    if (phone == null || phone.isEmpty || !mounted) return;

    await submit(() async {
      final idToken = await verifyFirebasePhone(context, phone);
      if (idToken == null) throw Exception('Phone verification cancelled.');
      await ref.read(sessionProvider.notifier).signInWithFirebasePhone(idToken);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final notice = session is SignedOut ? session.notice : null;
    return SlPage(
      children: [
        const Gap(SlSpace.xl),
        const Center(child: SlLogo(height: 44, stacked: true)),
        Center(child: Tag(ref.watch(appSpecProvider).name)),
        const Gap(SlSpace.xl),
        Text('Welcome Back', style: theme.headlineSmall, textAlign: TextAlign.center),
        const Text('Sign in to continue.', textAlign: TextAlign.center),
        if (notice != null) ...[
          const Gap(SlSpace.xs),
          Text(
            notice,
            style: const TextStyle(color: SlColors.warning),
            textAlign: TextAlign.center,
          ),
        ],
        const Gap(SlSpace.lg),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              children: [
                TextFormField(
                  controller: _identifier,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: const InputDecoration(
                    labelText: 'Email or Mobile Number',
                    prefixIcon: SlGlyph(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your email or mobile number' : null,
                ),
                const Gap(),
                SlPasswordField(
                  controller: _password,
                  validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                ),
              ],
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v!)),
                const Text('Remember me'),
              ],
            ),
            TextButton(onPressed: () => context.push('/forgot-password'), child: const Text('Forgot Password?')),
          ],
        ),
        errorText,
        SlSubmitButton('Sign In', busy: busy, onPressed: _signIn),
        const Gap(SlSpace.sm),
        SlSecondaryButton(
          'Sign In with Phone OTP',
          icon: Icons.sms_outlined,
          iconFirst: true,
          onPressed: busy ? null : () => _signInWithPhoneOtp(context),
        ),
        const Gap(SlSpace.sm),
        SlSecondaryButton('Create Account', onPressed: () => context.push('/register')),
        const Gap(),
        SlLegalLine(
          lead: 'By continuing, you agree to our',
          onTerms: () => context.push('/legal/terms'),
          onPrivacy: () => context.push('/legal/privacy'),
        ),
      ],
    );
  }
}

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> with Submitting {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _accepted = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    if (!_accepted) return setState(() => error = 'Accept the Terms & Conditions to continue.');
    await submit(() async {
      if (Firebase.apps.isEmpty) {
        await ref.read(sessionProvider.notifier).register(
          fullName: _name.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          acceptTerms: _accepted,
        );
        return;
      }
      final idToken = await verifyFirebasePhone(context, _phone.text.trim());
      if (idToken == null) throw Exception('Phone verification cancelled.');
      await ref.read(sessionProvider.notifier).registerWithFirebase(
            idToken: idToken,
            fullName: _name.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
            acceptTerms: _accepted,
          );
    });
  }

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon,
    String? Function(String) check, [
    TextInputType? keyboard,
  ]) => Padding(
    padding: const EdgeInsets.only(bottom: SlSpace.sm),
    child: TextFormField(
      controller: c,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label, prefixIcon: SlGlyph(icon)),
      validator: (v) => check((v ?? '').trim()),
    ),
  );

  @override
  Widget build(BuildContext context) => SlPage(
    title: ref.watch(appSpecProvider).registerTitle,
    children: [
      Form(
        key: _form,
        child: Column(
          children: [
            _field(_name, 'Full Name', Icons.person_outline, (v) => v.length < 2 ? 'Enter your full name' : null),
            _field(
              _phone,
              'Mobile Number',
              Icons.phone_outlined,
              (v) => v.length < 10 ? 'Enter your mobile number' : null,
              TextInputType.phone,
            ),
            _field(
              _email,
              'Email (optional)',
              Icons.mail_outline,
              (v) => v.isNotEmpty && !v.contains('@') ? 'Enter a valid email' : null,
              TextInputType.emailAddress,
            ),
            SlPasswordField(
              controller: _password,
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  slPasswordRules(v ?? '').every((r) => r.$2) ? null : 'The password does not meet the rules',
            ),
            const Gap(),
            SlPasswordField(
              controller: _again,
              label: 'Confirm Password',
              validator: (v) => v == _password.text ? null : 'The passwords do not match',
            ),
          ],
        ),
      ),
      if (_password.text.isNotEmpty) ...[const Gap(SlSpace.xs), SlPasswordChecklist(_password.text)],
      SlAgreement(
        value: _accepted,
        onChanged: (v) => setState(() => _accepted = v),
        onTerms: () => context.push('/legal/terms'),
        onPrivacy: () => context.push('/legal/privacy'),
      ),
      errorText,
      SlSubmitButton('Create Account', busy: busy, onPressed: _create),
    ],
  );
}

class VerifyPage extends ConsumerStatefulWidget {
  const VerifyPage({super.key});

  @override
  ConsumerState<VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends ConsumerState<VerifyPage> with Submitting {
  Timer? _timer;
  int _wait = 0;
  String _code = '';

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider);
    if (session is Verifying) _countdown(session.otp.resendIn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _countdown(int seconds) {
    _timer?.cancel();
    _wait = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _wait <= 0) return timer.cancel();
      setState(() => _wait--);
    });
  }

  Future<void> _verify(String code) => submit(() => ref.read(sessionProvider.notifier).submitCode(code));

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final (title, message, length, resend) = switch (session) {
      Verifying(:final otp) => ('Verify Your Number', 'Enter the code sent to ${otp.destination}.', otp.length, true),
      SecondFactor(:final method) => (
        'Two-Step Verification',
        method == 'totp' ? 'Enter the code from your authenticator app.' : 'Enter the code we sent by $method.',
        6,
        false,
      ),
      _ => ('Verification', '', 6, false),
    };
    return SlPage(
      title: title,
      onBack: ref.read(sessionProvider.notifier).cancel,
      children: [
        Text(message, textAlign: TextAlign.center),
        const Gap(SlSpace.lg),
        SlCodeField(length: length, onChanged: (v) => setState(() => _code = v), onCompleted: _verify),
        errorText,
        SlSubmitButton('Verify', busy: busy, onPressed: _code.length == length ? () => _verify(_code) : null),
        if (resend)
          TextButton(
            onPressed: _wait > 0
                ? null
                : () async {
                    if (await submit(() => ref.read(sessionProvider.notifier).resendCode()) && mounted) {
                      setState(() => _countdown(30));
                    }
                  },
            child: Text(_wait > 0 ? 'Resend code in ${_wait}s' : 'Resend OTP'),
          ),
      ],
    );
  }
}

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> with Submitting {
  final _identifier = TextEditingController();

  @override
  void dispose() {
    _identifier.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final id = _identifier.text.trim();
    if (id.isEmpty) return setState(() => error = 'Enter your email or mobile number.');
    if (await submit(() => ref.read(sessionProvider.notifier).forgotPassword(id)) && mounted) {
      await context.push('/reset-password?id=${Uri.encodeQueryComponent(id)}');
    }
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Forgot Password',
    children: [
      const Text('We will send you a code to set a new password.', textAlign: TextAlign.center),
      const Gap(SlSpace.lg),
      TextField(
        controller: _identifier,
        decoration: const InputDecoration(
          labelText: 'Email or Mobile Number',
          prefixIcon: SlGlyph(Icons.person_outline),
        ),
      ),
      errorText,
      SlSubmitButton('Send Code', busy: busy, onPressed: _send),
    ],
  );
}

class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage(this.identifier, {super.key});

  final String identifier;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> with Submitting {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    for (final c in [_code, _password, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final done = await submit(
      () => ref.read(sessionProvider.notifier).resetPassword(widget.identifier, _code.text.trim(), _password.text),
    );
    if (done && mounted) {
      showMessage(context, 'Password updated. Please sign in.');
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Reset Password',
    children: [
      Text('Enter the code sent to ${widget.identifier} and choose a new password.', textAlign: TextAlign.center),
      const Gap(SlSpace.lg),
      Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Verification code'),
              validator: (v) => (v ?? '').trim().length < 4 ? 'Enter the code' : null,
            ),
            const Gap(),
            SlPasswordField(
              controller: _password,
              label: 'New Password',
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  slPasswordRules(v ?? '').every((r) => r.$2) ? null : 'The password does not meet the rules',
            ),
            const Gap(),
            SlPasswordField(
              controller: _again,
              label: 'Confirm New Password',
              validator: (v) => v == _password.text ? null : 'The passwords do not match',
            ),
          ],
        ),
      ),
      const Gap(SlSpace.xs),
      SlPasswordChecklist(_password.text),
      errorText,
      SlSubmitButton('Update Password', busy: busy, onPressed: _save),
    ],
  );
}

/// A published legal page.
class LegalPage extends StatelessWidget {
  const LegalPage(this.slug, {super.key});

  final String slug;

  @override
  Widget build(BuildContext context) => SlPage(
    title: slug == 'privacy' ? 'Privacy Policy' : 'Terms & Conditions',
    children: [
      QueryView(
        SharedQueries.contentPage(slug),
        builder: (context, data) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(asMap(data).text('title'), style: Theme.of(context).textTheme.titleLarge),
            const Gap(),
            Text(asMap(data).text('body')),
          ],
        ),
      ),
    ],
  );
}

Future<void> showSessionExpired(BuildContext context) => showSlSheet<void>(
  context,
  (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SlGlyph(Icons.lock_clock_outlined, size: 64, color: SlColors.primary),
      const Gap(),
      Text('Session Expired', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
      const Gap(SlSpace.xs),
      const Text(
        'Your session has expired for security reasons. Please log in again to continue.',
        textAlign: TextAlign.center,
      ),
      const Gap(SlSpace.xl),
      FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Log In Again')),
    ],
  ),
);
