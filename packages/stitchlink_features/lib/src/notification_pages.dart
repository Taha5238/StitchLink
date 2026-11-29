import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'common.dart';
import 'shared_api.dart';

IconData notificationIcon(Object? category) => switch (category) {
  'orders' || 'assignments' => Icons.receipt_long_outlined,
  'pickups' || 'deliveries' => Icons.local_shipping_outlined,
  'payments' => Icons.account_balance_wallet_outlined,
  'fittings' || 'reminders' => Icons.event_outlined,
  'revisions' => Icons.published_with_changes,
  'deadlines' => Icons.schedule,
  'support' => Icons.headset_mic_outlined,
  'security' => Icons.shield_outlined,
  'promotions' => Icons.local_offer_outlined,
  _ => Icons.notifications_none,
};

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key, required this.categories});

  /// Filter chips: server category to label.
  final Map<String, String> categories;

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  String _category = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Notifications',
    actions: [
      PopupMenuButton<String>(
        tooltip: 'Notification options',
        onSelected: (v) => v == 'read'
            ? perform(context, ref, SharedCommands.readAllNotifications())
            : context.push('/notifications/preferences'),
        itemBuilder: (context) => const [
          PopupMenuItem(value: 'read', child: Text('Mark all as read')),
          PopupMenuItem(value: 'preferences', child: Text('Preferences')),
        ],
      ),
    ],
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: [
      SlChoices<String>(
        row: true,
        options: {'': 'All', ...widget.categories},
        value: _category,
        onChanged: (v) => setState(() => _category = v),
      ),
      const Gap(),
      PagedView(
        SharedQueries.notifications(_category.isEmpty ? null : _category),
        empty: const SlMessageState(
          title: 'No Notifications Yet',
          message: 'Updates about your work appear here.',
          icon: Icons.notifications_none,
        ),
        itemBuilder: (context, n) => SlTile(
          title: n.text('title'),
          subtitle: '${n.text('body')}\n${SlFormat.dateTime(n['created_at'])}',
          icon: notificationIcon(n['category']),
          trailing: n['read_at'] == null
              ? const SlGlyph(Icons.circle, size: 10, color: SlColors.primary, semanticLabel: 'Unread')
              : null,
          onTap: () => context.push('/notifications/${n['id']}'),
        ),
      ),
    ],
  );
}

/// Opening a notification marks it as read.
class NotificationDetailsPage extends ConsumerWidget {
  const NotificationDetailsPage(this.notificationId, {super.key, required this.orderRoute});

  final String notificationId;

  /// Where this app shows the order or task a notification is about.
  final String Function(JsonMap data) orderRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Notification Details',
    actions: [
      IconButton(
        tooltip: 'Delete notification',
        onPressed: () async {
          final (ok, _) = await perform(context, ref, SharedCommands.deleteNotification(notificationId));
          if (ok && context.mounted) context.leave();
        },
        icon: const SlGlyph(Icons.delete_outline),
      ),
    ],
    children: [
      QueryView(
        SharedQueries.notification(notificationId),
        builder: (context, data) {
          final n = asMap(data);
          final payload = n.child('data');
          final target = payload['order_id'] != null || payload['task_id'] != null ? orderRoute(payload) : '';
          final ticket = payload['ticket_id'];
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
              if (target.isNotEmpty)
                FilledButton(onPressed: () => context.push(target), child: const Text('View Details')),
              if (ticket != null)
                FilledButton(onPressed: () => context.push('/help/tickets/$ticket'), child: const Text('View Ticket')),
            ],
          );
        },
      ),
    ],
  );
}

class NotificationPreferencesPage extends ConsumerWidget {
  const NotificationPreferencesPage({super.key, required this.categories});

  final Map<String, String> categories;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Notification Preferences',
    children: [
      QueryView(
        SharedQueries.profile(),
        skeletonRows: 1,
        builder: (context, data) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const SlGlyph(Icons.notifications_none),
          title: const Text('Push Notifications'),
          subtitle: const Text('Receive instant updates on your device'),
          value: asMap(data).flag('push_enabled'),
          onChanged: (v) => perform(context, ref, SharedCommands.updateProfile({'push_enabled': v})),
        ),
      ),
      const Divider(),
      QueryView(
        SharedQueries.notificationPreferences(),
        builder: (context, data) {
          final preferences = asMap(data).child('preferences');
          final mandatory = asMap(data).strings('mandatory');
          return Column(
            children: [
              for (final MapEntry(key: category, value: label) in categories.entries)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: SlGlyph(notificationIcon(category)),
                  title: Text(label),
                  subtitle: mandatory.contains(category) ? const Text('Always on') : null,
                  value: preferences[category] != false,
                  onChanged: mandatory.contains(category)
                      ? null
                      : (v) => perform(context, ref, SharedCommands.saveNotificationPreferences({category: v})),
                ),
            ],
          );
        },
      ),
    ],
  );
}
