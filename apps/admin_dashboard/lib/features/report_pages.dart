/// Reports and business analytics (081–090) and the finance queues.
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
import 'order_pages.dart';

const _tabs = [
  ('Analytics', '/reports'),
  ('Orders & Revenue', '/reports/orders'),
  ('Customers', '/reports/customers'),
  ('Tailors', '/reports/tailors'),
  ('Riders', '/reports/riders'),
  ('Pickup & Delivery', '/reports/operations'),
  ('Financial', '/reports/financial'),
  ('Commission', '/reports/commission'),
  ('Report Builder', '/reports/builder'),
  ('Payouts & Refunds', '/finance'),
];

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

DateTimeRange _lastDays(int days) {
  final today = DateUtils.dateOnly(DateTime.now());
  return DateTimeRange(
    start: today.subtract(Duration(days: days - 1)),
    end: today,
  );
}

/// 081.
class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'Business Analytics',
      subtitle: 'Overall business performance and key insights',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.dashboard(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(
                      label: 'Total Revenue',
                      value: SlFormat.money(d.at('revenue.value'), '${d['currency']}'),
                      change: d.at('revenue.change_percent') as num?,
                      icon: Icons.payments_outlined,
                    ),
                    SlStatCard(
                      label: 'Total Orders',
                      value: value$(d, 'total_orders.value'),
                      change: d.at('total_orders.change_percent') as num?,
                      icon: Icons.shopping_bag_outlined,
                    ),
                    SlStatCard(label: 'Active Customers', value: value$(d, 'customers'), icon: Icons.groups),
                    SlStatCard(label: 'Active Tailors', value: value$(d, 'active_tailors'), icon: Icons.content_cut),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 380,
                  children: [
                    SlSection(
                      title: 'Revenue Trend',
                      child: TrendChart(rows: asRows(d['trend']), series: const {'Revenue': 'revenue'}),
                    ),
                    SlSection(
                      title: 'Orders by Service',
                      child: DonutChart(asMap(d['orders_by_type']), caption: 'Orders'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        QueryView(
          Queries.financeSummary(_iso(_lastDays(days).start), _iso(_lastDays(days).end)),
          skeletonRows: 2,
          builder: (context, data) {
            final f = asMap(data);
            return SlSection(
              title: 'Financial summary',
              child: Column(
                children: [
                  for (final key in [
                    'revenue',
                    'refunds',
                    'commission',
                    'service_fees',
                    'tailor_earnings',
                    'rider_earnings',
                    'platform_earnings',
                    'payouts_paid',
                    'payouts_pending',
                  ])
                    SlInfoRow(
                      SlFormat.title(key),
                      SlFormat.money(f[key], '${f['currency']}'),
                      emphasise: key == 'platform_earnings',
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 082–088: any server report with a date range, filters, paging and export.
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage(this.reportKey, {super.key, this.filters = const {}});

  final String reportKey;
  final Map<String, String> filters;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  DateTimeRange _range = _lastDays(30);
  int _page = 1;

  Map<String, dynamic> get _filter => {'start': _iso(_range.start), 'end': _iso(_range.end), ...widget.filters};

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() {
        _range = picked;
        _page = 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.reportKey;
    return PageBody(
      title: '${SlFormat.title(key)} Report',
      subtitle: '${SlFormat.date(_iso(_range.start))} – ${SlFormat.date(_iso(_range.end))}',
      tabs: const ModuleTabs(_tabs),
      actions: [
        OutlinedButton.icon(onPressed: _pickRange, icon: const SlGlyph(Icons.date_range), label: const Text('Dates')),
        // Screen 090.
        PopupMenuButton<String>(
          tooltip: 'Export',
          onSelected: (format) => exportFile(
            context,
            ref,
            Queries.reportFile(key, {..._filter, 'format': format}),
            '$key-${_filter['start']}-${_filter['end']}.$format',
          ),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'pdf', child: Text('PDF (Recommended)')),
            PopupMenuItem(value: 'xlsx', child: Text('Excel (.xlsx)')),
            PopupMenuItem(value: 'csv', child: Text('CSV (.csv)')),
          ],
          child: const Chip(avatar: SlGlyph(Icons.download, size: 18), label: Text('Export Report')),
        ),
      ],
      children: [
        QueryView(
          Queries.report(key, {..._filter, 'page': _page}),
          builder: (context, data) {
            final report = asMap(data);
            final columns = report.rows('columns');
            final rows = report.rows('rows');
            final count = report['row_count'] as int;
            final totals = asMap(report['totals']);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Rows', value: SlFormat.number(count), icon: Icons.table_rows_outlined),
                    for (final e in totals.entries)
                      SlStatCard(
                        label: 'Total ${SlFormat.title(e.key)}',
                        value: SlFormat.money(e.value),
                        icon: Icons.summarize_outlined,
                      ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlSection(
                  title: '${report['title']}',
                  child: rows.isEmpty
                      ? const SlMessageState(title: 'No data in this period')
                      : Column(
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: [for (final c in columns) DataColumn(label: Text('${c['label']}'))],
                                rows: [
                                  for (final row in rows)
                                    DataRow(cells: [for (final c in columns) DataCell(Text(row.text('${c['key']}')))]),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                IconButton(
                                  tooltip: 'Previous page',
                                  onPressed: _page > 1 ? () => setState(() => _page--) : null,
                                  icon: const SlGlyph(Icons.chevron_left),
                                ),
                                Text('Page $_page'),
                                IconButton(
                                  tooltip: 'Next page',
                                  onPressed: _page * 50 < count ? () => setState(() => _page++) : null,
                                  icon: const SlGlyph(Icons.chevron_right),
                                ),
                              ],
                            ),
                          ],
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

/// 089.
class ReportBuilderPage extends StatefulWidget {
  const ReportBuilderPage({super.key});

  @override
  State<ReportBuilderPage> createState() => _ReportBuilderPageState();
}

class _ReportBuilderPageState extends State<ReportBuilderPage> {
  String _report = 'orders';
  String _type = '';
  String _status = '';
  String _city = '';

  @override
  Widget build(BuildContext context) {
    DropdownButtonFormField<String> select(
      String label,
      String value,
      Map<String, String> options,
      ValueChanged<String> onChanged,
    ) => DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
      onChanged: (v) => onChanged(v ?? ''),
    );
    return PageBody(
      title: 'Custom Report Builder',
      subtitle: 'Create reports with custom filters',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.reportCatalogue(),
          builder: (context, data) => SlSection(
            title: '1. Select report type',
            child: Wrap(
              spacing: SlSpace.xs,
              runSpacing: SlSpace.xs,
              children: [
                for (final r in asRows(data))
                  ChoiceChip(
                    label: Text('${r['title']}'),
                    selected: _report == r['key'],
                    onSelected: (_) => setState(() => _report = '${r['key']}'),
                  ),
              ],
            ),
          ),
        ),
        SlSection(
          title: '2. Set filters',
          child: SlGrid(
            children: [
              select('Service type', _type, const {
                '': 'All services',
                'stitching': 'Stitching',
                'alteration': 'Alteration',
              }, (v) => setState(() => _type = v)),
              select('Order status', _status, {
                '': 'All statuses',
                ...orderStatuses,
              }, (v) => setState(() => _status = v)),
              TextFormField(
                initialValue: _city,
                decoration: const InputDecoration(labelText: 'City (tailor location)'),
                onChanged: (v) => _city = v.trim(),
              ),
            ],
          ),
        ),
        FilledButton.icon(
          icon: const SlGlyph(Icons.bar_chart),
          label: const Text('Generate Report'),
          onPressed: () => context.push(
            Uri(
              path: '/reports/run/$_report',
              queryParameters: {
                if (_type.isNotEmpty) 'order_type': _type,
                if (_status.isNotEmpty) 'status': _status,
                if (_city.isNotEmpty) 'city': _city,
              },
            ).toString(),
          ),
        ),
        Text(
          'Service, status and city filters apply to order based reports.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- finance

const _financeTabs = [
  ('Withdrawals', '/finance'),
  ('Refunds', '/finance/refunds'),
  ('Commissions', '/finance/commissions'),
  ('Payments', '/finance/payments'),
  ('Reports', '/reports'),
];

class WithdrawalsPage extends StatelessWidget {
  const WithdrawalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    bool open(Row$ r) => r['status'] == 'pending' || r['status'] == 'approved';
    return PageBody(
      title: 'Payouts & Withdrawals',
      subtitle: 'Approve and record tailor and rider payouts',
      tabs: const ModuleTabs(_financeTabs),
      children: [
        ResourceTable(
          id: 'withdrawals',
          query: Queries.withdrawals(),
          tabs: const [
            ('Pending', {'status': 'pending'}),
            ('Approved', {'status': 'approved'}),
            ('Paid', {'status': 'paid'}),
            ('All', {}),
          ],
          emptyTitle: 'No withdrawal requests',
          columns: [
            Col.text('Reference', 'code'),
            Col.text('User', 'user_name'),
            Col.titled('Type', 'account_type'),
            Col.money('Amount', 'amount'),
            Col('Method', (r) => Text('${SlFormat.title(r.at('method.type'))} •••• ${r.at('method.account_last4')}')),
            Col.badge('Status', 'status'),
            Col.time('Requested', 'created_at'),
          ],
          actions: [
            RowAction(
              'View account (audited)',
              Icons.visibility_outlined,
              (context, ref, row) => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Payout account'),
                  content: SizedBox(
                    width: 380,
                    height: 180,
                    child: QueryView(
                      Queries.payoutAccount('${row['id']}'),
                      builder: (_, data) => SelectionArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final e in asMap(data).entries) SlInfoRow(SlFormat.title(e.key), '${e.value ?? '—'}'),
                          ],
                        ),
                      ),
                    ),
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                ),
              ),
            ),
            RowAction(
              'Approve',
              Icons.check,
              (context, ref, row) async =>
                  perform(context, ref, Commands.reviewWithdrawal('${row['id']}', 'approve'), success: 'Approved.'),
              visible: (r) => r['status'] == 'pending',
            ),
            RowAction(
              'Mark as paid',
              Icons.payments,
              (context, ref, row) => showFormDialog(
                context,
                title: 'Record payment of ${SlFormat.money(row['amount'])}',
                fields: const [Field('reference', 'Bank / wallet transaction reference')],
                action: 'Mark paid',
                submit: (b) => Commands.reviewWithdrawal('${row['id']}', 'pay', reference: '${b['reference']}'),
              ),
              visible: open,
            ),
            RowAction(
              'Reject',
              Icons.close,
              (context, ref, row) => showFormDialog(
                context,
                title: 'Reject withdrawal',
                fields: const [Field('note', 'Reason')],
                action: 'Reject',
                submit: (b) => Commands.reviewWithdrawal('${row['id']}', 'reject', note: '${b['note']}'),
              ),
              visible: open,
            ),
          ],
        ),
      ],
    );
  }
}

enum FinanceList { refunds, commissions, payments }

class FinanceListPage extends StatelessWidget {
  const FinanceListPage(this.kind, {super.key});

  final FinanceList kind;

  @override
  Widget build(BuildContext context) {
    final (query, columns) = switch (kind) {
      FinanceList.refunds => (
        Queries.refunds(),
        [
          Col.text('Order', 'order_code'),
          Col.money('Amount', 'amount'),
          Col.text('Reason', 'reason'),
          Col.badge('Status', 'status'),
          Col.time('Processed', 'processed_at'),
        ],
      ),
      FinanceList.commissions => (
        Queries.commissions(),
        [
          Col.text('Order', 'order_code'),
          Col.text('Tailor', 'workshop_name'),
          Col.titled('Model', 'model'),
          Col.text('Rate', 'rate'),
          Col.money('Service amount', 'base_amount'),
          Col.money('Commission', 'commission_amount'),
          Col.money('Tailor share', 'tailor_amount'),
          Col.date('Date', 'created_at'),
        ],
      ),
      FinanceList.payments => (
        Queries.payments(),
        [
          Col.text('Order', 'order_code'),
          Col.titled('Method', 'method'),
          Col.money('Amount', 'amount', sort: 'amount'),
          Col.badge('Status', 'status'),
          Col.text('Reference', 'provider_reference'),
          Col.time('Paid', 'paid_at'),
        ],
      ),
    };
    return PageBody(
      title: SlFormat.title(kind.name),
      tabs: const ModuleTabs(_financeTabs),
      children: [
        ResourceTable(
          id: 'finance-${kind.name}',
          query: query,
          columns: columns,
          searchHint: kind == FinanceList.payments ? 'Search by order or reference…' : null,
          onTap: (context, row) => context.push('/orders/${row['order_id']}'),
        ),
      ],
    );
  }
}
