/// Deadline and SLA management (071–080).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';
import 'order_pages.dart';

const _tabs = [
  ('Overview', '/deadlines'),
  ('Approaching', '/deadlines/approaching'),
  ('At Risk', '/deadlines/at-risk'),
  ('Delayed', '/deadlines/delayed'),
  ('Urgent', '/deadlines/urgent'),
  ('Escalations', '/deadlines/escalations'),
  ('Extensions', '/deadlines/extensions'),
  ('Workload', '/deadlines/workload'),
  ('Alert Settings', '/deadlines/alerts'),
];

class DeadlineDashboardPage extends ConsumerWidget {
  const DeadlineDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PeriodPage(
      title: 'Deadline Management',
      subtitle: 'Monitor order deadlines, SLA and potential risks',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            icon: const SlGlyph(Icons.radar),
            label: const Text('Run risk scan now'),
            onPressed: () => perform(context, ref, Commands.scanDeadlines, success: 'Scan complete.'),
          ),
        ),
        QueryView(
          Queries.deadlineDashboard(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Total Orders', value: value$(d, 'total_orders'), icon: Icons.receipt_long),
                    SlStatCard(
                      label: 'On Time',
                      value: value$(d, 'on_time'),
                      icon: Icons.verified_outlined,
                      color: SlColors.success,
                    ),
                    SlStatCard(
                      label: 'At Risk',
                      value: value$(d, 'at_risk'),
                      icon: Icons.warning_amber,
                      color: SlColors.warning,
                    ),
                    SlStatCard(
                      label: 'Delayed',
                      value: value$(d, 'delayed'),
                      icon: Icons.error_outline,
                      color: SlColors.error,
                    ),
                    SlStatCard(
                      label: 'SLA performance',
                      value: d['sla_percent'] == null ? '—' : '${d['sla_percent']}%',
                      icon: Icons.speed,
                    ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 380,
                  children: [
                    SlSection(
                      title: 'Deadline Trend',
                      child: TrendChart(rows: asRows(d['trend']), series: const {'On Time': 'on_time', 'Late': 'late'}),
                    ),
                    SlSection(
                      title: 'Active orders by risk',
                      child: DonutChart(asMap(d['risk_levels']), caption: 'Active'),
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

/// 072, 073, 077: lists computed from live risk scores.
class RiskOrdersPage extends StatefulWidget {
  const RiskOrdersPage(this.view, {super.key});

  /// approaching | at_risk | delayed | urgent
  final String view;

  @override
  State<RiskOrdersPage> createState() => _RiskOrdersPageState();
}

class _RiskOrdersPageState extends State<RiskOrdersPage> {
  int _hours = 48;
  String? _level;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (widget.view) {
      'approaching' => ('Orders Approaching Deadline', 'Orders that will be due soon and need attention'),
      'delayed' => ('Delayed Orders Management', 'Orders that have missed their deadline'),
      'urgent' => ('Urgent Order Escalation', 'High priority orders that need immediate attention'),
      _ => ('At-Risk Orders', 'Orders likely to miss the deadline based on current progress'),
    };
    return PageBody(
      title: title,
      subtitle: subtitle,
      tabs: const ModuleTabs(_tabs),
      actions: [
        if (widget.view == 'approaching')
          DropdownButton<int>(
            value: _hours,
            items: const [
              DropdownMenuItem(value: 24, child: Text('Next 24 Hours')),
              DropdownMenuItem(value: 48, child: Text('Next 48 Hours')),
              DropdownMenuItem(value: 168, child: Text('Next 7 Days')),
            ],
            onChanged: (v) => setState(() => _hours = v ?? 48),
          ),
        if (widget.view == 'at_risk')
          Wrap(
            spacing: SlSpace.xs,
            children: [
              for (final level in [null, 'high', 'medium', 'low'])
                ChoiceChip(
                  label: Text(level == null ? 'All' : SlFormat.title(level)),
                  selected: _level == level,
                  onSelected: (_) => setState(() => _level = level),
                ),
            ],
          ),
      ],
      children: [
        QueryView(
          Queries.riskOrders(widget.view, hours: _hours),
          builder: (context, data) {
            final rows = asRows(data).where((r) => _level == null || r['risk_level'] == _level).toList();
            if (rows.isEmpty) return const SlMessageState(title: 'Nothing needs attention', icon: Icons.task_alt);
            return SlSection(
              title: '${rows.length} orders',
              child: Column(
                children: [
                  for (final r in rows)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('#${r['code']} · ${r['customer_name']} · ${r['workshop_name'] ?? 'Unassigned'}'),
                      subtitle: Text(
                        [
                          '${SlFormat.title(r['order_type'])} due ${SlFormat.date(r['due_date'])}',
                          '${r['risk_reason']}',
                        ].join(' · '),
                      ),
                      trailing: Wrap(
                        spacing: SlSpace.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [Text('${r['risk_score']}%'), SlStatusBadge(r['risk_level'])],
                      ),
                      onTap: () => context.push('/deadlines/orders/${r['id']}'),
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

/// 074 and 079.
class DeadlineDetailPage extends ConsumerWidget {
  const DeadlineDetailPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QueryView(
      Queries.riskOrder(id),
      builder: (context, data) {
        final r = asMap(data);
        return PageBody(
          back: true,
          title: 'Order Deadline Details – #${r['code']}',
          subtitle: '${r['title']}',
          actions: [
            SlStatusBadge(r['risk_level'], label: 'Risk ${r['risk_score']}%'),
            OutlinedButton.icon(
              icon: const SlGlyph(Icons.assignment_ind_outlined),
              label: const Text('Reassign Tailor'),
              onPressed: () => context.push('/assignments/orders/$id'),
            ),
            FilledButton.icon(
              icon: const SlGlyph(Icons.trending_up),
              label: const Text('Escalate to Manager'),
              onPressed: () => _escalate(context, ref),
            ),
          ],
          children: [
            SlGrid(
              minWidth: 320,
              children: [
                SlSection(
                  title: 'Order',
                  child: Column(
                    children: [
                      SlInfoRow('Customer', r.text('customer_name')),
                      SlInfoRow('Tailor', r.text('workshop_name', 'Unassigned')),
                      SlInfoRow('Due date', SlFormat.date(r['due_date'])),
                      SlInfoRow('Time remaining', r['delayed'] == true ? 'Overdue' : '${r['hours_left']} hours'),
                      SlInfoRow('Reason', r.text('risk_reason')),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Production Progress',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SlInfoRow('Status', SlFormat.title(r['status'])),
                      SlInfoRow('Stage', SlFormat.title(r['stage'])),
                      const SizedBox(height: SlSpace.xs),
                      LinearProgressIndicator(value: (r['progress'] as num) / 100, minHeight: 10),
                      Text('${r['progress']}%'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _escalate(BuildContext context, WidgetRef ref) async {
    final Map<String, String> managers;
    try {
      final page = await ref.read(adminRepositoryProvider).page(Queries.adminUsers());
      managers = {
        for (final user in page.items)
          if ((user['permissions'] as List).contains('deadlines:write')) '${user['id']}': '${user['full_name']}',
      };
    } catch (error) {
      if (context.mounted) showMessage(context, '$error', error: true);
      return;
    }
    if (!context.mounted) return;
    await showFormDialog(
      context,
      title: 'Escalate to Manager',
      fields: [
        Field('manager_id', 'Manager', type: FieldType.select, options: managers),
        const Field('note', 'Escalation reason', type: FieldType.multiline),
      ],
      action: 'Escalate',
      submit: (b) => Commands.escalate(id, '${b['manager_id']}', '${b['note']}'),
    );
  }
}

/// Open alerts, including escalations (079).
class EscalationsPage extends StatelessWidget {
  const EscalationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    bool open(Row$ r) => r['status'] != 'resolved';
    Future<void> act(BuildContext context, Row$ row, String status, String title) => showFormDialog(
      context,
      title: title,
      fields: const [Field('note', 'Resolution note', type: FieldType.multiline)],
      submit: (b) => Commands.alertAction('${row['id']}', status, '${b['note']}'),
    );
    return PageBody(
      title: 'Deadline Alerts & Escalations',
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'deadline-alerts',
          query: Queries.deadlineAlerts(),
          tabs: const [
            ('Escalations', {'alert_type': 'escalation'}),
            ('Open', {'status': 'open'}),
            ('In Resolution', {'status': 'in_resolution'}),
            ('Resolved', {'status': 'resolved'}),
          ],
          emptyTitle: 'No alerts',
          columns: [
            Col.text('Order', 'order_code'),
            Col.text('Customer', 'customer_name'),
            Col.text('Tailor', 'workshop_name'),
            Col.badge('Alert', 'alert_type'),
            Col('Risk', (r) => Text('${r['risk_score']}%'), sort: 'risk_score'),
            Col.text('Reason', 'reason'),
            Col.badge('Status', 'status'),
            Col.date('Due', 'due_date'),
          ],
          onTap: (context, row) => context.push('/deadlines/orders/${row['order_id']}'),
          actions: [
            RowAction(
              'Start resolving',
              Icons.play_arrow,
              (context, ref, row) => act(context, row, 'in_resolution', 'Start resolving'),
              visible: (r) => r['status'] == 'open',
            ),
            RowAction(
              'Resolve',
              Icons.check,
              (context, ref, row) => act(context, row, 'resolved', 'Resolve alert'),
              visible: open,
            ),
          ],
        ),
      ],
    );
  }
}

/// 078.
class ExtensionsPage extends StatelessWidget {
  const ExtensionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    bool pending(Row$ r) => r['status'] == 'pending';
    return PageBody(
      title: 'Deadline Extension Approval',
      subtitle: 'Manage deadline extension requests',
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'extensions',
          query: Queries.extensions(),
          tabs: const [
            ('Pending', {'status': 'pending'}),
            ('Approved', {'status': 'approved'}),
            ('Rejected', {'status': 'rejected'}),
          ],
          emptyTitle: 'No requests',
          columns: [
            Col.text('Order', 'order_code'),
            Col.text('Customer', 'customer_name'),
            Col.text('Requested By', 'workshop_name'),
            Col.date('Current Due', 'current_due'),
            Col.date('Requested Due', 'requested_due'),
            Col.text('Reason', 'reason'),
            Col.badge('Status', 'status'),
          ],
          actions: [
            RowAction('Approve', Icons.check, (context, ref, row) async {
              final ok = await confirm(
                context,
                title: 'Approve extension?',
                message: 'Order #${row['order_code']} will be due ${SlFormat.date(row['requested_due'])}.',
                action: 'Approve',
              );
              if (ok && context.mounted) {
                await perform(
                  context,
                  ref,
                  Commands.reviewExtension('${row['id']}', true, null),
                  success: 'Extension approved.',
                );
              }
            }, visible: pending),
            RowAction(
              'Reject',
              Icons.close,
              (context, ref, row) => showFormDialog(
                context,
                title: 'Reject extension',
                fields: const [Field('note', 'Reason')],
                action: 'Reject',
                submit: (b) => Commands.reviewExtension('${row['id']}', false, '${b['note']}'),
              ),
              visible: pending,
            ),
          ],
        ),
      ],
    );
  }
}

/// 075 and 076.
class WorkloadPage extends StatelessWidget {
  const WorkloadPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Tailor Workload & Capacity',
      subtitle: 'Monitor tailor workload, capacity and availability',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.workload(),
          builder: (context, data) {
            final rows = asRows(data);
            final overloaded = rows.where((r) => r['status'] == 'overloaded').length;
            final average = rows.isEmpty
                ? 0
                : rows.fold<num>(0, (s, r) => s + (r['utilization_percent'] as num)) / rows.length;
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Verified tailors', value: '${rows.length}', icon: Icons.groups),
                    SlStatCard(label: 'Avg. utilisation', value: '${average.round()}%', icon: Icons.speed),
                    SlStatCard(
                      label: 'Overloaded',
                      value: '$overloaded',
                      icon: Icons.warning_amber,
                      color: SlColors.error,
                    ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlSection(
                  title: 'Capacity',
                  child: Column(
                    children: [
                      if (rows.isEmpty) const Text('No verified tailors yet.'),
                      for (final r in rows)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: PersonAvatar('${r['name']}'),
                          title: Text('${r['name']} (${r['code']})'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r['current_orders']} of ${r['weekly_capacity']} per week'),
                              LinearProgressIndicator(
                                value: ((r['utilization_percent'] as num) / 100).clamp(0, 1).toDouble(),
                              ),
                            ],
                          ),
                          trailing: SlStatusBadge(r['status']),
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

/// 080.
class DeadlineSettingsPage extends StatelessWidget {
  const DeadlineSettingsPage({super.key});

  static const _alertLabels = {
    'reminder': 'Deadline Reminder Alerts',
    'at_risk': 'At-Risk Order Alerts',
    'delayed': 'Delay Alerts',
    'extension': 'Extension Request Notifications',
    'escalation': 'Escalation Notifications',
  };

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Deadline Alerts & Notification Configuration',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.deadlineConfig(),
          builder: (context, data) {
            final c = asMap(data);
            final alerts = asMap(c['alerts']);
            return Consumer(
              builder: (context, ref, _) => SlGrid(
                minWidth: 360,
                children: [
                  SlSection(
                    title: 'Alerts',
                    child: Column(
                      children: [
                        for (final e in _alertLabels.entries)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(e.value),
                            value: alerts[e.key] == true,
                            onChanged: (on) => perform(
                              context,
                              ref,
                              Commands.saveDeadlineConfig({
                                'alerts': {...alerts, e.key: on},
                              }),
                              success: 'Saved.',
                            ),
                          ),
                      ],
                    ),
                  ),
                  SlSection(
                    title: 'Alert Settings',
                    trailing: TextButton(
                      child: const Text('Edit'),
                      onPressed: () => showFormDialog(
                        context,
                        title: 'Alert Settings',
                        fields: [
                          for (final (key, label) in const [
                            ('reminder_hours', 'Reminder before deadline (hours)'),
                            ('approaching_hours', 'Approaching window (hours)'),
                            ('at_risk_threshold', 'At-risk threshold (%)'),
                            ('escalation_threshold', 'Escalation threshold (%)'),
                          ])
                            Field(key, label, type: FieldType.integer, initial: c[key]),
                        ],
                        submit: Commands.saveDeadlineConfig,
                      ),
                    ),
                    child: Column(
                      children: [
                        SlInfoRow('Reminder before deadline', '${c['reminder_hours']} hours'),
                        SlInfoRow('Approaching window', '${c['approaching_hours']} hours'),
                        SlInfoRow('At-risk threshold', '≥ ${c['at_risk_threshold']}%'),
                        SlInfoRow('Escalation threshold', '≥ ${c['escalation_threshold']}%'),
                      ],
                    ),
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
