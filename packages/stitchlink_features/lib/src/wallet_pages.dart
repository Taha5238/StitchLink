/// Earnings, reports, transactions and payouts. Tailors and riders share the same wallet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'app.dart';
import 'common.dart';
import 'shared_api.dart';

abstract final class WalletQueries {
  static Query overview() => const Query('/wallet/overview');
  static Query report(DateTime start, DateTime end) =>
      Query('/wallet/report', {'start': isoDate(start), 'end': isoDate(end)});
  static Query transactions([String? kind]) => Query('/wallet/transactions', {'kind': ?kind});
  static Query methods() => const Query('/wallet/methods');
  static Query withdrawals() => const Query('/wallet/withdrawals');
}

abstract final class WalletCommands {
  static Command saveMethod(Body body, [String? id]) =>
      id == null ? Command('POST', '/wallet/methods', body: body) : Command('PUT', '/wallet/methods/$id', body: body);
  static Command deleteMethod(String id) => Command('DELETE', '/wallet/methods/$id');
  static Command withdraw(num amount, String methodId, String key) => Command(
    'POST',
    '/wallet/withdrawals',
    body: {'amount': amount, 'payout_method_id': methodId},
    idempotencyKey: key,
  );
}

const _methodNames = {'bank': 'Bank Account', 'easypaisa': 'Easypaisa', 'jazzcash': 'JazzCash'};

String _methodTitle(JsonMap m) =>
    '${m['type'] == 'bank' ? m.text('bank_name', 'Bank Account') : _methodNames[m['type']]} •••• ${m['account_last4']}';

/// The wallet routes shared by the provider apps.
List<RouteBase> walletRoutes() => [
  page('/earnings/report/:period', (s) => EarningsReportPage(s.pathParameters['period']!)),
  page('/earnings/transactions', (_) => const TransactionsPage()),
  page('/earnings/payouts', (_) => const PayoutPage()),
  page('/earnings/methods', (_) => const PayoutMethodsPage()),
  page('/earnings/withdraw', (_) => const WithdrawPage()),
];

/// Totals and the way into every other money screen.
class EarningsOverview extends StatelessWidget {
  const EarningsOverview({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      QueryView(
        WalletQueries.overview(),
        builder: (context, data) {
          final o = asMap(data);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HeadlineCard(
                label: 'Total Earnings',
                value: money(o['this_month']),
                note: 'This Month',
                icon: Icons.payments_outlined,
              ),
              const Gap(),
              SlGrid(
                minWidth: 140,
                spacing: SlSpace.xs,
                children: [
                  Metric(
                    'Today',
                    money(o['today']),
                    icon: Icons.today_outlined,
                    stacked: true,
                    onTap: () => context.push('/earnings/report/daily'),
                  ),
                  Metric(
                    'This Week',
                    money(o['this_week']),
                    icon: Icons.date_range_outlined,
                    stacked: true,
                    onTap: () => context.push('/earnings/report/weekly'),
                  ),
                  Metric(
                    'This Month',
                    money(o['this_month']),
                    icon: Icons.calendar_month_outlined,
                    stacked: true,
                    onTap: () => context.push('/earnings/report/monthly'),
                  ),
                  Metric(
                    'All Time',
                    money(o['all_time']),
                    icon: Icons.payments_outlined,
                    stacked: true,
                    onTap: () => context.push('/earnings/transactions'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
      const Gap(),
      FilledButton.icon(
        onPressed: () => context.push('/earnings/payouts'),
        icon: const SlGlyph(Icons.account_balance_wallet_outlined),
        label: const Text('Withdraw Earnings'),
      ),
      const Gap(),
      SlTiles([
        for (final (title, icon, route) in const [
          ('Daily Earnings', Icons.today_outlined, '/earnings/report/daily'),
          ('Weekly Report', Icons.date_range_outlined, '/earnings/report/weekly'),
          ('Monthly Report', Icons.calendar_month_outlined, '/earnings/report/monthly'),
          ('Transaction History', Icons.receipt_long_outlined, '/earnings/transactions'),
          ('Payment Methods', Icons.account_balance_outlined, '/earnings/methods'),
        ])
          SlTile(title: title, icon: icon, onTap: () => context.push(route)),
      ]),
    ],
  );
}

/// Simple bars; the largest value fills the height.
class Bars extends StatelessWidget {
  const Bars(this.values, {super.key, this.height = 140});

  /// (label, value)
  final List<(String, num)> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = values.fold<num>(0, (max, v) => v.$2 > max ? v.$2 : max);
    final every = values.isEmpty ? 1 : (values.length / 8).ceil();
    return SizedBox(
      height: height + 22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Semantics(
                label: '${values[i].$1}: ${values[i].$2}',
                excludeSemantics: true,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      height: top == 0 ? 2 : (values[i].$2 / top * height).clamp(2, height).toDouble(),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                    SizedBox(
                      height: 22,
                      child: i % every == 0
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(values[i].$1, style: const TextStyle(fontSize: 10)),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// The first and last day of the period containing [anchor].
(DateTime, DateTime) periodRange(String period, DateTime anchor) {
  final day = DateTime(anchor.year, anchor.month, anchor.day);
  return switch (period) {
    'daily' => (day, day),
    'weekly' => (
      DateTime(day.year, day.month, day.day - day.weekday + 1),
      DateTime(day.year, day.month, day.day - day.weekday + 7),
    ),
    _ => (DateTime(day.year, day.month), DateTime(day.year, day.month + 1, 0)),
  };
}

class EarningsReportPage extends StatefulWidget {
  const EarningsReportPage(this.period, {super.key});

  /// `daily`, `weekly` or `monthly`.
  final String period;

  @override
  State<EarningsReportPage> createState() => _EarningsReportPageState();
}

class _EarningsReportPageState extends State<EarningsReportPage> {
  DateTime _anchor = DateTime.now();

  void _move(int steps) => setState(() {
    final a = _anchor;
    _anchor = switch (widget.period) {
      'daily' => DateTime(a.year, a.month, a.day + steps),
      'weekly' => DateTime(a.year, a.month, a.day + 7 * steps),
      _ => DateTime(a.year, a.month + steps),
    };
  });

  @override
  Widget build(BuildContext context) {
    final (start, end) = periodRange(widget.period, _anchor);
    final title = switch (widget.period) {
      'daily' => 'Daily Earnings',
      'weekly' => 'Weekly Earnings Report',
      _ => 'Monthly Earnings Report',
    };
    final label = widget.period == 'daily'
        ? SlFormat.date(isoDate(start))
        : '${SlFormat.date(isoDate(start))} – ${SlFormat.date(isoDate(end))}';
    final current = !end.isBefore(DateUtils.dateOnly(DateTime.now()));
    return SlPage(
      title: title,
      children: [
        Row(
          children: [
            IconButton(tooltip: 'Previous period', onPressed: () => _move(-1), icon: const SlGlyph(Icons.chevron_left)),
            Expanded(child: Text(label, textAlign: TextAlign.center)),
            IconButton(
              tooltip: 'Next period',
              onPressed: current ? null : () => _move(1),
              icon: const SlGlyph(Icons.chevron_right),
            ),
          ],
        ),
        const Gap(),
        QueryView(
          WalletQueries.report(start, end),
          builder: (context, data) {
            final r = asMap(data);
            final change = r['change_percent'];
            final series = r.rows('series');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SlSection(
                  child: Column(
                    children: [
                      Text(money(r['net']), style: Theme.of(context).textTheme.headlineSmall),
                      const Text('Net Earnings'),
                      if (change != null)
                        SlStatusBadge(
                          (change as num) >= 0 ? 'success' : 'failed',
                          label: '${change >= 0 ? '+' : ''}$change% from the previous period',
                        ),
                    ],
                  ),
                ),
                const Gap(),
                SlSection(
                  child: Column(
                    children: [
                      if (r.number('order_count') > 0 || r.number('pickups') + r.number('deliveries') == 0) ...[
                        SlInfoRow('Orders Completed (${r['order_count']})', money(r['gross'])),
                        SlInfoRow('Platform Commission', '- ${money(r['commission'])}'),
                        SlInfoRow('Average per Order', money(r['average_per_order'])),
                      ] else ...[
                        SlInfoRow('Pickups', '${r['pickups']}'),
                        SlInfoRow('Deliveries', '${r['deliveries']}'),
                        SlInfoRow('Trip Earnings', money(r['task_earnings'])),
                        SlInfoRow('Incentives', money(r['incentives'])),
                      ],
                      const Divider(),
                      SlInfoRow('Net Earnings', money(r['net']), emphasise: true),
                    ],
                  ),
                ),
                if (series.length > 1) ...[
                  const SectionTitle('Trend'),
                  Bars([
                    for (final p in series)
                      (
                        widget.period == 'weekly'
                            ? _weekdayNames[(DateTime.parse('${p['date']}').weekday - 1)]
                            : '${DateTime.parse('${p['date']}').day}',
                        p.number('amount'),
                      ),
                  ]),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

const _entryNames = {
  'order_earning': 'Order Earnings',
  'commission': 'Platform Commission',
  'task_earning': 'Trip Earnings',
  'incentive': 'Incentive',
  'withdrawal': 'Payout',
  'withdrawal_reversal': 'Payout Returned',
  'adjustment': 'Adjustment',
};

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  String _kind = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Transaction History',
    children: [
      SlChoices<String>(
        row: true,
        options: const {'': 'All', 'earnings': 'Earnings', 'payouts': 'Payouts', 'deductions': 'Deductions'},
        value: _kind,
        onChanged: (v) => setState(() => _kind = v),
      ),
      const Gap(),
      PagedView(
        WalletQueries.transactions(_kind.isEmpty ? null : _kind),
        empty: const SlMessageState(title: 'No transactions yet', icon: Icons.receipt_long_outlined),
        itemBuilder: (context, t) {
          final amount = t.number('amount');
          return SlTile(
            title: _entryNames[t['entry_type']] ?? SlFormat.title(t['entry_type']),
            subtitle: '${t.text('description')}\n${SlFormat.dateTime(t['created_at'])}',
            icon: amount >= 0 ? Icons.south_west : Icons.north_east,
            iconColor: amount >= 0 ? SlColors.success : SlColors.error,
            trailing: Text(
              '${amount >= 0 ? '+ ' : ''}${money(t['amount'])}',
              style: TextStyle(color: amount >= 0 ? SlColors.success : SlColors.error, fontWeight: FontWeight.w600),
            ),
          );
        },
      ),
    ],
  );
}

class PayoutPage extends StatelessWidget {
  const PayoutPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Payout Dashboard',
    bottom: FilledButton(onPressed: () => context.push('/earnings/withdraw'), child: const Text('Withdraw Earnings')),
    children: [
      QueryView(
        WalletQueries.overview(),
        builder: (context, data) {
          final o = asMap(data);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HeadlineCard(
                label: 'Available for Withdrawal',
                value: money(o['available']),
                icon: Icons.account_balance_wallet_outlined,
              ),
              const Gap(),
              SlGrid(
                minWidth: 140,
                spacing: SlSpace.xs,
                children: [
                  Metric('Total Earned', money(o['all_time']), icon: Icons.payments_outlined, stacked: true),
                  Metric(
                    'Total Withdrawn',
                    money(o['total_withdrawn']),
                    icon: Icons.account_balance_outlined,
                    stacked: true,
                  ),
                ],
              ),
            ],
          );
        },
      ),
      const Gap(),
      SlTile(
        title: 'Payment Methods',
        icon: Icons.account_balance_outlined,
        onTap: () => context.push('/earnings/methods'),
      ),
      const SectionTitle('Withdrawal Requests'),
      PagedView(
        WalletQueries.withdrawals(),
        empty: const Text('No withdrawals yet.'),
        itemBuilder: (context, w) => SlTile(
          title: money(w['amount']),
          subtitle: [
            '#${w['code']} • ${SlFormat.date(w['created_at'])}',
            if (w['note'] != null) '${w['note']}',
            if (w['reference'] != null) 'Reference ${w['reference']}',
          ].join('\n'),
          trailing: SlStatusBadge(w['status']),
        ),
      ),
    ],
  );
}

class PayoutMethodsPage extends ConsumerWidget {
  const PayoutMethodsPage({super.key});

  Future<void> _edit(BuildContext context, [JsonMap? method]) =>
      showSlSheet<void>(context, (context) => _MethodForm(method));

  Future<void> _delete(BuildContext context, WidgetRef ref, String id) async {
    final yes = await confirmSheet(
      context,
      title: 'Remove Payment Method?',
      message: 'You cannot withdraw to it after removing it.',
      action: 'Remove',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (yes && context.mounted) await perform(context, ref, WalletCommands.deleteMethod(id), success: 'Removed');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Payment Methods',
    bottom: OutlinedButton.icon(
      onPressed: () => _edit(context),
      icon: const SlGlyph(Icons.add),
      label: const Text('Add New Payment Method'),
    ),
    children: [
      QueryView(
        WalletQueries.methods(),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) {
            return const SlMessageState(title: 'No payment methods', icon: Icons.account_balance_outlined);
          }
          return SlTiles([
            for (final m in rows)
              SlTile(
                title: _methodTitle(m),
                subtitle: '${m['account_title']}${m.flag('is_primary') ? ' • Primary' : ''}',
                icon: m['type'] == 'bank' ? Icons.account_balance_outlined : Icons.phone_android,
                trailing: IconButton(
                  tooltip: 'Remove payment method',
                  onPressed: () => _delete(context, ref, '${m['id']}'),
                  icon: const SlGlyph(Icons.delete_outline),
                ),
                onTap: () => _edit(context, m),
              ),
          ]);
        },
      ),
    ],
  );
}

/// The server never returns a full account number, so editing asks for it again.
class _MethodForm extends ConsumerStatefulWidget {
  const _MethodForm(this.method);

  final JsonMap? method;

  @override
  ConsumerState<_MethodForm> createState() => _MethodFormState();
}

class _MethodFormState extends ConsumerState<_MethodForm> {
  late String _type = widget.method?.text('type') ?? 'bank';
  late final _title = TextEditingController(text: widget.method?.text('account_title', ''));
  late final _bank = TextEditingController(text: widget.method?.text('bank_name', ''));
  final _number = TextEditingController();
  late bool _primary = widget.method?.flag('is_primary') ?? true;

  @override
  void dispose() {
    for (final c in [_title, _bank, _number]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().length < 2 || _number.text.trim().length < 6) {
      return showMessage(context, 'Enter the account title and number.', error: true);
    }
    final (ok, _) = await perform(
      context,
      ref,
      WalletCommands.saveMethod({
        'type': _type,
        'account_title': _title.text.trim(),
        'account_number': _number.text.trim(),
        if (_type == 'bank') 'bank_name': _bank.text.trim(),
        'is_primary': _primary,
      }, widget.method?['id'] as String?),
      success: 'Payment method saved',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Payment Method', style: Theme.of(context).textTheme.titleLarge),
      const Gap(),
      SlChoices<String>(options: _methodNames, value: _type, onChanged: (v) => setState(() => _type = v)),
      const Gap(),
      if (_type == 'bank') ...[
        TextField(
          controller: _bank,
          decoration: const InputDecoration(labelText: 'Bank Name'),
        ),
        const Gap(),
      ],
      TextField(
        controller: _title,
        decoration: const InputDecoration(labelText: 'Account Title'),
      ),
      const Gap(),
      TextField(
        controller: _number,
        keyboardType: TextInputType.text,
        decoration: InputDecoration(labelText: _type == 'bank' ? 'Account Number' : 'Mobile Account Number'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Use as primary'),
        value: _primary,
        onChanged: (v) => setState(() => _primary = v),
      ),
      SlSubmitButton('Save', busy: ref.watch(actionProvider), onPressed: _save),
    ],
  );
}

class WithdrawPage extends ConsumerStatefulWidget {
  const WithdrawPage({super.key});

  @override
  ConsumerState<WithdrawPage> createState() => _WithdrawPageState();
}

class _WithdrawPageState extends ConsumerState<WithdrawPage> {
  final _amount = TextEditingController();
  final _key = 'withdraw-${DateTime.now().microsecondsSinceEpoch}';
  String? _method;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _request(String method) async {
    final amount = num.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) return showMessage(context, 'Enter an amount.', error: true);
    final yes = await confirmSheet(
      context,
      title: 'Request Withdrawal?',
      message: 'Withdraw ${money(amount)} to your selected account.',
      action: 'Request Withdrawal',
      icon: Icons.account_balance_wallet_outlined,
    );
    if (!yes || !mounted) return;
    final (ok, _) = await perform(
      context,
      ref,
      WalletCommands.withdraw(amount, method, '$_key-$amount'),
      success: 'Withdrawal requested',
    );
    if (ok && mounted) context.leave('/earnings/payouts');
  }

  @override
  Widget build(BuildContext context) {
    final methods = ref.watch(queryProvider(WalletQueries.methods()));
    final rows = methods.hasValue ? asRows(methods.value) : const <JsonMap>[];
    final selected = _method ?? (rows.where((m) => m.flag('is_primary')).firstOrNull ?? rows.firstOrNull)?['id'];
    return SlPage(
      title: 'Withdrawal Request',
      bottom: SlSubmitButton(
        'Request Withdrawal',
        busy: ref.watch(actionProvider),
        onPressed: selected == null ? null : () => _request('$selected'),
      ),
      children: [
        QueryView(
          WalletQueries.overview(),
          skeletonRows: 1,
          builder: (context, data) {
            final available = asMap(data).number('available');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SlSection(
                  child: Column(
                    children: [
                      const Text('Available Balance'),
                      Text(money(asMap(data)['available']), style: Theme.of(context).textTheme.headlineSmall),
                    ],
                  ),
                ),
                const Gap(),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Withdrawal Amount (PKR)'),
                ),
                const Gap(SlSpace.xs),
                Wrap(
                  spacing: SlSpace.xs,
                  children: [
                    for (final part in const [1000, 5000, 10000])
                      if (part <= available)
                        ActionChip(label: Text(money(part)), onPressed: () => _amount.text = '$part'),
                    if (available > 0)
                      ActionChip(label: const Text('All'), onPressed: () => _amount.text = '$available'),
                  ],
                ),
              ],
            );
          },
        ),
        const SectionTitle('Withdraw to'),
        if (methods.hasValue && rows.isEmpty)
          OutlinedButton(onPressed: () => context.push('/earnings/methods'), child: const Text('Add a Payment Method')),
        SlTiles([
          for (final m in rows)
            SlTile(
              title: _methodTitle(m),
              subtitle: m.text('account_title'),
              selected: m['id'] == selected,
              onTap: () => setState(() => _method = '${m['id']}'),
            ),
        ]),
      ],
    );
  }
}
