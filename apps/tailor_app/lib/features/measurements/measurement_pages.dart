/// Customer measurements of the workshop's orders (41–45).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/tailor_api.dart';

/// 41.
class MeasurementsPage extends StatefulWidget {
  const MeasurementsPage({super.key});

  @override
  State<MeasurementsPage> createState() => _MeasurementsPageState();
}

class _MeasurementsPageState extends State<MeasurementsPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Measurements',
    children: [
      QueryView(
        Queries.measurementStats(),
        skeletonRows: 1,
        builder: (context, data) {
          final s = asMap(data);
          return SlGrid(
            minWidth: 140,
            spacing: SlSpace.xs,
            children: [
              Metric('Customers', '${s['customers']}', icon: Icons.people_outline, stacked: true),
              Metric('Measurement Profiles', '${s['profiles']}', icon: Icons.layers_outlined, stacked: true),
              Metric('Total Versions', '${s['versions']}', icon: Icons.description_outlined, stacked: true),
              Metric('Recent Updates', '${s['recent_updates']}', icon: Icons.update, stacked: true),
            ],
          );
        },
      ),
      const Gap(),
      TextField(
        decoration: const InputDecoration(labelText: 'Search customer', prefixIcon: SlGlyph(Icons.search)),
        onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
      ),
      const Gap(),
      QueryView(
        Queries.measurementProfiles(),
        builder: (context, data) {
          final rows = asRows(
            data,
          ).where((p) => '${p['customer_name']} ${p['name']}'.toLowerCase().contains(_search)).toList();
          if (rows.isEmpty) {
            return const SlMessageState(
              title: 'No measurement profiles',
              message: 'Profiles of customers with orders at your workshop appear here.',
              icon: Icons.straighten,
            );
          }
          return SlTiles([
            for (final p in rows)
              SlTile(
                leading: PersonAvatar(p.text('customer_name')),
                title: p.text('customer_name'),
                subtitle: '${p.text('name')} • ${p.text('garment_name')}\nUpdated ${SlFormat.date(p['updated_at'])}',
                onTap: () => context.push('/measurements/${p['id']}'),
              ),
          ]);
        },
      ),
    ],
  );
}

/// 42 and 43.
class MeasurementProfilePage extends ConsumerStatefulWidget {
  const MeasurementProfilePage(this.profileId, {super.key});

  final String profileId;

  @override
  ConsumerState<MeasurementProfilePage> createState() => _MeasurementProfilePageState();
}

class _MeasurementProfilePageState extends ConsumerState<MeasurementProfilePage> {
  int _tab = 0;
  String? _unit;

  @override
  Widget build(BuildContext context) {
    final query = Queries.measurementProfile(widget.profileId, _unit);
    final value = ref.watch(queryProvider(query));
    final profile = value.hasValue ? asMap(value.value) : null;
    final current = profile?.child('current') ?? const <String, dynamic>{};
    final unit = _unit ?? profile?.text('unit', 'in') ?? 'in';
    return SlPage(
      title: 'Measurement Profile',
      bottom: profile == null
          ? null
          : FilledButton.icon(
              onPressed: () => context.push('/measurements/${widget.profileId}/edit'),
              icon: const SlGlyph(Icons.edit_outlined),
              label: const Text('Update Measurements'),
            ),
      children: [
        if (profile == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else ...[
          SlTile(
            leading: PersonAvatar(profile.text('customer_name')),
            title: profile.text('customer_name'),
            subtitle: '${profile.text('name')} • ${profile.text('garment_name')}',
          ),
          const Gap(),
          SlChoices<int>(
            row: true,
            options: const {0: 'Profile', 1: 'Measurements', 2: 'History'},
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const Gap(),
          if (_tab == 0) ...[
            SlSection(
              child: Column(
                children: [
                  SlInfoRow('Preferred Fit', SlFormat.title(profile['preferred_fit'])),
                  SlInfoRow('Customer Notes', profile.text('customer_notes', 'None')),
                  SlInfoRow('Version Notes', current.text('notes', 'None')),
                ],
              ),
            ),
          ] else if (_tab == 1) ...[
            SlChoices<String>(
              options: const {'in': 'Inches', 'cm': 'Centimeters'},
              value: unit,
              onChanged: (v) => setState(() => _unit = v),
            ),
            const Gap(),
            if (current.isEmpty)
              const SlMessageState(title: 'No measurements yet', icon: Icons.straighten)
            else ...[
              SlSection(
                title: 'Version ${current['number']}',
                child: Column(
                  children: [
                    for (final v in current.rows('values'))
                      SlInfoRow(v.text('label'), '${v['value']} ${current['unit']}'),
                  ],
                ),
              ),
              const Gap(),
              if (current['tailor_confirmed_at'] == null)
                OutlinedButton.icon(
                  onPressed: () => perform(
                    context,
                    ref,
                    Commands.confirmVersion('${current['id']}'),
                    success: 'Measurements confirmed',
                  ),
                  icon: const SlGlyph(Icons.verified_outlined),
                  label: const Text('Confirm These Measurements'),
                )
              else
                Text('Confirmed on ${SlFormat.date(current['tailor_confirmed_at'])}', textAlign: TextAlign.center),
            ],
          ] else
            SlTiles([
              for (final v in profile.rows(
                'versions',
              )..sort((a, b) => b.number('number').compareTo(a.number('number'))))
                SlTile(
                  title: 'Version ${v['number']}${v['number'] == current['number'] ? ' (Latest)' : ''}',
                  subtitle: [
                    '${SlFormat.dateTime(v['created_at'])} • ${SlFormat.title(v['source'])}',
                    if (v.strings('changed').isNotEmpty)
                      'Updated: ${v.strings('changed').map(SlFormat.title).join(', ')}',
                    if (v['approved'] != true) 'Waiting for customer approval',
                  ].join('\n'),
                  icon: Icons.description_outlined,
                  onTap: () => showSlSheet<void>(
                    context,
                    (context) => Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Version ${v['number']}', style: Theme.of(context).textTheme.titleLarge),
                        for (final row in v.rows('values'))
                          SlInfoRow(row.text('label'), '${row['value']} ${v['unit']}'),
                      ],
                    ),
                  ),
                ),
            ]),
        ],
      ],
    );
  }
}

/// 44 and 45: a new version with the tailor's corrections and notes.
class EditMeasurementPage extends ConsumerWidget {
  const EditMeasurementPage(this.profileId, {super.key});

  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileValue = ref.watch(queryProvider(Queries.measurementProfile(profileId)));
    final garments = ref.watch(queryProvider(Queries.garments()));
    final profile = profileValue.hasValue ? asMap(profileValue.value) : null;
    final garment = garments.hasValue && profile != null
        ? asRows(garments.value).where((g) => g['id'] == profile['garment_type_id']).firstOrNull
        : null;
    if (profile == null || garment == null) {
      final error = profileValue.error ?? garments.error;
      return SlPage(
        title: 'Add / Edit Measurements',
        children: [
          error != null
              ? errorState(error, () => ref.read(dataVersionProvider.notifier).bump())
              : profile != null && garments.hasValue
              ? const SlMessageState(title: 'Garment not found')
              : const SlSkeleton(),
        ],
      );
    }
    return _EditForm(profile: profile, garment: garment);
  }
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.profile, required this.garment});

  final JsonMap profile;
  final JsonMap garment;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final _values = {
    for (final f in widget.garment.rows('fields'))
      f.text('field.code'): TextEditingController(
        text: widget.profile
            .rows('current.values')
            .where((v) => v['code'] == f.at('field.code'))
            .map((v) => '${v['value']}')
            .firstOrNull,
      ),
  };
  final _notes = TextEditingController();

  @override
  void dispose() {
    for (final c in _values.values) {
      c.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final values = {for (final MapEntry(:key, :value) in _values.entries) key: ?num.tryParse(value.text.trim())};
    final missing = [
      for (final f in widget.garment.rows('fields'))
        if (f.flag('required') && !values.containsKey(f.at('field.code'))) f.text('field.label'),
    ];
    if (missing.isNotEmpty) return showMessage(context, 'Enter: ${missing.join(', ')}', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.addMeasurementVersion(
        '${widget.profile['id']}',
        values,
        widget.profile.text('unit', 'in'),
        _notes.text.trim(),
      ),
      success: 'Saved. The customer will be asked to approve it.',
    );
    if (ok && mounted) context.leave('/measurements/${widget.profile['id']}');
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.profile.text('unit', 'in');
    return SlPage(
      title: 'Add / Edit Measurements',
      bottom: SlSubmitButton('Save Measurements', busy: ref.watch(actionProvider), onPressed: _save),
      children: [
        SlTile(
          title: widget.profile.text('customer_name'),
          subtitle: widget.garment.text('name'),
          icon: Icons.checkroom,
        ),
        const Gap(),
        for (final f in widget.garment.rows('fields'))
          Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.sm),
            child: TextField(
              controller: _values[f.at('field.code')],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              decoration: InputDecoration(labelText: f.text('field.label'), suffixText: unit),
            ),
          ),
        TextField(
          controller: _notes,
          minLines: 3,
          maxLines: 5,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Measurement Notes'),
        ),
      ],
    );
  }
}
