/// Two-factor setup and profile (005–007) and profile & global screens (131–135, 138, 139).
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../domain/entities.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';

const profileTabs = [
  ('My Profile', '/profile'),
  ('Security', '/profile/security'),
  ('Notifications', '/profile/notifications'),
  ('Language & Region', '/profile/language'),
  ('Appearance', '/profile/appearance'),
];

const timezones = {
  'Asia/Karachi': '(GMT+05:00) Pakistan Standard Time',
  'Asia/Kolkata': '(GMT+05:30) India',
  'Asia/Dubai': '(GMT+04:00) Gulf',
  'Asia/Riyadh': '(GMT+03:00) Arabia',
  'Europe/London': 'United Kingdom',
  'America/New_York': 'US Eastern',
  'UTC': 'UTC',
};

/// Verify phone number via Firebase and update admin profile
Future<void> _verifyAdminPhoneFirebase(BuildContext context, WidgetRef ref, String? currentPhone) async {
  final phoneCtrl = TextEditingController(text: currentPhone ?? '');
  final phone = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Verify Phone with Firebase'),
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
        TextButton(onPressed: () => Navigator.pop(ctx, phoneCtrl.text.trim()), child: const Text('Send OTP')),
      ],
    ),
  );
  phoneCtrl.dispose();
  if (phone == null || phone.isEmpty) return;

  try {
    String? idToken;
    if (kIsWeb) {
      final confirmationResult = await FirebaseAuth.instance.signInWithPhoneNumber(phone);
      if (!context.mounted) return;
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
            TextButton(onPressed: () => Navigator.pop(ctx, codeCtrl.text.trim()), child: const Text('Verify')),
          ],
        ),
      );
      codeCtrl.dispose();
      if (code == null || code.isEmpty) return;
      final cred = await confirmationResult.confirm(code);
      idToken = await cred.user?.getIdToken();
    } else {
      final completer = Completer<String?>();
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (cred) async {
          final u = (await FirebaseAuth.instance.signInWithCredential(cred)).user;
          completer.complete(await u?.getIdToken());
        },
        verificationFailed: (e) => completer.completeError(e),
        codeSent: (vid, _) async {
          if (!context.mounted) return;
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
                TextButton(onPressed: () => Navigator.pop(ctx, codeCtrl.text.trim()), child: const Text('Verify')),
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

    if (idToken != null) {
      await ref.read(sessionProvider.notifier).verifyPhoneFirebase(idToken);
      if (context.mounted) {
        showMessage(context, 'Phone number successfully verified with Firebase!');
      }
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Firebase verification error: $e')),
      );
    }
  }
}

/// Save profile fields, then reload the signed-in user so the shell shows them.
Future<void> _saveProfile(BuildContext context, WidgetRef ref, Map<String, dynamic> body) async {
  final (ok, _) = await perform(context, ref, Commands.updateProfile(body), success: 'Saved.');
  if (ok) await ref.read(sessionProvider.notifier).reload();
}

/// 006 and 132.
Future<void> editProfile(BuildContext context, WidgetRef ref, SessionUser user) async {
  final saved = await showFormDialog(
    context,
    title: 'Edit Profile',
    message: 'Your phone number and email are managed under Admin Users.',
    fields: [
      Field('full_name', 'Full name', initial: user.fullName),
      Field(
        'timezone',
        'Time zone',
        type: FieldType.select,
        initial: user.timezone,
        options: {...timezones, if (!timezones.containsKey(user.timezone)) user.timezone: user.timezone},
      ),
      const Field('avatar_file_id', 'Profile photo', type: FieldType.file, purpose: 'avatar', required: false),
    ],
    submit: (body) {
      // A blank photo field means "keep the current one".
      if (body['avatar_file_id'] == null) body.remove('avatar_file_id');
      return Commands.updateProfile(body);
    },
  );
  if (saved != null) await ref.read(sessionProvider.notifier).reload();
}

/// 007 and 131.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    return PageBody(
      title: 'Admin Profile',
      tabs: const ModuleTabs(profileTabs),
      actions: [
        FilledButton.icon(
          icon: const SlGlyph(Icons.edit_outlined),
          label: const Text('Edit Profile'),
          onPressed: () => editProfile(context, ref, user),
        ),
      ],
      children: [
        SlSection(
          child: Wrap(
            spacing: SlSpace.lg,
            runSpacing: SlSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (user.avatarFileId == null)
                PersonAvatar(user.fullName, radius: 40)
              else
                StoredImage(user.avatarFileId, height: 88),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.fullName, style: Theme.of(context).textTheme.titleLarge),
                  SlStatusBadge('active', label: user.roleName),
                  Text(user.email ?? '—'),
                  Text(user.phone ?? '—'),
                ],
              ),
            ],
          ),
        ),
        SlSection(
          title: 'Personal Info',
          child: Column(
            children: [
              SlInfoRow('Full Name', user.fullName),
              SlInfoRow('Email Address', user.email ?? '—'),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: SlSpace.xs),
                child: Row(
                  children: [
                    Expanded(child: SlInfoRow('Phone Number', user.phone ?? 'Not verified')),
                    OutlinedButton.icon(
                      onPressed: () => _verifyAdminPhoneFirebase(context, ref, user.phone),
                      icon: const Icon(Icons.verified_outlined, size: 16),
                      label: Text(user.phone == null ? 'Verify with Firebase' : 'Re-verify with Firebase'),
                    ),
                  ],
                ),
              ),
              SlInfoRow('Role', user.roles.join(', ')),
              SlInfoRow('Time Zone', timezones[user.timezone] ?? user.timezone),
              SlInfoRow('Joined On', SlFormat.dateTime(user.createdAt)),
            ],
          ),
        ),
        SlSection(
          title: 'Recent Activity',
          child: ResourceTable(
            id: 'my-logins',
            query: Queries.myLogins(),
            emptyTitle: 'No sign-ins recorded',
            columns: [
              Col('Result', (r) => SlStatusBadge(r['success'] == true ? 'success' : 'failed')),
              Col.text('IP Address', 'ip_address'),
              Col.time('Time', 'created_at'),
            ],
          ),
        ),
      ],
    );
  }
}

/// 005 plus password and own sessions.
class ProfileSecurityPage extends ConsumerStatefulWidget {
  const ProfileSecurityPage({super.key});

  @override
  ConsumerState<ProfileSecurityPage> createState() => _ProfileSecurityPageState();
}

class _ProfileSecurityPageState extends ConsumerState<ProfileSecurityPage> {
  String _method = 'totp';

  static const _methods = {
    'totp': ('OTP via Authenticator App', 'Use Google Authenticator or a similar app.'),
    'sms': ('OTP via SMS', 'Receive a code on your mobile number.'),
    'email': ('OTP via Email', 'Receive a code at your email address.'),
  };

  Future<void> _enable() async {
    final setup = await showFormDialog(
      context,
      title: 'Confirm your password',
      fields: const [Field('password', 'Password', type: FieldType.password)],
      action: 'Continue',
      submit: (b) => Commands.setupTwoFactor(_method, '${b['password']}'),
    );
    if (setup is! Map || !mounted) return;
    final secret = setup['secret'];
    final done = await showFormDialog(
      context,
      title: 'Enter the verification code',
      message: secret == null
          ? 'We sent a code to your ${_method == 'sms' ? 'phone' : 'email address'}.'
          : 'Add this key to your authenticator app, then enter the 6-digit code.\n\n'
                'Key: $secret\n\nLink: ${setup['otpauth_url']}',
      fields: const [Field('code', 'Code')],
      action: 'Enable 2FA',
      submit: (b) => Commands.confirmTwoFactor(_method, '${b['code']}'),
    );
    if (done == null) return;
    await ref.read(sessionProvider.notifier).reload();
    if (mounted) showMessage(context, 'Two-factor authentication enabled.');
  }

  Future<void> _disable() async {
    final done = await showFormDialog(
      context,
      title: 'Turn off two-factor authentication?',
      message: 'Your account will be protected by your password only.',
      fields: const [Field('password', 'Password', type: FieldType.password)],
      action: 'Turn off',
      submit: (b) => Commands.setupTwoFactor('none', '${b['password']}'),
    );
    if (done != null) await ref.read(sessionProvider.notifier).reload();
  }

  Future<void> _changePassword() async {
    final done = await showFormDialog(
      context,
      title: 'Change Password',
      fields: const [
        Field('current_password', 'Current password', type: FieldType.password),
        Field(
          'new_password',
          'New password',
          type: FieldType.password,
          help: 'At least 8 characters with upper case, lower case and a number.',
        ),
      ],
      submit: (b) => Commands.changePassword('${b['current_password']}', '${b['new_password']}'),
    );
    if (done != null && mounted) showMessage(context, 'Password updated.');
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(currentUserProvider)?.twoFactorMethod ?? 'none';
    return PageBody(
      title: 'Security',
      tabs: const ModuleTabs(profileTabs),
      children: [
        SlGrid(
          minWidth: 360,
          children: [
            SlSection(
              title: 'Two-Factor Authentication',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (current != 'none') ...[
                    SlInfoRow('Status', 'On (${_methods[current]?.$1 ?? current})'),
                    const SizedBox(height: SlSpace.sm),
                    OutlinedButton(onPressed: _disable, child: const Text('Turn off 2FA')),
                  ] else ...[
                    const Text('Add an extra layer of security to your account.'),
                    RadioGroup<String>(
                      groupValue: _method,
                      onChanged: (v) => setState(() => _method = v ?? 'totp'),
                      child: Column(
                        children: [
                          for (final e in _methods.entries)
                            RadioListTile(value: e.key, title: Text(e.value.$1), subtitle: Text(e.value.$2)),
                        ],
                      ),
                    ),
                    FilledButton(onPressed: _enable, child: const Text('Enable 2FA')),
                    TextButton(onPressed: () => context.go('/dashboard'), child: const Text('Skip for Now')),
                  ],
                ],
              ),
            ),
            SlSection(
              title: 'Password',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Changing your password signs out your other devices.'),
                  const SizedBox(height: SlSpace.sm),
                  OutlinedButton.icon(
                    icon: const SlGlyph(Icons.lock_outline),
                    label: const Text('Change Password'),
                    onPressed: _changePassword,
                  ),
                ],
              ),
            ),
          ],
        ),
        SlSection(
          title: 'Signed-in devices',
          child: QueryView(
            Queries.mySessions(),
            builder: (context, data) => Column(
              children: [
                for (final s in asRows(data))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const SlGlyph(Icons.devices),
                    title: Text(s.text('device_name', 'Unknown device')),
                    subtitle: Text('${s.text('ip_address')} · last active ${SlFormat.dateTime(s['last_used_at'])}'),
                    trailing: s['current'] == true
                        ? const SlStatusBadge('active', label: 'This device')
                        : TextButton(
                            onPressed: () =>
                                perform(context, ref, Commands.endOwnSession('${s['id']}'), success: 'Signed out.'),
                            child: const Text('Sign out'),
                          ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 133.
class NotificationPreferencesPage extends ConsumerWidget {
  const NotificationPreferencesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return PageBody(
      title: 'Notification Preferences',
      tabs: const ModuleTabs(profileTabs),
      children: [
        QueryView(
          Queries.myPreferences(),
          builder: (context, data) {
            final preferences = asMap(asMap(data)['preferences']);
            final mandatory = (asMap(data)['mandatory'] as List).toSet();
            return SlSection(
              title: 'What to notify ${user?.fullName ?? 'me'} about',
              child: Column(
                children: [
                  for (final e in preferences.entries)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(SlFormat.title(e.key)),
                      subtitle: mandatory.contains(e.key) ? const Text('Always on') : null,
                      value: e.value == true,
                      onChanged: mandatory.contains(e.key)
                          ? null
                          : (on) => perform(context, ref, Commands.savePreferences({e.key: on}), success: 'Saved.'),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 134.
class LanguagePage extends ConsumerWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    return PageBody(
      title: 'Language & Region',
      tabs: const ModuleTabs(profileTabs),
      children: [
        SlSection(
          title: 'Language',
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SlGlyph(Icons.check_circle, color: SlColors.primary),
            title: Text('English'),
            subtitle: Text('The only language available at the moment.'),
          ),
        ),
        SlSection(
          title: 'Region',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey(user.timezone),
                isExpanded: true,
                initialValue: timezones.containsKey(user.timezone) ? user.timezone : null,
                decoration: const InputDecoration(labelText: 'Time zone used for your notifications'),
                items: [for (final e in timezones.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) {
                  if (v != null) _saveProfile(context, ref, {'timezone': v});
                },
              ),
              const SizedBox(height: SlSpace.xs),
              Text('Dates on screen follow this device\'s time zone.', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// 135.
class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(currentUserProvider)?.theme ?? 'light';
    return PageBody(
      title: 'Appearance',
      tabs: const ModuleTabs(profileTabs),
      children: [
        SlSection(
          title: 'Theme',
          child: RadioGroup<String>(
            groupValue: theme,
            onChanged: (v) {
              if (v != null) _saveProfile(context, ref, {'theme': v});
            },
            child: const Column(
              children: [
                RadioListTile(value: 'light', title: Text('Light')),
                RadioListTile(value: 'dark', title: Text('Dark')),
                RadioListTile(value: 'system', title: Text('System default')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The bell in the top bar: the signed-in admin's own notifications.
class InboxPage extends ConsumerWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: 'My Notifications',
      actions: [
        OutlinedButton(
          onPressed: () => perform(context, ref, Commands.markAllRead, success: 'All marked as read.'),
          child: const Text('Mark all as read'),
        ),
        TextButton(onPressed: () => context.go('/profile/notifications'), child: const Text('Preferences')),
      ],
      children: [
        ResourceTable(
          id: 'inbox',
          query: Queries.myNotifications(),
          tabs: const [
            ('All', {}),
            ('Unread', {'unread_only': 'true'}),
          ],
          emptyTitle: 'No notifications',
          columns: [
            Col(
              '',
              (r) => SlGlyph(
                r['read_at'] == null ? Icons.circle : Icons.circle_outlined,
                size: 10,
                color: SlColors.primary,
              ),
            ),
            Col.text('Title', 'title'),
            Col.text('Message', 'body'),
            Col.titled('Category', 'category'),
            Col.time('Received', 'created_at'),
          ],
          onTap: (context, row) => perform(context, ref, Commands.openNotification('${row['id']}')),
        ),
      ],
    );
  }
}

/// 138.
class SearchPage extends StatefulWidget {
  const SearchPage(this.term, {super.key});

  final String term;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  static const _routes = {
    'orders': '/orders',
    'customers': '/customers',
    'tailors': '/tailors',
    'riders': '/riders',
    'tickets': '/support',
  };

  @override
  Widget build(BuildContext context) {
    final term = widget.term.trim();
    return PageBody(
      title: 'Global Search',
      subtitle: term.isEmpty ? null : 'Results for "$term"',
      children: [
        TextFormField(
          key: ValueKey(term),
          initialValue: term,
          autofocus: term.isEmpty,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search orders, customers, tailors, riders, tickets…',
            prefixIcon: SlGlyph(Icons.search),
          ),
          onFieldSubmitted: (v) => context.go(Uri(path: '/search', queryParameters: {'q': v.trim()}).toString()),
        ),
        if (term.length < 2)
          const SlMessageState(title: 'Type at least two characters and press Enter', icon: Icons.search)
        else
          QueryView(
            Queries.search(term),
            builder: (context, data) {
              final results = asMap(data);
              if (results.values.every((v) => (v as List).isEmpty)) {
                return const SlMessageState(title: 'No results found', message: 'Try a different keyword.');
              }
              return Column(
                children: [
                  for (final section in results.entries)
                    if ((section.value as List).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: SlSpace.md),
                        child: SlSection(
                          title: SlFormat.title(section.key),
                          child: Column(
                            children: [
                              for (final r in asRows(section.value))
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('${r['title']}'),
                                  subtitle: Text('${r['subtitle']}'),
                                  trailing: SlStatusBadge(r['status']),
                                  onTap: () => context.push('${_routes[section.key]}/${r['id']}'),
                                ),
                            ],
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// 139.
class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  String _kind = 'all';

  static const _icons = {'order': Icons.receipt_long, 'user': Icons.person_outline, 'system': Icons.settings_outlined};

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Activity Center',
      subtitle: 'Orders, accounts, assignments and staff actions',
      children: [
        Wrap(
          spacing: SlSpace.xs,
          children: [
            for (final kind in const ['all', 'orders', 'users', 'assignments', 'system'])
              ChoiceChip(
                label: Text(SlFormat.title(kind)),
                selected: _kind == kind,
                onSelected: (_) => setState(() => _kind = kind),
              ),
          ],
        ),
        QueryView(
          Queries.activity(_kind),
          builder: (context, data) {
            final items = asRows(data);
            if (items.isEmpty) return const SlMessageState(title: 'No activity yet', icon: Icons.history);
            return SlSection(
              child: Column(
                children: [
                  for (final item in items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: SlColors.blush,
                        child: SlGlyph(_icons[item['type']] ?? Icons.history, color: SlColors.primary),
                      ),
                      title: Text(
                        item['type'] == 'order'
                            ? '${item['title']} · ${SlFormat.title(item['event'])}'
                            : '${item['title']}',
                      ),
                      subtitle: Text(
                        [
                          if (item['detail'] != null) '${item['detail']}',
                          if (item['type'] == 'user') SlFormat.title(item['event']),
                          SlFormat.dateTime(item['at']),
                        ].join(' · '),
                      ),
                      onTap: item['type'] == 'order' ? () => context.push('/orders/${item['entity_id']}') : null,
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
