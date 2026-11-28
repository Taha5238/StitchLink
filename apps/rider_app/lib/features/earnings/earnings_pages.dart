/// Rider earnings, trip payments and performance (41, 46, 49, 50, 91). Reports, transactions and
/// payouts come from `stitchlink_features`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/rider_api.dart';
import '../home/home_pages.dart';

/// 41.
class EarningsPage extends ConsumerWidget {
  const EarningsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Earnings Dashboard',
    actions: notificationActions(context, ref),
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: [
      const EarningsOverview(),
      const Gap(),
      SlTiles([
        SlTile(title: 'Performance & Ratings', icon: Icons.star_outline, onTap: () => context.push('/performance')),
        SlTile(title: 'Earnings Summary', icon: Icons.summarize_outlined, onTap: () => context.push('/summary')),
      ]),
    ],
  );
}

/// 46.
class TaskEarningPage extends ConsumerWidget {
  const TaskEarningPage(this.taskId, {super.key});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = Queries.taskEarning(taskId);
    return SlPage(
      title: 'Payment Details',
      children: [
        switch (ref.watch(queryProvider(query))) {
          // Nothing is paid until the trip is completed.
          AsyncValue(error: ApiException(status: 404)) => const SlMessageState(
            title: 'No Earnings Yet',
            message: 'You are paid when the trip is completed.',
            icon: Icons.hourglass_empty,
          ),
          AsyncValue(:final error?) => errorState(error, () => ref.invalidate(queryProvider(query))),
          AsyncValue(hasValue: false) => const SlSkeleton(),
          AsyncValue(:final value) => _Payment(asMap(value)),
        },
      ],
    );
  }
}

class _Payment extends StatelessWidget {
  const _Payment(this.e);

  final JsonMap e;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SlTile(title: 'Order #${e['order_code']}', icon: Icons.inventory_2_outlined),
      const Gap(),
      SlSection(
        child: Column(
          children: [
            SlInfoRow('Base Fee', money(e['base_fee'])),
            SlInfoRow(
              'Distance Bonus${e['distance_km'] == null ? '' : ' (${e['distance_km']} km)'}',
              money(e['distance_bonus']),
            ),
            SlInfoRow('Incentive Bonus', money(e['incentive'])),
            const Divider(),
            SlInfoRow('Total Earnings', money(e['total']), emphasise: true),
            if (e['completed_at'] != null) SlInfoRow('Completed On', SlFormat.dateTime(e['completed_at'])),
            SlInfoRow('Destination', e.text('destination_address')),
          ],
        ),
      ),
    ],
  );
}

/// 49.
class PerformancePage extends StatelessWidget {
  const PerformancePage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Performance & Ratings',
    children: [
      QueryView(
        Queries.performance(),
        builder: (context, data) {
          final p = asMap(data);
          final rated = p.number('rating_count') > 0;
          Widget bar(String label, num value, String text) => Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.sm),
            child: Column(
              children: [
                SlInfoRow(label, text),
                LinearProgressIndicator(value: value.clamp(0, 1).toDouble(), semanticsLabel: label),
              ],
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlSection(
                child: Column(
                  children: [
                    Text(
                      rated ? '${p['rating']} / 5.0' : 'Not rated yet',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text('Your Rider Rating (${p['rating_count']})'),
                  ],
                ),
              ),
              const Gap(),
              SlGrid(
                minWidth: 90,
                spacing: SlSpace.xs,
                children: [
                  Metric('Total Orders', '${p['completed_tasks']}'),
                  Metric('On-Time', '${p['on_time_percent']}%'),
                  Metric('Avg. Distance', '${p['average_distance_km']} km'),
                ],
              ),
              const SectionTitle('Performance Overview'),
              bar('On-Time Delivery', p.number('on_time_percent') / 100, '${p['on_time_percent']}%'),
              bar('Order Completion', p.number('completion_percent') / 100, '${p['completion_percent']}%'),
              bar('Customer Rating', p.number('rating') / 5, rated ? '${p['rating']}/5' : '—'),
            ],
          );
        },
      ),
      const SectionTitle('Customer Ratings'),
      QueryView(
        Queries.reviewSummary(),
        skeletonRows: 1,
        builder: (context, data) {
          final summary = asMap(data);
          final count = summary.number('count');
          if (count == 0) return const Text('No reviews yet.');
          final distribution = summary.child('distribution');
          return SlSection(
            child: Column(
              children: [
                for (var stars = 5; stars >= 1; stars--) SlInfoRow('$stars ★', '${distribution['$stars'] ?? 0}'),
                const Divider(),
                SlInfoRow('Satisfied customers', '${summary['satisfaction_percent']}%', emphasise: true),
              ],
            ),
          );
        },
      ),
    ],
  );
}

/// 50: this month at a glance, shareable as text.
class SummaryPage extends ConsumerWidget {
  const SummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (start, end) = periodRange('monthly', DateTime.now());
    final query = WalletQueries.report(start, end);
    final value = ref.watch(queryProvider(query));
    final r = value.hasValue ? asMap(value.value) : null;
    final trips = r == null ? 0 : (r.number('pickups') + r.number('deliveries')).toInt();
    return SlPage(
      title: 'Earnings Summary',
      bottom: r == null
          ? null
          : FilledButton.icon(
              onPressed: () => useDevice(
                context,
                () => ref
                    .read(deviceProvider)
                    .shareText(
                      'StitchLink earnings ${SlFormat.date(r['start'])} – ${SlFormat.date(r['end'])}\n'
                      'Pickups: ${r['pickups']}\nDeliveries: ${r['deliveries']}\nTotal: ${money(r['net'])}',
                    ),
              ),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Share Summary'),
            ),
      children: [
        if (r == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else ...[
          const Icon(Icons.savings_outlined, size: 72, color: SlColors.primary),
          Text(money(r['net']), style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
          const Text('Total Earnings This Month', textAlign: TextAlign.center),
          const Gap(),
          SlSection(
            child: Column(
              children: [
                SlInfoRow('Total Trips', '$trips'),
                SlInfoRow('Pickups', '${r['pickups']}'),
                SlInfoRow('Deliveries', '${r['deliveries']}'),
                SlInfoRow('Incentives', money(r['incentives'])),
                if (trips > 0)
                  SlInfoRow('Average per Trip', money((r.number('task_earnings') / trips).toStringAsFixed(2))),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
