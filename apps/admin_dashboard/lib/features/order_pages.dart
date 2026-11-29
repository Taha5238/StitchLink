/// Dashboard (002), orders (041–050) and finance queues.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';

const orderStatuses = {
  'placed': 'Placed',
  'awaiting_acceptance': 'Awaiting Acceptance',
  'assigned': 'Assigned',
  'at_workshop': 'At Workshop',
  'in_production': 'In Production',
  'quality_check': 'Quality Check',
  'ready': 'Ready',
  'out_for_delivery': 'Out for Delivery',
  'delivered': 'Delivered',
  'completed': 'Completed',
  'cancelled': 'Cancelled',
};

const orderColumns = [
  Col('Order ID', _code),
  Col('Customer', _customer),
  Col('Type', _type),
  Col('Total', _total, sort: 'total'),
  Col('Status', _status),
  Col('Due', _due, sort: 'due_date'),
  Col('Date', _created, sort: 'created_at'),
];

Widget _code(Row$ r) => Text('#${r['code']}');
Widget _customer(Row$ r) => Text(r.text('customer_name'));
Widget _type(Row$ r) => Text(SlFormat.title(r['order_type']));
Widget _total(Row$ r) => Text(SlFormat.money(r['total'], r.text('currency', 'PKR')));
Widget _status(Row$ r) => SlStatusBadge(r['status']);
Widget _due(Row$ r) => Text(SlFormat.date(r['due_date']));
Widget _created(Row$ r) => Text(SlFormat.date(r['created_at']));

const _orderTabs = [
  ('Overview', '/orders'),
  ('All Orders', '/orders/list'),
  ('Cancellations & Refunds', '/orders/cancellations'),
  ('Issues & Disputes', '/orders/issues'),
];

class PeriodPicker extends StatelessWidget {
  const PeriodPicker(this.days, this.onChanged, {super.key});

  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButton<int>(
    value: days,
    underline: const SizedBox.shrink(),
    items: const [
      DropdownMenuItem(value: 7, child: Text('Last 7 Days')),
      DropdownMenuItem(value: 30, child: Text('Last 30 Days')),
      DropdownMenuItem(value: 90, child: Text('Last 90 Days')),
      DropdownMenuItem(value: 365, child: Text('Last 12 Months')),
    ],
    onChanged: (v) => onChanged(v ?? days),
  );
}

/// A page whose content depends on a selectable period.
class PeriodPage extends StatefulWidget {
  const PeriodPage({super.key, required this.title, this.subtitle, this.tabs, required this.build});

  final String title;
  final String? subtitle;
  final Widget? tabs;
  final List<Widget> Function(BuildContext context, int days) build;

  @override
  State<PeriodPage> createState() => _PeriodPageState();
}

class _PeriodPageState extends State<PeriodPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) => PageBody(
    title: widget.title,
    subtitle: widget.subtitle,
    tabs: widget.tabs,
    actions: [PeriodPicker(_days, (v) => setState(() => _days = v))],
    children: widget.build(context, _days),
  );
}

/// The design's middle row: trend, today's activity and status side by side, stacked when narrow.
class _OverviewRow extends StatelessWidget {
  const _OverviewRow({required this.trend, required this.today, required this.status});

  final Widget trend;
  final Widget today;
  final Widget status;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 960) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SlSpace.md,
          children: [trend, today, status],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: SlSpace.md,
        children: [
          Expanded(flex: 5, child: trend),
          Expanded(flex: 2, child: today),
          Expanded(flex: 3, child: status),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------- 002 dashboard

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'Dashboard',
      subtitle: 'Overview of your tailoring operations',
      build: (context, days) => [
        QueryView(
          Queries.dashboard(days),
          skeletonRows: 5,
          builder: (context, data) {
            final d = asMap(data);
            num? change(String key) => d.at('$key.change_percent') as num?;
            String value(String key) => SlFormat.number(d.at('$key.value'));
            return Column(
              children: [
                SlGrid(
                  minWidth: 200,
                  children: [
                    SlStatCard(
                      label: 'Total Orders',
                      value: value('total_orders'),
                      change: change('total_orders'),
                      icon: Icons.receipt_long,
                    ),
                    SlStatCard(
                      label: 'Completed',
                      value: value('completed'),
                      change: change('completed'),
                      icon: Icons.verified_outlined,
                      color: SlColors.success,
                    ),
                    SlStatCard(
                      label: 'In Progress',
                      value: value('in_progress'),
                      icon: Icons.autorenew,
                      color: SlColors.warning,
                    ),
                    SlStatCard(
                      label: 'At Risk',
                      value: value('at_risk'),
                      icon: Icons.warning_amber,
                      color: SlColors.error,
                    ),
                    SlStatCard(
                      label: 'Total Revenue',
                      value: SlFormat.money(d.at('revenue.value'), '${d['currency']}'),
                      change: change('revenue'),
                      icon: Icons.payments_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                _OverviewRow(
                  trend: SlSection(
                    title: 'Orders Trend',
                    child: TrendChart(
                      rows: asRows(d['trend']),
                      series: const {'Orders': 'orders', 'Completed': 'completed'},
                    ),
                  ),
                  today: SlSection(
                    title: 'Most Active Today',
                    child: Column(
                      children: [
                        for (final (key, label, icon) in const [
                          ('orders', 'Orders', Icons.receipt_long),
                          ('pickups', 'Pickups', Icons.two_wheeler),
                          ('deliveries', 'Deliveries', Icons.local_shipping_outlined),
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: SlSpace.xs),
                            child: Row(
                              children: [
                                SlGlyph(icon, color: SlColors.primary),
                                const SizedBox(width: SlSpace.sm),
                                Expanded(child: Text(label)),
                                Text(value$(d, 'today.$key'), style: Theme.of(context).textTheme.titleMedium),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  status: SlSection(
                    title: 'Order Status',
                    child: DonutChart(asMap(d['orders_by_status']), caption: 'Orders'),
                  ),
                ),
                for (final (kind, label) in const [('tailors', 'Tailor'), ('riders', 'Rider')])
                  if (((d['pending_$kind'] as num?) ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: SlSpace.sm),
                      child: Card(
                        child: ListTile(
                          leading: const SlGlyph(Icons.how_to_reg_outlined, color: SlColors.primary),
                          title: Text('${d['pending_$kind']} $label application(s) waiting for review'),
                          trailing: const SlGlyph(Icons.chevron_right),
                          onTap: () => context.go('/$kind/requests'),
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

String value$(Row$ data, String path) => SlFormat.number(data.at(path));

// ---------------------------------------------------------------- 041, 042

class OrdersDashboardPage extends StatelessWidget {
  const OrdersDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'Order Management',
      subtitle: 'Overview of all tailoring orders',
      tabs: const ModuleTabs(_orderTabs),
      build: (context, days) => [
        QueryView(
          Queries.orderStats(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(
                      label: 'Total Orders',
                      value: value$(d, 'total_orders.value'),
                      change: d.at('total_orders.change_percent') as num?,
                      icon: Icons.receipt_long,
                    ),
                    SlStatCard(
                      label: 'Completed',
                      value: value$(d, 'completed.value'),
                      icon: Icons.verified_outlined,
                      color: SlColors.success,
                    ),
                    SlStatCard(
                      label: 'In Progress',
                      value: value$(d, 'in_progress.value'),
                      icon: Icons.autorenew,
                      color: SlColors.warning,
                    ),
                    SlStatCard(
                      label: 'Cancelled',
                      value: value$(d, 'cancelled'),
                      icon: Icons.cancel_outlined,
                      color: SlColors.error,
                    ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 380,
                  children: [
                    SlSection(
                      title: 'Orders Trend',
                      child: TrendChart(
                        rows: asRows(d['trend']),
                        series: const {'New Orders': 'orders', 'Completed': 'completed'},
                      ),
                    ),
                    SlSection(
                      title: 'Orders by Type',
                      child: DonutChart(asMap(d['orders_by_type']), caption: 'Orders'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class OrderListPage extends StatelessWidget {
  const OrderListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'All Orders',
      subtitle: 'View, search and manage all tailoring orders',
      tabs: const ModuleTabs(_orderTabs),
      children: [
        ResourceTable(
          id: 'orders',
          query: Queries.orders(),
          searchHint: 'Search by order ID, customer, tailor or phone…',
          tabs: const [
            ('All', {}),
            ('New', {'status': 'placed'}),
            ('In Production', {'status': 'in_production'}),
            ('Ready', {'status': 'ready'}),
            ('Completed', {'status': 'completed'}),
            ('Cancelled', {'status': 'cancelled'}),
          ],
          filters: const [
            FilterOption('order_type', 'Type', {'stitching': 'Stitching', 'alteration': 'Alteration'}),
            FilterOption('payment_status', 'Payment', {
              'unpaid': 'Unpaid',
              'pending': 'Pending',
              'paid': 'Paid',
              'failed': 'Failed',
              'refunded': 'Refunded',
              'partially_refunded': 'Partially Refunded',
            }),
          ],
          columns: orderColumns,
          onTap: (context, row) => context.push('/orders/${row['id']}'),
          emptyTitle: 'No orders yet',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 043–048

class OrderDetailPage extends ConsumerStatefulWidget {
  const OrderDetailPage(this.id, {super.key});

  final String id;

  @override
  ConsumerState<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends ConsumerState<OrderDetailPage> {
  String _tab = 'overview';

  @override
  Widget build(BuildContext context) {
    return QueryView(
      Queries.order(widget.id),
      builder: (context, data) {
        final o = asMap(data);
        String money(String key) => SlFormat.money(o[key], o.text('currency', 'PKR'));
        final status = '${o['status']}';
        final reassignable = const {
          'placed',
          'awaiting_acceptance',
          'assigned',
          'at_workshop',
          'in_production',
        }.contains(status);
        final cancellable = !const {'out_for_delivery', 'delivered', 'completed', 'cancelled'}.contains(status);
        return _live(
          PageBody(
            back: true,
            title: 'Order Details – #${o['code']}',
            subtitle: '${SlFormat.title(o['order_type'])} · ${o['title']}',
            actions: [
              SlStatusBadge(status),
              if (reassignable)
                FilledButton.icon(
                  onPressed: () => context.push('/assignments/orders/${widget.id}'),
                  icon: const SlGlyph(Icons.assignment_ind_outlined),
                  label: Text(o['workshop'] == null ? 'Assign Tailor' : 'Reassign'),
                ),
              if (cancellable)
                OutlinedButton.icon(
                  onPressed: () => showFormDialog(
                    context,
                    title: 'Cancel order #${o['code']}',
                    message: 'Any open pickup is cancelled and the customer is notified.',
                    fields: const [
                      Field(
                        'refund',
                        'Refund amount',
                        type: FieldType.decimal,
                        required: false,
                        help: 'Leave empty to refund everything paid.',
                      ),
                      Field('note', 'Reason', type: FieldType.multiline),
                    ],
                    action: 'Cancel order',
                    submit: (b) => Commands.cancelOrder(widget.id, '${b['note']}', b['refund'] as String?),
                  ),
                  icon: const SlGlyph(Icons.cancel_outlined),
                  label: const Text('Cancel'),
                ),
            ],
            children: [
              SlGrid(
                children: [
                  SlSection(
                    title: 'Customer',
                    child: Column(
                      children: [
                        SlInfoRow('Name', o.text('customer.name')),
                        SlInfoRow('Phone', o.text('customer.phone')),
                        SlInfoRow('Ordered on', SlFormat.dateTime(o['created_at'])),
                      ],
                    ),
                  ),
                  SlSection(
                    title: 'Tailor',
                    child: Column(
                      children: [
                        SlInfoRow('Workshop', o.text('workshop.name', 'Not assigned')),
                        SlInfoRow('Phone', o.text('workshop.phone')),
                        SlInfoRow('Due date', SlFormat.date(o['due_date'])),
                      ],
                    ),
                  ),
                  SlSection(
                    title: 'Payment',
                    child: Column(
                      children: [
                        SlInfoRow(
                          'Status',
                          '',
                          trailing: Align(alignment: Alignment.centerRight, child: SlStatusBadge(o['payment_status'])),
                        ),
                        SlInfoRow('Method', SlFormat.title(o['payment_method'])),
                        SlInfoRow('Total', money('total'), emphasise: true),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: SlSpace.xs,
                runSpacing: SlSpace.xs,
                children: [
                  for (final tab in ['overview', 'items', 'timeline', 'pricing', 'delivery'])
                    ChoiceChip(
                      label: Text(SlFormat.title(tab)),
                      selected: _tab == tab,
                      onSelected: (_) => setState(() => _tab = tab),
                    ),
                ],
              ),
              switch (_tab) {
                'items' => _Items(order: o),
                'timeline' => _Timeline(order: o),
                'pricing' => _Pricing(order: o),
                'delivery' => _Legs(orderId: widget.id, status: status),
                _ => SlGrid(
                  minWidth: 320,
                  children: [
                    SlSection(
                      title: 'Order Summary',
                      child: Column(
                        children: [
                          SlInfoRow('Type', SlFormat.title(o['order_type'])),
                          SlInfoRow('Items', '${o['item_count']}'),
                          SlInfoRow('Urgency', SlFormat.title(o['urgency'])),
                          SlInfoRow('Production stage', SlFormat.title(o['stage'])),
                          SlInfoRow('Progress', '${o['progress']}%'),
                          LinearProgressIndicator(value: (o['progress'] as num) / 100, minHeight: 8),
                          SlInfoRow('Instructions', o.text('instructions')),
                        ],
                      ),
                    ),
                    SlSection(
                      title: 'Handover',
                      child: Column(
                        children: [
                          SlInfoRow('Pickup', SlFormat.title(o['pickup_method'])),
                          SlInfoRow('Pickup address', _address(o['pickup_address'])),
                          SlInfoRow('Pickup date', SlFormat.date(o['pickup_date'])),
                          SlInfoRow('Delivery', SlFormat.title(o['delivery_method'])),
                          SlInfoRow('Delivery address', _address(o['delivery_address'])),
                        ],
                      ),
                    ),
                  ],
                ),
              },
            ],
          ),
        );
      },
    );
  }

  Widget _live(Widget child) => WatchOrders(orderIds: {widget.id}, child: child);

  static String _address(Object? value) {
    final a = asMap(value);
    return a.isEmpty ? '—' : '${a['line1']}, ${a['area']}, ${a['city']}';
  }
}

/// Stitching (044) and alteration (045) details.
class _Items extends StatelessWidget {
  const _Items({required this.order});

  final Row$ order;

  @override
  Widget build(BuildContext context) {
    final images = order.rows('images');
    return Column(
      children: [
        for (final item in order.rows('items'))
          Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.md),
            child: SlSection(
              title: '${item['title']} × ${item['quantity']}',
              trailing: Text(SlFormat.money(item['line_total'], '${order['currency']}')),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (images.any((i) => i['item_id'] == item['id']))
                    Wrap(
                      spacing: SlSpace.xs,
                      runSpacing: SlSpace.xs,
                      children: [
                        for (final image in images.where((i) => i['item_id'] == item['id']))
                          StoredImage('${image['file_id']}', height: 96),
                      ],
                    ),
                  if (item['fabric_name'] != null)
                    SlInfoRow(
                      'Fabric',
                      [
                        item['fabric_name'],
                        item['fabric_color'],
                        if (item['fabric_meters'] != null) '${item['fabric_meters']} m',
                        '(${item['fabric_source']})',
                      ].where((e) => e != null).join(' · '),
                    ),
                  for (final option in item.rows('options'))
                    SlInfoRow(SlFormat.title(option['group_code']), '${option['name']}'),
                  if (item['current_size'] != null) SlInfoRow('Current size', '${item['current_size']}'),
                  if (item['target_size'] != null) SlInfoRow('Target size', '${item['target_size']}'),
                  if (item['design_notes'] != null) SlInfoRow('Notes', '${item['design_notes']}'),
                  if (item['measurement'] != null)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        'Measurements – ${item.at('measurement.profile_name')} '
                        '(v${item.at('measurement.version_number')})',
                      ),
                      children: [
                        for (final e in asMap(item.at('measurement.values_cm')).entries)
                          SlInfoRow('${item.at('measurement.labels.${e.key}')}', '${e.value} cm'),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Screen 047.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});

  final Row$ order;

  @override
  Widget build(BuildContext context) {
    return QueryView(
      Queries.orderTimeline('${order['id']}'),
      builder: (context, data) => SlSection(
        title: 'Order Status & Timeline',
        child: Column(
          children: [
            for (final event in asRows(data))
              ListTile(
                dense: true,
                leading: const SlGlyph(Icons.check_circle, color: SlColors.primary, size: 20),
                title: Text(SlFormat.title(event['event'])),
                subtitle: Text([SlFormat.dateTime(event['created_at']), ?event['note']].join(' · ')),
                trailing: SlStatusBadge(event['status']),
              ),
          ],
        ),
      ),
    );
  }
}

/// Screen 048.
class _Pricing extends StatelessWidget {
  const _Pricing({required this.order});

  final Row$ order;

  @override
  Widget build(BuildContext context) {
    String money(Object? v) => SlFormat.money(v, '${order['currency']}');
    return Column(
      children: [
        SlSection(
          title: 'Pricing Details',
          trailing: order['payment_status'] == 'paid' || order['payment_status'] == 'partially_refunded'
              ? OutlinedButton.icon(
                  icon: const SlGlyph(Icons.currency_exchange),
                  label: const Text('Refund'),
                  onPressed: () => showFormDialog(
                    context,
                    title: 'Refund order #${order['code']}',
                    fields: const [
                      Field('amount', 'Amount', type: FieldType.decimal),
                      Field('reason', 'Reason', type: FieldType.multiline),
                    ],
                    action: 'Refund',
                    submit: (b) => Commands.refund('${order['id']}', '${b['amount']}', '${b['reason']}'),
                  ),
                )
              : null,
          child: Column(
            children: [
              for (final item in order.rows('items')) SlInfoRow('${item['title']}', money(item['line_total'])),
              const Divider(),
              SlInfoRow('Subtotal', money(order['subtotal'])),
              SlInfoRow('Urgency fee', money(order['urgency_fee'])),
              SlInfoRow('Pickup fee', money(order['pickup_fee'])),
              SlInfoRow('Delivery fee', money(order['delivery_fee'])),
              SlInfoRow('Discount', '- ${money(order['discount'])}'),
              SlInfoRow('Tax', money(order['tax'])),
              const Divider(),
              SlInfoRow('Total Amount', money(order['total']), emphasise: true),
            ],
          ),
        ),
        const SizedBox(height: SlSpace.md),
        ResourceTable(
          id: 'payments-${order['id']}',
          title: 'Payments',
          query: Queries.payments().copyWith(params: {'q': order['code']}),
          emptyTitle: 'No payments yet',
          columns: [
            Col.titled('Method', 'method'),
            Col.money('Amount', 'amount'),
            Col.money('Refunded', 'refunded_amount'),
            Col.badge('Status', 'status'),
            Col.text('Transaction ID', 'provider_reference'),
            Col.time('Paid On', 'paid_at'),
          ],
        ),
      ],
    );
  }
}

class _Legs extends ConsumerWidget {
  const _Legs({required this.orderId, required this.status});

  final String orderId;
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QueryView(
      Queries.tracking(orderId),
      builder: (context, data) {
        final legs = asRows(data);
        return Column(
          children: [
            if (status == 'ready' || status == 'assigned' || status == 'cancelled')
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  icon: const SlGlyph(Icons.add_road),
                  label: Text('Create new ${status == 'assigned' ? 'pickup' : 'delivery'}'),
                  onPressed: () => perform(
                    context,
                    ref,
                    Commands.createLeg(orderId, status == 'assigned' ? 'pickup' : 'delivery'),
                    success: 'Trip created.',
                  ),
                ),
              ),
            if (legs.isEmpty) const SlMessageState(title: 'No pickup or delivery yet'),
            for (final leg in legs)
              Padding(
                padding: const EdgeInsets.only(top: SlSpace.sm),
                child: SlSection(
                  child: ListTile(
                    leading: SlIcon(leg.at('task.kind') == 'pickup' ? 'package' : 'truck-delivery'),
                    title: Text(
                      '${SlFormat.title(leg.at('task.kind'))} ${leg.at('task.code')} · '
                      'attempt ${leg.at('task.attempt')}',
                    ),
                    subtitle: Text('Rider: ${leg.at('rider.name') ?? leg.at('task.rider_name') ?? '—'}'),
                    trailing: SlStatusBadge(leg.at('task.status')),
                    onTap: () => context.push('/operations/tasks/${leg.at('task.id')}'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- 049, 050

class CancellationsPage extends StatelessWidget {
  const CancellationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Order Cancellation / Refund',
      subtitle: 'Review cancellation requests',
      tabs: const ModuleTabs(_orderTabs),
      children: [
        ResourceTable(
          id: 'cancellations',
          query: Queries.cancellations(),
          tabs: const [
            ('Pending', {'status': 'pending'}),
            ('Approved', {'status': 'approved'}),
            ('Rejected', {'status': 'rejected'}),
            ('All', {}),
          ],
          emptyTitle: 'No cancellation requests',
          columns: [
            Col.text('Order', 'order_code'),
            Col.text('Customer', 'customer_name'),
            Col.text('Reason', 'reason'),
            Col.text('Details', 'details'),
            Col.text('Order Total', 'order_total'),
            Col.money('Refunded', 'refund_amount'),
            Col.badge('Status', 'status'),
            Col.time('Requested', 'created_at'),
          ],
          onTap: (context, row) => context.push('/orders/${row['order_id']}'),
          actions: [
            RowAction(
              'Approve & Refund',
              Icons.check,
              (context, ref, row) => showFormDialog(
                context,
                title: 'Approve cancellation #${row['order_code']}',
                fields: const [
                  Field(
                    'refund_amount',
                    'Refund amount',
                    type: FieldType.decimal,
                    required: false,
                    help: 'Leave empty to refund everything paid.',
                  ),
                  Field('note', 'Note to customer'),
                ],
                action: 'Approve',
                submit: (b) => Commands.reviewCancellation('${row['id']}', {...b, 'approve': true}),
              ),
              visible: (r) => r['status'] == 'pending',
            ),
            RowAction(
              'Reject Request',
              Icons.close,
              (context, ref, row) => showFormDialog(
                context,
                title: 'Reject cancellation #${row['order_code']}',
                fields: const [Field('note', 'Reason')],
                action: 'Reject',
                submit: (b) => Commands.reviewCancellation('${row['id']}', {...b, 'approve': false}),
              ),
              visible: (r) => r['status'] == 'pending',
            ),
          ],
        ),
      ],
    );
  }
}

class IssuesPage extends StatelessWidget {
  const IssuesPage({super.key});

  static Future<void> _act(BuildContext context, Row$ row, String action, String title) => showFormDialog(
    context,
    title: title,
    fields: const [Field('note', 'Note', type: FieldType.multiline)],
    submit: (b) => Commands.issueAction('${row['id']}', action, '${b['note']}'),
  );

  @override
  Widget build(BuildContext context) {
    bool open(Row$ r) => r['status'] != 'resolved';
    return PageBody(
      title: 'Order Issue & Dispute',
      subtitle: 'Problems reported by customers',
      tabs: const ModuleTabs(_orderTabs),
      children: [
        ResourceTable(
          id: 'issues',
          query: Queries.issues(),
          tabs: const [
            ('Open', {'status': 'open'}),
            ('Escalated', {'status': 'escalated'}),
            ('Resolved', {'status': 'resolved'}),
            ('All', {}),
          ],
          emptyTitle: 'No reported issues',
          columns: [
            Col.text('Order', 'order_code'),
            Col.text('Raised By', 'customer_name'),
            Col.text('Issue Type', 'issue_type'),
            Col(
              'Description',
              (r) => SizedBox(
                width: 260,
                child: Text(r.text('description'), maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
            Col(
              'Photos',
              (r) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final id in (r['file_ids'] as List? ?? const []).take(3))
                    Padding(padding: const EdgeInsets.only(right: 4), child: StoredImage('$id', height: 40)),
                ],
              ),
            ),
            Col.badge('Status', 'status'),
            Col.time('Raised On', 'created_at'),
          ],
          onTap: (context, row) => context.push('/orders/${row['order_id']}'),
          actions: [
            RowAction(
              'Add Note',
              Icons.note_add_outlined,
              (context, ref, row) => _act(context, row, 'note', 'Add note'),
              visible: open,
            ),
            RowAction(
              'Resolve Dispute',
              Icons.check_circle_outline,
              (context, ref, row) => _act(context, row, 'resolve', 'Resolve dispute'),
              visible: open,
            ),
            RowAction(
              'Escalate',
              Icons.trending_up,
              (context, ref, row) => _act(context, row, 'escalate', 'Escalate'),
              visible: (r) => r['status'] == 'open',
            ),
          ],
        ),
      ],
    );
  }
}
