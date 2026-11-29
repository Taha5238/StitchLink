/// Notification suite (115–120).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';

/// The design's categories, each covering one or more server categories.
const notificationGroups = {
  'orders': (
    'Order Updates',
    'Stitching, alteration, delivery and payments',
    Icons.inventory_2_outlined,
    ['orders', 'pickups', 'deliveries', 'payments', 'assignments', 'deadlines'],
  ),
  'fittings': (
    'Fittings & Appointments',
    'Booking, reminders and reschedules',
    Icons.event_outlined,
    ['fittings', 'reminders'],
  ),
  'revisions': (
    'Revisions & Adjustments',
    'Revision requests and completion',
    Icons.published_with_changes,
    ['revisions'],
  ),
  'promotions': (
    'Offers & Promotions',
    'Deals, discounts and special offers',
    Icons.local_offer_outlined,
    ['promotions'],
  ),
  'general': (
    'General Updates',
    'News, support and important alerts',
    Icons.campaign_outlined,
    ['general', 'support', 'security'],
  ),
};

IconData notificationIcon(Object? category) {
  for (final group in notificationGroups.values) {
    if (group.$4.contains(category)) return group.$3;
  }
  return Icons.notifications_none;
}

/// 115 and 120.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key, this.group});

  final String? group;

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  late String _group = widget.group ?? '';

  @override
  Widget build(BuildContext context) {
    final categories = notificationGroups[_group]?.$4;
    // The server filters one category at a time.
    final single = categories?.length == 1 ? categories!.single : null;
    return SlPage(
      title: 'Notifications',
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Notification options',
          onSelected: (v) => switch (v) {
            'read' => perform(context, ref, Commands.readAllNotifications()),
            'categories' => context.push('/notifications/categories'),
            _ => context.push('/notifications/preferences'),
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'read', child: Text('Mark all as read')),
            PopupMenuItem(value: 'categories', child: Text('Categories')),
            PopupMenuItem(value: 'preferences', child: Text('Preferences')),
          ],
        ),
      ],
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        const Text('Stay updated with your orders, fittings, deliveries and more.', textAlign: TextAlign.center),
        const Gap(),
        SlChoices<String>(
          row: true,
          options: const {
            '': 'All',
            'orders': 'Orders',
            'fittings': 'Fittings',
            'revisions': 'Revisions',
            'promotions': 'Offers',
            'general': 'Updates',
          },
          value: _group,
          onChanged: (v) => setState(() => _group = v),
        ),
        const Gap(),
        PagedView(
          Queries.notifications(single),
          empty: SlMessageState(
            title: 'No Notifications Yet',
            message: "You'll see updates about your orders, fittings and deliveries here.",
            icon: Icons.notifications_none,
            actionLabel: 'Refresh',
            onAction: () => ref.read(dataVersionProvider.notifier).bump(),
          ),
          where: categories == null ? null : (n) => categories.contains(n['category']),
          itemBuilder: (context, n) {
            return SlTile(
              title: n.text('title'),
              subtitle: '${n.text('body')}\n${SlFormat.dateTime(n['created_at'])}',
              icon: notificationIcon(n['category']),
              trailing: n['read_at'] == null
                  ? const SlGlyph(Icons.circle, size: 10, color: SlColors.primary, semanticLabel: 'Unread')
                  : null,
              onTap: () => context.push('/notifications/${n['id']}'),
            );
          },
        ),
      ],
    );
  }
}

/// 116.
class NotificationCategoriesPage extends StatelessWidget {
  const NotificationCategoriesPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Notification Categories',
    children: [
      const Text('Open the type of notifications you want to see.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.notificationCounts(),
        builder: (context, data) {
          final counts = asMap(data).child('by_category');
          return SlTiles([
            for (final MapEntry(:key, value: (title, subtitle, icon, categories)) in notificationGroups.entries)
              SlTile(
                title: title,
                subtitle: subtitle,
                icon: icon,
                trailing: Badge(label: Text('${categories.fold<num>(0, (sum, c) => sum + counts.number(c))}')),
                onTap: () => context.push('/notifications?group=$key'),
              ),
          ]);
        },
      ),
    ],
  );
}

/// 117. Opening it marks the notification as read.
class NotificationDetailsPage extends ConsumerWidget {
  const NotificationDetailsPage(this.notificationId, {super.key});

  final String notificationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Notification Details',
    actions: [
      IconButton(
        tooltip: 'Delete notification',
        onPressed: () async {
          final (ok, _) = await perform(context, ref, Commands.deleteNotification(notificationId));
          if (ok && context.mounted) context.leave();
        },
        icon: const SlGlyph(Icons.delete_outline),
      ),
    ],
    children: [
      QueryView(
        Queries.notification(notificationId),
        builder: (context, data) {
          final n = asMap(data);
          final orderId = n.at('data.order_id');
          final ticketId = n.at('data.ticket_id');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: SlColors.blush,
                child: SlGlyph(notificationIcon(n['category']), size: 40, color: SlColors.primary),
              ),
              const Gap(),
              Text(n.text('title'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
              const Gap(SlSpace.xs),
              Text(n.text('body'), textAlign: TextAlign.center),
              const Gap(),
              SlInfoRow('Received', SlFormat.dateTime(n['created_at'])),
              const Gap(),
              if (orderId != null)
                FilledButton(
                  onPressed: () => context.push('/orders/$orderId'),
                  child: const Text('View Order Details'),
                ),
              if (ticketId != null)
                FilledButton(
                  onPressed: () => context.push('/help/tickets/$ticketId'),
                  child: const Text('View Ticket'),
                ),
            ],
          );
        },
      ),
    ],
  );
}

/// 118.
class NotificationPreferencesPage extends ConsumerWidget {
  const NotificationPreferencesPage({super.key});

  Future<void> _quietHours(BuildContext context, WidgetRef ref) async {
    final from = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 22, minute: 0),
      helpText: 'Quiet hours start',
    );
    if (from == null || !context.mounted) return;
    final to = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
      helpText: 'Quiet hours end',
    );
    if (to == null || !context.mounted) return;
    String text(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';
    await perform(
      context,
      ref,
      Commands.updateProfile({'quiet_hours_start': text(from), 'quiet_hours_end': text(to)}),
      success: 'Quiet hours saved',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Notification Preferences',
    children: [
      const Text('Manage how and when you want to receive notifications.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.profile(),
        skeletonRows: 1,
        builder: (context, data) {
          final profile = asMap(data);
          final quiet = profile['quiet_hours_start'];
          return Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const SlGlyph(Icons.notifications_none),
                title: const Text('Push Notifications'),
                subtitle: const Text('Receive instant updates on your device'),
                value: profile.flag('push_enabled'),
                onChanged: (v) => perform(context, ref, Commands.updateProfile({'push_enabled': v})),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const SlGlyph(Icons.schedule),
                title: const Text('Quiet Hours'),
                subtitle: Text(
                  quiet == null
                      ? 'Not set'
                      : '${'$quiet'.substring(0, 5)} – ${profile.text('quiet_hours_end').substring(0, 5)}',
                ),
                trailing: const SlGlyph(Icons.chevron_right),
                onTap: () => _quietHours(context, ref),
              ),
            ],
          );
        },
      ),
      const Divider(),
      QueryView(
        Queries.notificationPreferences(),
        builder: (context, data) {
          final preferences = asMap(data).child('preferences');
          final mandatory = asMap(data).strings('mandatory');
          return Column(
            children: [
              for (final (title, _, icon, categories) in notificationGroups.values)
                Builder(
                  builder: (context) {
                    final optional = categories.where((c) => !mandatory.contains(c)).toList();
                    return SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: SlGlyph(icon),
                      title: Text(title),
                      subtitle: optional.length < categories.length
                          ? const Text('Essential alerts are always on')
                          : null,
                      value: optional.isEmpty || optional.any((c) => preferences[c] != false),
                      onChanged: optional.isEmpty
                          ? null
                          : (v) => perform(
                              context,
                              ref,
                              Commands.saveNotificationPreferences({for (final c in optional) c: v}),
                            ),
                    );
                  },
                ),
            ],
          );
        },
      ),
      const Gap(),
      OutlinedButton(
        onPressed: () => context.push('/notifications/permission'),
        child: const Text('Device Notification Setup'),
      ),
    ],
  );
}

/// 119. Delivery to the device needs the push service to be configured for the release build.
class PushPermissionPage extends ConsumerWidget {
  const PushPermissionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Notifications',
    bottom: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlSubmitButton(
          'Allow Notifications',
          busy: ref.watch(actionProvider),
          onPressed: () async {
            final (ok, _) = await perform(
              context,
              ref,
              Commands.updateProfile({'push_enabled': true}),
              success: 'Notifications are on',
            );
            if (ok && context.mounted) context.leave();
          },
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => context.leave(), child: const Text('Not Now')),
      ],
    ),
    children: const [
      SlGlyph(Icons.notifications_active_outlined, size: 96, color: SlColors.primary),
      Gap(),
      Text('Stay in the Loop!', textAlign: TextAlign.center, style: TextStyle(fontSize: 22)),
      Gap(SlSpace.xs),
      Text(
        'Get instant updates about your orders, fittings, deliveries, offers and more.',
        textAlign: TextAlign.center,
      ),
      Gap(),
      SlTiles([
        SlTile(title: 'Real-time order updates', icon: Icons.inventory_2_outlined),
        SlTile(title: 'Fitting and pickup reminders', icon: Icons.event_outlined),
        SlTile(title: 'Exclusive offers and discounts', icon: Icons.local_offer_outlined),
      ]),
    ],
  );
}
