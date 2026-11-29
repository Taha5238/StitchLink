/// Screens 001–004: login, forgot password, one-time code, reset password.
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/common.dart';

/// Centred card with the brand panel beside it on wide screens.
class AuthFrame extends StatelessWidget {
  const AuthFrame({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SlSpace.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SlLogo(height: 40, caption: 'Admin Panel', stacked: true)),
              const SizedBox(height: SlSpace.xl),
              ...children,
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < SlBreakpoints.tablet
              ? form
              : Row(
                  children: [
                    const Expanded(child: _BrandPanel()),
                    Expanded(child: form),
                  ],
                ),
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    const white = SlColors.onPrimary;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SlColors.primaryDark, SlColors.primary],
        ),
      ),
      padding: const EdgeInsets.all(SlSpace.xxxl),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SlLogo(height: 44, color: white),
            const SizedBox(height: SlSpace.xl),
            Text(
              'Tailoring Operations\nMade Smarter',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(color: white),
            ),
            const SizedBox(height: SlSpace.xl),
            for (final (icon, text) in const [
              ('clipboard', 'Manage Orders'),
              ('truck', 'Track Pickups & Deliveries'),
              ('users', 'Monitor Tailors & Riders'),
              ('chart', 'Grow Your Business'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: SlSpace.xs),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SlIcon(icon, color: white),
                    const SizedBox(width: SlSpace.sm),
                    Text(text, style: const TextStyle(color: white)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: SlSpace.lg),
    child: Column(
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: SlSpace.xxs),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
      ],
    ),
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: SlSpace.sm),
          child: Semantics(
            liveRegion: true,
            child: Text(message!, style: const TextStyle(color: SlColors.error)),
          ),
        );
}

class _BusyButton extends StatelessWidget {
  const _BusyButton(this.label, {required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SlSubmitButton(
    label,
    busy: busy,
    onPressed: onPressed,
  );
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _hidden = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      ref.read(sessionProvider.notifier).signIn(_email.text, _password.text, remember: _remember);
    }
  }

  Future<void> _signInWithPhoneOtp(BuildContext context) async {
    final phoneCtrl = TextEditingController();
    final phone = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Admin Phone Sign In'),
        content: TextField(
          controller: phoneCtrl,
          keyboardType: TextInputType.phone,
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

    try {
      String? idToken;
      if (kIsWeb) {
        final confirmationResult = await FirebaseAuth.instance.signInWithPhoneNumber(phone);
        if (!mounted) return;
        final codeCtrl = TextEditingController();
        final code = await showDialog<String>(
          context: context, // ignore: use_build_context_synchronously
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
        if (code == null || code.isEmpty) return;
        final userCred = await confirmationResult.confirm(code);
        idToken = await userCred.user?.getIdToken();
      } else {
        final completer = Completer<String?>();
        await FirebaseAuth.instance.verifyPhoneNumber(
          phoneNumber: phone,
          verificationCompleted: (cred) async {
            final u = (await FirebaseAuth.instance.signInWithCredential(cred)).user;
            completer.complete(await u?.getIdToken());
          },
          verificationFailed: (e) {
            completer.completeError(e);
          },
          codeSent: (vid, _) async {
            if (!mounted) return;
            final codeCtrl = TextEditingController();
            final code = await showDialog<String>(
              context: context,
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
            final cred = PhoneAuthProvider.credential(verificationId: vid, smsCode: code);
            final u = (await FirebaseAuth.instance.signInWithCredential(cred)).user;
            completer.complete(await u?.getIdToken());
          },
          codeAutoRetrievalTimeout: (_) {},
        );
        idToken = await completer.future;
      }

      if (idToken != null && mounted) {
        await ref.read(sessionProvider.notifier).signInWithFirebasePhone(idToken, remember: _remember);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar( // ignore: use_build_context_synchronously
          SnackBar(content: Text('Firebase verification error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionProvider);
    if (state is AwaitingCode) return const TwoFactorLoginPage();
    final out = state is SignedOut ? state : null;
    return AuthFrame(
      children: [
        const _Heading('Welcome Back', 'Sign in to your admin account'),
        if (out?.notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.sm),
            child: Text(out!.notice!, textAlign: TextAlign.center),
          ),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  autofillHints: const [AutofillHints.username],
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: SlGlyph(Icons.mail_outline),
                  ),
                  validator: (v) => (v ?? '').contains('@') ? null : 'Enter your email address',
                ),
                const SizedBox(height: SlSpace.md),
                TextFormField(
                  controller: _password,
                  autofillHints: const [AutofillHints.password],
                  obscureText: _hidden,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const SlGlyph(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _hidden ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => _hidden = !_hidden),
                      icon: SlGlyph(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    ),
                  ),
                  validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: SlSpace.xs),
        Row(
          children: [
            Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v ?? false)),
            const Expanded(child: Text('Remember me')),
            TextButton(onPressed: () => context.go('/forgot-password'), child: const Text('Forgot Password?')),
          ],
        ),
        const SizedBox(height: SlSpace.xs),
        _ErrorText(out?.error),
        _BusyButton('Login', busy: out?.busy ?? false, onPressed: _submit),
        const SizedBox(height: SlSpace.sm),
        OutlinedButton.icon(
          onPressed: (out?.busy ?? false) ? null : () => _signInWithPhoneOtp(context),
          icon: const Icon(Icons.sms_outlined),
          label: const Text('Sign In with Phone OTP (Firebase)'),
        ),
      ],
    );
  }
}

/// The second sign-in step (screen 003 / 005).
class TwoFactorLoginPage extends ConsumerStatefulWidget {
  const TwoFactorLoginPage({super.key});

  @override
  ConsumerState<TwoFactorLoginPage> createState() => _TwoFactorLoginPageState();
}

class _TwoFactorLoginPageState extends ConsumerState<TwoFactorLoginPage> {
  String _code = '';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionProvider);
    if (state is! AwaitingCode) return const SizedBox.shrink();
    final model = ref.read(sessionProvider.notifier);
    final source = switch (state.method) {
      'totp' => 'from your authenticator app',
      'sms' => 'sent to your phone',
      _ => 'sent to your email',
    };
    return AuthFrame(
      children: [
        _Heading('Verify Your Account', 'Enter the 6-digit code $source'),
        TextField(
          autofocus: true,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(letterSpacing: 12),
          decoration: const InputDecoration(counterText: '', labelText: 'Verification code'),
          onChanged: (v) => _code = v,
          onSubmitted: model.submitCode,
        ),
        const SizedBox(height: SlSpace.md),
        _ErrorText(state.error),
        _BusyButton('Verify OTP', busy: state.busy, onPressed: () => model.submitCode(_code)),
        TextButton.icon(onPressed: model.backToLogin, icon: const SlGlyph(Icons.arrow_back), label: const Text('Back')),
      ],
    );
  }
}

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _email = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter your email address');
      return;
    }
    final result = await ref.read(actionProvider.notifier).run(Commands.forgotPassword(email), refresh: false);
    if (!mounted) return;
    switch (result) {
      case ActionSuccess():
        context.go('/reset-password?email=${Uri.encodeQueryComponent(email)}');
      case ActionFailure(:final message):
        setState(() => _error = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      children: [
        const _Heading('Forgot Password?', 'Enter your email address and we will send you a reset code.'),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email Address', prefixIcon: SlGlyph(Icons.mail_outline)),
          onSubmitted: (_) => _send(),
        ),
        const SizedBox(height: SlSpace.md),
        _ErrorText(_error),
        _BusyButton('Send Reset Code', busy: ref.watch(actionProvider), onPressed: _send),
        TextButton.icon(
          onPressed: () => context.go('/login'),
          icon: const SlGlyph(Icons.arrow_back),
          label: const Text('Back to Login'),
        ),
      ],
    );
  }
}

/// Rules shown under a new password field, mirroring the server policy.
List<(String, bool)> passwordRules(String value) => [
  ('At least 8 characters', value.length >= 8),
  ('One uppercase letter (A–Z)', RegExp('[A-Z]').hasMatch(value)),
  ('One lowercase letter (a–z)', RegExp('[a-z]').hasMatch(value)),
  ('One number (0–9)', RegExp(r'\d').hasMatch(value)),
];

class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key, required this.email});

  final String email;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  String _code = '';
  String _password = '';
  String _repeat = '';
  String? _error;

  Future<void> _submit() async {
    String? problem;
    if (_code.length < 4) {
      problem = 'Enter the code from your email';
    } else if (passwordRules(_password).any((r) => !r.$2)) {
      problem = 'The password does not meet the rules';
    } else if (_password != _repeat) {
      problem = 'The passwords do not match';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final result = await ref
        .read(actionProvider.notifier)
        .run(Commands.resetPassword(widget.email, _code, _password), refresh: false);
    if (!mounted) return;
    switch (result) {
      case ActionSuccess():
        showMessage(context, 'Password updated. Sign in with your new password.');
        context.go('/login');
      case ActionFailure(:final message):
        setState(() => _error = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      children: [
        _Heading('Reset Your Password', 'Enter the code sent to ${widget.email} and choose a new password.'),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Reset code'),
          onChanged: (v) => _code = v.trim(),
        ),
        const SizedBox(height: SlSpace.md),
        TextField(
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New Password'),
          onChanged: (v) => setState(() => _password = v),
        ),
        const SizedBox(height: SlSpace.md),
        TextField(
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Confirm New Password'),
          onChanged: (v) => _repeat = v,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: SlSpace.sm),
        for (final (label, met) in passwordRules(_password))
          Row(
            children: [
              SlGlyph(
                met ? Icons.check_circle : Icons.circle_outlined,
                size: 16,
                color: met ? SlColors.success : SlColors.muted,
              ),
              const SizedBox(width: SlSpace.xs),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        const SizedBox(height: SlSpace.md),
        _ErrorText(_error),
        _BusyButton('Reset Password', busy: ref.watch(actionProvider), onPressed: _submit),
        TextButton(onPressed: () => context.go('/login'), child: const Text('Back to Login')),
      ],
    );
  }
}
