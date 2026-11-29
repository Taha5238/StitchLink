/// Bottom navigation, dashboard and profile tab (21, 88).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/gate.dart';
import '../../domain/tailor_api.dart';
import '../orders/order_pages.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell(this.shell, {super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps live updates flowing while the main app is on screen.
    ref.watch(realtimeProvider);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (shell.currentIndex != 0) return shell.goBranch(0);
        await confirmExit(context);
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: SlGlyph(Icons.home_outlined), selectedIcon: SlGlyph(Icons.home), label: 'Home'),
            NavigationDestination(icon: SlGlyph(Icons.receipt_long_outlined), label: 'Orders'),
            NavigationDestination(icon: SlGlyph(Icons.content_cut), label: 'Production'),
            NavigationDestination(icon: SlGlyph(Icons.account_balance_wallet_outlined), label: 'Earnings'),
            NavigationDestination(
              icon: SlGlyph(Icons.person_outline),
              selectedIcon: SlGlyph(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

String greeting(DateTime now) => now.hour < 12
    ? 'Good Morning!'
    : now.hour < 17
    ? 'Good Afternoon!'
    : 'Good Evening!';

/// The photo, greeting and verification mark at the top of the dashboards.
class WelcomeHeader extends ConsumerWidget {
  const WelcomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tailor = ref.watch(tailorProvider).value ?? const <String, dynamic>{};
    final avatar = tailor.at('user.avatar_file_id') as String?;
    final name = tailor.text('user.full_name', '');
    return Row(
      children: [
        avatar != null ? StoredImage(avatar, height: 56, radius: 28, placeholder: Icons.person) : PersonAvatar(name),
        const Gap(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting(DateTime.now()), style: Theme.of(context).textTheme.bodySmall),
              Text(name, style: Theme.of(context).textTheme.titleMedium),
              if (tailor['verification_status'] == 'approved') const SlStatusBadge('verified', label: 'Verified'),
            ],
          ),
        ),
      ],
    );
  }
}

List<Widget> notificationActions(BuildContext context, WidgetRef ref) {
  final counts = ref.watch(queryProvider(SharedQueries.notificationCounts()));
  final unread = counts.hasValue ? asMap(counts.value).number('unread') : 0;
  return [
    IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const SlGlyph(Icons.notifications_none)),
    ),
  ];
}

/// 21.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    titleWidget: const SlLogo(height: 24),
    leading: IconButton(tooltip: 'Menu', onPressed: () => context.go('/profile'), icon: const SlGlyph(Icons.menu)),
    actions: notificationActions(context, ref),
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: [
      const WelcomeHeader(),
      const Gap(),
      QueryView(
        Queries.dashboard(),
        builder: (context, data) {
          final d = asMap(data);
          final requests = d.number('new_requests').toInt();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlGrid(
                minWidth: 140,
                spacing: SlSpace.xs,
                children: [
                  Metric(
                    'Active Orders',
                    '${d['active_orders']}',
                    icon: Icons.shopping_bag_outlined,
                    onTap: () => context.go('/orders'),
                  ),
                  Metric(
                    'New Requests',
                    '$requests',
                    icon: Icons.mark_email_unread_outlined,
                    onTap: () => context.push('/requests'),
                  ),
                  Metric(
                    'Due Today',
                    '${d['due_today']}',
                    icon: Icons.event_outlined,
                    onTap: () => context.go('/production'),
                  ),
                  Metric(
                    'Total Earnings',
                    money(d.at('earnings.all_time')),
                    icon: Icons.payments_outlined,
                    onTap: () => context.go('/earnings'),
                  ),
                ],
              ),
              const Gap(),
              if (requests > 0)
                SlBanner(
                  art: SlArtwork.sewingMachine,
                  artFirst: true,
                  title: 'New Order Requests',
                  subtitle: '$requests ${requests == 1 ? 'order is' : 'orders are'} waiting for your response.',
                  action: 'View Requests',
                  onPressed: () => context.push('/requests'),
                ),
            ],
          );
        },
      ),
      const SectionTitle('Quick Actions'),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, icon, route) in const [
            ('My Orders', Icons.assignment_outlined, '/orders'),
            ('Earnings', Icons.payments_outlined, '/earnings'),
            ('Availability', Icons.event_available_outlined, '/workshop/calendar'),
            ('Messages', Icons.chat_bubble_outline, '/chats'),
          ])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Card(
                  child: InkWell(
                    onTap: () => context.push(route),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: SlSpace.sm, horizontal: 2),
                      child: Column(
                        children: [
                          SlGlyph(icon, color: Theme.of(context).colorScheme.primary),
                          const Gap(SlSpace.xxs),
                          // Shrinks instead of cutting a word on narrow phones.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      SectionTitle('Active Orders', action: 'See All', onAction: () => context.go('/orders')),
      QueryView(
        Queries.orders('active'),
        skeletonRows: 2,
        builder: (context, data) {
          final orders = asRows(data).take(3);
          if (orders.isEmpty) return const Text('No active orders right now.');
          return SlTiles([for (final o in orders) OrderTile(o)]);
        },
      ),
    ],
  );
}

class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    titleWidget: const SlLogo(height: 24),
    children: [
      const WelcomeHeader(),
      const Gap(),
      SlTiles([
        for (final (title, icon, route) in const [
          ('Profile & Account', Icons.person_outline, '/settings/profile'),
          ('Workshop', Icons.storefront_outlined, '/workshop'),
          ('Measurements', Icons.straighten, '/measurements'),
          ('Messages', Icons.chat_bubble_outline, '/chats'),
          ('Ratings & Reviews', Icons.star_outline, '/ratings'),
          ('Business Analytics', Icons.insights_outlined, '/analytics'),
          ('Portfolio', Icons.photo_library_outlined, '/portfolio'),
          ('Help & Support', Icons.help_outline, '/help'),
          ('App Settings', Icons.settings_outlined, '/settings'),
        ])
          SlTile(title: title, icon: icon, onTap: () => context.push(route)),
      ]),
    ],
  );
}
