/// Registration, sign-in, one-time codes and password reset (07–10), plus the legal pages they link to.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../../presentation/view_models.dart';
import '../../presentation/widgets.dart';

String? _required(String? value, String message) => (value ?? '').trim().isEmpty ? message : null;

String? _newPassword(String? value) =>
    slPasswordRules(value ?? '').every((rule) => rule.$2) ? null : 'Choose a stronger password';

/// 07.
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
  final _confirm = TextEditingController();
  bool _accepted = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _register() {
    if (!_form.currentState!.validate()) return;
    if (!_accepted) {
      setState(() => error = 'Accept the Terms & Conditions to continue.');
      return;
    }
    submit(
      () => ref
          .read(sessionProvider.notifier)
          .register(
            fullName: _name.text,
            phone: _phone.text,
            email: _email.text,
            password: _password.text,
            acceptTerms: true,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: SlSpace.sm);
    return FormPage(
      title: 'Create Account',
      subtitle: 'Join StitchLink and start your custom tailoring journey.',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              children: [
                TextFormField(
                  controller: _name,
                  autofillHints: const [AutofillHints.name],
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline)),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your full name' : null,
                ),
                gap,
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    hintText: '0300 1234567',
                    prefixIcon: Icon(Icons.call_outlined),
                  ),
                  validator: (v) => _required(v, 'Enter your mobile number'),
                ),
                gap,
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Email Address (optional)',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty || v!.contains('@') ? null : 'Enter a valid email',
                ),
                gap,
                SlPasswordField(controller: _password, validator: _newPassword, onChanged: (_) => setState(() {})),
                gap,
                SlPasswordField(
                  controller: _confirm,
                  label: 'Confirm Password',
                  validator: (v) => v == _password.text ? null : 'Passwords do not match',
                ),
                gap,
                SlPasswordChecklist(_password.text),
              ],
            ),
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _accepted,
          onChanged: (v) => setState(() => _accepted = v ?? false),
          title: const Text('I agree to the Terms & Conditions and Privacy Policy'),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(onPressed: () => context.push('/legal/terms'), child: const Text('Terms & Conditions')),
            TextButton(onPressed: () => context.push('/legal/privacy'), child: const Text('Privacy Policy')),
          ],
        ),
        errorText,
        SlSubmitButton('Create Account', busy: busy, onPressed: _register),
      ],
    );
  }
}

/// 08.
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
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _signIn() {
    if (!_form.currentState!.validate()) return;
    submit(() => ref.read(sessionProvider.notifier).signIn(_identifier.text, _password.text, remember: _remember));
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      title: 'Welcome Back',
      subtitle: 'Sign in to your StitchLink account.',
      children: [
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
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (v) => _required(v, 'Enter your email or mobile number'),
                ),
                const SizedBox(height: SlSpace.sm),
                SlPasswordField(controller: _password, validator: (v) => _required(v, 'Enter your password')),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v ?? false)),
            const Expanded(child: Text('Remember me')),
            TextButton(onPressed: () => context.push('/forgot-password'), child: const Text('Forgot Password?')),
          ],
        ),
        errorText,
        SlSubmitButton('Sign In', busy: busy, onPressed: _signIn),
        const SizedBox(height: SlSpace.md),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Don\'t have an account?'),
            TextButton(onPressed: () => context.pushReplacement('/register'), child: const Text('Create Account')),
          ],
        ),
      ],
    );
  }
}

/// A countdown that enables "Resend" when it reaches zero.
class ResendTimer extends StatefulWidget {
  const ResendTimer({super.key, required this.seconds, required this.onResend});

  final int seconds;
  final Future<void> Function() onResend;

  @override
  State<ResendTimer> createState() => _ResendTimerState();
}

class _ResendTimerState extends State<ResendTimer> with Submitting {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_left <= 1) timer.cancel();
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    if (await submit(widget.onResend) && mounted) {
      setState(() => _left = widget.seconds);
      _start();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (_left > 0)
        Text('Resend OTP in 00:${_left.toString().padLeft(2, '0')}')
      else
        TextButton(onPressed: busy ? null : _resend, child: const Text('Resend OTP')),
      if (error != null) errorText,
    ],
  );
}

/// 09: confirms a new account, or completes two-factor sign-in.
class VerifyPage extends ConsumerStatefulWidget {
  const VerifyPage({super.key});

  @override
  ConsumerState<VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends ConsumerState<VerifyPage> with Submitting {
  String _code = '';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionProvider);
    final model = ref.read(sessionProvider.notifier);
    final (title, subtitle, length) = switch (state) {
      Verifying(:final otp) => (
        otp.destination.contains('@') ? 'Verify Your Email' : 'Verify Your Number',
        'Enter the ${otp.length}-digit OTP sent to\n${otp.destination}',
        otp.length,
      ),
      SecondFactor(:final method) => (
        'Two-Factor Verification',
        method == 'totp' ? 'Enter the code from your authenticator app' : 'Enter the code we sent you',
        6,
      ),
      _ => ('Verification', '', 6),
    };
    void confirm() {
      if (_code.length == length) submit(() => model.submitCode(_code));
    }

    return FormPage(
      title: title,
      subtitle: subtitle,
      onBack: model.cancel,
      children: [
        SlCodeField(length: length, onChanged: (v) => setState(() => _code = v), onCompleted: (_) => confirm()),
        const SizedBox(height: SlSpace.md),
        if (state is Verifying) ResendTimer(seconds: state.otp.resendIn, onResend: model.resendCode),
        errorText,
        SlSubmitButton('Verify & Continue', busy: busy, onPressed: _code.length == length ? confirm : null),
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
    final identifier = _identifier.text.trim();
    if (identifier.isEmpty) {
      setState(() => error = 'Enter your email or mobile number.');
      return;
    }
    final sent = await submit(() => ref.read(authRepositoryProvider).forgotPassword(identifier));
    if (sent && mounted) {
      unawaited(context.push(Uri(path: '/reset-password', queryParameters: {'id': identifier}).toString()));
    }
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Forgot Password',
    subtitle: 'We will send a code to reset your password.',
    children: [
      TextField(
        controller: _identifier,
        keyboardType: TextInputType.emailAddress,
        onSubmitted: (_) => _send(),
        decoration: const InputDecoration(labelText: 'Email or Mobile Number', prefixIcon: Icon(Icons.mail_outline)),
      ),
      errorText,
      SlSubmitButton('Send Code', busy: busy, onPressed: _send),
    ],
  );
}

/// 10.
class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key, required this.identifier});

  final String identifier;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> with Submitting {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _code = '';

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    if (!_form.currentState!.validate()) return;
    if (_code.length < 6) {
      setState(() => error = 'Enter the code we sent you.');
      return;
    }
    final done = await submit(
      () => ref.read(authRepositoryProvider).resetPassword(widget.identifier, _code, _password.text),
    );
    if (done && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Password updated. Sign in with your new password.')));
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Reset Password',
    subtitle: 'Enter the code sent to ${widget.identifier} and create a new password.',
    children: [
      SlCodeField(length: 6, onChanged: (v) => _code = v),
      const SizedBox(height: SlSpace.md),
      Form(
        key: _form,
        child: Column(
          children: [
            SlPasswordField(
              controller: _password,
              label: 'New Password',
              validator: _newPassword,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: SlSpace.sm),
            SlPasswordChecklist(_password.text),
            const SizedBox(height: SlSpace.sm),
            SlPasswordField(
              controller: _confirm,
              label: 'Confirm New Password',
              validator: (v) => v == _password.text ? null : 'Passwords do not match',
            ),
          ],
        ),
      ),
      errorText,
      SlSubmitButton('Update Password', busy: busy, onPressed: _update),
    ],
  );
}

class LegalPage extends ConsumerWidget {
  const LegalPage(this.slug, {super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(contentPageProvider(slug));
    void retry() => ref.invalidate(contentPageProvider(slug));
    return Scaffold(
      appBar: AppBar(title: Text(page.hasValue ? page.requireValue.title : '')),
      body: SafeArea(
        child: page.when(
          data: (p) => SingleChildScrollView(
            padding: const EdgeInsets.all(SlSpace.md),
            child: SelectionArea(child: Text(p.body)),
          ),
          loading: () => const Padding(padding: EdgeInsets.all(SlSpace.md), child: SlSkeleton()),
          error: (e, _) => e is ApiException && e.isNetwork
              ? SlMessageState.offline(onAction: retry)
              : SlMessageState.error(message: '$e', onAction: retry),
        ),
      ),
    );
  }
}
