/// Production and work progress (31–40), with fittings and revisions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/tailor_api.dart';
import '../home/home_pages.dart';
import '../orders/order_pages.dart';

/// 31.
class ProductionPage extends ConsumerWidget {
  const ProductionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    titleWidget: const SlLogo(height: 24),
    actions: notificationActions(context, ref),
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: [
      const WelcomeHeader(),
      const Gap(),
      QueryView(
        Queries.productionDashboard(),
        builder: (context, data) {
          final d = asMap(data);
          final today = d.rows('today');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlGrid(
                minWidth: 90,
                spacing: SlSpace.xs,
                children: [
                  Metric('In Production', '${d['in_production']}', icon: Icons.design_services_outlined, stacked: true),
                  Metric('Ready for Pickup', '${d['ready']}', icon: Icons.check_circle_outline, stacked: true),
                  Metric('Due Today', '${d['due_today']}', icon: Icons.schedule, stacked: true),
                ],
              ),
              const Gap(),
              SlBanner(
                art: SlArtwork.mannequin,
                artFirst: true,
                title: 'Continue Your Stitching Work',
                subtitle: 'Keep orders on track and meet deadlines.',
                action: 'View Orders',
                onPressed: () => context.go('/orders'),
              ),
              const SectionTitle("Today's Work"),
              if (today.isEmpty)
                const SlMessageState(title: 'Nothing scheduled for today', icon: Icons.task_alt)
              else
                SlTiles([for (final o in today) OrderTile(o)]),
            ],
          );
        },
      ),
    ],
  );
}

/// 32, 38 and 39 share one layout: a question about the order and the action that answers it.
class _Confirm extends StatelessWidget {
  const _Confirm({
    required this.orderId,
    required this.title,
    required this.question,
    required this.message,
    required this.action,
    required this.icon,
    required this.command,
    required this.onDone,
  });

  final String orderId;
  final String title;
  final String question;
  final String Function(JsonMap order) message;
  final String action;
  final IconData icon;
  final Command command;
  final void Function(BuildContext context) onDone;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: title,
    bottom: (context, ref, order) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlSubmitButton(
          action,
          busy: ref.watch(actionProvider),
          onPressed: () async {
            final (ok, _) = await perform(context, ref, command);
            if (ok && context.mounted) onDone(context);
          },
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => context.leave('/orders/$orderId'), child: const Text('Not Now')),
      ],
    ),
    builder: (context, ref, order) => [
      Center(
        child: icon == Icons.content_cut
            ? const SlArt(SlArtwork.sewingMachine, height: 180)
            : SlGlyph(icon, size: 88, color: SlColors.primary),
      ),
      const Gap(),
      Text(question, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
      Text(message(order), textAlign: TextAlign.center),
      const Gap(),
      OrderTile.summary(order),
    ],
  );
}

/// 32.
class StartWorkPage extends StatelessWidget {
  const StartWorkPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => _Confirm(
    orderId: orderId,
    title: 'Work Started',
    question: 'Start Production?',
    message: (o) => 'Are you ready to start work on order #${o['code']}?',
    action: 'Yes, Start Work',
    icon: Icons.content_cut,
    command: Commands.startWork(orderId),
    onDone: (context) {
      showMessage(context, 'Work started. The customer has been told.');
      context.pushReplacement('/orders/$orderId/progress');
    },
  );
}

const productionStages = [
  ('cutting', 'Cutting Completed', Icons.content_cut),
  ('stitching', 'Stitching In Progress', Icons.design_services_outlined),
  ('fitting', 'Fitting / Trial', Icons.accessibility_new),
  ('finishing', 'Finishing', Icons.auto_fix_high),
  ('quality_inspection', 'Quality Check', Icons.verified_outlined),
];

const _stageOrder = [
  'accepted',
  'work_started',
  'cutting',
  'stitching',
  'fitting',
  'finishing',
  'quality_inspection',
  'ready_for_pickup',
  'completed',
];

/// 33–36: the progress so far, the new stage, photos and a note.
class ProgressPage extends ConsumerStatefulWidget {
  const ProgressPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends ConsumerState<ProgressPage> {
  final _note = TextEditingController();
  List<String> _photos = const [];
  String? _stage;
  int _step = 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final (ok, _) = await perform(
      context,
      ref,
      Commands.progress(widget.orderId, _stage!, _note.text.trim(), _photos),
      success: 'Progress updated',
    );
    if (!ok || !mounted) return;
    final quality = _stage == 'quality_inspection';
    setState(() {
      _step = 0;
      _stage = null;
      _photos = const [];
      _note.clear();
    });
    if (quality) await context.push('/orders/${widget.orderId}/quality');
  }

  void _next() {
    switch (_step) {
      case 0:
        setState(() => _step = 1);
      case 1:
        if (_stage == null) return showMessage(context, 'Choose the current stage.', error: true);
        setState(() => _step = 2);
      default:
        _save();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _step--);
    },
    child: OrderScaffold(
      widget.orderId,
      title: const ['Update Progress', 'Select Production Stage', 'Photos & Notes'][_step],
      bottom: (context, ref, order) => !const {'in_production', 'quality_check'}.contains(order['status'])
          ? null
          : SlSubmitButton(
              const ['Update Progress', 'Continue', 'Save Update'][_step],
              busy: ref.watch(actionProvider),
              onPressed: _next,
            ),
      builder: (context, ref, order) => switch (_step) {
        0 => [
          OrderTile.summary(order),
          const Gap(),
          QueryView(
            Queries.production(widget.orderId),
            builder: (context, data) {
              final production = asMap(data);
              final updates = production.rows('updates');
              final reached = _stageOrder.indexOf(production.text('stage', 'accepted'));
              String? when(String stage) {
                final update = updates.where((u) => u['stage'] == stage).lastOrNull;
                if (update == null) return null;
                return [
                  SlFormat.dateTime(update['created_at']),
                  if (update['note'] != null) '${update['note']}',
                ].join('\n');
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: production.number('progress') / 100,
                    semanticsLabel: 'Progress ${production['progress']}%',
                  ),
                  const Gap(),
                  SlTimeline([
                    ('Work Started', when('work_started'), reached >= 1),
                    for (final (code, label, _) in productionStages)
                      (label, when(code), reached >= _stageOrder.indexOf(code)),
                    ('Ready for Pickup', when('ready_for_pickup'), reached >= _stageOrder.indexOf('ready_for_pickup')),
                  ]),
                  for (final u in updates.where((u) => u.strings('photo_ids').isNotEmpty))
                    Wrap(
                      spacing: SlSpace.xs,
                      children: [for (final id in u.strings('photo_ids')) StoredImage(id, height: 72, openOnTap: true)],
                    ),
                  const Gap(),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/orders/${widget.orderId}/quality'),
                    icon: const SlGlyph(Icons.verified_outlined),
                    label: const Text('Quality Inspection'),
                  ),
                ],
              );
            },
          ),
        ],
        1 => [
          const Text('Choose the current stage of this order.', textAlign: TextAlign.center),
          const Gap(),
          SlTiles([
            for (final (code, label, icon) in productionStages)
              SlTile(title: label, icon: icon, selected: _stage == code, onTap: () => setState(() => _stage = code)),
          ]),
        ],
        _ => [
          const Text('Add photos of the current progress (max 5 photos).', textAlign: TextAlign.center),
          const Gap(),
          UploadStrip(
            fileIds: _photos,
            purpose: 'production',
            max: 5,
            onChanged: (ids) => setState(() => _photos = ids),
          ),
          const Gap(),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 5,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Production Notes'),
          ),
        ],
      },
    ),
  );
}

/// 37.
class QualityPage extends ConsumerStatefulWidget {
  const QualityPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends ConsumerState<QualityPage> {
  final _passed = <String>{};
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _confirm(List<JsonMap> items) async {
    final results = {for (final i in items) '${i['code']}': _passed.contains(i['code'])};
    final all = results.values.every((v) => v);
    if (!all) {
      final yes = await confirmSheet(
        context,
        title: 'Send Back to Finishing?',
        message: 'Some checks are not ticked, so the order returns to finishing.',
        action: 'Save Inspection',
        icon: Icons.replay,
      );
      if (!yes || !mounted) return;
    }
    final (ok, _) = await perform(
      context,
      ref,
      Commands.qualityCheck(widget.orderId, results, _note.text.trim()),
      success: all ? 'Quality approved' : 'Inspection saved',
    );
    if (!ok || !mounted) return;
    all ? context.pushReplacement('/orders/${widget.orderId}/finishing') : context.leave('/orders/${widget.orderId}');
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(queryProvider(Queries.checklist()));
    final items = value.hasValue ? asRows(value.value) : const <JsonMap>[];
    return SlPage(
      title: 'Quality Inspection Checklist',
      bottom: SlSubmitButton(
        'Confirm Quality',
        icon: Icons.verified_outlined,
        busy: ref.watch(actionProvider),
        onPressed: items.isEmpty ? null : () => _confirm(items),
      ),
      children: [
        const Text('Check and confirm the quality before marking the order finished.', textAlign: TextAlign.center),
        const Gap(),
        if (items.isEmpty)
          value.hasError
              ? errorState(value.error!, () => ref.invalidate(queryProvider(Queries.checklist())))
              : const SlSkeleton(),
        for (final item in items)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.text('label')),
            value: _passed.contains(item['code']),
            onChanged: (on) => setState(() => on! ? _passed.add('${item['code']}') : _passed.remove(item['code'])),
          ),
        const Gap(),
        TextField(
          controller: _note,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Inspection note (optional)'),
        ),
      ],
    );
  }
}

/// 38: shown after the quality checklist passes.
class FinishingPage extends StatelessWidget {
  const FinishingPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Final Finishing & Completion',
    bottom: (context, ref, order) => SlSubmitButton(
      'Continue to Ready for Pickup',
      icon: Icons.check,
      onPressed: () => context.pushReplacement('/orders/$orderId/ready'),
    ),
    builder: (context, ref, order) => [
      const SlResult(title: 'Work Completed', message: 'Stitching and finishing for this order are complete.'),
      OrderTile.summary(order),
      for (final check in const ['Stitching Completed', 'Finishing Done', 'Quality Checked'])
        ListTile(
          leading: const SlGlyph(Icons.check_circle, color: SlColors.success),
          title: Text(check),
        ),
    ],
  );
}

/// 39.
class ReadyPage extends StatelessWidget {
  const ReadyPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => _Confirm(
    orderId: orderId,
    title: 'Ready for Pickup',
    question: 'Mark Order Ready for Pickup?',
    message: (o) => o['delivery_method'] == 'doorstep'
        ? 'A rider will be arranged to deliver it to the customer.'
        : 'The customer will be asked to collect it.',
    action: 'Yes, Mark Ready',
    icon: Icons.shopping_bag_outlined,
    command: Commands.markReady(orderId),
    onDone: (context) {
      showMessage(context, 'Order marked ready');
      context.go('/orders/$orderId');
    },
  );
}

/// 40.
class CompletedPage extends StatelessWidget {
  const CompletedPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Order Completed',
    bottom: (context, ref, order) => SlSubmitButton(
      'View Order Details',
      icon: Icons.arrow_forward,
      onPressed: () => context.leave('/orders/$orderId'),
    ),
    builder: (context, ref, order) {
      final done = order['status'] == 'completed';
      return [
        SlResult(
          title: done ? 'Order Completed!' : 'Order Delivered',
          message: done
              ? 'Order #${order['code']} has been completed and delivered.'
              : 'Delivered. Your earnings are credited once the customer confirms.',
        ),
        SlSection(
          child: Column(
            children: [
              SlInfoRow('Item', order.text('title')),
              SlInfoRow('Customer', order.text('customer_name')),
              SlInfoRow('Amount', money(order['total'])),
              SlInfoRow('Completed', SlFormat.date(order['completed_at'] ?? order['delivered_at'])),
            ],
          ),
        ),
      ];
    },
  );
}

const _revisionActions = {
  'requested': [('approve', 'Approve'), ('reject', 'Decline')],
  'approved': [('start', 'Start Changes')],
  'in_progress': [('ready', 'Ready for Re-Fitting')],
  'ready_for_refitting': [('complete', 'Mark Completed')],
};

/// Fitting appointments and revision requests of an order.
class FittingsPage extends ConsumerWidget {
  const FittingsPage(this.orderId, {super.key});

  final String orderId;

  Future<void> _revision(BuildContext context, WidgetRef ref, String id, String action) async {
    String? note;
    if (action == 'reject' || action == 'complete') {
      note = await textSheet(
        context,
        title: action == 'reject' ? 'Decline Revision' : 'Changes Made',
        label: action == 'reject' ? 'Reason' : 'Describe the changes',
        action: 'Send',
      );
      if (note == null || !context.mounted) return;
    }
    await perform(context, ref, Commands.revisionAction(orderId, id, action, note), success: 'Revision updated');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Fittings & Revisions',
    children: [
      const SectionTitle('Fitting Appointments'),
      QueryView(
        Queries.fittings(orderId),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) return const Text('The customer has not booked a fitting.');
          return SlTiles([
            for (final f in rows)
              SlTile(
                title: SlFormat.dateTime(f['starts_at']),
                subtitle: [
                  f['location'] == 'home' ? 'At the customer' : 'At your workshop',
                  if (f['satisfaction'] != null) SlFormat.title(f['satisfaction']),
                  if (f['feedback'] != null) '${f['feedback']}',
                ].join('\n'),
                trailing: f['status'] == 'scheduled'
                    ? TextButton(
                        onPressed: () => perform(
                          context,
                          ref,
                          Commands.completeFitting(orderId, '${f['id']}'),
                          success: 'Fitting completed',
                        ),
                        child: const Text('Done'),
                      )
                    : SlStatusBadge(f['status']),
              ),
          ]);
        },
      ),
      const SectionTitle('Revision Requests'),
      QueryView(
        Queries.revisions(orderId),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) return const Text('No revisions requested.');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in rows)
                SlSection(
                  title: r.strings('changes').map(SlFormat.title).join(', '),
                  trailing: SlStatusBadge(r['status']),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(r.text('details')),
                      if (r.strings('photo_ids').isNotEmpty)
                        Wrap(
                          spacing: SlSpace.xs,
                          children: [
                            for (final id in r.strings('photo_ids')) StoredImage(id, height: 72, openOnTap: true),
                          ],
                        ),
                      for (final (action, label) in _revisionActions[r['status']] ?? const <(String, String)>[])
                        Padding(
                          padding: const EdgeInsets.only(top: SlSpace.xs),
                          child: OutlinedButton(
                            onPressed: () => _revision(context, ref, '${r['id']}', action),
                            child: Text(label),
                          ),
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
