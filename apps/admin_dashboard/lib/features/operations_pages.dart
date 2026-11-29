/// Pickup and delivery operations (061–070).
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
import '../presentation/widgets/live_map.dart';
import '../presentation/widgets/resource_table.dart';
import 'order_pages.dart';

const _tabs = [
  ('Overview', '/operations'),
  ('Pickups', '/operations/pickups'),
  ('All Pickups', '/operations/pickups/list'),
  ('Deliveries', '/operations/deliveries'),
  ('All Deliveries', '/operations/deliveries/list'),
  ('Live Map', '/operations/live'),
  ('Failed', '/operations/failed'),
];

/// 061, 062 (kind = pickup) and 067 (kind = delivery).
class OperationsDashboardPage extends StatelessWidget {
  const OperationsDashboardPage({super.key, this.kind});

  final String? kind;

  @override
  Widget build(BuildContext context) {
    final title = switch (kind) {
      'pickup' => 'Pickup Management',
      'delivery' => 'Delivery Management',
      _ => 'Operations Management',
    };
    return PeriodPage(
      title: title,
      subtitle: 'Pickups, deliveries and completion',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.operationsDashboard(days),
          builder: (context, data) {
            final d = asMap(data);
            final byDate = <String, Map<String, dynamic>>{};
            for (final row in asRows(d['trend'])) {
              final point = byDate.putIfAbsent(
                '${row['date']}',
                () => {'date': row['date'], 'pickup': 0, 'delivery': 0},
              );
              point['${row['kind']}'] = row['count'];
            }
            final kinds = kind == null ? ['pickup', 'delivery'] : [kind!];
            return Column(
              children: [
                for (final k in kinds) ...[
                  SlGrid(
                    minWidth: 170,
                    children: [
                      SlStatCard(
                        label: 'Total ${k == 'pickup' ? 'pickups' : 'deliveries'}',
                        value: value$(d, '$k.total'),
                        icon: Icons.local_shipping_outlined,
                      ),
                      SlStatCard(
                        label: 'Completed',
                        value: value$(d, '$k.completed'),
                        icon: Icons.check_circle_outline,
                        color: SlColors.success,
                      ),
                      SlStatCard(
                        label: 'In progress',
                        value: value$(d, '$k.in_progress'),
                        icon: Icons.two_wheeler,
                        color: SlColors.warning,
                      ),
                      SlStatCard(label: 'Waiting', value: value$(d, '$k.pending'), icon: Icons.hourglass_empty),
                      SlStatCard(
                        label: 'Failed',
                        value: value$(d, '$k.failed'),
                        icon: Icons.error_outline,
                        color: SlColors.error,
                      ),
                    ],
                  ),
                  const SizedBox(height: SlSpace.md),
                ],
                SlGrid(
                  minWidth: 380,
                  children: [
                    SlSection(
                      title: 'Trend',
                      child: TrendChart(
                        rows: byDate.values.toList(),
                        series: {for (final k in kinds) SlFormat.title(k): k},
                      ),
                    ),
                    for (final k in kinds)
                      SlSection(
                        title: '${SlFormat.title(k)} Status',
                        child: DonutChart({
                          for (final s in ['completed', 'in_progress', 'assigned', 'pending', 'failed'])
                            s: d.at('$k.$s'),
                        }, caption: 'Trips'),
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

Future<void> rescheduleTask(BuildContext context, String taskId) => showFormDialog(
  context,
  title: 'Reschedule trip',
  fields: const [
    Field('scheduled_date', 'Date (YYYY-MM-DD)', type: FieldType.date),
    Field('slot_start', 'From (HH:MM)', required: false),
    Field('slot_end', 'To (HH:MM)', required: false),
  ],
  action: 'Reschedule',
  submit: (b) => Commands.rescheduleTask(taskId, b),
);

/// 063, 068 and 070.
class TaskListPage extends StatelessWidget {
  const TaskListPage({super.key, this.kind, this.failedOnly = false});

  final String? kind;
  final bool failedOnly;

  @override
  Widget build(BuildContext context) {
    final title = failedOnly
        ? 'Failed Pickup / Delivery Management'
        : 'All ${kind == 'pickup' ? 'Pickup' : 'Delivery'} Requests';
    return PageBody(
      title: title,
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'tasks-${kind ?? 'failed'}-$failedOnly',
          query: Queries.tasks().copyWith(params: {if (failedOnly) 'status': 'failed', 'kind': ?kind}),
          searchHint: 'Search by order ID, name or address…',
          tabs: failedOnly
              ? const [
                  ('All', {}),
                  ('Failed Pickups', {'kind': 'pickup'}),
                  ('Failed Deliveries', {'kind': 'delivery'}),
                ]
              : const [
                  ('All', {}),
                  ('Pending', {'status': 'pending'}),
                  ('Assigned', {'status': 'assigned'}),
                  ('Completed', {'status': 'completed'}),
                  ('Failed', {'status': 'failed'}),
                ],
          emptyTitle: failedOnly ? 'No failed trips' : 'No requests yet',
          columns: [
            Col.text('Order', 'order_code'),
            Col.titled('Type', 'kind'),
            Col.text('Customer', kind == 'pickup' ? 'origin.name' : 'destination.name'),
            Col.text('Address', kind == 'pickup' ? 'origin.address' : 'destination.address'),
            if (failedOnly) Col.text('Reason', 'failure_reason') else Col.badge('Status', 'status'),
            Col.text('Rider', 'rider_name'),
            Col.date('Scheduled', 'scheduled_date', sort: 'scheduled_date'),
          ],
          onTap: (context, row) => context.push('/operations/tasks/${row['id']}'),
          actions: [
            if (failedOnly)
              RowAction(
                'Reschedule',
                Icons.event_repeat,
                (context, ref, row) => rescheduleTask(context, '${row['id']}'),
              ),
            RowAction(
              'Follow up',
              Icons.open_in_new,
              (context, ref, row) async => context.push('/operations/tasks/${row['id']}'),
            ),
          ],
        ),
      ],
    );
  }
}

/// 066 / 069 overview of all riders on a trip.
class LiveMapPage extends ConsumerWidget {
  const LiveMapPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: 'Live Tracking Map',
      subtitle: 'Riders currently on a trip',
      tabs: const ModuleTabs(_tabs),
      actions: [
        OutlinedButton.icon(
          onPressed: () => ref.read(dataVersionProvider.notifier).bump(),
          icon: const SlGlyph(Icons.refresh),
          label: const Text('Refresh'),
        ),
      ],
      children: [
        QueryView(
          Queries.liveRiders(),
          builder: (context, data) {
            final trips = asRows(data);
            final markers = [
              for (final t in trips)
                ?MapMarker.from(MarkerKind.rider, t['latitude'], t['longitude'], '${t['rider_name']}'),
              for (final t in trips)
                ?MapMarker.from(
                  MarkerKind.destination,
                  (t['destination'] as List)[0],
                  (t['destination'] as List)[1],
                  '#${t['order_code']}',
                ),
            ];
            return WatchOrders(
              orderIds: {for (final t in trips) '${t['order_id']}'},
              child: Column(
                children: [
                  LiveMap(markers: markers, height: 420),
                  const SizedBox(height: SlSpace.md),
                  for (final t in trips)
                    ListTile(
                      leading: const SlIcon('bike'),
                      title: Text('${t['rider_name']} · #${t['order_code']} (${SlFormat.title(t['kind'])})'),
                      subtitle: Text(t['remaining_km'] == null ? 'Location unknown' : '${t['remaining_km']} km to go'),
                      trailing: SlStatusBadge(t['status']),
                      onTap: () => context.push('/operations/tasks/${t['task_id']}'),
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

/// 064, 065, 066, 069: one trip with rider assignment and tracking.
class TaskDetailPage extends ConsumerWidget {
  const TaskDetailPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return QueryView(
      Queries.task(id),
      builder: (context, data) {
        final leg = asMap(data);
        final t = asMap(leg['task']);
        final status = '${t['status']}';
        final assignable = const {'pending', 'assigned', 'accepted', 'en_route_to_origin'}.contains(status);
        final beforePickup = assignable || status == 'arrived_at_origin';
        final open = !const {'completed', 'failed', 'cancelled'}.contains(status);
        final path = [
          for (final p in (leg['path'] as List? ?? const [])) [(p as List)[0] as double? ?? 0, p[1] as double? ?? 0],
        ];
        return WatchOrders(
          orderIds: {'${t['order_id']}'},
          child: PageBody(
            back: true,
            title: '${SlFormat.title(t['kind'])} Request – #${t['order_code']}',
            subtitle: '${t['code']} · attempt ${t['attempt']}',
            actions: [
              SlStatusBadge(status),
              OutlinedButton(onPressed: () => context.push('/orders/${t['order_id']}'), child: const Text('Order')),
              if (const {'pending', 'assigned', 'accepted', 'failed'}.contains(status))
                OutlinedButton.icon(
                  onPressed: () => rescheduleTask(context, id),
                  icon: const SlGlyph(Icons.event_repeat),
                  label: const Text('Reschedule'),
                ),
              if (open)
                OutlinedButton.icon(
                  onPressed: () => showFormDialog(
                    context,
                    title: 'Rider incentive',
                    fields: [Field('amount', 'Amount', type: FieldType.decimal, initial: t['incentive'])],
                    submit: (b) => Commands.incentive(id, '${b['amount']}'),
                  ),
                  icon: const SlGlyph(Icons.add_card),
                  label: const Text('Incentive'),
                ),
              if (open && beforePickup)
                OutlinedButton.icon(
                  onPressed: () => showFormDialog(
                    context,
                    title: 'Cancel this trip?',
                    fields: const [Field('reason', 'Reason')],
                    action: 'Cancel trip',
                    submit: (b) => Commands.cancelTask(id, '${b['reason']}'),
                  ),
                  icon: const SlGlyph(Icons.cancel_outlined),
                  label: const Text('Cancel trip'),
                ),
            ],
            children: [
              SlGrid(
                minWidth: 320,
                children: [
                  _stop('Pick up from', asMap(t['origin'])),
                  _stop('Deliver to', asMap(t['destination'])),
                  SlSection(
                    title: 'Trip',
                    child: Column(
                      children: [
                        SlInfoRow('Scheduled', SlFormat.date(t['scheduled_date'])),
                        SlInfoRow('Time slot', '${t.text('slot_start')} – ${t.text('slot_end')}'),
                        SlInfoRow('Distance', t['distance_km'] == null ? '—' : '${t['distance_km']} km'),
                        SlInfoRow('Rider earning', SlFormat.money(t['earning'])),
                        SlInfoRow('Cash to collect', SlFormat.money(t['cash_to_collect'])),
                        if (t['failure_reason'] != null)
                          SlInfoRow('Failure', '${t['failure_reason']}. ${t.text('failure_note', '')}'),
                      ],
                    ),
                  ),
                  SlSection(
                    title: 'Assigned Rider',
                    child: leg['rider'] == null
                        ? Text(t.text('rider_name', 'No rider yet'))
                        : Column(
                            children: [
                              SlInfoRow('Name', leg.text('rider.name')),
                              SlInfoRow('Phone', leg.text('rider.phone')),
                              SlInfoRow(
                                'Vehicle',
                                '${leg.text('rider.vehicle')} (${leg.text('rider.vehicle_number')})',
                              ),
                              SlInfoRow('Rating', '★ ${leg.text('rider.rating')}'),
                              if (leg['eta_minutes'] != null)
                                SlInfoRow('ETA', '${leg['eta_minutes']} min (${leg['remaining_km']} km)'),
                            ],
                          ),
                  ),
                ],
              ),
              if (open && leg['latitude'] != null)
                SlSection(
                  title: 'Live Tracking',
                  trailing: const SlStatusBadge('success', label: 'Live'),
                  child: LiveMap(
                    path: path,
                    markers: [
                      ?MapMarker.from(MarkerKind.rider, leg['latitude'], leg['longitude'], 'Rider'),
                      ?MapMarker.from(MarkerKind.origin, t.at('origin.latitude'), t.at('origin.longitude'), 'Origin'),
                      ?MapMarker.from(
                        MarkerKind.destination,
                        t.at('destination.latitude'),
                        t.at('destination.longitude'),
                        'Destination',
                      ),
                    ],
                  ),
                ),
              if (assignable)
                QueryView(
                  Queries.riderCandidates(id),
                  builder: (context, data) => SlSection(
                    title: 'Rider Assignment',
                    child: Column(
                      children: [
                        for (final c in asRows(data))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: PersonAvatar('${c['name']}'),
                            title: Text('${c['name']} (${c['code']})'),
                            subtitle: Text(
                              c['eligible'] == true
                                  ? '${c['distance_km'] ?? '—'} km · ${c['workload']} active · ★ ${c['rating']} · '
                                        '${(c['score'] as num).round()}% match'
                                  : 'Not eligible: ${(c['reasons'] as List).join(', ')}',
                            ),
                            trailing: FilledButton(
                              onPressed: c['eligible'] != true || c['id'] == t['rider_id']
                                  ? null
                                  : () => showFormDialog(
                                      context,
                                      title: 'Assign ${c['name']}',
                                      fields: [
                                        Field(
                                          'reason',
                                          t['rider_id'] == null ? 'Note (optional)' : 'Reason (required)',
                                          required: t['rider_id'] != null,
                                        ),
                                      ],
                                      action: 'Assign Rider',
                                      submit: (b) => Commands.assignRider(id, '${c['id']}', b['reason'] as String?),
                                    ),
                              child: const Text('Assign'),
                            ),
                          ),
                        if (asRows(data).isEmpty) const Text('No verified riders yet.'),
                      ],
                    ),
                  ),
                ),
              SlSection(
                title: 'Timeline',
                child: Column(
                  children: [
                    for (final e in leg.rows('events'))
                      SlInfoRow(
                        SlFormat.dateTime(e['created_at']),
                        [SlFormat.title(e['status']), ?e['note']].join(' · '),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stop(String title, Row$ stop) => SlSection(
    title: title,
    child: Column(
      children: [
        SlInfoRow('Name', stop.text('name')),
        SlInfoRow('Phone', stop.text('phone')),
        SlInfoRow('Address', stop.text('address')),
      ],
    ),
  );
}
