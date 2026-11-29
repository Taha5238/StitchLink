/// Digital measurements (21–28, 141).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../booking/booking_model.dart';
import '../states/states.dart';

String unitName(Object? unit) => unit == 'cm' ? 'cm' : 'in';

Widget _profileTile(BuildContext context, JsonMap p) => SlTile(
  title: p.text('name'),
  subtitle: '${p.text('garment_name')} • Updated ${SlFormat.date(p['updated_at'])}',
  icon: garmentIcon(p.text('garment_name').toLowerCase()),
  trailing: p['current'] != null && !p.flag('current.approved')
      ? const SlStatusBadge('pending', label: 'Review')
      : p.flag('is_default')
      ? const SlStatusBadge('active', label: 'Default')
      : null,
  onTap: () => context.push('/measurements/${p['id']}'),
);

/// 21.
class MeasurementCenterPage extends StatelessWidget {
  const MeasurementCenterPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Measurement Center',
    children: [
      const Text('Create, manage and reuse your body measurements for a perfect fit.', textAlign: TextAlign.center),
      const Gap(),
      SlTiles([
        SlTile(
          title: 'AI Camera Measurement',
          subtitle: 'Estimate measurements using your camera.',
          icon: Icons.photo_camera_outlined,
          onTap: () => context.push('/measurements/ai'),
        ),
        SlTile(
          title: 'Manual Measurement',
          subtitle: 'Enter your measurements with a guide.',
          icon: Icons.straighten,
          onTap: () => context.push('/measurements/new'),
        ),
        SlTile(
          title: 'Measurement Guide',
          subtitle: 'Learn how to measure accurately.',
          icon: Icons.menu_book_outlined,
          onTap: () => context.push('/measurements/guide'),
        ),
      ]),
      SectionTitle(
        'Your Measurement Profiles',
        action: 'See All',
        onAction: () => context.push('/measurements/profiles'),
      ),
      QueryView(
        Queries.measurementProfiles(),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) return const Text('You have no saved profiles yet.');
          return SlTiles([for (final p in rows.take(3)) _profileTile(context, p)]);
        },
      ),
    ],
  );
}

/// 22.
class MeasurementProfilesPage extends StatefulWidget {
  const MeasurementProfilesPage({super.key});

  @override
  State<MeasurementProfilesPage> createState() => _MeasurementProfilesPageState();
}

class _MeasurementProfilesPageState extends State<MeasurementProfilesPage> {
  String _garment = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'My Measurements',
    actions: [
      IconButton(
        tooltip: 'New profile',
        onPressed: () => context.push('/measurements/new'),
        icon: const SlGlyph(Icons.add_circle, color: SlColors.primary),
      ),
    ],
    children: [
      QueryView(
        Queries.measurementProfiles(),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) {
            return SlMessageState(
              title: 'No measurement profiles',
              message: 'Create one to reuse it in your orders.',
              icon: Icons.straighten,
              actionLabel: 'Create Profile',
              onAction: () => context.push('/measurements/new'),
            );
          }
          final garments = <String, int>{};
          for (final p in rows) {
            garments.update(p.text('garment_name'), (n) => n + 1, ifAbsent: () => 1);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<String>(
                row: true,
                options: {
                  '': 'All (${rows.length})',
                  for (final MapEntry(:key, :value) in garments.entries) key: '$key ($value)',
                },
                value: _garment,
                onChanged: (v) => setState(() => _garment = v),
              ),
              const Gap(),
              SlTiles([
                for (final p in rows.where((p) => _garment.isEmpty || p['garment_name'] == _garment))
                  _profileTile(context, p),
              ]),
            ],
          );
        },
      ),
    ],
  );
}

/// 23.
class CreateProfilePage extends ConsumerStatefulWidget {
  const CreateProfilePage({super.key, this.garmentId});

  final String? garmentId;

  @override
  ConsumerState<CreateProfilePage> createState() => _CreateProfilePageState();
}

class _CreateProfilePageState extends ConsumerState<CreateProfilePage> {
  final _name = TextEditingController();
  late String? _garment = widget.garmentId;
  String _unit = 'in';
  String _method = 'manual';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _continue(List<JsonMap> garments) {
    final garment = garments.where((g) => g['id'] == _garment).firstOrNull;
    if (garment == null) return showMessage(context, 'Choose a garment category.', error: true);
    if (_method == 'ai') {
      context.pushReplacement('/measurements/ai?garment=$_garment');
      return;
    }
    if (_name.text.trim().isEmpty) return showMessage(context, 'Name this profile.', error: true);
    context.pushReplacement(
      Uri(
        path: '/measurements/enter',
        queryParameters: {'garment': _garment, 'unit': _unit, 'name': _name.text.trim()},
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(queryProvider(Queries.garments()));
    final garments = value.hasValue ? asRows(value.value) : const <JsonMap>[];
    return SlPage(
      title: 'Create Measurement Profile',
      bottom: SlSubmitButton('Continue', onPressed: garments.isEmpty ? null : () => _continue(garments)),
      children: [
        const Text('Set up a new measurement profile for your custom stitching.', textAlign: TextAlign.center),
        const Gap(SlSpace.md),
        TextField(
          controller: _name,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Profile Name',
            prefixIcon: SlGlyph(Icons.person_outline),
            counterText: '',
          ),
        ),
        const Gap(),
        if (value.hasError)
          errorState(value.error!, () => ref.invalidate(queryProvider(Queries.garments())))
        else if (garments.isEmpty)
          const SlSkeleton(rows: 1)
        else
          DropdownButtonFormField<String>(
            initialValue: _garment,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Garment Category', prefixIcon: SlGlyph(Icons.checkroom)),
            items: [for (final g in garments) DropdownMenuItem(value: '${g['id']}', child: Text('${g['name']}'))],
            onChanged: (v) => setState(() => _garment = v),
          ),
        const SectionTitle('Measurement Unit'),
        SlChoices<String>(
          options: const {'in': 'Inches (in)', 'cm': 'Centimeters (cm)'},
          value: _unit,
          onChanged: (v) => setState(() => _unit = v),
        ),
        const SectionTitle('Measurement Method'),
        SlTiles([
          SlTile(
            title: 'AI Camera Measurement',
            icon: Icons.photo_camera_outlined,
            selected: _method == 'ai',
            onTap: () => setState(() => _method = 'ai'),
          ),
          SlTile(
            title: 'Manual Measurement',
            icon: Icons.straighten,
            selected: _method == 'manual',
            onTap: () => setState(() => _method = 'manual'),
          ),
        ]),
      ],
    );
  }
}

/// 24 for a new profile and 27 for a new version of an existing one.
class MeasurementEntryPage extends ConsumerWidget {
  const MeasurementEntryPage({super.key, this.profileId, this.garmentId, this.name, this.unit = 'in'});

  final String? profileId;
  final String? garmentId;
  final String? name;
  final String unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = profileId;
    final profileValue = id == null ? null : ref.watch(queryProvider(Queries.measurementProfile(id)));
    final profile = profileValue != null && profileValue.hasValue ? asMap(profileValue.value) : null;
    final garments = ref.watch(queryProvider(Queries.garments()));
    final target = profile?['garment_type_id'] ?? garmentId;
    final garment = garments.hasValue ? asRows(garments.value).where((g) => g['id'] == target).firstOrNull : null;
    if (garment == null || (id != null && profile == null)) {
      final error = garments.error ?? profileValue?.error;
      return SlPage(
        title: id == null ? 'Enter Measurements' : 'Edit Measurements',
        children: [
          error != null
              ? errorState(error, () => ref.read(dataVersionProvider.notifier).bump())
              : garments.hasValue && (id == null || profile != null)
              ? const SlMessageState(title: 'Garment not found')
              : const SlSkeleton(),
        ],
      );
    }
    return _Entry(garment: garment, profile: profile, name: name, unit: profile?.text('unit') ?? unit);
  }
}

class _Entry extends ConsumerStatefulWidget {
  const _Entry({required this.garment, required this.profile, required this.name, required this.unit});

  final JsonMap garment;
  final JsonMap? profile;
  final String? name;
  final String unit;

  @override
  ConsumerState<_Entry> createState() => _EntryState();
}

class _EntryState extends ConsumerState<_Entry> {
  final _values = <String, TextEditingController>{};
  int _step = 0;
  bool _dirty = false;

  List<JsonMap> get _fields => widget.garment.rows('fields');

  List<String> get _sections => [
    for (final s in ['upper', 'lower'])
      if (_fields.any((f) => f.at('field.section') == s)) s,
  ];

  @override
  void initState() {
    super.initState();
    final current = {
      for (final v in widget.profile?.rows('current.values') ?? const <JsonMap>[]) v['code']: '${v['value']}',
    };
    for (final f in _fields) {
      final code = f.text('field.code');
      _values[code] = TextEditingController(text: current[code] ?? '');
    }
  }

  @override
  void dispose() {
    for (final c in _values.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, num> get _entered => {
    for (final MapEntry(:key, :value) in _values.entries) key: ?num.tryParse(value.text.trim().replaceAll(',', '.')),
  };

  /// The required fields of the section on screen that are still empty.
  List<String> get _missing => [
    for (final f in _fields)
      if (f.flag('required') &&
          f.at('field.section') == _sections.elementAtOrNull(_step) &&
          _entered[f.at('field.code')] == null)
        f.text('field.label'),
  ];

  Future<void> _next() async {
    if (_step < _sections.length) {
      if (_missing.isNotEmpty) {
        return showMessage(context, 'Enter: ${_missing.join(', ')}', error: true);
      }
      return setState(() => _step++);
    }
    final profile = widget.profile;
    final command = profile == null
        ? Commands.createProfile({
            'name': widget.name ?? '${widget.garment['name']} fit',
            'garment_type_id': widget.garment['id'],
            'unit': widget.unit,
            'values': _entered,
          })
        : Commands.addVersion('${profile['id']}', _entered, widget.unit);
    final (ok, data) = await perform(context, ref, command, success: 'Measurements saved');
    if (!ok || !mounted) return;
    setState(() => _dirty = false);
    final saved = asMap(data);
    // A booking in progress picks up the new profile straight away.
    if (profile == null && ref.read(bookingProvider).garment?['id'] == widget.garment['id']) {
      ref.read(bookingProvider.notifier).update((d) => d.copyWith(profile: saved));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.leave();
    });
  }

  @override
  Widget build(BuildContext context) {
    final review = _step >= _sections.length;
    String sectionName(String s) => s == 'upper' ? 'Upper Body' : 'Lower Body';
    return DiscardGuard(
      dirty: _dirty,
      child: SlPage(
        title: widget.profile == null ? 'Enter Measurements' : 'Edit Measurements',
        onBack: _step > 0 ? () => setState(() => _step--) : null,
        bottom: SlSubmitButton(
          review
              ? 'Save ${widget.profile == null ? 'Profile' : 'Changes'}'
              : _step + 1 < _sections.length
              ? 'Next: ${sectionName(_sections[_step + 1])}'
              : 'Review',
          busy: ref.watch(actionProvider),
          onPressed: _next,
        ),
        children: [
          SlSteps([for (final s in _sections) sectionName(s), 'Review'], current: _step),
          if (review)
            SlSection(
              title: 'Review',
              child: Column(
                children: [
                  for (final f in _fields)
                    if (_entered[f.at('field.code')] != null)
                      SlInfoRow(f.text('field.label'), '${_entered[f.at('field.code')]} ${unitName(widget.unit)}'),
                ],
              ),
            )
          else ...[
            SectionTitle('${sectionName(_sections[_step])} Measurements'),
            for (final f in _fields.where((f) => f.at('field.section') == _sections[_step]))
              Padding(
                key: ValueKey(f.at('field.code')),
                padding: const EdgeInsets.only(bottom: SlSpace.sm),
                child: TextField(
                  controller: _values[f.at('field.code')],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  onChanged: (_) {
                    if (!_dirty) setState(() => _dirty = true);
                  },
                  decoration: InputDecoration(
                    labelText: '${f.text('field.label')}${f.flag('required') ? '' : ' (optional)'}',
                    suffixText: unitName(widget.unit),
                    prefixIcon: IconButton(
                      tooltip: 'How to measure ${f.text('field.label')}',
                      onPressed: () => showSlSheet<void>(
                        context,
                        (context) => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(f.text('field.label'), style: Theme.of(context).textTheme.titleLarge),
                            const Gap(),
                            Text(f.text('field.guide', 'Keep the tape snug, not tight.')),
                          ],
                        ),
                      ),
                      icon: const SlGlyph(Icons.info_outline),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// 25.
class MeasurementGuidePage extends StatefulWidget {
  const MeasurementGuidePage({super.key});

  @override
  State<MeasurementGuidePage> createState() => _MeasurementGuidePageState();
}

class _MeasurementGuidePageState extends State<MeasurementGuidePage> {
  String? _garment;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Measurement Guide',
    bottom: SlSubmitButton('Got It', onPressed: () => context.leave()),
    children: [
      const Text('Learn how to take accurate body measurements for a perfect fit.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.garments(),
        builder: (context, data) {
          final garments = asRows(data);
          final chosen = garments.where((g) => g['id'] == _garment).firstOrNull ?? garments.firstOrNull;
          if (chosen == null) return const SlMessageState(title: 'No guides yet');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<String>(
                options: {for (final g in garments) '${g['id']}': '${g['name']}'},
                value: '${chosen['id']}',
                onChanged: (v) => setState(() => _garment = v),
              ),
              const Gap(),
              SlTiles([
                for (final f in chosen.rows('fields'))
                  SlTile(title: f.text('field.label'), subtitle: f.text('field.guide'), icon: Icons.straighten),
              ]),
            ],
          );
        },
      ),
      const Gap(),
      const SlTile(
        title: 'Tips for accurate measurements',
        subtitle: 'Use a flexible tape • Stand straight and relaxed • Keep the tape snug, not too tight',
        icon: Icons.lightbulb_outline,
      ),
    ],
  );
}

/// 26.
class ProfileDetailsPage extends ConsumerStatefulWidget {
  const ProfileDetailsPage(this.profileId, {super.key});

  final String profileId;

  @override
  ConsumerState<ProfileDetailsPage> createState() => _ProfileDetailsPageState();
}

class _ProfileDetailsPageState extends ConsumerState<ProfileDetailsPage> {
  int _tab = 0;
  String? _unit;

  /// 141.
  Future<void> _delete(JsonMap profile) async {
    final yes = await confirmSheet(
      context,
      title: 'Delete Measurement Profile?',
      message: "Do you want to delete '${profile['name']}'? This action cannot be undone.",
      action: 'Delete Profile',
      icon: Icons.delete_outline,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final (ok, _) = await perform(context, ref, Commands.deleteProfile(widget.profileId), success: 'Profile deleted');
    if (ok && mounted) context.leave();
  }

  @override
  Widget build(BuildContext context) {
    final query = Queries.measurementProfile(widget.profileId, _unit);
    final value = ref.watch(queryProvider(query));
    final profile = value.hasValue ? asMap(value.value) : null;
    return SlPage(
      title: profile?.text('name') ?? 'Profile',
      actions: profile == null
          ? null
          : [
              PopupMenuButton<String>(
                tooltip: 'Profile options',
                onSelected: (v) => v == 'delete'
                    ? _delete(profile)
                    : perform(context, ref, Commands.updateProfileInfo(widget.profileId, {'is_default': true})),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'default', child: Text('Set as default')),
                  PopupMenuItem(value: 'delete', child: Text('Delete profile')),
                ],
              ),
            ],
      bottom: profile == null
          ? null
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/measurements/${widget.profileId}/edit'),
                    icon: const SlGlyph(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                ),
                const Gap(),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: profile.flag('current.approved')
                        ? () {
                            ref.read(bookingProvider.notifier).start('stitching');
                            context.push('/book/flow');
                          }
                        : null,
                    icon: const SlGlyph(Icons.shopping_cart_outlined),
                    label: const Text('Use in Order'),
                  ),
                ),
              ],
            ),
      children: [
        if (profile == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else ...[
          Text(
            '${profile['garment_name']} • Last updated: ${SlFormat.date(profile['updated_at'])}',
            textAlign: TextAlign.center,
          ),
          const Gap(),
          SlChoices<int>(
            row: true,
            options: const {0: 'Measurements', 1: 'History', 2: 'Used In'},
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const Gap(),
          if (profile['current'] != null && !profile.flag('current.approved')) ...[
            SlTile(
              title: 'Approve these measurements',
              subtitle: 'They came from ${SlFormat.title(profile.at('current.source'))}. Check them, then approve.',
              icon: Icons.fact_check_outlined,
              onTap: () => perform(
                context,
                ref,
                Commands.approveVersion(widget.profileId, profile.number('current.number').toInt()),
                success: 'Measurements approved',
              ),
            ),
            const Gap(),
          ],
          if (_tab == 0) ...[
            SlChoices<String>(
              options: const {'in': 'in', 'cm': 'cm'},
              value: _unit ?? profile.text('unit'),
              onChanged: (v) => setState(() => _unit = v),
            ),
            const Gap(),
            for (final (code, label) in const [('upper', 'Upper Body'), ('lower', 'Lower Body')])
              if (profile.rows('current.values').any((v) => v['section'] == code)) ...[
                SlSection(
                  title: label,
                  child: Column(
                    children: [
                      for (final v in profile.rows('current.values').where((v) => v['section'] == code))
                        SlInfoRow(v.text('label'), '${v['value']} ${unitName(profile.at('current.unit'))}'),
                    ],
                  ),
                ),
                const Gap(),
              ],
            if (profile['current'] == null) const SlMessageState(title: 'No measurements yet'),
          ] else if (_tab == 1)
            _History(profile)
          else
            QueryView(
              Queries.profileOrders(widget.profileId),
              builder: (context, data) {
                final orders = asRows(data);
                if (orders.isEmpty) return const SlMessageState(title: 'Not used in an order yet');
                return SlTiles([
                  for (final o in orders)
                    SlTile(
                      title: '#${o['code']}',
                      subtitle: SlFormat.date(o['created_at']),
                      trailing: StatusBadge(o['status']),
                      onTap: () => context.push('/orders/${o['order_id']}'),
                    ),
                ]);
              },
            ),
        ],
      ],
    );
  }
}

/// 28.
class _History extends StatelessWidget {
  const _History(this.profile);

  final JsonMap profile;

  @override
  Widget build(BuildContext context) {
    final versions = profile.rows('versions')..sort((a, b) => b.number('number').compareTo(a.number('number')));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Track changes and view previous versions of your measurements.'),
        const Gap(),
        SlTiles([
          for (final v in versions)
            SlTile(
              title: 'Version ${v['number']}${v['number'] == profile.at('current.number') ? ' (Current)' : ''}',
              subtitle: [
                '${SlFormat.dateTime(v['created_at'])} • ${SlFormat.title(v['source'])}',
                v.strings('changed').isEmpty
                    ? 'Initial measurement'
                    : 'Updated: ${v.strings('changed').map(SlFormat.title).join(', ')}',
                if (v['tailor_confirmed_at'] != null) 'Confirmed by tailor',
              ].join('\n'),
              icon: Icons.history,
            ),
        ]),
        if (versions.length > 1)
          OutlinedButton.icon(
            onPressed: () => showSlSheet<void>(
              context,
              (_) => _Compare(
                '${profile['id']}',
                versions[1].number('number').toInt(),
                versions[0].number('number').toInt(),
                profile.text('unit'),
              ),
            ),
            icon: const SlGlyph(Icons.compare_arrows),
            label: const Text('Compare Versions'),
          ),
      ],
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare(this.profileId, this.first, this.second, this.unit);

  final String profileId;
  final int first;
  final int second;
  final String unit;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Version $first → Version $second', style: Theme.of(context).textTheme.titleLarge),
      const Gap(),
      QueryView(
        Queries.compareVersions(profileId, first, second, unit),
        builder: (context, data) => Column(
          children: [
            for (final row in asRows(data))
              SlInfoRow(
                row.text('label'),
                '${row.text('first')} → ${row.text('second')} ${unitName(unit)}'
                '${row.number('difference') == 0 ? '' : ' (${row.number('difference') > 0 ? '+' : ''}${row['difference']})'}',
              ),
          ],
        ),
      ),
    ],
  );
}
