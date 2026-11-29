/// Pickup and delivery: scheduling, tracking, rider and confirmation (94, 108–114).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../booking/booking_model.dart';
import '../chat/chat_pages.dart';
import 'order_pages.dart';

const _legSteps = [
  ('pending', 'Scheduled'),
  ('assigned', 'Rider Assigned'),
  ('accepted', 'Rider Confirmed'),
  ('en_route_to_origin', 'Rider On the Way'),
  ('arrived_at_origin', 'Rider Arrived'),
  ('picked_up', 'Garment Collected'),
  ('en_route_to_destination', 'On the Way to Destination'),
  ('arrived_at_destination', 'Arriving'),
  ('completed', 'Completed'),
];

String legName(Object? kind) => kind == 'pickup' ? 'Pickup' : 'Delivery';

/// The legs of an order, rebuilt as the server announces changes.
class _Legs extends StatelessWidget {
  const _Legs(this.orderId, {required this.builder});

  final String orderId;
  final List<Widget> Function(BuildContext context, JsonMap order, List<JsonMap> legs) builder;

  @override
  Widget build(BuildContext context) => QueryView(
    Queries.order(orderId),
    skeletonRows: 1,
    builder: (context, order) => QueryView(
      Queries.tracking(orderId),
      builder: (context, data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: builder(context, asMap(order), asRows(data)),
      ),
    ),
  );
}

/// The newest leg that still matters: an open one, else the latest.
JsonMap? currentLeg(List<JsonMap> legs) =>
    legs.where((l) => !const {'completed', 'cancelled', 'failed'}.contains(l.at('task.status'))).firstOrNull ??
    legs.lastOrNull;

/// 94, 110 and 112.
class TrackingPage extends StatelessWidget {
  const TrackingPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => WatchOrder(
    orderId,
    child: SlPage(
      title: 'Order Tracking',
      children: [
        _Legs(
          orderId,
          builder: (context, order, legs) {
            final leg = currentLeg(legs);
            if (leg == null) {
              return [
                OrderSummaryCard(order),
                const SlMessageState(
                  title: 'Nothing on the road yet',
                  message: 'Tracking starts when a pickup or delivery is scheduled.',
                  icon: Icons.local_shipping_outlined,
                ),
                OutlinedButton(
                  onPressed: () => context.push('/orders/$orderId/timeline'),
                  child: const Text('View Order Timeline'),
                ),
              ];
            }
            final task = leg.child('task');
            final status = '${task['status']}';
            final at = _legSteps.indexWhere((s) => s.$1 == status);
            final events = leg.rows('events');
            String? when(String code) {
              final event = events.where((e) => e['status'] == code).lastOrNull;
              return event == null ? null : SlFormat.dateTime(event['created_at']);
            }

            return [
              OrderSummaryCard(order),
              const Gap(),
              if (leg['latitude'] != null || (leg['path'] as List? ?? const []).length > 1) ...[
                RouteMap(leg),
                const Gap(),
              ],
              SectionTitle('${legName(task['kind'])} for Order #${order['code']}'),
              if (leg['eta_minutes'] != null)
                SlTile(
                  title: 'Arriving in about ${leg['eta_minutes']} min',
                  subtitle: leg['remaining_km'] == null ? null : '${leg['remaining_km']} km away',
                  icon: Icons.schedule,
                )
              else
                SlTile(
                  title: 'Scheduled for ${SlFormat.date(task['scheduled_date'])}',
                  subtitle: slotText(task['slot_start'], task['slot_end']),
                  icon: Icons.event_outlined,
                ),
              const Gap(),
              if (status == 'failed')
                SlTile(
                  title: '${legName(task['kind'])} Failed',
                  subtitle: task.text('failure_note', SlFormat.title(task['failure_reason'])),
                  icon: Icons.report_problem_outlined,
                  destructive: true,
                  onTap: () => context.push('/orders/$orderId/reschedule/${task['id']}'),
                )
              else
                SlTimeline([
                  for (var i = 0; i < _legSteps.length; i++) (_legSteps[i].$2, when(_legSteps[i].$1), i <= at),
                ]),
              if (leg['rider'] != null) ...[
                const SectionTitle('Rider Details'),
                SlTile(
                  leading: PersonAvatar(leg.text('rider.name')),
                  title: leg.text('rider.name'),
                  subtitle: '★ ${leg.text('rider.rating', '—')} • ${leg.text('rider.completed_tasks', '0')} trips',
                  onTap: () => context.push('/orders/$orderId/rider/${task['id']}'),
                ),
              ],
            ];
          },
        ),
      ],
    ),
  );
}

/// The rider's travelled path and positions. No street map: no map provider has been chosen (G11).
class RouteMap extends StatelessWidget {
  const RouteMap(this.leg, {super.key});

  final JsonMap leg;

  @override
  Widget build(BuildContext context) {
    (double, double)? point(Object? lat, Object? lng) {
      final a = double.tryParse('$lat'), b = double.tryParse('$lng');
      return a == null || b == null ? null : (a, b);
    }

    final path = [
      for (final p in (leg['path'] as List? ?? const []))
        if (p is List && p.length >= 2) ?point(p[0], p[1]),
    ];
    final from = point(leg.at('task.origin.latitude'), leg.at('task.origin.longitude'));
    final to = point(leg.at('task.destination.latitude'), leg.at('task.destination.longitude'));
    final rider = point(leg['latitude'], leg['longitude']);
    return Semantics(
      label: 'Route sketch with the rider position',
      child: Container(
        height: 180,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: SlColors.ivory, borderRadius: BorderRadius.circular(SlRadius.large)),
        child: CustomPaint(
          painter: _RoutePainter(path: path, from: from, to: to, rider: rider),
        ),
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter({required this.path, this.from, this.to, this.rider});

  final List<(double, double)> path;
  final (double, double)? from;
  final (double, double)? to;
  final (double, double)? rider;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = SlColors.border;
    for (var x = 0.0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final all = [...path, ?from, ?to, ?rider];
    if (all.isEmpty) return;
    final minLat = all.map((p) => p.$1).reduce(math.min), maxLat = all.map((p) => p.$1).reduce(math.max);
    final minLng = all.map((p) => p.$2).reduce(math.min), maxLng = all.map((p) => p.$2).reduce(math.max);
    // A minimum span keeps a single point in the middle.
    final latSpan = math.max(maxLat - minLat, 0.004), lngSpan = math.max(maxLng - minLng, 0.004);
    Offset place((double, double) p) => Offset(
      size.width / 2 + (p.$2 - (minLng + maxLng) / 2) / lngSpan * (size.width - 48),
      size.height / 2 - (p.$1 - (minLat + maxLat) / 2) / latSpan * (size.height - 48),
    );
    if (path.length > 1) {
      final line = Path()..moveTo(place(path.first).dx, place(path.first).dy);
      for (final p in path.skip(1)) {
        line.lineTo(place(p).dx, place(p).dy);
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = SlColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
    void pin((double, double)? p, Color color, double radius) {
      if (p == null) return;
      canvas.drawCircle(place(p), radius + 3, Paint()..color = SlColors.surface);
      canvas.drawCircle(place(p), radius, Paint()..color = color);
    }

    pin(from, SlColors.muted, 7);
    pin(to, SlColors.primaryDark, 7);
    pin(rider, SlColors.success, 9);
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.path != path || old.rider != rider;
}

/// 111.
class RiderPage extends ConsumerWidget {
  const RiderPage(this.orderId, this.taskId, {super.key});

  final String orderId;
  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Rider Information',
    children: [
      _Legs(
        orderId,
        builder: (context, order, legs) {
          final leg = legs.where((l) => l.at('task.id') == taskId).firstOrNull;
          if (leg == null || leg['rider'] == null) {
            return const [SlMessageState(title: 'No rider assigned yet', icon: Icons.two_wheeler)];
          }
          final rider = leg.child('rider');
          final phone = rider['phone'] as String?;
          return [
            Center(
              child: rider['avatar_file_id'] != null
                  ? StoredImage('${rider['avatar_file_id']}', height: 112, radius: 56)
                  : PersonAvatar(rider.text('name'), radius: 56),
            ),
            const Gap(),
            Text(rider.text('name'), style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
            Text(
              '★ ${rider.text('rating', '—')} (${rider.text('completed_tasks', '0')} deliveries)',
              textAlign: TextAlign.center,
            ),
            const Gap(),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: phone == null
                        ? null
                        : () => useDevice(context, () => ref.read(deviceProvider).call(phone)),
                    icon: const SlGlyph(Icons.call_outlined),
                    label: const Text('Call'),
                  ),
                ),
                const Gap(SlSpace.xs),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openOrderChat(context, ref, orderId, role: 'rider'),
                    icon: const SlGlyph(Icons.chat_bubble_outline),
                    label: const Text('Chat'),
                  ),
                ),
              ],
            ),
            const Gap(SlSpace.xs),
            OutlinedButton.icon(
              onPressed: () => context.push('/orders/$orderId/tracking'),
              icon: const SlGlyph(Icons.location_on_outlined),
              label: const Text('Live Location'),
            ),
            const Gap(),
            SlSection(
              child: Column(
                children: [
                  SlInfoRow('Vehicle', rider.text('vehicle')),
                  SlInfoRow('Vehicle Number', rider.text('vehicle_number')),
                  SlInfoRow('Assigned For', '${legName(leg.at('task.kind'))} – Order #${order['code']}'),
                ],
              ),
            ),
          ];
        },
      ),
    ],
  );
}

/// 109: both legs with their schedule.
class DeliveryDetailsPage extends ConsumerWidget {
  const DeliveryDetailsPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WatchOrder(
    orderId,
    child: SlPage(
      title: 'Delivery Details',
      bottom: OutlinedButton.icon(
        onPressed: () => context.push('/orders/$orderId/support'),
        icon: const SlGlyph(Icons.call_outlined),
        label: const Text('Contact Support'),
      ),
      children: [
        _Legs(
          orderId,
          builder: (context, order, legs) {
            final address = order.child('delivery_address');
            return [
              OrderSummaryCard(order),
              const Gap(),
              SlSection(
                child: Column(
                  children: [
                    SlInfoRow(
                      'Delivery Method',
                      order['delivery_method'] == 'doorstep' ? 'Doorstep Delivery' : 'Collect from Tailor',
                    ),
                    if (address.isNotEmpty) SlInfoRow('Delivery Address', addressText(address)),
                    SlInfoRow('Expected Delivery', SlFormat.date(order['due_date'])),
                    if (order['pickup_date'] != null)
                      SlInfoRow(
                        'Pickup',
                        '${SlFormat.date(order['pickup_date'])} '
                            '${slotText(order['pickup_slot_start'], order['pickup_slot_end'])}',
                      ),
                  ],
                ),
              ),
              const SectionTitle('Trips'),
              if (legs.isEmpty) const Text('No trips have been scheduled yet.'),
              SlTiles([
                for (final leg in legs)
                  SlTile(
                    title: '${legName(leg.at('task.kind'))} • ${SlFormat.date(leg.at('task.scheduled_date'))}',
                    subtitle: slotText(leg.at('task.slot_start'), leg.at('task.slot_end')),
                    trailing: StatusBadge(leg.at('task.status')),
                    onTap: const {'pending', 'assigned', 'accepted', 'failed'}.contains(leg.at('task.status'))
                        ? () => context.push('/orders/$orderId/reschedule/${leg.at('task.id')}')
                        : () => context.push('/orders/$orderId/tracking'),
                  ),
              ]),
              const Gap(SlSpace.xs),
              const Text('Our rider will contact you before arriving.'),
            ];
          },
        ),
      ],
    ),
  );
}

/// 108 and 114: choose a new time (and address) for a waiting or failed trip.
class ReschedulePage extends ConsumerStatefulWidget {
  const ReschedulePage(this.orderId, this.taskId, {super.key});

  final String orderId;
  final String taskId;

  @override
  ConsumerState<ReschedulePage> createState() => _ReschedulePageState();
}

class _ReschedulePageState extends ConsumerState<ReschedulePage> {
  DateTime? _day;
  String? _slot;
  String? _address;

  Future<void> _submit() async {
    final day = _day;
    final slot = _slot;
    if (day == null || slot == null) return showMessage(context, 'Choose a date and a time slot.', error: true);
    final end = pickupSlots.firstWhere((s) => s.$1 == slot).$2;
    final (ok, _) = await perform(
      context,
      ref,
      Commands.rescheduleTask(widget.taskId, {
        'scheduled_date': isoDate(day),
        'slot_start': slot,
        'slot_end': end,
        'address_id': ?_address,
      }),
      success: 'New time confirmed',
    );
    if (ok && mounted) context.leave();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final value = ref.watch(queryProvider(Queries.tracking(widget.orderId)));
    final leg = value.hasValue ? asRows(value.value).where((l) => l.at('task.id') == widget.taskId).firstOrNull : null;
    final kind = leg?.at('task.kind');
    final failed = leg?.at('task.status') == 'failed';
    return SlPage(
      title: failed ? '${legName(kind)} Update' : 'Schedule ${legName(kind)}',
      bottom: SlSubmitButton('Confirm ${legName(kind)}', busy: ref.watch(actionProvider), onPressed: _submit),
      children: [
        if (failed) ...[
          SlResult(
            success: false,
            icon: Icons.local_shipping,
            title: '${legName(kind)} Failed',
            message: leg!.text('task.failure_note', SlFormat.title(leg.at('task.failure_reason'))),
          ),
          const Text('Choose a new date and time, or a different address.', textAlign: TextAlign.center),
          const Gap(),
        ] else
          const Text('Choose a convenient date and time.', textAlign: TextAlign.center),
        const Gap(),
        SlTile(
          title: '${legName(kind)} Date',
          subtitle: _day == null ? 'Select a date' : SlFormat.date(isoDate(_day!)),
          icon: Icons.calendar_today_outlined,
          onTap: () async {
            final day = await showDatePicker(
              context: context,
              initialDate: _day ?? today,
              firstDate: today,
              lastDate: today.add(const Duration(days: 30)),
            );
            if (day != null && mounted) setState(() => _day = day);
          },
        ),
        const SectionTitle('Select Time'),
        SlChoices<String>(
          options: {for (final (start, end) in pickupSlots) start: slotText(start, end)},
          value: _slot,
          onChanged: (v) => setState(() => _slot = v),
        ),
        const SectionTitle('Change Address (Optional)'),
        QueryView(
          Queries.addresses(),
          skeletonRows: 1,
          builder: (context, data) => SlTiles([
            for (final a in asRows(data))
              SlTile(
                title: a.text('title'),
                subtitle: addressText(a),
                selected: _address == a['id'],
                onTap: () => setState(() => _address = _address == a['id'] ? null : '${a['id']}'),
              ),
          ]),
        ),
      ],
    );
  }
}

/// 113.
class ConfirmDeliveryPage extends ConsumerStatefulWidget {
  const ConfirmDeliveryPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<ConfirmDeliveryPage> createState() => _ConfirmDeliveryPageState();
}

class _ConfirmDeliveryPageState extends ConsumerState<ConfirmDeliveryPage> {
  static const _checks = [
    'Received the correct garment',
    'Stitching/alteration is as requested',
    'Garment is in good condition',
  ];
  final _done = <int>{};

  Future<void> _confirm() async {
    final (ok, _) = await perform(
      context,
      ref,
      Commands.confirmDelivery(widget.orderId),
      success: 'Delivery confirmed',
    );
    if (ok && mounted) context.pushReplacement('/orders/${widget.orderId}/review');
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    widget.orderId,
    title: 'Confirm Delivery',
    bottom: (context, ref, order) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlSubmitButton(
          'Confirm Delivery',
          busy: ref.watch(actionProvider),
          onPressed: order['status'] == 'delivered' && _done.length == _checks.length ? _confirm : null,
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(
          onPressed: () => context.push('/orders/${widget.orderId}/issue'),
          child: const Text('Something Is Wrong'),
        ),
      ],
    ),
    builder: (context, ref, order) => [
      const SlGlyph(Icons.inventory_2_outlined, size: 72, color: SlColors.primary),
      const Gap(),
      Text('Did you receive your order?', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
      const Text('Please confirm that your garment arrived in good condition.', textAlign: TextAlign.center),
      const Gap(),
      OrderSummaryCard(order),
      const Gap(),
      for (var i = 0; i < _checks.length; i++)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(_checks[i]),
          value: _done.contains(i),
          onChanged: (on) => setState(() => on! ? _done.add(i) : _done.remove(i)),
        ),
    ],
  );
}
