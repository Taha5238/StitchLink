/// Profile, saved items, settings and privacy (121, 123, 124, 130–137).
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../states/states.dart';

const appVersion = '1.0.0';

/// 121.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    titleWidget: const SlLogo(height: 24),
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: [
      QueryView(
        Queries.profile(),
        skeletonRows: 1,
        builder: (context, data) {
          final profile = asMap(data);
          return Row(
            children: [
              profile['avatar_file_id'] != null
                  ? StoredImage('${profile['avatar_file_id']}', height: 72, radius: 36, placeholder: Icons.person)
                  : PersonAvatar(profile.text('full_name'), radius: 36),
              const Gap(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.text('full_name'), style: Theme.of(context).textTheme.titleLarge),
                    const Tag('Customer'),
                    TextButton(onPressed: () => context.push('/profile/edit'), child: const Text('Edit Profile')),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      const Gap(),
      QueryView(
        Queries.customer(),
        skeletonRows: 1,
        builder: (context, data) {
          final c = asMap(data);
          return Row(
            children: [
              for (final (label, value, route) in [
                ('Orders', c.number('orders'), '/orders'),
                ('Fittings', c.number('fittings'), '/orders'),
                ('Revisions', c.number('revisions'), '/orders'),
              ])
                Expanded(
                  child: Card(
                    child: InkWell(
                      onTap: () => context.go(route),
                      child: Padding(
                        padding: const EdgeInsets.all(SlSpace.sm),
                        child: Column(
                          children: [
                            Text('$value', style: Theme.of(context).textTheme.titleLarge),
                            Text(label, style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const Gap(),
      SlTiles([
        for (final (title, icon, route) in const [
          ('Saved Designs', Icons.favorite_border, '/saved-designs'),
          ('Favorite Tailors', Icons.storefront_outlined, '/favorites'),
          ('My Measurements', Icons.straighten, '/measurements'),
          ('Address Book', Icons.location_on_outlined, '/addresses'),
          ('Messages', Icons.chat_bubble_outline, '/chats'),
          ('Help & Support', Icons.help_outline, '/help'),
          ('Settings', Icons.settings_outlined, '/settings'),
        ])
          SlTile(title: title, icon: icon, onTap: () => context.push(route)),
      ]),
    ],
  );
}

/// 123.
class SavedDesignsPage extends ConsumerStatefulWidget {
  const SavedDesignsPage({super.key});

  @override
  ConsumerState<SavedDesignsPage> createState() => _SavedDesignsPageState();
}

class _SavedDesignsPageState extends ConsumerState<SavedDesignsPage> {
  String _kind = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Saved Designs',
    children: [
      QueryView(
        Queries.savedDesigns(),
        builder: (context, data) {
          final all = asRows(data);
          if (all.isEmpty) {
            return SlMessageState(
              title: 'Nothing saved yet',
              message: 'Save designs from AI Studio and try-on.',
              icon: Icons.favorite_border,
              actionLabel: 'Open AI Studio',
              onAction: () => context.go('/studio'),
            );
          }
          final ai = all.where((d) => d['ai_design_id'] != null).toList();
          final tryOns = all.where((d) => d['tryon_job_id'] != null).toList();
          final shown = switch (_kind) {
            'ai' => ai,
            'tryon' => tryOns,
            _ => all,
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<String>(
                row: true,
                options: {
                  '': 'All (${all.length})',
                  'ai': 'AI Designs (${ai.length})',
                  'tryon': 'Try-Ons (${tryOns.length})',
                },
                value: _kind,
                onChanged: (v) => setState(() => _kind = v),
              ),
              const Gap(),
              SlTiles([
                for (final d in shown)
                  SlTile(
                    leading: StoredImage(d['image_file_id'] as String?, height: 72, placeholder: Icons.auto_awesome),
                    title: d.text('title'),
                    subtitle: SlFormat.date(d['created_at']),
                    trailing: IconButton(
                      tooltip: 'Remove saved design',
                      onPressed: () => perform(context, ref, Commands.removeDesign('${d['id']}'), success: 'Removed'),
                      icon: const SlGlyph(Icons.favorite, color: SlColors.primary),
                    ),
                    onTap: () => d['ai_design_id'] != null
                        ? context.push('/studio/designs/${d['ai_design_id']}')
                        : context.push('/tryon/jobs/${d['tryon_job_id']}'),
                  ),
              ]),
            ],
          );
        },
      ),
    ],
  );
}

/// 124.
class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Favorite Tailors',
    children: [
      QueryView(
        Queries.favorites(ref.watch(locationProvider)),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) {
            return SlMessageState(
              title: 'No favorite tailors yet',
              icon: Icons.favorite_border,
              actionLabel: 'Find Tailors',
              onAction: () => context.push('/search/results'),
            );
          }
          return SlTiles([for (final t in rows) TailorCard(t)]);
        },
      ),
    ],
  );
}

/// 130.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Settings',
    bottom: OutlinedButton.icon(
      onPressed: () => confirmLogout(context, ref),
      icon: const SlGlyph(Icons.logout),
      label: const Text('Log Out'),
    ),
    children: [
      SlTiles([
        for (final (title, subtitle, icon, route) in [
          ('Account', 'Manage your account', Icons.person_outline, '/profile/edit'),
          ('Notifications', 'Manage notifications', Icons.notifications_none, '/notifications/preferences'),
          ('Privacy & Data', 'Your data and privacy', Icons.verified_user_outlined, '/settings/privacy'),
          ('Security', 'Password and sessions', Icons.lock_outline, '/settings/security'),
          ('Language', 'English', Icons.language, '/settings/language'),
          ('Theme', SlFormat.title(ref.watch(themeProvider)), Icons.dark_mode_outlined, '/settings/theme'),
          ('About StitchLink', 'App info and version', Icons.info_outline, '/about'),
        ])
          SlTile(title: title, subtitle: subtitle, icon: icon, onTap: () => context.push(route)),
      ]),
    ],
  );
}

/// 131.
class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(actionProvider.notifier).read(Queries.dataExport());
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
    title: 'Privacy & Data',
    children: [
      const SlGlyph(Icons.verified_user, size: 72, color: SlColors.primary),
      const Gap(),
      Text('Your Privacy Matters', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
      const Text(
        'We are committed to keeping your personal data safe and giving you control over it.',
        textAlign: TextAlign.center,
      ),
      const Gap(),
      SlTiles([
        SlTile(
          title: 'Data Usage',
          subtitle: 'How we use your data',
          icon: Icons.data_usage,
          onTap: () => context.push('/legal/privacy'),
        ),
        SlTile(
          title: 'Download My Data',
          subtitle: 'Get a copy of your personal data',
          icon: Icons.download,
          onTap: () => _export(context, ref),
        ),
        SlTile(
          title: 'Deactivate Account',
          subtitle: 'Switch your account off',
          icon: Icons.pause_circle_outline,
          onTap: () => confirmDeleteAccount(context, ref, permanent: false),
        ),
        SlTile(
          title: 'Delete My Account',
          subtitle: 'Permanently remove your account and data',
          icon: Icons.delete_forever_outlined,
          destructive: true,
          onTap: () => confirmDeleteAccount(context, ref),
        ),
      ]),
    ],
  );
}

/// Sign-in security: password and other devices.
class SecurityPage extends ConsumerWidget {
  const SecurityPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Security',
    children: [
      SlTile(title: 'Change Password', icon: Icons.password, onTap: () => context.push('/settings/password')),
      const SectionTitle('Signed-in Devices'),
      QueryView(
        Queries.sessions(),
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
                      onPressed: () =>
                          perform(context, ref, Commands.revokeSession('${s['id']}'), success: 'Device signed out'),
                      icon: const SlGlyph(Icons.logout),
                    ),
            ),
        ]),
      ),
      OutlinedButton(
        onPressed: () => perform(context, ref, Commands.signOutOthers(), success: 'Other devices signed out'),
        child: const Text('Sign Out Other Devices'),
      ),
    ],
  );
}

/// 132.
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
      Commands.changePassword(_current.text, _next.text),
      success: 'Password updated',
    );
    if (ok && mounted) context.leave();
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Change Password',
    bottom: SlSubmitButton('Update Password', busy: ref.watch(actionProvider), onPressed: _submit),
    children: [
      const SlGlyph(Icons.lock, size: 64, color: SlColors.primary),
      const Text('Update your password to keep your account secure.', textAlign: TextAlign.center),
      const Gap(),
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

/// 133. English is the only translation supplied so far (see G12).
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) => const SlPage(
    title: 'Select Language',
    children: [
      SlTile(title: 'English', icon: Icons.language, selected: true),
      Gap(),
      Text('More languages will appear here once translations are available.', textAlign: TextAlign.center),
    ],
  );
}

/// 134.
class ThemePage extends ConsumerStatefulWidget {
  const ThemePage({super.key});

  @override
  ConsumerState<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends ConsumerState<ThemePage> {
  late String _theme = ref.read(themeProvider);

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Choose Theme',
    bottom: SlSubmitButton(
      'Apply Theme',
      busy: ref.watch(actionProvider),
      onPressed: () async {
        final (ok, _) = await perform(context, ref, Commands.updateProfile({'theme': _theme}), success: 'Theme saved');
        if (!ok || !context.mounted) return;
        ref.read(themeProvider.notifier).choose(_theme);
        context.leave();
      },
    ),
    children: [
      const Text('Select your preferred app appearance.', textAlign: TextAlign.center),
      const Gap(),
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

/// 137.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(platformProvider);
    final config = platform.hasValue ? platform.value! : const <String, dynamic>{};
    return SlPage(
      title: 'About StitchLink',
      children: [
        const Center(child: SlLogo(height: 48, stacked: true)),
        const Text('Your Smart Tailoring Partner', textAlign: TextAlign.center),
        const Text('Version $appVersion', textAlign: TextAlign.center),
        const Gap(),
        Text(config.text('business.description', ''), textAlign: TextAlign.center),
        const Gap(),
        SlTiles([
          SlTile(
            title: 'Share StitchLink',
            icon: Icons.share_outlined,
            onTap: () => useDevice(
              context,
              () => ref.read(deviceProvider).shareText('Try StitchLink for custom stitching and alterations.'),
            ),
          ),
          SlTile(
            title: 'Check for Updates',
            icon: Icons.refresh,
            onTap: () async {
              ref.invalidate(platformProvider);
              final latest = await ref.read(platformProvider.future);
              if (!context.mounted) return;
              final minimum = latest.text('app.min_version', appVersion);
              showMessage(
                context,
                _older(appVersion, minimum)
                    ? 'Version $minimum or newer is required. Please update the app.'
                    : 'You have a supported version.',
              );
            },
          ),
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
}

bool _older(String version, String minimum) {
  final a = version.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final b = minimum.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  for (var i = 0; i < 3; i++) {
    final left = i < a.length ? a[i] : 0, right = i < b.length ? b[i] : 0;
    if (left != right) return left < right;
  }
  return false;
}
