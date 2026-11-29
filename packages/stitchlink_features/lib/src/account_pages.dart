/// Settings, profile, security and privacy, with the account confirmations.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'common.dart';
import 'device.dart';
import 'session.dart';
import 'shared_api.dart';

Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider.notifier);
  final yes = await confirmSheet(
    context,
    title: 'Logout from StitchLink?',
    message: "You'll need to log in again to access your account.",
    action: 'Logout',
    icon: Icons.logout,
  );
  if (yes) await session.signOut();
}

Future<void> confirmExit(BuildContext context) async {
  final yes = await confirmSheet(
    context,
    title: 'Exit Application?',
    message: 'Are you sure you want to close StitchLink?',
    action: 'Exit App',
    icon: Icons.exit_to_app,
  );
  if (yes) await SystemNavigator.pop();
}

/// Deactivation or deletion. Both need the password; the server refuses while work is open.
Future<void> confirmAccountEnd(BuildContext context, WidgetRef ref, {required bool permanent}) async {
  final session = ref.read(sessionProvider.notifier);
  final done = await showSlSheet<bool>(context, (_) => _AccountEndForm(permanent: permanent));
  if (done == true) {
    await session.ended(permanent ? 'Your account has been deleted.' : 'Your account has been deactivated.');
  }
}

class _AccountEndForm extends ConsumerStatefulWidget {
  const _AccountEndForm({required this.permanent});

  final bool permanent;

  @override
  ConsumerState<_AccountEndForm> createState() => _AccountEndFormState();
}

class _AccountEndFormState extends ConsumerState<_AccountEndForm> {
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final command = widget.permanent
        ? SharedCommands.deleteAccount(_password.text)
        : SharedCommands.deactivate(_password.text);
    final result = await ref.read(actionProvider.notifier).run(command, refresh: false);
    if (!mounted) return;
    switch (result) {
      case ActionSuccess():
        Navigator.pop(context, true);
      case ActionFailure(:final message):
        setState(() => _error = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(actionProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SlGlyph(Icons.delete_forever_outlined, size: 56, color: SlColors.error),
        const Gap(),
        Text(
          widget.permanent ? 'Delete Your Account?' : 'Deactivate Account?',
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.xs),
        Text(
          widget.permanent
              ? 'This action is permanent. Your profile and personal data will be removed.'
              : 'Your account is switched off and you are signed out. Contact support to reactivate it.',
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.md),
        SlPasswordField(controller: _password, onChanged: (_) => setState(() {})),
        if (_error != null) ...[const Gap(SlSpace.xs), Text(_error!, style: const TextStyle(color: SlColors.error))],
        const Gap(SlSpace.md),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: SlColors.error),
          onPressed: busy || _password.text.isEmpty ? null : _submit,
          child: Text(widget.permanent ? 'Delete Account' : 'Deactivate Account'),
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      ],
    );
  }
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'App Settings',
    bottom: OutlinedButton.icon(
      onPressed: () => confirmLogout(context, ref),
      icon: const SlGlyph(Icons.logout),
      label: const Text('Log Out'),
    ),
    children: [
      SlTiles([
        for (final (title, subtitle, icon, route) in [
          ('Profile & Account', 'Manage your details', Icons.person_outline, '/settings/profile'),
          ('Notifications', 'Manage notifications', Icons.notifications_none, '/notifications/preferences'),
          ('Security & Privacy', 'Password, devices and data', Icons.verified_user_outlined, '/settings/security'),
          ('Language', 'English', Icons.language, '/settings/language'),
          ('Theme', SlFormat.title(ref.watch(themeProvider)), Icons.dark_mode_outlined, '/settings/theme'),
          ('Account Actions', 'Sign out, deactivate or delete', Icons.manage_accounts_outlined, '/settings/account'),
          ('About StitchLink', 'App info and legal', Icons.info_outline, '/settings/about'),
        ])
          SlTile(title: title, subtitle: subtitle, icon: icon, onTap: () => context.push(route)),
      ]),
    ],
  );
}

/// Name, photo and gender.
class ProfileFormPage extends StatelessWidget {
  const ProfileFormPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Profile & Account',
    children: [
      QueryView(SharedQueries.profile(), builder: (context, data) => ProfileForm(asMap(data), action: 'Save Changes')),
    ],
  );
}

class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm(this.profile, {super.key, required this.action, this.onSaved});

  final JsonMap profile;
  final String action;

  /// Runs after a successful save instead of leaving the screen.
  final Future<void> Function()? onSaved;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _name = TextEditingController(text: '${widget.profile['full_name'] ?? ''}');
  late String? _gender = widget.profile['gender'] as String?;
  late String? _avatar = widget.profile['avatar_file_id'] as String?;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) return showMessage(context, 'Enter your full name', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      SharedCommands.updateProfile({'full_name': _name.text.trim(), 'gender': ?_gender, 'avatar_file_id': ?_avatar}),
      success: widget.onSaved == null ? 'Profile updated' : null,
    );
    if (!ok || !mounted) return;
    final next = widget.onSaved;
    next == null ? context.leave() : await next();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final busy = ref.watch(actionProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Stack(
            children: [
              StoredImage(_avatar, height: 104, radius: 52, placeholder: Icons.person),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconButton.filled(
                  tooltip: 'Change photo',
                  onPressed: busy
                      ? null
                      : () async {
                          final id = await pickAndUpload(context, ref, 'avatar');
                          if (id != null && mounted) setState(() => _avatar = id);
                        },
                  icon: const SlGlyph(Icons.photo_camera, size: 18),
                ),
              ),
            ],
          ),
        ),
        const Gap(SlSpace.lg),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: SlGlyph(Icons.person_outline)),
        ),
        const Gap(),
        if (widget.profile['phone'] != null) SlInfoRow('Phone Number', widget.profile.text('phone')),
        if (widget.profile['email'] != null) SlInfoRow('Email Address', widget.profile.text('email')),
        const Gap(),
        Text('Gender', style: theme.titleSmall),
        const Gap(SlSpace.xs),
        SlChoices<String>(
          options: const {'male': 'Male', 'female': 'Female', 'other': 'Other'},
          value: _gender,
          onChanged: (v) => setState(() => _gender = v),
        ),
        const Gap(SlSpace.xl),
        SlSubmitButton(widget.action, busy: busy, onPressed: _save),
      ],
    );
  }
}

class SecurityPage extends ConsumerWidget {
  const SecurityPage({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(actionProvider.notifier).read(SharedQueries.dataExport());
    if (!context.mounted) return;
    switch (result) {
      case ActionSuccess(:final data):
        final bytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(data));
        await useDevice(
          context,
          () => ref.read(deviceProvider).shareFile(bytes, 'stitchlink-data.json', 'application/json'),
        );
      case ActionFailure(:final message):
        showMessage(context, message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Security & Privacy',
    children: [
      SlTiles([
        SlTile(title: 'Change Password', icon: Icons.password, onTap: () => context.push('/settings/password')),
        SlTile(
          title: 'Two-Step Verification',
          subtitle: 'Ask for a code when signing in',
          icon: Icons.verified_user_outlined,
          onTap: () => context.push('/settings/two-factor'),
        ),
        SlTile(title: 'Login Activity', icon: Icons.history, onTap: () => context.push('/settings/activity')),
        SlTile(
          title: 'Download My Data',
          subtitle: 'Get a copy of your personal data',
          icon: Icons.download,
          onTap: () => _export(context, ref),
        ),
        SlTile(title: 'Privacy Policy', icon: Icons.shield_outlined, onTap: () => context.push('/legal/privacy')),
      ]),
      const SectionTitle('Signed-in Devices'),
      QueryView(
        SharedQueries.sessions(),
        builder: (context, data) => SlTiles([
          for (final s in asRows(data))
            SlTile(
              title: s.text('device_name', 'Unknown device'),
              subtitle: '${s.text('platform')} • Last used ${SlFormat.dateTime(s['last_used_at'])}',
              icon: Icons.devices,
              trailing: s.flag('current')
                  ? const SlStatusBadge('active', label: 'This device')
                  : IconButton(
                      tooltip: 'Sign this device out',
                      onPressed: () => perform(
                        context,
                        ref,
                        SharedCommands.revokeSession('${s['id']}'),
                        success: 'Device signed out',
                      ),
                      icon: const SlGlyph(Icons.logout),
                    ),
            ),
        ]),
      ),
      OutlinedButton(
        onPressed: () => perform(context, ref, SharedCommands.signOutOthers(), success: 'Other devices signed out'),
        child: const Text('Sign Out Other Devices'),
      ),
    ],
  );
}

class AccountActionsPage extends ConsumerWidget {
  const AccountActionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Account Actions',
    children: [
      SlTiles([
        SlTile(title: 'Log Out', icon: Icons.logout, onTap: () => confirmLogout(context, ref)),
        SlTile(
          title: 'Deactivate Account',
          subtitle: 'Switch your account off',
          icon: Icons.pause_circle_outline,
          onTap: () => confirmAccountEnd(context, ref, permanent: false),
        ),
        SlTile(
          title: 'Delete My Account',
          subtitle: 'Permanently remove your account and data',
          icon: Icons.delete_forever_outlined,
          destructive: true,
          onTap: () => confirmAccountEnd(context, ref, permanent: true),
        ),
      ]),
    ],
  );
}

class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    for (final c in [_current, _next, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final (ok, _) = await perform(
      context,
      ref,
      SharedCommands.changePassword(_current.text, _next.text),
      success: 'Password updated',
    );
    if (ok && mounted) context.leave();
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Change Password',
    bottom: SlSubmitButton('Update Password', busy: ref.watch(actionProvider), onPressed: _submit),
    children: [
      Form(
        key: _form,
        child: Column(
          children: [
            SlPasswordField(
              controller: _current,
              label: 'Current Password',
              validator: (v) => (v ?? '').isEmpty ? 'Enter your current password' : null,
            ),
            const Gap(),
            SlPasswordField(
              controller: _next,
              label: 'New Password',
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  slPasswordRules(v ?? '').every((r) => r.$2) ? null : 'The password does not meet the rules',
            ),
            const Gap(),
            SlPasswordField(
              controller: _again,
              label: 'Confirm New Password',
              validator: (v) => v == _next.text ? null : 'The passwords do not match',
            ),
          ],
        ),
      ),
      const Gap(),
      SlPasswordChecklist(_next.text),
    ],
  );
}

/// English is the only translation supplied so far (see G12).
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) => const SlPage(
    title: 'Language',
    children: [
      SlTile(title: 'English', icon: Icons.language, selected: true),
      Gap(),
      Text('More languages will appear here once translations are available.', textAlign: TextAlign.center),
    ],
  );
}

class ThemePage extends ConsumerStatefulWidget {
  const ThemePage({super.key});

  @override
  ConsumerState<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends ConsumerState<ThemePage> {
  late String _theme = ref.read(themeProvider);

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Theme',
    bottom: SlSubmitButton(
      'Apply Theme',
      busy: ref.watch(actionProvider),
      onPressed: () async {
        final (ok, _) = await perform(
          context,
          ref,
          SharedCommands.updateProfile({'theme': _theme}),
          success: 'Theme saved',
        );
        if (!ok || !context.mounted) return;
        ref.read(themeProvider.notifier).choose(_theme);
        context.leave();
      },
    ),
    children: [
      SlTiles([
        for (final (value, label, icon) in const [
          ('light', 'Light', Icons.light_mode_outlined),
          ('dark', 'Dark', Icons.dark_mode_outlined),
          ('system', 'Same as Device', Icons.phone_android),
        ])
          SlTile(title: label, icon: icon, selected: _theme == value, onTap: () => setState(() => _theme = value)),
      ]),
    ],
  );
}

class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'About StitchLink',
    children: [
      const Center(child: SlLogo(height: 48, stacked: true)),
      Text(ref.watch(appSpecProvider).name, textAlign: TextAlign.center),
      const Text('Version 1.0.0', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        SharedQueries.platform(),
        skeletonRows: 1,
        builder: (context, data) => Text(asMap(data).text('business.description', ''), textAlign: TextAlign.center),
      ),
      const Gap(),
      SlTiles([
        SlTile(
          title: 'Terms & Conditions',
          icon: Icons.description_outlined,
          onTap: () => context.push('/legal/terms'),
        ),
        SlTile(title: 'Privacy Policy', icon: Icons.shield_outlined, onTap: () => context.push('/legal/privacy')),
      ]),
    ],
  );
}

class TwoFactorPage extends ConsumerStatefulWidget {
  const TwoFactorPage({super.key});

  @override
  ConsumerState<TwoFactorPage> createState() => _TwoFactorPageState();
}

class _TwoFactorPageState extends ConsumerState<TwoFactorPage> {
  static const _methods = {
    'none': ('Off', 'Sign in with your password only', Icons.lock_open),
    'sms': ('Code by SMS', 'Receive a code on your phone', Icons.sms_outlined),
    'email': ('Code by Email', 'Receive a code in your inbox', Icons.mail_outline),
    'totp': ('Authenticator App', 'Use codes from an authenticator', Icons.qr_code_2),
  };

  final _password = TextEditingController();
  final _code = TextEditingController();
  String? _method;

  /// Set once the server waits for a confirmation code.
  JsonMap? _setup;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _start(String method) async {
    if (_password.text.isEmpty) return showMessage(context, 'Enter your password.', error: true);
    final (ok, data) = await perform(context, ref, SharedCommands.setupTwoFactor(method, _password.text));
    if (!ok || !mounted) return;
    if (method == 'none') {
      showMessage(context, 'Two-step verification is off');
      return context.leave('/settings/security');
    }
    setState(() => _setup = asMap(data));
  }

  Future<void> _confirm(String method) async {
    final (ok, _) = await perform(
      context,
      ref,
      SharedCommands.confirmTwoFactor(method, _code.text.trim()),
      success: 'Two-step verification is on',
    );
    if (ok && mounted) context.leave('/settings/security');
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(queryProvider(SharedQueries.me()));
    final current = account.hasValue ? asMap(account.value).text('two_factor_method', 'none') : 'none';
    final method = _method ?? current;
    final setup = _setup;
    return SlPage(
      title: 'Two-Step Verification',
      bottom: SlSubmitButton(
        setup == null ? 'Save Changes' : 'Confirm Code',
        busy: ref.watch(actionProvider),
        onPressed: setup == null ? () => _start(method) : () => _confirm(method),
      ),
      children: [
        const SlGlyph(Icons.verified_user_outlined, size: 64, color: SlColors.primary),
        const Text('Add an extra layer of security to your account.', textAlign: TextAlign.center),
        const Gap(),
        if (setup == null) ...[
          SlTiles([
            for (final MapEntry(:key, value: (title, subtitle, icon)) in _methods.entries)
              SlTile(
                title: title,
                subtitle: subtitle,
                icon: icon,
                selected: method == key,
                onTap: () => setState(() => _method = key),
              ),
          ]),
          SlPasswordField(controller: _password),
        ] else ...[
          if (setup['secret'] != null)
            SlSection(title: 'Add this key to your authenticator app', child: SelectableText(setup.text('secret')))
          else
            Text('Enter the code sent to ${setup.text('otp.destination')}.', textAlign: TextAlign.center),
          const Gap(),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Verification code'),
          ),
        ],
      ],
    );
  }
}

class LoginActivityPage extends StatelessWidget {
  const LoginActivityPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Login Activity',
    children: [
      PagedView(
        SharedQueries.loginActivity(),
        empty: const SlMessageState(title: 'No activity yet', icon: Icons.history),
        itemBuilder: (context, e) => SlTile(
          title: e.flag('success') ? 'Signed in' : 'Failed sign-in',
          subtitle: [SlFormat.dateTime(e['created_at']), if (e['ip_address'] != null) '${e['ip_address']}'].join(' • '),
          icon: e.flag('success') ? Icons.login : Icons.report_gmailerrorred,
          destructive: !e.flag('success'),
        ),
      ),
    ],
  );
}
