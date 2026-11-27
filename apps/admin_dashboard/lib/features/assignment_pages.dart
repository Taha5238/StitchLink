/// Smart assignment (051–060).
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
  ('Overview', '/assignments'),
  ('Unassigned Orders', '/assignments/unassigned'),
  ('Rider Assignment', '/assignments/riders'),
  ('Auto Configuration', '/assignments/config'),
  ('History & Logs', '/assignments/history'),
];

class AssignmentDashboardPage extends StatelessWidget {
  const AssignmentDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'Assignment Management',
      subtitle: 'Smart assignment of orders to tailors and riders',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.assignmentDashboard(days),
          builder: (context, data) {
            final d = asMap(data);
            final byDate = <String, Map<String, dynamic>>{};
            for (final row in asRows(d['trend'])) {
              final point = byDate.putIfAbsent('${row['date']}', () => {'date': row['date'], 'auto': 0, 'manual': 0});
              point[row['source'] == 'manual' ? 'manual' : 'auto'] += row['count'] as int;
            }
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Assignments', value: value$(d, 'total'), icon: Icons.assignment_outlined),
                    SlStatCard(
                      label: 'Auto assigned',
                      value: value$(d, 'auto'),
                      icon: Icons.auto_awesome,
                      color: SlColors.success,
                    ),
                    SlStatCard(label: 'Manual', value: value$(d, 'manual'), icon: Icons.person_outline),
                    SlStatCard(
                      label: 'Unassigned',
                      value: value$(d, 'unassigned'),
                      icon: Icons.warning_amber,
                      color: SlColors.error,
                    ),
                    SlStatCard(
                      label: 'Acceptance',
                      value: '${d['acceptance_percent']}%',
                      icon: Icons.thumb_up_outlined,
                    ),
                    SlStatCard(
                      label: 'Avg. response (min)',
                      value: '${d['average_response_minutes'] ?? '—'}',
                      icon: Icons.timer_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 380,
                  children: [
                    SlSection(
                      title: 'Assignment Trend',
                      child: TrendChart(
                        rows: byDate.values.toList(),
                        series: const {'Auto': 'auto', 'Manual': 'manual'},
                      ),
                    ),
                    SlSection(
                      title: 'Assignment Status',
                      child: DonutChart({
                        'awaiting_acceptance': d['awaiting_acceptance'],
                        'reassigned': d['reassigned'],
                        'rejected': d['rejected'],
                        'unassigned': d['unassigned'],
                      }, caption: 'Open'),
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

class UnassignedOrdersPage extends StatelessWidget {
  const UnassignedOrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Unassigned Orders',
      subtitle: 'Orders waiting for a tailor',
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'unassigned',
          query: Queries.unassigned(),
          searchHint: 'Search by order ID…',
          emptyTitle: 'Every order has a tailor',
          columns: [
            Col('Order ID', (r) => Text('#${r['code']}')),
            Col.text('Customer', 'customer_name'),
            Col.titled('Service', 'order_type'),
            Col.date('Deadline', 'due_date', sort: 'due_date'),
            Col.badge('Priority', 'priority'),
            Col.text('Declined by', 'declined_by'),
          ],
          onTap: (context, row) => context.push('/assignments/orders/${row['id']}'),
          actions: [
            RowAction(
              'Assign',
              Icons.assignment_ind_outlined,
              (context, ref, row) async => context.push('/assignments/orders/${row['id']}'),
            ),
            RowAction(
              'Run automatic assignment',
              Icons.auto_awesome,
              (context, ref, row) async =>
                  perform(context, ref, Commands.autoAssign('${row['id']}'), success: 'Automatic assignment finished.'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Screens 053–056 and 060: recommendations, comparison, manual assignment and reassignment.
class AssignOrderPage extends ConsumerStatefulWidget {
  const AssignOrderPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<AssignOrderPage> createState() => _AssignOrderPageState();
}

class _AssignOrderPageState extends ConsumerState<AssignOrderPage> {
  final Set<String> _compare = {};

  Future<void> _assign(Row$ order, Row$ candidate) async {
    final reassign = order['workshop'] != null;
    if (reassign) {
      await showFormDialog(
        context,
        title: 'Reassign Assignment',
        message: 'Move order #${order['code']} to ${candidate['name']}?',
        fields: const [Field('reason', 'Reason (required)', type: FieldType.multiline)],
        action: 'Reassign',
        submit: (b) => Commands.assignTailor(widget.orderId, '${candidate['id']}', '${b['reason']}'),
      );
    } else {
      await showFormDialog(
        context,
        title: 'Assign to ${candidate['name']}',
        fields: const [Field('reason', 'Note (optional)', required: false)],
        action: 'Assign',
        submit: (b) => Commands.assignTailor(widget.orderId, '${candidate['id']}', b['reason'] as String?),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return QueryView(
      Queries.order(widget.orderId),
      builder: (context, data) {
        final order = asMap(data);
        return PageBody(
          back: true,
          title: 'Order Assignment – #${order['code']}',
          subtitle: '${order['title']} · due ${SlFormat.date(order['due_date'])}',
          actions: [
            SlStatusBadge(order['status']),
            OutlinedButton(
              onPressed: () => context.push('/orders/${widget.orderId}'),
              child: const Text('Order details'),
            ),
          ],
          children: [
            SlSection(title: 'Current assignment', child: Text(order.text('workshop.name', 'Unassigned'))),
            QueryView(
              Queries.tailorCandidates(widget.orderId),
              builder: (context, data) {
                final candidates = asRows(data);
                if (candidates.isEmpty) {
                  return const SlMessageState(
                    title: 'No tailor offers these services',
                    message: 'Add the service to a verified workshop first.',
                  );
                }
                final chosen = candidates.where((c) => _compare.contains(c['id'])).toList();
                return Column(
                  children: [
                    SlSection(
                      title: 'Recommended Tailors',
                      trailing: const SlStatusBadge('info', label: 'Rule based ranking'),
                      child: Column(
                        children: [
                          for (final c in candidates)
                            _CandidateTile(
                              candidate: c,
                              selected: _compare.contains(c['id']),
                              onSelect: (on) => setState(() {
                                on && _compare.length < 3 ? _compare.add('${c['id']}') : _compare.remove(c['id']);
                              }),
                              onAssign: c['eligible'] == true && c['id'] != order.at('workshop.id')
                                  ? () => _assign(order, c)
                                  : null,
                            ),
                        ],
                      ),
                    ),
                    if (chosen.length > 1) ...[const SizedBox(height: SlSpace.md), _Comparison(chosen)],
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({required this.candidate, required this.selected, required this.onSelect, this.onAssign});

  final Row$ candidate;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback? onAssign;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final eligible = c['eligible'] == true;
    final facts = [
      '★ ${c['rating']} (${c['rating_count']})',
      'Workload ${c['utilization_percent']}%',
      if (c['distance_km'] != null) '${c['distance_km']} km',
      if (c['on_time_percent'] != null) 'On time ${c['on_time_percent']}%',
    ].join('  ·  ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Checkbox(value: selected, onChanged: (v) => onSelect(v ?? false)),
      title: Wrap(
        spacing: SlSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${c['name']}'),
          SlStatusBadge(eligible ? 'success' : 'failed', label: '${(c['score'] as num).round()}% match'),
        ],
      ),
      subtitle: Text(eligible ? facts : '$facts\nNot eligible: ${(c['reasons'] as List).join(', ')}'),
      isThreeLine: !eligible,
      trailing: FilledButton(onPressed: onAssign, child: const Text('Assign')),
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison(this.candidates);

  final List<Row$> candidates;

  @override
  Widget build(BuildContext context) {
    final factors = asMap(candidates.first['breakdown']).keys.toList();
    DataRow row(String label, String Function(Row$ c) value) =>
        DataRow(cells: [DataCell(Text(label)), for (final c in candidates) DataCell(Text(value(c)))]);
    return SlSection(
      title: 'Compare Available Tailors',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            const DataColumn(label: Text('Factor')),
            for (final c in candidates) DataColumn(label: Text('${c['name']}')),
          ],
          rows: [
            row('Match score', (c) => '${c['score']}%'),
            row('Rating', (c) => '★ ${c['rating']}'),
            row('Active orders', (c) => '${c['workload']}'),
            row('Distance', (c) => c['distance_km'] == null ? '—' : '${c['distance_km']} km'),
            for (final f in factors)
              row(SlFormat.title(f), (c) => '${((c.at('breakdown.$f') as num? ?? 0) * 100).round()}%'),
          ],
        ),
      ),
    );
  }
}

/// Screen 058.
class RiderAssignmentPage extends StatelessWidget {
  const RiderAssignmentPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Rider Assignment Management',
      subtitle: 'Assign and manage riders for pickups and deliveries',
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'rider-queue',
          query: Queries.tasks(),
          tabs: const [
            ('Waiting for a rider', {'status': 'pending'}),
            ('Offered', {'status': 'assigned'}),
            ('Accepted', {'status': 'accepted'}),
            ('All open', {'open_only': 'true'}),
          ],
          emptyTitle: 'No trips in this queue',
          columns: [
            Col.text('Order', 'order_code'),
            Col.titled('Type', 'kind'),
            Col.text('Location', 'destination.address'),
            Col.date('Scheduled', 'scheduled_date', sort: 'scheduled_date'),
            Col.text('Rider', 'rider_name'),
            Col.badge('Status', 'status'),
          ],
          onTap: (context, row) => context.push('/operations/tasks/${row['id']}'),
          actions: [
            RowAction(
              'Assign rider',
              Icons.delivery_dining,
              (context, ref, row) async => context.push('/operations/tasks/${row['id']}'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Screen 057.
class AssignmentConfigPage extends ConsumerWidget {
  const AssignmentConfigPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: 'Automatic Assignment Configuration',
      subtitle: 'Hard checks always apply; weights only rank eligible tailors and riders',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.assignmentConfig(),
          builder: (context, data) {
            final c = asMap(data);
            Future<void> editRules() => showFormDialog(
              context,
              title: 'Assignment rules',
              fields: [
                Field(
                  'auto_enabled',
                  'Enable automatic assignment',
                  type: FieldType.toggle,
                  initial: c['auto_enabled'],
                ),
                Field(
                  'max_distance_km',
                  'Maximum distance (km)',
                  type: FieldType.decimal,
                  initial: c['max_distance_km'],
                ),
                Field('min_rating', 'Minimum rating', type: FieldType.decimal, initial: c['min_rating']),
                Field(
                  'max_utilization_percent',
                  'Maximum workload (%)',
                  type: FieldType.integer,
                  initial: c['max_utilization_percent'],
                ),
                Field('offer_hours', 'Hours to respond', type: FieldType.integer, initial: c['offer_hours']),
                Field(
                  'reassign_delayed_after_hours',
                  'Reassign if delayed (hours)',
                  type: FieldType.integer,
                  initial: c['reassign_delayed_after_hours'],
                ),
              ],
              submit: Commands.saveAssignmentConfig,
            );
            Future<void> editWeights(String group, String title) {
              final weights = asMap(c[group]);
              return showFormDialog(
                context,
                title: title,
                fields: [
                  for (final e in weights.entries)
                    Field(e.key, SlFormat.title(e.key), type: FieldType.integer, initial: e.value),
                ],
                submit: (b) => Commands.saveAssignmentConfig({group: b}),
              );
            }

            Widget weightCard(String group, String title) => SlSection(
              title: title,
              trailing: TextButton(onPressed: () => editWeights(group, title), child: const Text('Edit')),
              child: ShareBars({for (final e in asMap(c[group]).entries) SlFormat.title(e.key): e.value as num}),
            );
            return SlGrid(
              minWidth: 340,
              children: [
                SlSection(
                  title: 'Rules',
                  trailing: TextButton(onPressed: editRules, child: const Text('Edit')),
                  child: Column(
                    children: [
                      SlInfoRow('Automatic assignment', c['auto_enabled'] == true ? 'On' : 'Off'),
                      SlInfoRow('Maximum distance', '${c['max_distance_km']} km'),
                      SlInfoRow('Minimum rating', '${c['min_rating']}'),
                      SlInfoRow('Maximum workload', '${c['max_utilization_percent']}%'),
                      SlInfoRow('Response window', '${c['offer_hours']} hours'),
                      SlInfoRow('Reassign if delayed', '${c['reassign_delayed_after_hours']} hours'),
                    ],
                  ),
                ),
                weightCard('tailor_weights', 'Tailor ranking weights'),
                weightCard('rider_weights', 'Rider ranking weights'),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Screen 059.
class AssignmentHistoryPage extends StatelessWidget {
  const AssignmentHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Assignment History & Logs',
      subtitle: 'Complete log of assignments and changes',
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'assignment-history',
          query: Queries.assignmentHistory(),
          searchHint: 'Search by order ID…',
          filters: const [
            FilterOption('assignee_type', 'For', {'tailor': 'Tailor', 'rider': 'Rider'}),
            FilterOption('status', 'Status', {
              'offered': 'Offered',
              'accepted': 'Accepted',
              'rejected': 'Rejected',
              'expired': 'Expired',
              'reassigned': 'Reassigned',
              'cancelled': 'Cancelled',
              'completed': 'Completed',
            }),
          ],
          columns: [
            Col.time('Date & Time', 'created_at', sort: 'created_at'),
            Col.text('Order', 'order_code'),
            Col.titled('For', 'assignee_type'),
            Col.text('Assignee', 'assignee_name'),
            Col.badge('Status', 'status'),
            Col.titled('Source', 'source'),
            Col.text('Score', 'score'),
            Col.text('Reason', 'reason'),
            Col.text('Response', 'response_reason'),
            Col.text('By', 'assigned_by_name'),
          ],
          onTap: (context, row) => context.push('/orders/${row['order_id']}'),
        ),
      ],
    );
  }
}
