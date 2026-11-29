/// Workshop and availability management (51–60, 79, 96).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/gate.dart';
import '../../domain/tailor_api.dart';
import '../home/home_pages.dart';
import 'editors.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// 51.
class WorkshopPage extends ConsumerWidget {
  const WorkshopPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tailor = ref.watch(tailorProvider).value ?? const <String, dynamic>{};
    final shop = tailor.child('workshop');
    return SlPage(
      title: 'Workshop',
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        const WelcomeHeader(),
        const Gap(),
        SlTile(
          leading: StoredImage(shop['cover_file_id'] as String?, height: 56, placeholder: Icons.storefront),
          title: shop.text('name'),
          subtitle: '${shop.text('area')}, ${shop.text('city')}',
          onTap: () => context.push('/workshop/profile'),
        ),
        const Gap(),
        QueryView(
          Queries.capacity(),
          skeletonRows: 1,
          builder: (context, data) {
            final c = asMap(data);
            return SlGrid(
              minWidth: 140,
              spacing: SlSpace.xs,
              children: [
                Metric('Active Orders', '${c['active_orders']}', icon: Icons.shopping_bag_outlined, stacked: true),
                Metric(
                  'Capacity (Today)',
                  '${c['accepted_today']} / ${c['daily_capacity']}',
                  icon: Icons.layers_outlined,
                  stacked: true,
                ),
                Metric(
                  'Weekly Utilisation',
                  '${c['utilization_percent']}%',
                  icon: Icons.event_available_outlined,
                  stacked: true,
                ),
                Metric(
                  'Workshop Rating',
                  shop.number('rating_count') == 0 ? '—' : '${shop['rating_avg']}',
                  icon: Icons.star_outline,
                  stacked: true,

                  onTap: () => context.push('/ratings'),
                ),
              ],
            );
          },
        ),
        const SectionTitle('Manage Your Workshop'),
        SlTiles([
          for (final (title, icon, route) in const [
            ('Workshop Profile', Icons.storefront_outlined, '/workshop/profile'),
            ('Working Hours', Icons.schedule, '/workshop/hours'),
            ('Availability Calendar', Icons.calendar_month_outlined, '/workshop/calendar'),
            ('Order Acceptance Settings', Icons.tune, '/workshop/acceptance'),
            ('Temporary Closure', Icons.pause_circle_outline, '/workshop/closure'),
            ('Holidays & Leave', Icons.event_busy_outlined, '/workshop/holidays'),
            ('Capacity', Icons.layers_outlined, '/workshop/capacity'),
          ])
            SlTile(title: title, icon: icon, onTap: () => context.push(route)),
        ]),
      ],
    );
  }
}

/// 52.
class WorkshopProfilePage extends ConsumerWidget {
  const WorkshopProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tailor = ref.watch(tailorProvider).value ?? const <String, dynamic>{};
    final shop = tailor.child('workshop');
    return SlPage(
      title: 'Workshop Profile Details',
      children: [
        StoredImage(
          shop['cover_file_id'] as String?,
          width: double.infinity,
          height: 170,
          radius: SlRadius.large,
          placeholder: Icons.storefront,
        ),
        const Gap(),
        Row(
          children: [
            Expanded(child: Text(shop.text('name'), style: Theme.of(context).textTheme.titleLarge)),
            if (tailor['verification_status'] == 'approved') const SlStatusBadge('verified', label: 'Verified'),
          ],
        ),
        const Gap(),
        SlTiles([
          SlTile(
            title: shop.text('business_type'),
            subtitle: shop.text('description', 'No description yet'),
            icon: Icons.storefront_outlined,
            onTap: () => context.push('/workshop/edit/information'),
          ),
          SlTile(
            title: 'Address',
            subtitle: '${shop.text('address')}\n${shop.text('area')}, ${shop.text('city')}',
            icon: Icons.location_on_outlined,
            onTap: () => context.push('/workshop/edit/address'),
          ),
          SlTile(
            title: 'Experience',
            subtitle: '${tailor.number('experience_years')} Years',
            icon: Icons.workspace_premium_outlined,
            onTap: () => context.push('/workshop/edit/information'),
          ),
          SlTile(
            title: 'Specializations',
            subtitle: shop.strings('specializations').map((s) => specializations[s]?.$1 ?? s).join(', '),
            icon: Icons.category_outlined,
            onTap: () => context.push('/workshop/edit/specializations'),
          ),
          SlTile(
            title: 'Services & Pricing',
            subtitle: '${shop.rows('services').length} services',
            icon: Icons.sell_outlined,
            onTap: () => context.push('/workshop/edit/services'),
          ),
          SlTile(
            title: shop.number('rating_count') == 0
                ? 'No reviews yet'
                : '${shop['rating_avg']} (${shop['rating_count']} Reviews)',
            icon: Icons.star_outline,
            onTap: () => context.push('/ratings'),
          ),
        ]),
      ],
    );
  }
}

/// 53 and the other single-part edits.
class WorkshopEditPage extends ConsumerWidget {
  const WorkshopEditPage(this.part, {super.key});

  final String part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tailor = ref.watch(tailorProvider).value;
    final title = switch (part) {
      'address' => 'Edit Address',
      'specializations' => 'Specializations',
      'services' => 'Services & Pricing',
      'hours' => 'Working Hours Management',
      'portfolio' => 'Workshop Portfolio',
      _ => 'Edit Workshop Information',
    };
    if (tailor == null) {
      return SlPage(title: title, children: const [SlSkeleton()]);
    }
    void saved() {
      if (part == 'hours') {
        context.pushReplacement('/workshop/updated');
      } else {
        if (part != 'portfolio') showMessage(context, 'Saved');
        context.leave('/workshop');
      }
    }

    const action = 'Save Changes';
    return SlPage(
      title: title,
      children: [
        switch (part) {
          'address' => AddressEditor(tailor: tailor, action: action, onSaved: saved),
          'specializations' => SpecializationEditor(tailor: tailor, action: action, onSaved: saved),
          'services' => ServicesEditor(tailor: tailor, action: action, onSaved: saved),
          'hours' => HoursEditor(tailor: tailor, action: 'Save Working Hours', onSaved: saved),
          'portfolio' => PortfolioEditor(tailor: tailor, action: 'Done', onSaved: saved),
          _ => WorkshopEditor(tailor: tailor, action: action, onSaved: saved),
        },
      ],
    );
  }
}

/// 55.
class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  /// Changes not yet saved: date to (status, capacity).
  final _changes = <String, ({String status, int? capacity})>{};

  static const _colors = {'available': SlColors.success, 'limited': SlColors.warning, 'closed': SlColors.error};

  Future<void> _choose(String day) async {
    final status = await chooseSheet<String>(
      context,
      title: 'Availability on ${SlFormat.date(day)}',
      options: const [
        ('available', 'Available', Icons.check_circle_outline),
        ('limited', 'Limited', Icons.do_not_disturb_on_outlined),
        ('closed', 'Closed', Icons.block),
      ],
    );
    if (status == null || !mounted) return;
    int? capacity;
    if (status == 'limited') {
      final text = await textSheet(
        context,
        title: 'Limited Capacity',
        label: 'Orders you can take that day',
        action: 'Set',
        initial: '2',
        minLength: 1,
        maxLines: 1,
      );
      capacity = int.tryParse(text ?? '');
      if (capacity == null) return;
    }
    setState(() => _changes[day] = (status: status, capacity: capacity));
  }

  Future<void> _save() async {
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveCalendar([
        for (final MapEntry(:key, :value) in _changes.entries)
          {'day': key, 'status': value.status, 'capacity': ?value.capacity},
      ]),
    );
    if (ok && mounted) context.pushReplacement('/workshop/updated');
  }

  @override
  Widget build(BuildContext context) {
    final last = DateTime(_month.year, _month.month + 1, 0);
    final today = DateUtils.dateOnly(DateTime.now());
    return SlPage(
      title: 'Availability Calendar',
      bottom: SlSubmitButton(
        'Update Availability',
        icon: Icons.event_available_outlined,
        busy: ref.watch(actionProvider),
        onPressed: _changes.isEmpty ? null : _save,
      ),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
              icon: const SlGlyph(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_months[_month.month - 1]} ${_month.year}',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
              icon: const SlGlyph(Icons.chevron_right),
            ),
          ],
        ),
        QueryView(
          Queries.calendar(isoDate(_month), isoDate(last)),
          builder: (context, data) {
            final days = {for (final d in asRows(data)) '${d['day']}': d};
            final cells = <Widget>[
              for (final name in weekdays)
                Center(child: Text(name.substring(0, 2), style: Theme.of(context).textTheme.bodySmall)),
              for (var blank = 1; blank < _month.weekday; blank++) const SizedBox.shrink(),
              for (var n = 1; n <= last.day; n++) _day(DateTime(_month.year, _month.month, n), days, today),
            ];
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: cells,
            );
          },
        ),
        const Gap(),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: SlSpace.md,
          children: [
            for (final MapEntry(:key, :value) in _colors.entries)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SlGlyph(Icons.square_rounded, color: value.withValues(alpha: 0.4)),
                  const Gap(SlSpace.xxs),
                  Text(SlFormat.title(key)),
                ],
              ),
          ],
        ),
        if (_changes.isNotEmpty) Text('${_changes.length} unsaved changes', textAlign: TextAlign.center),
      ],
    );
  }

  Widget _day(DateTime date, Map<String, JsonMap> days, DateTime today) {
    final key = isoDate(date);
    final status = _changes[key]?.status ?? '${days[key]?['status'] ?? 'available'}';
    final past = date.isBefore(today);
    final color = _colors[status] ?? SlColors.success;
    return Semantics(
      button: !past,
      label: '${date.day} ${SlFormat.title(status)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: past ? null : () => _choose(key),
        borderRadius: BorderRadius.circular(SlRadius.small),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: past ? null : color.withValues(alpha: _changes.containsKey(key) ? 0.45 : 0.18),
            borderRadius: BorderRadius.circular(SlRadius.small),
          ),
          child: Text('${date.day}', style: TextStyle(color: past ? SlColors.muted : null)),
        ),
      ),
    );
  }
}

/// A number with minus and plus buttons.
class _Counter extends StatelessWidget {
  const _Counter({required this.label, required this.value, required this.onChanged, this.max = 200});

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleSmall),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.outlined(
            tooltip: 'Decrease $label',
            onPressed: value <= 1 ? null : () => onChanged(value - 1),
            icon: const SlGlyph(Icons.remove),
          ),
          SizedBox(width: 48, child: Text('$value', textAlign: TextAlign.center)),
          IconButton.outlined(
            tooltip: 'Increase $label',
            onPressed: value >= max ? null : () => onChanged(value + 1),
            icon: const SlGlyph(Icons.add),
          ),
        ],
      ),
    ],
  );
}

/// 56 and 96.
class AcceptancePage extends ConsumerWidget {
  const AcceptancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(tailorProvider).value?.child('workshop');
    if (shop == null) return const SlPage(title: 'Order Acceptance Settings', children: [SlSkeleton()]);
    return _AcceptanceForm(shop);
  }
}

class _AcceptanceForm extends ConsumerStatefulWidget {
  const _AcceptanceForm(this.shop);

  final JsonMap shop;

  @override
  ConsumerState<_AcceptanceForm> createState() => _AcceptanceFormState();
}

class _AcceptanceFormState extends ConsumerState<_AcceptanceForm> {
  late bool _accepting = widget.shop.flag('accepting_orders');
  late bool _auto = widget.shop.flag('auto_accept');
  late int _perDay = widget.shop.number('max_orders_per_day').toInt().clamp(1, 200);
  late final _minimum = TextEditingController(text: widget.shop.text('min_order_value', '0').replaceAll('.00', ''));

  @override
  void dispose() {
    _minimum.dispose();
    super.dispose();
  }

  /// 96.
  Future<void> _toggle(bool on) async {
    if (!on) {
      final yes = await confirmSheet(
        context,
        title: 'Pause New Order Requests?',
        message: 'You will not receive new orders until you turn this on again. Current orders continue.',
        action: 'Pause Requests',
        icon: Icons.pause_circle_outline,
      );
      if (!yes || !mounted) return;
    }
    setState(() => _accepting = on);
  }

  Future<void> _save() async {
    final minimum = num.tryParse(_minimum.text.trim());
    if (minimum == null || minimum < 0) return showMessage(context, 'Enter a valid minimum value.', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveAcceptance({
        'accepting_orders': _accepting,
        'auto_accept': _auto,
        'max_orders_per_day': _perDay,
        'min_order_value': minimum,
      }),
      success: 'Settings saved',
    );
    if (ok && mounted) context.leave('/workshop');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Order Acceptance Settings',
    bottom: SlSubmitButton('Save Settings', icon: Icons.check, busy: ref.watch(actionProvider), onPressed: _save),
    children: [
      const Text('Manage how you receive and accept stitching orders.', textAlign: TextAlign.center),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Receive New Order Requests'),
        value: _accepting,
        onChanged: _toggle,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Auto-Accept Orders'),
        subtitle: const Text('Automatically accept orders that match your preferences.'),
        value: _auto,
        onChanged: (v) => setState(() => _auto = v),
      ),
      const Gap(),
      _Counter(label: 'Maximum Orders per Day', value: _perDay, onChanged: (v) => setState(() => _perDay = v)),
      const Gap(),
      TextField(
        controller: _minimum,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Minimum Order Value (PKR)'),
      ),
    ],
  );
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.label, required this.value, required this.onPicked, this.first});

  final String label;
  final DateTime? value;
  final DateTime? first;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) => SlTile(
    title: label,
    subtitle: value == null ? 'Select a date' : SlFormat.date(isoDate(value!)),
    icon: Icons.event_outlined,
    onTap: () async {
      final start = first ?? DateUtils.dateOnly(DateTime.now());
      final picked = await showDatePicker(
        context: context,
        initialDate: value != null && !value!.isBefore(start) ? value! : start,
        firstDate: start,
        lastDate: start.add(const Duration(days: 365)),
      );
      if (picked != null) onPicked(picked);
    },
  );
}

/// A closure form: temporary closure (57), holiday or leave (58).
class ClosureForm extends ConsumerStatefulWidget {
  const ClosureForm({super.key, required this.kind, required this.action, required this.onSaved, this.existing});

  final String kind;
  final String action;
  final JsonMap? existing;
  final VoidCallback onSaved;

  @override
  ConsumerState<ClosureForm> createState() => _ClosureFormState();
}

class _ClosureFormState extends ConsumerState<ClosureForm> {
  late String _kind = widget.existing?.text('kind') ?? widget.kind;
  late final _title = TextEditingController(
    text: widget.existing?.text('title', '') ?? (widget.kind == 'temporary' ? 'Temporary closure' : ''),
  );
  late final _reason = TextEditingController(text: widget.existing?.text('reason', ''));
  late DateTime? _from = DateTime.tryParse('${widget.existing?['start_date']}');
  late DateTime? _to = DateTime.tryParse('${widget.existing?['end_date']}');

  @override
  void dispose() {
    _title.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().length < 2 || _from == null || _to == null) {
      return showMessage(context, 'Enter a title and both dates.', error: true);
    }
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveClosure({
        'kind': _kind,
        'title': _title.text.trim(),
        'start_date': isoDate(_from!),
        'end_date': isoDate(_to!),
        if (_reason.text.trim().isNotEmpty) 'reason': _reason.text.trim(),
      }, widget.existing?['id'] as String?),
    );
    if (ok && mounted) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.kind != 'temporary') ...[
        SlChoices<String>(
          options: const {'holiday': 'Holiday', 'leave': 'Leave'},
          value: _kind,
          onChanged: (v) => setState(() => _kind = v),
        ),
        const Gap(),
      ],
      TextField(
        controller: _title,
        decoration: const InputDecoration(labelText: 'Title'),
      ),
      const Gap(),
      _DateTile(
        label: 'From Date',
        value: _from,
        onPicked: (d) => setState(() {
          _from = d;
          if (_to != null && _to!.isBefore(d)) _to = d;
        }),
      ),
      const Gap(SlSpace.xs),
      _DateTile(label: 'To Date', value: _to, first: _from, onPicked: (d) => setState(() => _to = d)),
      const Gap(),
      TextField(
        controller: _reason,
        minLines: 2,
        maxLines: 4,
        maxLength: 200,
        decoration: const InputDecoration(labelText: 'Reason'),
      ),
      SlSubmitButton(widget.action, busy: ref.watch(actionProvider), onPressed: _save),
    ],
  );
}

/// 57.
class ClosurePage extends StatelessWidget {
  const ClosurePage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Temporary Workshop Closure',
    children: [
      const SlGlyph(Icons.door_front_door_outlined, size: 72, color: SlColors.primary),
      Text('Temporarily Close Workshop?', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
      const Text('You can pause receiving new orders for a specific period.', textAlign: TextAlign.center),
      const Gap(),
      ClosureForm(
        kind: 'temporary',
        action: 'Close Workshop',
        onSaved: () => context.pushReplacement('/workshop/updated'),
      ),
    ],
  );
}

/// 58.
class HolidaysPage extends ConsumerStatefulWidget {
  const HolidaysPage({super.key});

  @override
  ConsumerState<HolidaysPage> createState() => _HolidaysPageState();
}

class _HolidaysPageState extends ConsumerState<HolidaysPage> {
  String _kind = 'holiday';

  Future<void> _edit([JsonMap? existing]) => showSlSheet<void>(
    context,
    (context) => ClosureForm(kind: _kind, existing: existing, action: 'Save', onSaved: () => Navigator.pop(context)),
  );

  Future<void> _delete(String id) async {
    final yes = await confirmSheet(
      context,
      title: 'Remove This Entry?',
      message: 'Your workshop will be open on these dates again.',
      action: 'Remove',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (yes && mounted) await perform(context, ref, Commands.deleteClosure(id), success: 'Removed');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Holiday & Leave Management',
    bottom: OutlinedButton.icon(
      onPressed: _edit,
      icon: const SlGlyph(Icons.add),
      label: const Text('Add Holiday / Leave'),
    ),
    children: [
      QueryView(
        Queries.closures(),
        builder: (context, data) {
          final all = asRows(data);
          final shown = all.where((c) => c['kind'] == _kind).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<String>(
                row: true,
                options: {
                  for (final (kind, label) in const [
                    ('holiday', 'Holidays'),
                    ('leave', 'Leave'),
                    ('temporary', 'Closures'),
                  ])
                    kind: '$label (${all.where((c) => c['kind'] == kind).length})',
                },
                value: _kind,
                onChanged: (v) => setState(() => _kind = v),
              ),
              const Gap(),
              if (shown.isEmpty) const SlMessageState(title: 'Nothing scheduled', icon: Icons.event_available_outlined),
              SlTiles([
                for (final c in shown)
                  SlTile(
                    title: c.text('title'),
                    subtitle: '${SlFormat.date(c['start_date'])} – ${SlFormat.date(c['end_date'])}',
                    icon: Icons.event_busy_outlined,
                    trailing: IconButton(
                      tooltip: 'Remove ${c['title']}',
                      onPressed: () => _delete('${c['id']}'),
                      icon: const SlGlyph(Icons.delete_outline),
                    ),
                    onTap: () => _edit(c),
                  ),
              ]),
            ],
          );
        },
      ),
    ],
  );
}

/// 59.
class CapacityPage extends ConsumerWidget {
  const CapacityPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(tailorProvider).value?.child('workshop');
    if (shop == null) return const SlPage(title: 'Workshop Capacity', children: [SlSkeleton()]);
    return _CapacityForm(shop);
  }
}

class _CapacityForm extends ConsumerStatefulWidget {
  const _CapacityForm(this.shop);

  final JsonMap shop;

  @override
  ConsumerState<_CapacityForm> createState() => _CapacityFormState();
}

class _CapacityFormState extends ConsumerState<_CapacityForm> {
  late int _daily = widget.shop.number('daily_capacity').toInt().clamp(1, 200);
  late int _weekly = widget.shop.number('weekly_capacity').toInt().clamp(1, 1000);

  Future<void> _save() async {
    if (_weekly < _daily) {
      return showMessage(context, 'Weekly capacity cannot be below daily capacity.', error: true);
    }
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveAcceptance({'daily_capacity': _daily, 'weekly_capacity': _weekly}),
    );
    if (ok && mounted) context.pushReplacement('/workshop/updated');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Workshop Capacity',
    bottom: SlSubmitButton('Save Capacity', icon: Icons.check, busy: ref.watch(actionProvider), onPressed: _save),
    children: [
      const SlGlyph(Icons.layers_outlined, size: 56, color: SlColors.primary),
      const Text('Manage your daily and weekly capacity to receive orders.', textAlign: TextAlign.center),
      const Gap(),
      _Counter(label: 'Daily Order Capacity', value: _daily, onChanged: (v) => setState(() => _daily = v)),
      const Gap(),
      _Counter(
        label: 'Weekly Order Capacity',
        value: _weekly,
        max: 1000,
        onChanged: (v) => setState(() => _weekly = v),
      ),
      const SectionTitle('Current Workload'),
      QueryView(
        Queries.capacity(),
        skeletonRows: 1,
        builder: (context, data) {
          final c = asMap(data);
          final percent = c.number('utilization_percent');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${c['active_orders']} / ${c['weekly_capacity']} Orders'),
              LinearProgressIndicator(value: (percent / 100).clamp(0, 1).toDouble(), semanticsLabel: 'Workload'),
              Text('$percent%'),
            ],
          );
        },
      ),
      const Gap(),
      const SlTile(
        title: 'Set a realistic capacity based on your team, time and production resources.',
        icon: Icons.info_outline,
      ),
    ],
  );
}

/// 60.
class AvailabilityUpdatedPage extends ConsumerWidget {
  const AvailabilityUpdatedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(tailorProvider).value?.child('workshop') ?? const <String, dynamic>{};
    return SlPage(
      bottom: SlSubmitButton('Done', onPressed: () => context.leave('/workshop')),
      children: [
        const SlResult(
          title: 'Availability Updated!',
          message: 'Your workshop availability and capacity have been successfully updated.',
        ),
        SlSection(
          child: Column(
            children: [
              SlInfoRow('Daily Capacity', '${shop.number('daily_capacity')} Orders'),
              SlInfoRow('Weekly Capacity', '${shop.number('weekly_capacity')} Orders'),
              SlInfoRow('New Requests', shop.flag('accepting_orders') ? 'Receiving' : 'Paused'),
            ],
          ),
        ),
      ],
    );
  }
}
