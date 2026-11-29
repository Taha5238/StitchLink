/// Pickup and delivery trips (22–40, 83–86, 90).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/location.dart';
import '../../domain/rider_api.dart';
import 'route_map.dart';
import 'scanner.dart';

String kindName(JsonMap task) => task['kind'] == 'pickup' ? 'Pickup' : 'Delivery';

/// "Today, 11:00 AM – 1:00 PM"
String taskTime(JsonMap task) {
  final day = DateTime.tryParse('${task['scheduled_date']}');
  final today = DateUtils.dateOnly(DateTime.now());
  final when = day != null && DateUtils.isSameDay(day, today) ? 'Today' : SlFormat.date(task['scheduled_date']);
  return task['slot_start'] == null ? when : '$when, ${slotText(task['slot_start'], task['slot_end'])}';
}

/// The person the rider is heading to: the origin until the parcel is collected.
JsonMap currentStop(JsonMap task) => task.child(
  const {'picked_up', 'en_route_to_destination', 'arrived_at_destination', 'completed'}.contains(task['status'])
      ? 'destination'
      : 'origin',
);

class TaskTile extends StatelessWidget {
  const TaskTile(this.task, {super.key, this.onTap});

  final JsonMap task;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SlTile(
    leading: StoredImage(task['image_file_id'] as String?, height: 56, placeholder: Icons.inventory_2_outlined),
    title: '#${task.text('order_code')}',
    subtitle: [
      currentStop(task).text('address'),
      [taskTime(task), if (task['distance_km'] != null) '${task['distance_km']} km'].join(' • '),
    ].join('\n'),
    trailing: task['status'] == 'assigned' || task['status'] == 'accepted'
        ? Tag(kindName(task))
        : SlStatusBadge(task['status']),
    onTap: onTap ?? () => context.push('/tasks/${task['id']}'),
  );
}

/// 22 and 31 (90 when empty).
class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String _scope = 'active';
  String _kind = '';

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
          options: const {'active': 'Active', 'today': 'Today', 'history': 'History'},
          value: _scope,
          onChanged: (v) => setState(() => _scope = v),
        ),
        const Gap(SlSpace.xs),
        SlChoices<String>(
          row: true,
          options: const {'': 'All', 'pickup': 'Pickup', 'delivery': 'Delivery'},
          value: _kind,
          onChanged: (v) => setState(() => _kind = v),
        ),
        const Gap(),
        PagedView(
          Queries.tasks(_scope, _kind.isEmpty ? null : _kind),
          empty: SlMessageState(
            title: 'No Tasks',
            message: 'Accepted pickups and deliveries appear here.',
            icon: Icons.inventory_2_outlined,
            actionLabel: 'See New Requests',
            onAction: () => context.push('/requests'),
          ),
          itemBuilder: (context, task) => TaskTile(task),
        ),
      ],
    ),
  );
}

/// 23.
class RequestsPage extends StatelessWidget {
  const RequestsPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'New Requests',
    children: [
      QueryView(
        Queries.tasks('requests'),
        builder: (context, data) {
          final tasks = asRows(data);
          if (tasks.isEmpty) {
            return const SlMessageState(
              title: 'No New Requests',
              message: 'Stay online to receive pickup and delivery requests.',
              icon: Icons.inbox_outlined,
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${tasks.length} New ${tasks.length == 1 ? 'Request' : 'Requests'}',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const Gap(),
              SlTiles([for (final t in tasks) TaskTile(t)]),
            ],
          );
        },
      ),
    ],
  );
}

const rejectReasons = ['Too far away', 'Vehicle problem', 'Already busy', 'Cannot make the time', 'Other'];

Future<String?> reasonSheet(BuildContext context, String title, List<String> reasons) async {
  final reason = await chooseSheet<String>(context, title: title, options: [for (final r in reasons) (r, r, null)]);
  if (reason != 'Other' || !context.mounted) return reason;
  return textSheet(context, title: title, label: 'Reason', action: 'Continue');
}

/// 25 and 83. Returns once the request was answered.
Future<void> respondToRequest(BuildContext context, WidgetRef ref, JsonMap task) async {
  final accept = await showSlSheet<bool>(
    context,
    (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${kindName(task)} Request', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        Text('Do you want to accept this ${kindName(task).toLowerCase()} request?', textAlign: TextAlign.center),
        const Gap(),
        TaskTile(task, onTap: () {}),
        const Gap(),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const SlGlyph(Icons.check),
          label: const Text('Accept Request'),
        ),
        const Gap(SlSpace.xs),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context, false),
          icon: const SlGlyph(Icons.close),
          label: const Text('Reject Request'),
        ),
      ],
    ),
  );
  if (accept == null || !context.mounted) return;
  final id = '${task['id']}';
  if (accept) {
    await perform(context, ref, Commands.respond(id, true), success: 'Request accepted');
    return;
  }
  final reason = await reasonSheet(context, 'Reject Request', rejectReasons);
  if (reason == null || !context.mounted) return;
  final (ok, _) = await perform(context, ref, Commands.respond(id, false, reason), success: 'Request rejected');
  if (ok && context.mounted) context.leave('/requests');
}

/// Loads one trip and builds a page around it, with live updates.
class TaskScaffold extends ConsumerWidget {
  const TaskScaffold(this.taskId, {super.key, required this.title, required this.builder, this.bottom, this.actions});

  final String taskId;
  final String Function(JsonMap task) title;
  final List<Widget> Function(BuildContext context, WidgetRef ref, JsonMap task) builder;
  final Widget? Function(BuildContext context, WidgetRef ref, JsonMap task)? bottom;
  final List<Widget>? Function(BuildContext context, WidgetRef ref, JsonMap task)? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = Queries.task(taskId);
    final value = ref.watch(queryProvider(query));
    final task = value.hasValue ? asMap(value.value) : null;
    final page = SlPage(
      title: task == null ? 'Trip' : title(task),
      actions: task == null ? null : actions?.call(context, ref, task),
      bottom: task == null ? null : bottom?.call(context, ref, task),
      onRefresh: () async => ref.invalidate(queryProvider(query)),
      children: task == null
          ? [value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()]
          : builder(context, ref, task),
    );
    return task == null ? page : WatchOrder('${task['order_id']}', child: page);
  }
}

/// Where to go, who to meet and what to carry.
class TaskFacts extends ConsumerWidget {
  const TaskFacts(this.task, {super.key});

  final JsonMap task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stop = currentStop(task);
    final phone = stop['phone'] as String?;
    return SlTiles([
      SlTile(
        title: stop.text('name'),
        subtitle: stop.text('address'),
        icon: Icons.location_on_outlined,
        trailing: IconButton.outlined(
          tooltip: 'Navigate',
          onPressed: () => openNavigation(context, ref, stop),
          icon: const SlGlyph(Icons.navigation_outlined),
        ),
      ),
      if (phone != null)
        SlTile(
          title: 'Contact',
          subtitle: phone,
          icon: Icons.person_outline,
          onTap: () => context.push('/tasks/${task['id']}/contact'),
        )
      else
        const SlTile(
          title: 'Contact details',
          subtitle: 'Shown after you accept the request.',
          icon: Icons.lock_outline,
        ),
      SlSection(
        padding: const EdgeInsets.symmetric(horizontal: SlSpace.md, vertical: SlSpace.xs),
        child: Column(
          children: [
            for (final (i, (icon, label, value)) in [
              (Icons.sell_outlined, 'Order Type', '${SlFormat.title(task['order_type'])} • ${task['title']}'),
              (Icons.inventory_2_outlined, 'Items', '${task['item_count']}'),
              (Icons.schedule, '${kindName(task)} Time', taskTime(task)),
              if (task['distance_km'] != null)
                (Icons.route_outlined, 'Estimated Distance', '${task['distance_km']} km'),
              (Icons.payments_outlined, 'Your Earning', money(task['earning'])),
              if (task.number('cash_to_collect') > 0)
                (Icons.account_balance_wallet_outlined, 'Cash to Collect', money(task['cash_to_collect'])),
              if (task['notes'] != null) (Icons.description_outlined, 'Notes', task.text('notes')),
            ].indexed) ...[if (i > 0) const Divider(height: 1), SlFactRow(icon: icon, label: label, value: value)],
          ],
        ),
      ),
    ]);
  }
}

Future<void> openNavigation(BuildContext context, WidgetRef ref, JsonMap stop) {
  final lat = stop['latitude'], lng = stop['longitude'];
  final target = lat != null ? '$lat,$lng' : Uri.encodeComponent(stop.text('address'));
  return useDevice(
    context,
    () => ref.read(deviceProvider).open('https://www.google.com/maps/dir/?api=1&destination=$target'),
  );
}

const _progress = ['accepted', 'en_route_to_origin', 'arrived_at_origin', 'picked_up', 'completed'];

int _phase(Object? status) => switch (status) {
  'accepted' => 0,
  'en_route_to_origin' => 1,
  'arrived_at_origin' => 2,
  'picked_up' || 'en_route_to_destination' || 'arrived_at_destination' => 3,
  _ => _progress.length - 1,
};

/// 24, 26, 28, 30, 32, 33, 35, 39 and 40: one screen that follows the trip's state.
class TaskPage extends ConsumerWidget {
  const TaskPage(this.taskId, {super.key});

  final String taskId;

  /// Advances the trip, telling the server where the rider is.
  Future<void> _step(BuildContext context, WidgetRef ref, String action) async {
    final position = await ref.read(locationProvider.notifier).current();
    if (!context.mounted) return;
    await perform(context, ref, Commands.step(taskId, action, position));
  }

  /// 84.
  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final reason = await reasonSheet(context, 'Cancel Task', rejectReasons);
    if (reason == null || !context.mounted) return;
    final yes = await confirmSheet(
      context,
      title: 'Cancel This Task?',
      message: 'The trip will be given to another rider.',
      action: 'Yes, Cancel',
      cancel: 'Keep Task',
      destructive: true,
      icon: Icons.cancel_outlined,
    );
    if (!yes || !context.mounted) return;
    final (ok, _) = await perform(context, ref, Commands.cancel(taskId, reason), success: 'Task cancelled');
    if (ok && context.mounted) context.go('/tasks');
  }

  Widget? _bottom(BuildContext context, WidgetRef ref, JsonMap task) {
    final busy = ref.watch(actionProvider);
    final delivery = task['kind'] == 'delivery';
    Widget buttons(String label, IconData icon, VoidCallback onPressed, {String? second, VoidCallback? onSecond}) =>
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SlSubmitButton(label, icon: icon, busy: busy, onPressed: onPressed),
            if (second != null) ...[const Gap(SlSpace.xs), OutlinedButton(onPressed: onSecond, child: Text(second))],
          ],
        );
    void navigate() => context.push('/tasks/$taskId/navigate');
    return switch (task['status']) {
      'assigned' => buttons('Respond to Request', Icons.reply, () => respondToRequest(context, ref, task)),
      'accepted' => buttons(
        delivery ? 'Start Delivery' : 'Start Pickup',
        Icons.arrow_forward,
        () => _step(context, ref, 'start'),
      ),
      'en_route_to_origin' => buttons(
        'Confirm Arrival',
        Icons.check,
        () => _step(context, ref, 'arrive_origin'),
        second: 'View on Map',
        onSecond: navigate,
      ),
      'arrived_at_origin' => buttons(
        delivery ? 'Verify Picked Order' : 'Scan Order QR Code',
        Icons.qr_code_scanner,
        () => context.push('/tasks/$taskId/scan'),
      ),
      'picked_up' => buttons(
        delivery ? 'Head to Customer' : 'Head to Workshop',
        Icons.navigation,
        () => _step(context, ref, 'head_to_destination'),
      ),
      'en_route_to_destination' => buttons(
        'Confirm Arrival',
        Icons.check,
        () => _step(context, ref, 'arrive_destination'),
        second: 'View on Map',
        onSecond: navigate,
      ),
      'arrived_at_destination' => buttons(
        delivery ? 'Enter Delivery OTP' : 'Complete Drop-off',
        Icons.task_alt,
        () => context.push('/tasks/$taskId/complete'),
        second: 'Contact',
        onSecond: () => context.push('/tasks/$taskId/contact'),
      ),
      'completed' => buttons(
        'Continue to Next Task',
        Icons.arrow_forward,
        () => context.go('/tasks'),
        second: 'Payment Details',
        onSecond: () => context.push('/earnings/tasks/$taskId'),
      ),
      _ => buttons('Back to Home', Icons.home_outlined, () => context.go('/home')),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => TaskScaffold(
    taskId,
    title: (task) => switch (task['status']) {
      'assigned' => '${kindName(task)} Request Details',
      'arrived_at_origin' || 'arrived_at_destination' => 'Arrived at ${kindName(task)}',
      'completed' => '${kindName(task)} Confirmation',
      'failed' => '${kindName(task)} Failed',
      _ => 'Active ${kindName(task)}',
    },
    actions: (context, ref, task) {
      final status = task['status'];
      final open = !const {'assigned', 'completed', 'failed', 'cancelled'}.contains(status);
      if (!open) return null;
      return [
        PopupMenuButton<String>(
          tooltip: 'Task options',
          onSelected: (v) => v == 'cancel' ? _cancel(context, ref) : context.push('/tasks/$taskId/$v'),
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'contact', child: Text('Contact')),
            const PopupMenuItem(value: 'problem', child: Text('Report a Problem')),
            if (const {'accepted', 'en_route_to_origin', 'arrived_at_origin'}.contains(status))
              const PopupMenuItem(value: 'cancel', child: Text('Cancel Task')),
          ],
        ),
      ];
    },
    bottom: _bottom,
    builder: (context, ref, task) {
      final status = task['status'];
      return [
        if (status == 'completed')
          SlResult(
            title: '${kindName(task)} Successful!',
            message: 'Order #${task['order_code']} has been completed successfully.',
          )
        else if (status == 'failed')
          SlResult(
            success: false,
            title: '${kindName(task)} Not Completed',
            message: task.text('failure_note', SlFormat.title(task['failure_reason'])),
          )
        else if (status != 'assigned' && status != 'cancelled')
          SlSteps(['Accepted', 'Go to ${kindName(task)}', 'Collect', 'On the Way', 'Done'], current: _phase(status)),
        TaskTile(task, onTap: () {}),
        const Gap(),
        TaskFacts(task),
      ];
    },
  );
}

/// 27 and 34.
class NavigatePage extends ConsumerWidget {
  const NavigatePage(this.taskId, {super.key});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = ref.watch(locationProvider).position;
    return TaskScaffold(
      taskId,
      title: (task) => '${kindName(task)} Location',
      bottom: (context, ref, task) => SlSubmitButton(
        'Start Navigation',
        icon: Icons.navigation,
        onPressed: () => openNavigation(context, ref, currentStop(task)),
      ),
      builder: (context, ref, task) => [
        RouteMap(origin: task.child('origin'), destination: task.child('destination'), rider: here),
        const Gap(),
        TaskFacts(task),
      ],
    );
  }
}

/// 29, 33 and 37: the parcel's code proves the rider holds the right order.
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage(this.taskId, {super.key});

  final String taskId;

  @override
  ConsumerState<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends ConsumerState<ScanPage> {
  final _code = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit(String code) async {
    final value = code.trim();
    if (_sending || value.length < 4) return;
    _sending = true;
    final (ok, _) = await perform(context, ref, Commands.collect(widget.taskId, value), success: 'Parcel collected');
    _sending = false;
    if (ok && mounted) context.leave('/tasks/${widget.taskId}');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Scan Order QR Code',
    bottom: SlSubmitButton('Confirm Code', busy: ref.watch(actionProvider), onPressed: () => _submit(_code.text)),
    children: [
      const Text('Scan the order QR code to pick up the package.', textAlign: TextAlign.center),
      const Gap(),
      ref.watch(scannerProvider)(_submit),
      const Gap(),
      const Text('Or type the code printed under it.', textAlign: TextAlign.center),
      const Gap(SlSpace.xs),
      TextField(
        controller: _code,
        autocorrect: false,
        decoration: const InputDecoration(labelText: 'Parcel code', prefixIcon: SlGlyph(Icons.qr_code)),
        onSubmitted: _submit,
      ),
    ],
  );
}

/// 38: the delivery code, cash collection and an optional photo as proof.
class CompletePage extends ConsumerStatefulWidget {
  const CompletePage(this.taskId, {super.key});

  final String taskId;

  @override
  ConsumerState<CompletePage> createState() => _CompletePageState();
}

class _CompletePageState extends ConsumerState<CompletePage> {
  String _otp = '';
  bool _cash = false;
  List<String> _proof = const [];

  Future<void> _complete(JsonMap task) async {
    final delivery = task['kind'] == 'delivery';
    final due = task.number('cash_to_collect');
    if (delivery && _otp.length < 4) return showMessage(context, 'Enter the delivery code.', error: true);
    if (due > 0 && !_cash) return showMessage(context, 'Confirm that you collected the cash.', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.complete(widget.taskId, otp: delivery ? _otp : null, proofId: _proof.firstOrNull, cashCollected: _cash),
    );
    if (ok && mounted) context.leave('/tasks/${widget.taskId}');
  }

  @override
  Widget build(BuildContext context) => TaskScaffold(
    widget.taskId,
    title: (task) => task['kind'] == 'delivery' ? 'Verify Customer OTP' : 'Complete Drop-off',
    bottom: (context, ref, task) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlSubmitButton(
          task['kind'] == 'delivery' ? 'Verify OTP' : 'Confirm Drop-off',
          busy: ref.watch(actionProvider),
          onPressed: () => _complete(task),
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(
          onPressed: () => context.push('/tasks/${widget.taskId}/problem'),
          child: Text('${kindName(task)} Not Completed'),
        ),
      ],
    ),
    builder: (context, ref, task) => [
      if (task['kind'] == 'delivery') ...[
        const SlGlyph(Icons.lock_outline, size: 64, color: SlColors.primary),
        Text('Enter Delivery OTP', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        const Text('Ask the customer for the code to complete the delivery.', textAlign: TextAlign.center),
        const Gap(),
        SlCodeField(length: 4, onChanged: (v) => _otp = v),
        const Gap(),
      ] else
        const Text('Confirm that you handed the garment to the workshop.', textAlign: TextAlign.center),
      TaskTile(task, onTap: () {}),
      if (task.number('cash_to_collect') > 0)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text('I collected ${money(task['cash_to_collect'])} in cash'),
          value: _cash,
          onChanged: (v) => setState(() => _cash = v!),
        ),
      const SectionTitle('Photo Proof (Optional)'),
      UploadStrip(fileIds: _proof, purpose: 'proof', max: 1, onChanged: (v) => setState(() => _proof = v)),
    ],
  );
}

/// 36 and 85.
class ContactPage extends ConsumerWidget {
  const ContactPage(this.taskId, {super.key});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TaskScaffold(
    taskId,
    title: (_) => 'Contact',
    builder: (context, ref, task) {
      final stop = currentStop(task);
      final phone = stop['phone'] as String?;
      // The customer is at the start of a pickup and the end of a delivery.
      final customer = (stop['address'] == task.at('origin.address')) == (task['kind'] == 'pickup');
      final role = customer ? 'Customer' : 'Tailor';
      Widget button(IconData icon, String label, VoidCallback? onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(84),
              padding: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SlGlyph(icon, size: 28),
                const Gap(SlSpace.xs),
                // Shrinks instead of breaking a word on narrow phones.
                FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
              ],
            ),
          ),
        ),
      );
      return [
        Center(child: PersonAvatar(stop.text('name'), radius: 48)),
        const Gap(),
        Text(stop.text('name'), style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        Text(role, textAlign: TextAlign.center),
        const Gap(),
        Row(
          children: [
            button(
              Icons.call_outlined,
              'Call',
              phone == null ? null : () => useDevice(context, () => ref.read(deviceProvider).call(phone)),
            ),
            button(
              Icons.chat_bubble_outline,
              'Chat',
              () => openOrderChat(context, ref, '${task['order_id']}', role: role),
            ),
            button(
              Icons.forum_outlined,
              'WhatsApp',
              phone == null
                  ? null
                  : () => useDevice(
                      context,
                      () => ref.read(deviceProvider).open('https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}'),
                    ),
            ),
          ],
        ),
        const Gap(),
        SlTile(
          title: 'Address',
          subtitle: stop.text('address'),
          icon: Icons.location_on_outlined,
          onTap: () => openNavigation(context, ref, stop),
        ),
      ];
    },
  );
}

const _failReasons = {
  'Customer Not Available': Icons.person_off_outlined,
  'Wrong Address': Icons.wrong_location_outlined,
  'Customer Refused': Icons.block,
  'Parcel Damaged': Icons.broken_image_outlined,
  'Vehicle Breakdown': Icons.car_crash_outlined,
  'Other': Icons.more_horiz,
};

/// 40 and 86: a trip that cannot be completed.
class ProblemPage extends ConsumerStatefulWidget {
  const ProblemPage(this.taskId, {super.key});

  final String taskId;

  @override
  ConsumerState<ProblemPage> createState() => _ProblemPageState();
}

class _ProblemPageState extends ConsumerState<ProblemPage> {
  final _note = TextEditingController();
  String _reason = _failReasons.keys.first;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _fail() async {
    final yes = await confirmSheet(
      context,
      title: 'Mark as Failed?',
      message: 'The trip is closed as not completed and the platform will arrange the next step.',
      action: 'Mark as Failed',
      destructive: true,
      icon: Icons.report_problem_outlined,
    );
    if (!yes || !mounted) return;
    final note = _note.text.trim();
    final (ok, _) = await perform(context, ref, Commands.fail(widget.taskId, _reason, note.isEmpty ? null : note));
    if (ok && mounted) context.go('/tasks/${widget.taskId}');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Report a Problem',
    bottom: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlSubmitButton('Mark as Failed', busy: ref.watch(actionProvider), onPressed: _fail),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => context.push('/help/new-ticket'), child: const Text('Contact Support Instead')),
      ],
    ),
    children: [
      const Text('Select what went wrong.', textAlign: TextAlign.center),
      const Gap(),
      SlTiles([
        for (final MapEntry(key: reason, value: icon) in _failReasons.entries)
          SlTile(title: reason, icon: icon, selected: _reason == reason, onTap: () => setState(() => _reason = reason)),
      ]),
      TextField(
        controller: _note,
        minLines: 2,
        maxLines: 4,
        maxLength: 300,
        decoration: const InputDecoration(labelText: 'Details (optional)'),
      ),
    ],
  );
}
