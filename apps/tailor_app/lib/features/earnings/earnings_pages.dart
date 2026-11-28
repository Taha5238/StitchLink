/// Tailor earnings (61, 66, 67). Reports and payouts come from `stitchlink_features`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/tailor_api.dart';
import '../home/home_pages.dart';

/// 61.
class EarningsPage extends ConsumerWidget {
  const EarningsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    titleWidget: const SlLogo(height: 24),
    actions: notificationActions(context, ref),
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: const [WelcomeHeader(), Gap(), EarningsOverview()],
  );
}

/// 66 and 67.
class OrderEarningPage extends ConsumerWidget {
  const OrderEarningPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Order Payment Details',
    bottom: FilledButton(onPressed: () => context.push('/orders/$orderId'), child: const Text('View Order Details')),
    children: [
      switch (ref.watch(queryProvider(Queries.orderEarning(orderId)))) {
        // The server has nothing to show until the order is completed.
        AsyncValue(error: ApiException(status: 404)) => const SlMessageState(
          title: 'No Earnings Yet',
          message: 'Earnings are credited when the customer confirms the completed order.',
          icon: Icons.hourglass_empty,
        ),
        AsyncValue(:final error?) => errorState(
          error,
          () => ref.invalidate(queryProvider(Queries.orderEarning(orderId))),
        ),
        AsyncValue(hasValue: false) => const SlSkeleton(),
        AsyncValue(:final value) => _Breakdown(asMap(value)),
      },
    ],
  );
}

class _Breakdown extends StatelessWidget {
  const _Breakdown(this.e);

  final JsonMap e;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SlTile(
        title: '#${e['order_code']}',
        subtitle: e['completed_at'] == null
            ? 'Earnings are credited when the order completes.'
            : 'Completed on ${SlFormat.dateTime(e['completed_at'])}',
        icon: Icons.receipt_long_outlined,
      ),
      const SectionTitle('Payment Breakdown'),
      SlSection(
        child: Column(
          children: [
            SlInfoRow('Order Amount', money(e['order_amount'])),
            SlInfoRow('Platform Commission', '- ${money(e['commission'])}'),
            SlInfoRow('Other Deductions', '- ${money(e['other_deductions'])}'),
            const Divider(),
            SlInfoRow('Net Earnings', money(e['net']), emphasise: true),
          ],
        ),
      ),
      const Gap(),
      const SlTile(
        title: 'Platform Commission',
        subtitle:
            'A commission is deducted from each completed order to maintain the platform, payment security '
            'and customer support.',
        icon: Icons.info_outline,
      ),
    ],
  );
}
