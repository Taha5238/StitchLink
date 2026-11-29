/// Bottom navigation, dashboard and new request alerts (21, 61–64, 82, 87, 88).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/gate.dart';
import '../../app/location.dart';
import '../../domain/rider_api.dart';
import '../tasks/task_pages.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell(this.shell, {super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  /// Requests already announced, so each one alerts once.
  final _seen = <Object?>{};
  bool _alerting = false;

  /// 62 and 63: a new request is shown where the rider is.
  Future<void> _alert(List<JsonMap> requests) async {
    final fresh = requests.where((t) => !_seen.contains(t['id'])).toList();
    _seen.addAll(requests.map((t) => t['id']));
    if (fresh.isEmpty || _alerting || !mounted) return;
    _alerting = true;
    final task = fresh.first;
    final open = await showSlSheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SlGlyph(
            task['kind'] == 'pickup' ? Icons.inventory_2_outlined : Icons.local_shipping_outlined,
            size: 56,
            color: SlColors.primary,
          ),
          Text(
            'New ${kindName(task)} Request',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const Gap(),
          TaskTile(task, onTap: () => Navigator.pop(context, true)),
          const Gap(),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('View Request')),
          const Gap(SlSpace.xs),
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
        ],
      ),
    );
    _alerting = false;
    if (open == true && mounted) unawaited(context.push('/tasks/${task['id']}'));
  }

  @override
  Widget build(BuildContext context) {
    // Keeps live updates flowing while the main app is on screen.
    ref.watch(realtimeProvider);
    ref.listen(queryProvider(Queries.tasks('requests')), (_, next) {
      if (next.hasValue) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _alert(asRows(next.value)));
      }
    });
    ref.listen(riderProvider, (_, next) {
      final online = next.value?['is_online'] == true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(locationProvider.notifier).share(online);
      });
    });
    final shell = widget.shell;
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
            NavigationDestination(icon: SlGlyph(Icons.inventory_2_outlined), label: 'Orders'),
            NavigationDestination(icon: SlGlyph(Icons.account_balance_wallet_outlined), label: 'Earnings'),
            NavigationDestination(icon: SlGlyph(Icons.event_outlined), label: 'Schedule'),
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

/// 52 and 82: turning availability off is confirmed.
Future<void> setOnline(BuildContext context, WidgetRef ref, bool online) async {
  if (!online) {
    final yes = await confirmSheet(
      context,
      title: 'Go Offline?',
      message: 'You will stop receiving pickup and delivery requests.',
      action: 'Go Offline',
      cancel: 'Stay Online',
      icon: Icons.power_settings_new,
    );
    if (!yes || !context.mounted) return;
  } else {
    // 87: a position is needed to be offered nearby trips.
    final position = await ref.read(locationProvider.notifier).current();
    if (!context.mounted) return;
    if (position == null) {
      final proceed = await confirmSheet(
        context,
        title: 'Location Needed',
        message:
            '${ref.read(locationProvider).problem ?? 'Your location is unavailable.'} '
            'Without it you may not be offered nearby trips.',
        action: 'Go Online Anyway',
        icon: Icons.location_off_outlined,
      );
      if (!proceed || !context.mounted) return;
    }
  }
  await perform(context, ref, Commands.setOnline(online), success: online ? 'You are online' : 'You are offline');
}

/// The rider's online switch, shown on the dashboards.
class OnlineCard extends ConsumerWidget {
  const OnlineCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(riderProvider).value?['is_online'] == true;
    return Card(
      child: SwitchListTile(
        title: Text(online ? 'You are Online' : 'You are Offline'),
        subtitle: Text(online ? 'Accepting pickup and delivery orders' : 'Go online to receive requests'),
        secondary: SlGlyph(Icons.circle, size: 14, color: online ? SlColors.success : SlColors.muted),
        value: online,
        onChanged: (v) => setOnline(context, ref, v),
      ),
    );
  }
}

/// 88.
class LocationWarning extends ConsumerWidget {
  const LocationWarning({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem = ref.watch(locationProvider).problem;
    if (problem == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: SlSpace.xs),
      child: SlTile(
        title: 'GPS Problem',
        subtitle: '$problem Tap to try again.',
        icon: Icons.gps_off,
        destructive: true,
        onTap: () => ref.read(locationProvider.notifier).current(),
      ),
    );
  }
}

/// 21.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(riderProvider).value ?? const <String, dynamic>{};
    final name = rider.text('user.full_name', '');
    final requests = ref.watch(queryProvider(Queries.tasks('requests')));
    final waiting = requests.hasValue ? asRows(requests.value).length : 0;
    final hour = DateTime.now().hour;
    return SlPage(
      titleWidget: const SlLogo(height: 24),
      leading: IconButton(tooltip: 'Menu', onPressed: () => context.go('/profile'), icon: const SlGlyph(Icons.menu)),
      actions: notificationActions(context, ref),
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        Row(
          children: [
            PersonAvatar(name),
            const Gap(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hour < 12
                        ? 'Good Morning!'
                        : hour < 17
                        ? 'Good Afternoon!'
                        : 'Good Evening!',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(name, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            ),
          ],
        ),
        const Gap(),
        const OnlineCard(),
        const Gap(SlSpace.xs),
        const LocationWarning(),
        QueryView(
          Queries.summary(),
          skeletonRows: 1,
          builder: (context, data) {
            final s = asMap(data);
            return SlGrid(
              minWidth: 90,
              spacing: SlSpace.xs,
              children: [
                Metric("Today's Tasks", '${s['total']}', stacked: true, onTap: () => context.go('/tasks')),
                Metric('Pickups', '${s['pickups']}', stacked: true, onTap: () => context.go('/tasks')),
                Metric('Deliveries', '${s['deliveries']}', stacked: true, onTap: () => context.go('/tasks')),
              ],
            );
          },
        ),
        const Gap(SlSpace.xs),
        QueryView(
          Queries.availability(),
          skeletonRows: 1,
          builder: (context, data) => HeadlineCard(
            label: "Today's Earnings",
            value: money(asMap(data)['earnings_today']),
            icon: Icons.payments_outlined,
            onTap: () => context.go('/earnings'),
          ),
        ),
        const SectionTitle('Quick Actions'),
        SlGrid(
          minWidth: 130,
          spacing: SlSpace.xs,
          children: [
            for (final (label, icon, route, badge) in [
              ('New Requests', Icons.inventory_2_outlined, '/requests', waiting),
              ('Active Orders', Icons.route_outlined, '/tasks', 0),
              ('Earnings', Icons.payments_outlined, '/earnings', 0),
              ('Schedule', Icons.event_outlined, '/schedule', 0),
            ])
              Card(
                child: ListTile(
                  leading: Badge(isLabelVisible: badge > 0, label: Text('$badge'), child: SlGlyph(icon)),
                  title: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => context.push(route),
                ),
              ),
          ],
        ),
        SectionTitle('Current Tasks', action: 'See All', onAction: () => context.go('/tasks')),
        QueryView(
          Queries.tasks('active'),
          skeletonRows: 2,
          builder: (context, data) {
            final tasks = asRows(data).take(3);
            if (tasks.isEmpty) return const Text('No active tasks right now.');
            return SlTiles([for (final t in tasks) TaskTile(t)]);
          },
        ),
      ],
    );
  }
}
