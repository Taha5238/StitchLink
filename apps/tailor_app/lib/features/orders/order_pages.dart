/// Order requests and active orders (22–30, 49, 94, 95, 98).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/tailor_api.dart';

/// Days from today to the order's due date; negative when it is late.
int daysLeft(Object? due, [DateTime? now]) {
  final date = DateTime.tryParse('$due');
  if (date == null) return 0;
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  return DateUtils.dateOnly(date).difference(today).inDays;
}

/// How close the due date is: "3 Days Left", "Today" or "2 days late".
String dueNote(Object? due) {
  final left = daysLeft(due);
  if (left < 0) return '${-left} days late';
  if (left == 0) return 'Today';
  return '$left ${left == 1 ? 'Day' : 'Days'} Left';
}

/// An order in a list: picture, code, garment, customer, price and due date.
class OrderTile extends StatelessWidget {
  const OrderTile(this.order, {super.key, this.to}) : linked = true;

  /// The order at the top of a page about it, which leads nowhere.
  const OrderTile.summary(this.order, {super.key}) : to = null, linked = false;

  final JsonMap order;

  /// Where a tap goes when it is not the order's own page.
  final String? to;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final urgent = order['urgency'] != null && order['urgency'] != 'normal';
    return Card(
      child: InkWell(
        onTap: linked ? () => context.push(to ?? '/orders/${order['id']}') : null,
        child: Padding(
          padding: const EdgeInsets.all(SlSpace.sm),
          child: Row(
            children: [
              StoredImage(order['image_file_id'] as String?, height: 84),
              const Gap(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: SlSpace.xs,
                      children: [
                        Text('#${order.text('code')}', style: theme.textTheme.titleSmall),
                        urgent ? const SlStatusBadge('high', label: 'Urgent') : SlStatusBadge(order['status']),
                      ],
                    ),
                    Text(order.text('title'), style: theme.textTheme.bodySmall),
                    Row(
                      children: [
                        SlGlyph(Icons.person_outline, size: 14, color: theme.colorScheme.primary),
                        const Gap(SlSpace.xxs),
                        Flexible(child: Text(order.text('customer_name'), style: theme.textTheme.bodySmall)),
                      ],
                    ),
                    Text(money(order['total']), style: theme.textTheme.titleSmall),
                    Text(
                      'Due: ${SlFormat.date(order['due_date'])}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (linked) const SlGlyph(Icons.chevron_right, color: SlColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 22 (and 98 when there are none).
class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key});

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  bool _urgentOnly = false;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'New Order Requests',
    actions: [
      IconButton(
        tooltip: 'Pause new requests',
        onPressed: () => context.push('/workshop/acceptance'),
        icon: const SlGlyph(Icons.pause_circle_outline),
      ),
    ],
    children: [
      QueryView(
        Queries.requests(),
        builder: (context, data) {
          final all = asRows(data);
          final urgent = all.where((o) => o['urgency'] != 'normal').toList();
          final shown = _urgentOnly ? urgent : all;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<bool>(
                row: true,
                options: {false: 'All (${all.length})', true: 'Urgent (${urgent.length})'},
                value: _urgentOnly,
                onChanged: (v) => setState(() => _urgentOnly = v),
              ),
              const Gap(),
              if (shown.isEmpty)
                const SlMessageState(
                  title: 'No Orders',
                  message: 'New requests appear here as soon as customers book you.',
                  icon: Icons.inbox_outlined,
                ),
              SlTiles([for (final o in shown) OrderTile(o, to: '/requests/${o['id']}')]),
            ],
          );
        },
      ),
    ],
  );
}

const _rejectReasons = [
  'Too much work right now',
  'Cannot meet the deadline',
  'This garment is not my speciality',
  'Details are not clear',
  'Other',
];

Future<String?> _reasonSheet(BuildContext context, String title) async {
  final reason = await chooseSheet<String>(
    context,
    title: title,
    options: [for (final r in _rejectReasons) (r, r, null)],
  );
  if (reason != 'Other' || !context.mounted) return reason;
  return textSheet(context, title: title, label: 'Reason', action: 'Continue');
}

/// 23, 24 and 94.
class RequestDetailsPage extends ConsumerWidget {
  const RequestDetailsPage(this.orderId, {super.key});

  final String orderId;

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    final (ok, _) = await perform(context, ref, Commands.accept(orderId));
    if (ok && context.mounted) context.pushReplacement('/orders/$orderId/accepted');
  }

  /// 94.
  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final reason = await _reasonSheet(context, 'Reject Order');
    if (reason == null || !context.mounted) return;
    final (ok, _) = await perform(context, ref, Commands.reject(orderId, reason), success: 'Order rejected');
    if (ok && context.mounted) context.leave('/requests');
  }

  /// 24.
  Future<void> _respond(BuildContext context, WidgetRef ref, JsonMap order) async {
    final answer = await showSlSheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Respond to Order', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          Text('Do you want to accept this ${order['order_type']} order?', textAlign: TextAlign.center),
          const Gap(),
          OrderTile.summary(order),
          const Gap(),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const SlGlyph(Icons.check),
            label: const Text('Accept Order'),
          ),
          const Gap(SlSpace.xs),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, false),
            icon: const SlGlyph(Icons.close),
            label: const Text('Reject Order'),
          ),
        ],
      ),
    );
    if (answer == null || !context.mounted) return;
    answer ? await _accept(context, ref) : await _reject(context, ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => OrderScaffold(
    orderId,
    title: 'Order Request Details',
    bottom: (context, ref, order) => order['accepted_at'] != null
        ? null
        : Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: () => _reject(context, ref), child: const Text('Reject')),
              ),
              const Gap(),
              Expanded(
                child: SlSubmitButton(
                  'Accept',
                  busy: ref.watch(actionProvider),
                  onPressed: () => _respond(context, ref, order),
                ),
              ),
            ],
          ),
    builder: (context, ref, order) => [
      OrderTile.summary(order),
      const Gap(),
      OrderFacts(order),
      const SectionTitle('Items in This Order'),
      for (final item in order.rows('items'))
        SlTile(
          title: item.text('title'),
          subtitle: [
            ...item.rows('options').map((o) => o['name']),
            if (item['fabric_name'] != null) item['fabric_name'],
          ].join(', '),
          icon: Icons.check,
        ),
    ],
  );
}

/// Loads one order and builds a page around it, with live updates.
class OrderScaffold extends ConsumerWidget {
  const OrderScaffold(this.orderId, {super.key, required this.title, required this.builder, this.bottom, this.actions});

  final String orderId;
  final String title;
  final List<Widget> Function(BuildContext context, WidgetRef ref, JsonMap order) builder;
  final Widget? Function(BuildContext context, WidgetRef ref, JsonMap order)? bottom;
  final List<Widget>? Function(BuildContext context, WidgetRef ref, JsonMap order)? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = Queries.order(orderId);
    final value = ref.watch(queryProvider(query));
    final order = value.hasValue ? asMap(value.value) : null;
    return WatchOrder(
      orderId,
      child: SlPage(
        title: title,
        actions: order == null ? null : actions?.call(context, ref, order),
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

/// Customer, money, deadline and handover of an order.
class OrderFacts extends ConsumerWidget {
  const OrderFacts(this.order, {super.key});

  final JsonMap order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = order.at('customer.phone') as String?;
    final address = order.child('pickup_address').isNotEmpty
        ? order.child('pickup_address')
        : order.child('delivery_address');
    return SlSection(
      padding: const EdgeInsets.symmetric(horizontal: SlSpace.md, vertical: SlSpace.xs),
      child: Column(
        children: [
          SlFactRow(
            icon: Icons.person_outline,
            label: 'Customer',
            value: order.text('customer_name'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (phone != null)
                  IconButton.outlined(
                    tooltip: 'Call customer',
                    onPressed: () => useDevice(context, () => ref.read(deviceProvider).call(phone)),
                    icon: const SlGlyph(Icons.call_outlined),
                  ),
                if (order['accepted_at'] != null)
                  IconButton.outlined(
                    tooltip: 'Message customer',
                    onPressed: () => openOrderChat(context, ref, '${order['id']}', role: 'customer'),
                    icon: const SlGlyph(Icons.chat_bubble_outline),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          SlFactRow(icon: Icons.payments_outlined, label: 'Order Amount', value: money(order['total'])),
          const Divider(height: 1),
          SlFactRow(
            icon: Icons.event_outlined,
            label: 'Required By',
            value: SlFormat.date(order['due_date']),
            note: dueNote(order['due_date']),
          ),
          const Divider(height: 1),
          SlFactRow(
            icon: Icons.local_shipping_outlined,
            label: 'Pickup / Delivery',
            value: order['pickup_method'] == 'doorstep' ? 'Pickup by Rider' : 'Customer brings it',
          ),
          if (address.isNotEmpty) ...[
            const Divider(height: 1),
            SlFactRow(
              icon: Icons.location_on_outlined,
              label: 'Location',
              value: '${address['area']}, ${address['city']}',
            ),
          ],
          const Divider(height: 1),
          SlFactRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Payment',
            value:
                '${SlFormat.title(order['payment_method'])} • '
                '${SlFormat.title(order['payment_status'])}',
          ),
        ],
      ),
    );
  }
}

/// 25.
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String _group = 'active';

  @override
  Widget build(BuildContext context) => Consumer(
    builder: (context, ref, _) => SlPage(
      title: 'My Orders',
      actions: [
        IconButton(
          tooltip: 'New requests',
          onPressed: () => context.push('/requests'),
          icon: const SlGlyph(Icons.mark_email_unread_outlined),
        ),
      ],
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        SlChoices<String>(
          row: true,
          options: const {
            'active': 'Active',
            'in_progress': 'In Progress',
            'in_review': 'In Review',
            'completed': 'Completed',
            'cancelled': 'Cancelled',
          },
          value: _group,
          onChanged: (v) => setState(() => _group = v),
        ),
        const Gap(),
        PagedView(
          Queries.orders(_group),
          empty: const SlMessageState(title: 'No Orders', icon: Icons.receipt_long_outlined),
          itemBuilder: (context, row) => OrderTile(row),
        ),
      ],
    ),
  );
}

/// 26, with the cancel action of 95.
class OrderDetailsPage extends ConsumerStatefulWidget {
  const OrderDetailsPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<OrderDetailsPage> createState() => _OrderDetailsPageState();
}

class _OrderDetailsPageState extends ConsumerState<OrderDetailsPage> {
  int _tab = 0;

  String get _id => widget.orderId;

  /// 95.
  Future<void> _withdraw() async {
    final reason = await _reasonSheet(context, 'Cancel Accepted Order');
    if (reason == null || !mounted) return;
    final yes = await confirmSheet(
      context,
      title: 'Cancel This Order?',
      message: 'The order will be given to another tailor. Frequent cancellations affect your ranking.',
      action: 'Yes, Cancel',
      cancel: 'Keep Order',
      destructive: true,
      icon: Icons.cancel_outlined,
    );
    if (!yes || !mounted) return;
    final (ok, _) = await perform(context, ref, Commands.withdraw(_id, reason), success: 'Order released');
    if (ok && mounted) context.go('/orders');
  }

  Future<void> _handOver(JsonMap order) async {
    final cash = order['payment_method'] == 'cash_on_delivery' && order['payment_status'] != 'paid';
    final yes = await confirmSheet(
      context,
      title: 'Hand Over to Customer?',
      message: cash
          ? 'Confirm that the customer collected the order and paid ${money(order['total'])} in cash.'
          : 'Confirm that the customer collected the order.',
      action: 'Yes, Handed Over',
      icon: Icons.handshake_outlined,
    );
    if (yes && mounted) {
      await perform(context, ref, Commands.handOver(_id, cashReceived: cash), success: 'Order handed over');
    }
  }

  /// The next step the workshop owes this order.
  Widget? _primary(BuildContext context, WidgetRef ref, JsonMap order) {
    final status = order['status'];
    final busy = ref.watch(actionProvider);
    SlSubmitButton button(String label, IconData icon, VoidCallback onPressed) =>
        SlSubmitButton(label, icon: icon, busy: busy, onPressed: onPressed);
    return switch (status) {
      'awaiting_acceptance' => button('Respond to Request', Icons.reply, () => context.push('/requests/$_id')),
      'assigned' => button(
        'Garment Received',
        Icons.inventory_2_outlined,
        () => perform(context, ref, Commands.received(_id), success: 'Garment received'),
      ),
      'at_workshop' => button('Start Work', Icons.play_arrow, () => context.push('/orders/$_id/start')),
      'in_production' => button('Update Progress', Icons.refresh, () => context.push('/orders/$_id/progress')),
      'quality_check' => button('Mark Ready', Icons.local_shipping_outlined, () => context.push('/orders/$_id/ready')),
      'ready' when order['delivery_method'] == 'self' => button(
        'Hand Over to Customer',
        Icons.handshake_outlined,
        () => _handOver(order),
      ),
      'completed' ||
      'delivered' => button('View Completion', Icons.task_alt, () => context.push('/orders/$_id/completed')),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    _id,
    title: 'Order Details',
    actions: (context, ref, order) => [
      PopupMenuButton<String>(
        tooltip: 'Order options',
        onSelected: (v) => switch (v) {
          'cancel' => _withdraw(),
          'support' => context.push('/help/new-ticket?order=$_id'),
          _ => context.push('/orders/$_id/$v'),
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'timeline', child: Text('Order Timeline')),
          const PopupMenuItem(value: 'clarification', child: Text('Ask for Clarification')),
          const PopupMenuItem(value: 'extension', child: Text('Request More Time')),
          const PopupMenuItem(value: 'history', child: Text('Communication History')),
          const PopupMenuItem(value: 'support', child: Text('Contact Support')),
          if (const {'assigned', 'at_workshop', 'in_production'}.contains(order['status']))
            const PopupMenuItem(value: 'cancel', child: Text('Cancel Accepted Order')),
        ],
      ),
    ],
    bottom: _primary,
    builder: (context, ref, order) => [
      OrderTile.summary(order),
      const Gap(),
      if (order['pickup_qr_code'] != null) ...[
        SlTile(
          title: 'Hand-over code: ${order['pickup_qr_code']}',
          subtitle: 'Show this to the rider collecting the order.',
          icon: Icons.qr_code_2,
        ),
        const Gap(),
      ],
      SlChoices<int>(
        row: true,
        options: const {0: 'Details', 1: 'Measurements', 2: 'Notes'},
        value: _tab,
        onChanged: (v) => setState(() => _tab = v),
      ),
      const Gap(),
      switch (_tab) {
        1 => OrderMeasurements(order),
        2 => OrderNotes(order),
        _ => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OrderFacts(order),
            const Gap(),
            SlTiles([
              SlTile(
                title: 'Garment Images',
                subtitle: '${order.rows('images').length} photos',
                icon: Icons.photo_library_outlined,
                onTap: () => context.push('/orders/$_id/images'),
              ),
              SlTile(
                title: 'Customer Measurements',
                icon: Icons.straighten,
                onTap: () => context.push('/orders/$_id/measurements'),
              ),
              SlTile(
                title: 'Stitching Instructions',
                icon: Icons.description_outlined,
                onTap: () => context.push('/orders/$_id/instructions'),
              ),
              if (order['accepted_at'] != null)
                SlTile(
                  title: 'Fittings & Revisions',
                  icon: Icons.published_with_changes,
                  onTap: () => context.push('/orders/$_id/fittings'),
                ),
              if (order['accepted_at'] != null)
                SlTile(
                  title: 'Payment Details',
                  icon: Icons.receipt_long_outlined,
                  onTap: () => context.push('/earnings/orders/$_id'),
                ),
            ]),
          ],
        ),
      },
    ],
  );
}

/// 27.
class GarmentImagesPage extends StatefulWidget {
  const GarmentImagesPage(this.orderId, {super.key});

  final String orderId;

  @override
  State<GarmentImagesPage> createState() => _GarmentImagesPageState();
}

class _GarmentImagesPageState extends State<GarmentImagesPage> {
  bool _reference = false;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    widget.orderId,
    title: 'Garment Images',
    builder: (context, ref, order) {
      final images = order.rows('images');
      final references = images.where((i) => i['kind'] == 'reference' || i['kind'] == 'fabric').toList();
      final garments = images.where((i) => !references.contains(i)).toList();
      final shown = _reference ? references : garments;
      return [
        SlChoices<bool>(
          row: true,
          options: {false: 'Order Images (${garments.length})', true: 'Reference (${references.length})'},
          value: _reference,
          onChanged: (v) => setState(() => _reference = v),
        ),
        const Gap(),
        if (shown.isEmpty) const SlMessageState(title: 'No images', icon: Icons.image_not_supported_outlined),
        SlGrid(
          minWidth: 150,
          spacing: SlSpace.xs,
          children: [
            for (final image in shown)
              Column(
                children: [
                  StoredImage('${image['file_id']}', width: double.infinity, height: 170, openOnTap: true),
                  Text(SlFormat.title(image['kind']), style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
          ],
        ),
      ];
    },
  );
}

/// The measurements frozen with each item.
class OrderMeasurements extends StatelessWidget {
  const OrderMeasurements(this.order, {super.key});

  final JsonMap order;

  @override
  Widget build(BuildContext context) {
    final items = order.rows('items').where((i) => i['measurement'] != null).toList();
    if (items.isEmpty) return const SlMessageState(title: 'No measurements', icon: Icons.straighten);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items) ...[
          SlSection(
            title: 'Garment: ${item.text('title')}',
            child: Column(
              children: [
                for (final MapEntry(key: code, :value) in item.child('measurement.values_cm').entries)
                  SlInfoRow(
                    item.text('measurement.labels.$code', SlFormat.title(code)),
                    '${(num.parse('$value') / 2.54).toStringAsFixed(1)} in  •  $value cm',
                  ),
                const Divider(),
                SlInfoRow(
                  'Profile',
                  '${item.text('measurement.profile_name')} (v${item.text('measurement.version_number')})',
                ),
                SlInfoRow(
                  'Tailor confirmation',
                  item.at('measurement.tailor_confirmed') == true ? 'Confirmed' : 'Not confirmed yet',
                ),
              ],
            ),
          ),
          const Gap(),
        ],
        const SlTile(
          title: 'Measurements provided by the customer.',
          subtitle: 'Ask for clarification if anything looks wrong.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }
}

/// 28.
class OrderMeasurementsPage extends StatelessWidget {
  const OrderMeasurementsPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Customer Measurements',
    bottom: (context, ref, order) => OutlinedButton.icon(
      onPressed: () => context.push('/orders/$orderId/clarification'),
      icon: const SlGlyph(Icons.help_outline),
      label: const Text('Ask for Clarification'),
    ),
    builder: (context, ref, order) => [OrderMeasurements(order)],
  );
}

/// Instructions, per item notes and attachments.
class OrderNotes extends StatelessWidget {
  const OrderNotes(this.order, {super.key});

  final JsonMap order;

  @override
  Widget build(BuildContext context) {
    final attachments = order.rows('images').where((i) => i['kind'] == 'reference').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlSection(
          title: 'Instructions from Customer',
          child: Text(order.text('instructions', 'No special instructions.')),
        ),
        const Gap(),
        for (final item in order.rows('items').where((i) => i['design_notes'] != null)) ...[
          SlSection(title: item.text('title'), child: Text(item.text('design_notes'))),
          const Gap(),
        ],
        if (order['pickup_notes'] != null) ...[
          SlSection(title: 'Pickup Notes', child: Text(order.text('pickup_notes'))),
          const Gap(),
        ],
        if (attachments.isNotEmpty) ...[
          const SectionTitle('Attachments'),
          Wrap(
            spacing: SlSpace.xs,
            runSpacing: SlSpace.xs,
            children: [for (final a in attachments) StoredImage('${a['file_id']}', height: 96, openOnTap: true)],
          ),
        ],
      ],
    );
  }
}

/// 29 and 45.
class InstructionsPage extends StatelessWidget {
  const InstructionsPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) =>
      OrderScaffold(orderId, title: 'Stitching Instructions', builder: (context, ref, order) => [OrderNotes(order)]);
}

/// 30.
class AcceptedPage extends StatelessWidget {
  const AcceptedPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Order Accepted',
    bottom: (context, ref, order) => SlSubmitButton(
      'View Order Details',
      icon: Icons.arrow_forward,
      onPressed: () => context.pushReplacement('/orders/$orderId'),
    ),
    builder: (context, ref, order) => [
      SlResult(title: 'Order Accepted!', message: 'You have successfully accepted order #${order['code']}.'),
      SlSection(
        child: Column(
          children: [
            SlInfoRow('Item', order.text('title')),
            SlInfoRow('Customer', order.text('customer_name')),
            SlInfoRow('Amount', money(order['total'])),
            SlInfoRow('Due Date', SlFormat.date(order['due_date'])),
          ],
        ),
      ),
    ],
  );
}

class TimelinePage extends StatelessWidget {
  const TimelinePage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Order Timeline',
    children: [
      QueryView(
        Queries.timeline(orderId),
        builder: (context, data) => SlTimeline([
          for (final e in asRows(data))
            (
              SlFormat.title(e['event']),
              [SlFormat.dateTime(e['created_at']), if (e['note'] != null) '${e['note']}'].join('\n'),
              true,
            ),
        ]),
      ),
    ],
  );
}

const _clarificationReasons = {
  'measurements': 'Measurements',
  'design': 'Design details',
  'fabric': 'Fabric',
  'deadline': 'Deadline',
  'other': 'Something else',
};

/// 49.
class ClarificationPage extends ConsumerStatefulWidget {
  const ClarificationPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<ClarificationPage> createState() => _ClarificationPageState();
}

class _ClarificationPageState extends ConsumerState<ClarificationPage> {
  final _message = TextEditingController();
  String _reason = 'measurements';

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_message.text.trim().length < 2) return showMessage(context, 'Write your question.', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.askClarification(widget.orderId, _reason, _message.text.trim()),
      success: 'Question sent to the customer',
    );
    if (ok && mounted) context.leave('/orders/${widget.orderId}');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Clarification Request',
    bottom: SlSubmitButton('Send Request', busy: ref.watch(actionProvider), onPressed: _send),
    children: [
      const Text('Ask the customer about anything that is not clear.'),
      const Gap(),
      SlChoices<String>(options: _clarificationReasons, value: _reason, onChanged: (v) => setState(() => _reason = v)),
      const Gap(),
      TextField(
        controller: _message,
        minLines: 4,
        maxLines: 6,
        maxLength: 500,
        decoration: const InputDecoration(labelText: 'Your question'),
      ),
    ],
  );
}

/// 50: questions, answers and the way back to the chat.
class CommunicationHistoryPage extends ConsumerWidget {
  const CommunicationHistoryPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Communication History',
    bottom: FilledButton.icon(
      onPressed: () => openOrderChat(context, ref, orderId, role: 'customer'),
      icon: const SlGlyph(Icons.chat_bubble_outline),
      label: const Text('Open Chat'),
    ),
    children: [
      const SectionTitle('Clarifications'),
      QueryView(
        Queries.clarifications(orderId),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) return const Text('No questions asked on this order.');
          return SlTiles([
            for (final c in rows)
              SlTile(
                title: c.text('message'),
                subtitle: [
                  '${SlFormat.title(c['reason'])} • ${SlFormat.dateTime(c['created_at'])}',
                  c['response'] == null ? 'Waiting for the customer' : 'Answer: ${c['response']}',
                ].join('\n'),
                icon: c['response'] == null ? Icons.hourglass_empty : Icons.mark_chat_read_outlined,
              ),
          ]);
        },
      ),
      const SectionTitle('Conversations'),
      QueryView(
        SharedQueries.chats(orderId),
        builder: (context, data) {
          final chats = asRows(data);
          if (chats.isEmpty) return const Text('No messages on this order yet.');
          return SlTiles([
            for (final chat in chats)
              SlTile(
                title: chat.text('other.name'),
                subtitle: chat.text('last_message.body', 'No messages yet'),
                icon: Icons.chat_bubble_outline,
                onTap: () => context.push('/chats/${chat['id']}'),
              ),
          ]);
        },
      ),
    ],
  );
}

/// Asking the platform for a later due date.
class ExtensionPage extends ConsumerStatefulWidget {
  const ExtensionPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<ExtensionPage> createState() => _ExtensionPageState();
}

class _ExtensionPageState extends ConsumerState<ExtensionPage> {
  final _reason = TextEditingController();
  DateTime? _date;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_date == null || _reason.text.trim().length < 3) {
      return showMessage(context, 'Choose a new date and give a reason.', error: true);
    }
    final (ok, _) = await perform(
      context,
      ref,
      Commands.requestExtension(widget.orderId, isoDate(_date!), _reason.text.trim()),
      success: 'Request sent for approval',
    );
    if (ok && mounted) context.leave('/orders/${widget.orderId}');
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    widget.orderId,
    title: 'Request More Time',
    bottom: (context, ref, order) => SlSubmitButton('Send Request', busy: ref.watch(actionProvider), onPressed: _send),
    builder: (context, ref, order) {
      final due = DateTime.tryParse('${order['due_date']}') ?? DateTime.now();
      return [
        SlInfoRow('Current due date', SlFormat.date(order['due_date'])),
        const Gap(),
        SlTile(
          title: 'New due date',
          subtitle: _date == null ? 'Select a date' : SlFormat.date(isoDate(_date!)),
          icon: Icons.event_outlined,
          onTap: () async {
            final today = DateUtils.dateOnly(DateTime.now());
            final first = DateUtils.dateOnly(due.isAfter(today) ? due : today).add(const Duration(days: 1));
            final picked = await showDatePicker(
              context: context,
              initialDate: _date ?? first,
              firstDate: first,
              lastDate: first.add(const Duration(days: 60)),
            );
            if (picked != null && mounted) setState(() => _date = picked);
          },
        ),
        const Gap(),
        TextField(
          controller: _reason,
          minLines: 3,
          maxLines: 5,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Reason'),
        ),
      ];
    },
  );
}
