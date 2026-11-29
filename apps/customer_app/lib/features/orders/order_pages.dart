/// My orders and order management (56–58, 85–93).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../booking/booking_pages.dart';
import '../states/states.dart';

/// 85.
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String _group = '';
  String _type = '';

  @override
  Widget build(BuildContext context) => Consumer(
    builder: (context, ref, _) => SlPage(
      titleWidget: const SlLogo(height: 24),
      actions: [
        IconButton(
          tooltip: 'Messages',
          onPressed: () => context.push('/chats'),
          icon: const SlGlyph(Icons.chat_bubble_outline),
        ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.push('/notifications'),
          icon: const SlGlyph(Icons.notifications_none),
        ),
      ],
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        Text('My Orders', style: Theme.of(context).textTheme.headlineSmall),
        Text(
          'Track and manage all your stitching and alteration orders.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const Gap(),
        SlChoices<String>(
          row: true,
          options: const {'': 'All', 'stitching': 'Stitching', 'alteration': 'Alteration'},
          value: _type,
          onChanged: (v) => setState(() => _type = v),
        ),
        const Gap(SlSpace.xs),
        SlChoices<String>(
          row: true,
          options: const {'': 'Any Status', 'active': 'Active', 'completed': 'Completed', 'cancelled': 'Cancelled'},
          value: _group,
          onChanged: (v) => setState(() => _group = v),
        ),
        const Gap(),
        PagedView(
          Queries.orders(_group.isEmpty ? null : _group).withParams({if (_type.isNotEmpty) 'order_type': _type}),
          empty: SlMessageState(
            title: 'No Orders Yet',
            message: 'Your stitching and alteration orders will appear here.',
            icon: Icons.receipt_long_outlined,
            actionLabel: 'Start Stitching',
            onAction: () => context.push('/book/stitching'),
          ),
          itemBuilder: (context, row) => OrderCard(row),
        ),
      ],
    ),
  );
}

/// Loads one order and builds the page around it, with live updates.
class OrderScaffold extends ConsumerWidget {
  const OrderScaffold(this.orderId, {super.key, required this.title, required this.builder, this.bottom});

  final String orderId;
  final String title;
  final List<Widget> Function(BuildContext context, WidgetRef ref, JsonMap order) builder;
  final Widget? Function(BuildContext context, WidgetRef ref, JsonMap order)? bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = Queries.order(orderId);
    final value = ref.watch(queryProvider(query));
    final order = value.hasValue ? asMap(value.value) : null;
    return WatchOrder(
      orderId,
      child: SlPage(
        title: title,
        bottom: order == null ? null : bottom?.call(context, ref, order),
        onRefresh: () async => ref.invalidate(queryProvider(query)),
        children: order == null
            ? [
                value.hasError
                    ? errorState(value.error!, () => ref.invalidate(queryProvider(query)))
                    : const SlSkeleton(),
              ]
            : builder(context, ref, order),
      ),
    );
  }
}

/// The order card shown at the top of order related screens.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard(this.order, {super.key});

  final JsonMap order;

  @override
  Widget build(BuildContext context) => SlTile(
    leading: StoredImage(order['image_file_id'] as String?, height: 56),
    title: 'Order #${order.text('code')}',
    subtitle: '${order.text('title')}\n${money(order['total'])}',
    trailing: StatusBadge(order['status']),
  );
}

const _phases = [
  ('Placed', {'placed', 'awaiting_acceptance'}),
  ('Assigned', {'assigned', 'at_workshop'}),
  ('In Progress', {'in_production', 'quality_check'}),
  ('Ready', {'ready', 'out_for_delivery'}),
  ('Delivered', {'delivered', 'completed'}),
];

/// 56 and 86.
class OrderDetailsPage extends StatelessWidget {
  const OrderDetailsPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Order Details',
    bottom: (context, ref, order) => Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => context.push('/orders/$orderId/support'),
            icon: const SlGlyph(Icons.headset_mic_outlined),
            label: const Text('Need Help?'),
          ),
        ),
        const Gap(),
        Expanded(
          child: FilledButton(
            onPressed: () => context.push('/orders/$orderId/tracking'),
            child: const Text('Track Order'),
          ),
        ),
      ],
    ),
    builder: (context, ref, order) {
      final status = '${order['status']}';
      final phase = _phases.indexWhere((p) => p.$2.contains(status));
      final items = order.rows('items');
      final delivered = status == 'delivered';
      final fittable = const {'in_production', 'quality_check', 'ready', 'delivered'}.contains(status);
      final unpaid =
          const {'unpaid', 'pending', 'failed'}.contains(order['payment_status']) &&
          status != 'cancelled' &&
          order['payment_method'] != 'cash_on_delivery';
      final otp = order['delivery_otp'];
      final qr = order['pickup_qr_code'];
      return [
        Row(
          children: [
            Expanded(child: Text('#${order.text('code')}', style: Theme.of(context).textTheme.titleLarge)),
            StatusBadge(status),
          ],
        ),
        const Gap(),
        if (status != 'cancelled') SlSteps([for (final p in _phases) p.$1], current: phase < 0 ? 0 : phase),
        if (order.flag('cancellation_pending'))
          const SlTile(
            title: 'Cancellation under review',
            subtitle: 'We will notify you once it is decided.',
            icon: Icons.hourglass_top,
          ),
        for (final item in items) ...[
          SlTile(
            leading: StoredImage(order['image_file_id'] as String?, height: 56),
            title: '${item.text('title')}${item.number('quantity') > 1 ? ' × ${item['quantity']}' : ''}',
            subtitle: [
              ...item.rows('options').map((o) => o['name']),
              if (item['fabric_name'] != null) item['fabric_name'],
              if (item['fabric_color'] != null) item['fabric_color'],
            ].join(', '),
            trailing: Text(money(item['line_total'])),
          ),
          if (item['measurement'] != null)
            SlInfoRow(
              'Measurements',
              '${item.text('measurement.profile_name')} (v${item.text('measurement.version_number')})',
            ),
          if (item['design_notes'] != null) SlInfoRow('Notes', item.text('design_notes')),
          const Gap(SlSpace.xs),
        ],
        SlSection(
          child: Column(
            children: [
              SlInfoRow('Order Type', order['order_type'] == 'stitching' ? 'New Stitching' : 'Alteration'),
              SlInfoRow('Tailor', order.text('workshop_name', 'Assigning...')),
              if (order['pickup_date'] != null)
                SlInfoRow(
                  'Pickup',
                  '${SlFormat.date(order['pickup_date'])} '
                      '${slotText(order['pickup_slot_start'], order['pickup_slot_end'])}',
                ),
              SlInfoRow('Deadline', SlFormat.date(order['due_date']), emphasise: true),
              SlInfoRow(
                'Payment',
                '${paymentName('${order['payment_method']}')} • '
                    '${SlFormat.title(order['payment_status'])}',
              ),
              if (order['instructions'] != null) SlInfoRow('Instructions', order.text('instructions')),
            ],
          ),
        ),
        const Gap(),
        if (qr != null)
          SlTile(title: 'Pickup code: $qr', subtitle: 'Show this to the rider at pickup.', icon: Icons.qr_code_2),
        if (otp != null)
          SlTile(
            title: 'Delivery OTP: $otp',
            subtitle: 'Share it with the rider only after you receive your order.',
            icon: Icons.password,
          ),
        const Gap(),
        if (unpaid) ...[
          FilledButton.icon(
            onPressed: () => startPayment(context, ref, orderId, '${order['payment_method']}'),
            icon: const SlGlyph(Icons.payment),
            label: Text('Pay ${money(order['total'])}'),
          ),
          const Gap(),
        ],
        _Clarifications(orderId),
        SlTiles([
          if (order['workshop_id'] == null && status != 'cancelled')
            SlTile(
              title: 'Tailor Assignment',
              icon: Icons.person_search_outlined,
              onTap: () => context.push('/orders/$orderId/assignment'),
            ),
          if (order['workshop_id'] != null)
            SlTile(
              title: 'Tailor Information',
              icon: Icons.storefront_outlined,
              onTap: () => context.push('/orders/$orderId/tailor/${order['workshop_id']}'),
            ),
          SlTile(title: 'Order Timeline', icon: Icons.timeline, onTap: () => context.push('/orders/$orderId/timeline')),
          SlTile(
            title: 'Pickup & Delivery',
            icon: Icons.local_shipping_outlined,
            onTap: () => context.push('/orders/$orderId/delivery'),
          ),
          if (fittable)
            SlTile(
              title: 'Fitting Appointment',
              icon: Icons.accessibility_new,
              onTap: () => context.push('/orders/$orderId/fittings'),
            ),
          if (fittable || status == 'completed')
            SlTile(
              title: 'Revisions',
              icon: Icons.published_with_changes,
              onTap: () => context.push('/orders/$orderId/revisions'),
            ),
          SlTile(
            title: 'Receipt',
            icon: Icons.receipt_long_outlined,
            onTap: () => context.push('/orders/$orderId/receipt'),
          ),
          if (delivered)
            SlTile(
              title: 'Confirm Delivery',
              icon: Icons.task_alt,
              onTap: () => context.push('/orders/$orderId/confirm-delivery'),
            ),
          if (delivered || status == 'completed')
            SlTile(
              title: 'Rate Your Experience',
              icon: Icons.star_outline,
              onTap: () => context.push('/orders/$orderId/review'),
            ),
          if (order.flag('can_cancel') && !order.flag('cancellation_pending'))
            SlTile(
              title: 'Cancel Order',
              icon: Icons.delete_outline,
              destructive: true,
              onTap: () => context.push('/orders/$orderId/cancel'),
            ),
        ]),
      ];
    },
  );
}

/// Questions the tailor has asked about the order.
class _Clarifications extends ConsumerWidget {
  const _Clarifications(this.orderId);

  final String orderId;

  Future<void> _reply(BuildContext context, WidgetRef ref, JsonMap request) async {
    final answer = await textSheet(
      context,
      title: 'Reply to your tailor',
      message: request.text('message'),
      label: 'Your answer',
      action: 'Send Reply',
      minLength: 1,
    );
    if (answer == null || !context.mounted) return;
    await perform(
      context,
      ref,
      Commands.replyClarification(orderId, '${request['id']}', {'response': answer}),
      success: 'Reply sent',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(queryProvider(Queries.clarifications(orderId)));
    final open = value.hasValue
        ? asRows(value.value).where((c) => c['responded_at'] == null).toList()
        : const <JsonMap>[];
    return SlTiles([
      for (final c in open)
        SlTile(
          title: 'Your tailor has a question',
          subtitle: c.text('message'),
          icon: Icons.help_outline,
          onTap: () => _reply(context, ref, c),
        ),
    ]);
  }
}

/// 57 and 58: matching progress, or the assigned tailor.
class AssignmentPage extends StatelessWidget {
  const AssignmentPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Tailor Assignment',
    builder: (context, ref, order) {
      final status = '${order['status']}';
      if (order['accepted_at'] != null) {
        final shop = order.child('workshop');
        return [
          const SlResult(title: 'Tailor Assigned!', message: 'Your order has been assigned to a tailor.'),
          SlTile(
            title: order.text('workshop_name'),
            subtitle: shop.number('rating_count') > 0 ? '★ ${shop['rating']} (${shop['rating_count']} reviews)' : null,
            icon: Icons.storefront,
            onTap: () => context.push('/orders/$orderId/tailor/${order['workshop_id']}'),
          ),
          const Gap(),
          SlInfoRow('Order ID', order.text('code')),
          SlInfoRow('Deadline', SlFormat.date(order['due_date'])),
          SlInfoRow('Total Amount', money(order['total']), emphasise: true),
          const Gap(),
          FilledButton(onPressed: () => context.leave(), child: const Text('View Order Details')),
        ];
      }
      final waiting = status == 'awaiting_acceptance';
      return [
        const SlGlyph(Icons.hourglass_top, size: 80, color: SlColors.primary),
        const Gap(),
        Text('Assigning a Tailor', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
        const Gap(SlSpace.xs),
        const Text(
          'We are finding the best tailor for your order based on workload, location, and specialization.',
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.lg),
        SlTimeline([
          ('Order Received', null, true),
          ('Matching with Tailors', null, waiting),
          ('Awaiting Acceptance', null, false),
          ('Tailor Assignment', null, false),
        ]),
        const SlTile(
          title: "This usually takes a few minutes. We'll notify you once a tailor is assigned.",
          icon: Icons.lightbulb_outline,
        ),
      ];
    },
  );
}

const _events = {
  'placed': 'Order Placed',
  'awaiting_acceptance': 'Waiting for the Tailor',
  'assigned': 'Tailor Assigned',
  'at_workshop': 'At the Workshop',
  'in_production': 'In Progress',
  'quality_check': 'Quality Check',
  'ready': 'Ready',
  'out_for_delivery': 'Out for Delivery',
  'delivered': 'Delivered',
  'completed': 'Completed',
  'cancelled': 'Cancelled',
};

/// 87.
class TimelinePage extends StatelessWidget {
  const TimelinePage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Order Timeline',
    builder: (context, ref, order) => [
      QueryView(
        Queries.timeline(orderId),
        builder: (context, data) {
          final done = [
            for (final e in asRows(data))
              (
                SlFormat.title(e['event']),
                [SlFormat.dateTime(e['created_at']), if (e['note'] != null) '${e['note']}'].join('\n'),
                true,
              ),
          ];
          // What is still ahead.
          final keys = _events.keys.toList()..remove('cancelled');
          final at = keys.indexOf('${order['status']}');
          final ahead = at < 0 ? const <String>[] : keys.sublist(at + 1);
          return SlTimeline([...done, for (final status in ahead) (_events[status]!, null, false)]);
        },
      ),
    ],
  );
}

const _cancelReasons = [
  'Change in plan',
  'Need to modify the design',
  'Found a better option',
  'Price is too high',
  'Other',
];

/// 89 and 90.
class CancelOrderPage extends ConsumerStatefulWidget {
  const CancelOrderPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<CancelOrderPage> createState() => _CancelOrderPageState();
}

class _CancelOrderPageState extends ConsumerState<CancelOrderPage> {
  final _details = TextEditingController();
  String _reason = _cancelReasons.first;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit(JsonMap order) async {
    final yes = await confirmSheet(
      context,
      title: 'Confirm Cancellation?',
      message: 'Cancel order #${order['code']} (${money(order['total'])})? This action cannot be undone.',
      action: 'Yes, Cancel Order',
      cancel: 'Keep Order',
      icon: Icons.remove_shopping_cart_outlined,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final details = _details.text.trim();
    final (ok, data) = await perform(
      context,
      ref,
      Commands.cancelOrder(widget.orderId, _reason, details.isEmpty ? null : details),
    );
    if (!ok || !mounted) return;
    final pending = asMap(data)['status'] == 'pending';
    showMessage(context, pending ? 'Cancellation requested. We will review it.' : 'Your order was cancelled.');
    context.leave();
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    widget.orderId,
    title: 'Cancel Order Request',
    bottom: (context, ref, order) => SlSubmitButton(
      'Request Cancellation',
      busy: ref.watch(actionProvider),
      onPressed: order.flag('can_cancel') ? () => _submit(order) : null,
    ),
    builder: (context, ref, order) => [
      OrderSummaryCard(order),
      const SectionTitle('Why do you want to cancel?'),
      RadioGroup<String>(
        groupValue: _reason,
        onChanged: (v) => setState(() => _reason = v!),
        child: Column(
          children: [
            for (final reason in _cancelReasons)
              RadioListTile<String>(contentPadding: EdgeInsets.zero, value: reason, title: Text(reason)),
          ],
        ),
      ),
      TextField(
        controller: _details,
        minLines: 3,
        maxLines: 5,
        maxLength: 300,
        decoration: const InputDecoration(labelText: 'Add more details (optional)'),
      ),
    ],
  );
}

/// 91.
class ReportIssuePage extends StatelessWidget {
  const ReportIssuePage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Report Order Issue',
    builder: (context, ref, order) => [
      const Text('Facing a problem with your order? Tell us what happened.', textAlign: TextAlign.center),
      const Gap(),
      OrderSummaryCard(order),
      const Gap(),
      QueryView(
        Queries.issues(orderId),
        skeletonRows: 1,
        builder: (context, data) => SlTiles([
          for (final issue in asRows(data))
            SlTile(
              title: SlFormat.title(issue['issue_type']),
              subtitle: issue['resolution'] == null ? issue.text('description') : 'Resolved: ${issue['resolution']}',
              trailing: StatusBadge(issue['status']),
            ),
        ]),
      ),
      IssueForm(orderId, onDone: () => context.leave()),
    ],
  );
}

/// 92.
class ReceiptPage extends StatelessWidget {
  const ReceiptPage(this.orderId, {super.key});

  final String orderId;

  Future<void> _download(BuildContext context, WidgetRef ref, JsonMap order) async {
    try {
      final bytes = await ref.read(dataRepositoryProvider).download(Queries.receipt(orderId));
      await ref.read(deviceProvider).shareFile(bytes, 'StitchLink-${order['code']}.pdf', 'application/pdf');
    } catch (_) {
      if (context.mounted) showMessage(context, 'The receipt could not be saved.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Order Receipt',
    bottom: (context, ref, order) => Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _download(context, ref, order),
            icon: const SlGlyph(Icons.download),
            label: const Text('Download PDF'),
          ),
        ),
        const Gap(),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => useDevice(
              context,
              () => ref
                  .read(deviceProvider)
                  .shareText('StitchLink order #${order['code']} — ${order['title']} — ${money(order['total'])}'),
            ),
            icon: const SlGlyph(Icons.share_outlined),
            label: const Text('Share Receipt'),
          ),
        ),
      ],
    ),
    builder: (context, ref, order) => [
      Row(
        children: [
          const Expanded(
            child: Align(alignment: Alignment.centerLeft, child: SlLogo(height: 28)),
          ),
          StatusBadge(order['payment_status']),
        ],
      ),
      const Gap(),
      SlSection(
        child: Column(
          children: [
            SlInfoRow('Order ID', '#${order['code']}'),
            SlInfoRow('Order Date', SlFormat.date(order['created_at'])),
            SlInfoRow('Order Type', SlFormat.title(order['order_type'])),
            const Divider(),
            for (final item in order.rows('items')) SlInfoRow(item.text('title'), money(item['line_total'])),
          ],
        ),
      ),
      const Gap(),
      PriceRows(order),
      const Gap(),
      SlInfoRow('Payment Method', paymentName('${order['payment_method']}')),
      QueryView(
        Queries.orderPayments(orderId),
        skeletonRows: 1,
        builder: (context, data) => Column(
          children: [
            for (final p in asRows(data).where((p) => p['status'] == 'paid')) ...[
              SlInfoRow('Paid On', SlFormat.dateTime(p['paid_at'])),
              SlInfoRow('Transaction ID', p.text('provider_reference')),
              if (p.number('refunded_amount') > 0) SlInfoRow('Refunded', money(p['refunded_amount'])),
            ],
          ],
        ),
      ),
    ],
  );
}

/// 93.
class OrderSupportPage extends ConsumerWidget {
  const OrderSupportPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Order Support',
    children: [
      const Text("Need help with your order? We're here to assist you.", textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.supportContact(),
        builder: (context, data) {
          final contact = asMap(data);
          final phone = contact.text('support_phone', '');
          final email = contact.text('support_email', '');
          return SlTiles([
            SlTile(
              title: 'Chat with Support',
              subtitle: 'Open a support ticket for this order',
              icon: Icons.chat_bubble_outline,
              onTap: () => context.push('/help/contact?order=$orderId'),
            ),
            if (phone.isNotEmpty)
              SlTile(
                title: 'Call Support',
                subtitle: contact.text('support_hours', phone),
                icon: Icons.call_outlined,
                onTap: () => useDevice(context, () => ref.read(deviceProvider).call(phone)),
              ),
            if (email.isNotEmpty)
              SlTile(
                title: 'Email Us',
                subtitle: email,
                icon: Icons.mail_outline,
                onTap: () => useDevice(context, () => ref.read(deviceProvider).open('mailto:$email')),
              ),
            SlTile(
              title: 'FAQs',
              subtitle: 'Find quick answers to common questions',
              icon: Icons.help_outline,
              onTap: () => context.push('/help/faq'),
            ),
            SlTile(
              title: 'Report an Issue',
              subtitle: 'Something wrong with this order?',
              icon: Icons.report_problem_outlined,
              onTap: () => context.push('/orders/$orderId/issue'),
            ),
            SlTile(
              title: 'Quick Report',
              subtitle: 'Report without leaving this screen',
              icon: Icons.flag_outlined,
              onTap: () => reportIssueSheet(context, orderId),
            ),
          ]);
        },
      ),
    ],
  );
}

/// Rating the tailor and the rider after delivery.
class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends ConsumerState<ReviewPage> {
  final _comment = TextEditingController();
  String _target = 'workshop';
  final _ratings = <String, int>{'rating': 0};

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_ratings['rating'] == 0) return showMessage(context, 'Choose a star rating.', error: true);
    final comment = _comment.text.trim();
    final (ok, _) = await perform(
      context,
      ref,
      Commands.review({
        'order_id': widget.orderId,
        'target': _target,
        for (final MapEntry(:key, :value) in _ratings.entries)
          if (value > 0) key: value,
        if (comment.isNotEmpty) 'comment': comment,
      }),
      success: 'Thank you for your review',
    );
    if (ok && mounted) context.leave();
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    widget.orderId,
    title: 'Rate Your Experience',
    bottom: (context, ref, order) =>
        SlSubmitButton('Submit Review', busy: ref.watch(actionProvider), onPressed: _submit),
    builder: (context, ref, order) => [
      OrderSummaryCard(order),
      const Gap(),
      SlChoices<String>(
        options: const {'workshop': 'Tailor', 'rider': 'Rider'},
        value: _target,
        onChanged: (v) => setState(() {
          _target = v;
          _ratings
            ..clear()
            ..['rating'] = 0;
        }),
      ),
      const Gap(),
      for (final (key, label) in [
        ('rating', 'Overall'),
        if (_target == 'workshop') ...[
          ('quality', 'Stitching quality'),
          ('fitting', 'Fitting'),
          ('communication', 'Communication'),
          ('timeliness', 'On time'),
        ],
      ])
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(label),
            Stars(_ratings[key] ?? 0, size: 28, onChanged: (v) => setState(() => _ratings[key] = v)),
          ],
        ),
      const Gap(),
      TextField(
        controller: _comment,
        minLines: 3,
        maxLines: 5,
        maxLength: 500,
        decoration: const InputDecoration(labelText: 'Tell others about your experience (optional)'),
      ),
    ],
  );
}
