/// Fitting appointments and revisions (95–104).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import 'order_pages.dart';

const _times = [10, 11, 12, 14, 15, 16];

String _time(int hour) => clock('$hour:00');

/// Date and time chooser for booking and rescheduling (97).
class FittingTimeForm extends StatefulWidget {
  const FittingTimeForm({super.key, required this.action, required this.onPicked, this.homeAllowed});

  final String action;

  /// When set, the visitor also chooses between the shop and home.
  final bool? homeAllowed;
  final void Function(DateTime startsAt, String location) onPicked;

  @override
  State<FittingTimeForm> createState() => _FittingTimeFormState();
}

class _FittingTimeFormState extends State<FittingTimeForm> {
  late DateTime _day = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1));
  int _hour = _times.first;
  String _location = 'shop';

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.homeAllowed != null) ...[
          SlChoices<String>(
            options: {'shop': 'At the Tailor', if (widget.homeAllowed!) 'home': 'Home Fitting'},
            value: _location,
            onChanged: (v) => setState(() => _location = v),
          ),
          const Gap(),
        ],
        CalendarDatePicker(
          initialDate: _day,
          firstDate: today,
          lastDate: today.add(const Duration(days: 89)),
          onDateChanged: (d) => setState(() => _day = d),
        ),
        Text('Select Time Slot', style: Theme.of(context).textTheme.titleSmall),
        const Gap(SlSpace.xs),
        SlChoices<int>(
          options: {for (final h in _times) h: _time(h)},
          value: _hour,
          onChanged: (v) => setState(() => _hour = v),
        ),
        const Gap(SlSpace.md),
        FilledButton(
          onPressed: () => widget.onPicked(DateTime(_day.year, _day.month, _day.day, _hour), _location),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

/// 95 and 96.
class FittingsPage extends StatelessWidget {
  const FittingsPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Fitting Appointment',
    builder: (context, ref, order) => [
      QueryView(
        Queries.fittings(orderId),
        builder: (context, data) {
          final rows = asRows(data);
          final scheduled = rows.where((f) => f['status'] == 'scheduled').firstOrNull;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (scheduled != null)
                _Appointment(orderId, order, scheduled)
              else ...[
                Text(
                  'Request a Fitting',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const Gap(SlSpace.xs),
                const Text(
                  'Try your stitched outfit, check the fit and request any adjustments if needed.',
                  textAlign: TextAlign.center,
                ),
                const Gap(),
                const SlTiles([
                  SlTile(title: 'Book a fitting appointment', icon: Icons.event_outlined),
                  SlTile(title: 'Check fit, size and comfort', icon: Icons.straighten),
                  SlTile(title: 'Request adjustments (if needed)', icon: Icons.tune),
                  SlTile(title: 'In-person or home fitting', icon: Icons.home_outlined),
                ]),
                const Gap(),
                FilledButton(
                  onPressed: () => context.push('/orders/$orderId/fittings/new'),
                  child: const Text('Book Fitting'),
                ),
              ],
              if (rows.any((f) => f['status'] != 'scheduled')) const SectionTitle('Past Appointments'),
              SlTiles([
                for (final f in rows.where((f) => f['status'] != 'scheduled'))
                  SlTile(
                    title: SlFormat.dateTime(f['starts_at']),
                    subtitle: f['satisfaction'] == null ? null : SlFormat.title(f['satisfaction']),
                    trailing: StatusBadge(f['status']),
                    onTap: f['status'] == 'completed' && f['rating'] == null
                        ? () => context.push('/orders/$orderId/fittings/${f['id']}/feedback')
                        : null,
                  ),
              ]),
            ],
          );
        },
      ),
    ],
  );
}

class _Appointment extends ConsumerWidget {
  const _Appointment(this.orderId, this.order, this.fitting);

  final String orderId;
  final JsonMap order;
  final JsonMap fitting;

  Future<void> _reschedule(BuildContext context, WidgetRef ref) async {
    final picked = await showSlSheet<DateTime>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Reschedule Fitting', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const Gap(),
          FittingTimeForm(
            action: 'Confirm New Appointment',
            onPicked: (startsAt, _) => Navigator.pop(context, startsAt),
          ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    await perform(
      context,
      ref,
      Commands.rescheduleFitting(orderId, '${fitting['id']}', picked),
      success: 'Fitting rescheduled',
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final reason = await textSheet(context, title: 'Cancel Fitting?', label: 'Reason', action: 'Cancel Fitting');
    if (reason == null || !context.mounted) return;
    await perform(
      context,
      ref,
      Commands.cancelFitting(orderId, '${fitting['id']}', reason),
      success: 'Fitting cancelled',
    );
  }

  Future<void> _complete(BuildContext context, WidgetRef ref) async {
    final (ok, _) = await perform(context, ref, Commands.completeFitting(orderId, '${fitting['id']}'));
    if (ok && context.mounted) {
      await context.push('/orders/$orderId/fittings/${fitting['id']}/feedback');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final starts = DateTime.tryParse('${fitting['starts_at']}');
    final due = starts != null && starts.isBefore(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderSummaryCard(order),
        const Gap(),
        SlSection(
          child: Column(
            children: [
              SlInfoRow('Fitting Date', SlFormat.date(fitting['starts_at'])),
              SlInfoRow('Time', SlFormat.dateTime(fitting['starts_at']).split(', ').last),
              SlInfoRow('Fitting Location', fitting['location'] == 'home' ? 'Your home' : order.text('workshop_name')),
            ],
          ),
        ),
        const Gap(),
        const SlTile(
          title: 'What to expect?',
          subtitle: 'Try your stitched outfit • Check fit and comfort • Discuss any required adjustments',
          icon: Icons.info_outline,
        ),
        const Gap(),
        if (due) ...[
          FilledButton(onPressed: () => _complete(context, ref), child: const Text('Fitting Done – Give Feedback')),
          const Gap(SlSpace.xs),
        ],
        FilledButton.icon(
          onPressed: () => _reschedule(context, ref),
          icon: const SlGlyph(Icons.event_repeat),
          label: const Text('Reschedule Appointment'),
        ),
        const Gap(SlSpace.xs),
        OutlinedButton.icon(
          onPressed: () => _cancel(context, ref),
          icon: const SlGlyph(Icons.close),
          label: const Text('Cancel Fitting'),
        ),
      ],
    );
  }
}

class BookFittingPage extends ConsumerWidget {
  const BookFittingPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OrderScaffold(
    orderId,
    title: 'Book Fitting',
    builder: (context, ref, order) {
      final shopId = order['workshop_id'] as String?;
      final shop = shopId == null ? null : ref.watch(queryProvider(Queries.workshop(shopId)));
      final home = shop != null && shop.hasValue && asMap(shop.value).flag('home_fitting');
      return [
        FittingTimeForm(
          action: 'Confirm Appointment',
          homeAllowed: home,
          onPicked: (startsAt, location) async {
            final (ok, _) = await perform(
              context,
              ref,
              Commands.bookFitting(orderId, startsAt, location),
              success: 'Fitting booked',
            );
            if (ok && context.mounted) context.leave();
          },
        ),
      ];
    },
  );
}

/// 98 and 99.
class FittingFeedbackPage extends ConsumerStatefulWidget {
  const FittingFeedbackPage(this.orderId, this.fittingId, {super.key});

  final String orderId;
  final String fittingId;

  @override
  ConsumerState<FittingFeedbackPage> createState() => _FittingFeedbackPageState();
}

class _FittingFeedbackPageState extends ConsumerState<FittingFeedbackPage> {
  final _comment = TextEditingController();
  int _rating = 0;
  String? _satisfaction;
  bool _second = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final comment = _comment.text.trim();
    final (ok, _) = await perform(
      context,
      ref,
      Commands.fittingFeedback(widget.orderId, widget.fittingId, {
        'rating': _rating,
        if (comment.isNotEmpty) 'feedback': comment,
        'satisfaction': _satisfaction,
      }),
      success: 'Feedback sent',
    );
    if (!ok || !mounted) return;
    if (_satisfaction == 'perfect') return context.leave();
    context.pushReplacement('/orders/${widget.orderId}/revisions/new');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SlPage(
      title: _second ? "How's the Fit?" : 'Fitting Feedback',
      onBack: _second ? () => setState(() => _second = false) : null,
      bottom: SlSubmitButton(
        _second ? 'Continue' : 'Next',
        busy: ref.watch(actionProvider),
        onPressed: () {
          if (!_second) {
            if (_rating == 0) return showMessage(context, 'Choose a star rating.', error: true);
            setState(() => _second = true);
          } else if (_satisfaction == null) {
            showMessage(context, 'Choose how the outfit fits.', error: true);
          } else {
            _submit();
          }
        },
      ),
      children: _second
          ? [
              const Text('Are you satisfied with the fit of your outfit?', textAlign: TextAlign.center),
              const Gap(),
              SlTiles([
                for (final (value, title, subtitle, icon) in const [
                  ('perfect', 'Fits Perfectly', "No changes needed. I'm satisfied!", Icons.check_circle_outline),
                  ('minor_adjustments', 'Needs Minor Adjustments', 'Small changes to sleeves or length.', Icons.tune),
                  ('major_changes', 'Needs Major Changes', 'Multiple adjustments are required.', Icons.sync),
                ])
                  SlTile(
                    title: title,
                    subtitle: subtitle,
                    icon: icon,
                    selected: _satisfaction == value,
                    onTap: () => setState(() => _satisfaction = value),
                  ),
              ]),
            ]
          : [
              const Text('How was your fitting experience?', textAlign: TextAlign.center),
              const Gap(SlSpace.lg),
              Text('Share your fitting feedback', style: theme.titleSmall),
              Center(child: Stars(_rating, size: 36, onChanged: (v) => setState(() => _rating = v))),
              const Gap(),
              TextField(
                controller: _comment,
                minLines: 4,
                maxLines: 6,
                maxLength: 300,
                decoration: const InputDecoration(labelText: 'Tell us about fit, comfort and finish'),
              ),
            ],
    );
  }
}

const _changes = {
  'length': 'Shorten / Length Adjustment',
  'fit': 'Tighten / Loosen (Fit)',
  'sleeves': 'Sleeve Adjustment',
  'neck_collar': 'Neck / Collar Change',
  'other': 'Other (Specify)',
};

/// 100–102.
class NewRevisionPage extends ConsumerStatefulWidget {
  const NewRevisionPage(this.orderId, {super.key});

  final String orderId;

  @override
  ConsumerState<NewRevisionPage> createState() => _NewRevisionPageState();
}

class _NewRevisionPageState extends ConsumerState<NewRevisionPage> {
  final _details = TextEditingController();
  final _selected = <String>{};
  List<String> _photos = const [];
  int _step = 0;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_step < 2) return setState(() => _step++);
    if (_selected.isEmpty) return showMessage(context, 'Select the changes you need.', error: true);
    if (_details.text.trim().length < 3) return showMessage(context, 'Describe the changes.', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.requestRevision(widget.orderId, _selected.toList(), _details.text.trim(), _photos),
      success: 'Revision requested',
    );
    if (ok && mounted) context.pushReplacement('/orders/${widget.orderId}/revisions');
  }

  @override
  Widget build(BuildContext context) => OrderScaffold(
    widget.orderId,
    title: const ['Request a Revision', 'Upload Revision Photos', 'Revision Details'][_step],
    bottom: (context, ref, order) => SlSubmitButton(
      const ['Request Revision', 'Continue', 'Submit Revision Request'][_step],
      busy: ref.watch(actionProvider),
      onPressed: _next,
    ),
    builder: (context, ref, order) => switch (_step) {
      0 => [
        const Text(
          'Not completely satisfied with the fit or finish? Request a revision and get the changes done.',
          textAlign: TextAlign.center,
        ),
        const Gap(),
        const SlTiles([
          SlTile(title: 'Specify the changes you need', icon: Icons.tune),
          SlTile(title: 'Upload reference or issue photos', icon: Icons.photo_outlined),
          SlTile(title: 'Track your revision progress', icon: Icons.schedule),
          SlTile(title: 'Get the updated garment on time', icon: Icons.verified_user_outlined),
        ]),
      ],
      1 => [
        const Text('Add clear photos to show the issue or required changes.', textAlign: TextAlign.center),
        const Gap(),
        UploadStrip(fileIds: _photos, purpose: 'issue', max: 5, onChanged: (ids) => setState(() => _photos = ids)),
        const Gap(),
        const SlTile(
          title: 'Photo Tips',
          subtitle: 'Take clear, well-lit photos • Highlight the area to change • Up to 5 photos',
          icon: Icons.lightbulb_outline,
        ),
      ],
      _ => [
        OrderSummaryCard(order),
        const SectionTitle('What changes do you need?'),
        for (final MapEntry(:key, :value) in _changes.entries)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(value),
            value: _selected.contains(key),
            onChanged: (on) => setState(() => on! ? _selected.add(key) : _selected.remove(key)),
          ),
        TextField(
          controller: _details,
          minLines: 3,
          maxLines: 5,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Additional Details'),
        ),
      ],
    },
  );
}

const _flow = [
  ('requested', 'Revision Requested', 'Your revision request has been submitted.'),
  ('approved', 'Approved by Tailor', 'Your tailor has accepted the changes.'),
  ('in_progress', 'Revision in Progress', 'Your garment is being adjusted.'),
  ('ready_for_refitting', 'Ready for Re-Fitting', 'Your revised outfit is ready for fitting.'),
  ('completed', 'Revision Completed', 'Your revision has been completed.'),
];

/// 103 and 104.
class RevisionsPage extends StatelessWidget {
  const RevisionsPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context) => OrderScaffold(
    orderId,
    title: 'Revision Tracking',
    builder: (context, ref, order) => [
      QueryView(
        Queries.revisions(orderId),
        builder: (context, data) {
          final rows = asRows(data)..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
          final latest = rows.firstOrNull;
          final status = latest?['status'];
          final at = _flow.indexWhere((s) => s.$1 == status);
          final open = latest != null && status != 'completed' && status != 'rejected';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (latest == null)
                const SlMessageState(title: 'No revisions requested', icon: Icons.published_with_changes),
              if (status == 'completed') ...[
                const SlResult(
                  title: 'Revision Completed!',
                  message: 'Your requested changes have been completed successfully.',
                ),
                SlInfoRow('Completed On', SlFormat.date(latest!['completed_at'])),
                SlInfoRow(
                  'Changes Made',
                  latest.text('completion_notes', latest.strings('changes').map((c) => _changes[c]).join(', ')),
                ),
              ] else if (status == 'rejected')
                SlTile(
                  title: 'Revision declined',
                  subtitle: latest!.text('response_note'),
                  icon: Icons.cancel_outlined,
                  destructive: true,
                )
              else if (latest != null) ...[
                Center(child: StatusBadge(status)),
                const Gap(),
                SlTimeline([
                  for (var i = 0; i < _flow.length; i++)
                    (
                      _flow[i].$2,
                      i == 0 ? '${SlFormat.dateTime(latest['created_at'])}\n${_flow[i].$3}' : _flow[i].$3,
                      i <= at,
                    ),
                ]),
                if (latest['response_note'] != null) Text('Tailor: ${latest['response_note']}'),
              ],
              const Gap(),
              if (!open)
                OutlinedButton(
                  onPressed: () => context.push('/orders/$orderId/revisions/new'),
                  child: const Text('Request a Revision'),
                ),
              const Gap(SlSpace.xs),
              OutlinedButton(onPressed: () => context.go('/orders'), child: const Text('Back to My Orders')),
            ],
          );
        },
      ),
    ],
  );
}
