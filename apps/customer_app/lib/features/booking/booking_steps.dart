/// The individual steps of booking (40–51, 60–66).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../account/address_pages.dart';
import 'booking_model.dart';

/// Title and explanation of a step, as printed in the designs.
(String, String) stepHeading(BookingDraft d) => switch (d.step) {
  BookingStep.category =>
    d.stitching
        ? ('Select Garment Category', 'Choose the type of garment you want to stitch.')
        : ('Select Garment', 'Choose the garment you want to alter.'),
  BookingStep.garmentType => ('Select ${d.garment?['name'] ?? 'Garment'} Type', 'Choose your preferred style.'),
  BookingStep.fabric => ('Fabric Details', 'Tell us about the fabric for your outfit.'),
  BookingStep.design => ('Design & Style', 'Customize your design and style.'),
  BookingStep.preview => ('Design Preview', 'Check your choices before continuing.'),
  BookingStep.measurements => (
    'Select Measurements',
    'Use a saved measurement, take AI measurements, or enter manually.',
  ),
  BookingStep.photos => ('Upload Garment Photos', 'Upload clear photos of your garment from different angles.'),
  BookingStep.alterationType => ('Select Alteration Type', 'What do you want to change?'),
  BookingStep.describe => ('Describe Alteration', 'Tell us more about the changes you need.'),
  BookingStep.instructions => ('Additional Instructions', 'Add any special requirements for your stitching.'),
  BookingStep.deadline => (
    'Select Deadline',
    d.stitching ? 'When do you need your outfit?' : 'When do you need your alteration back?',
  ),
  BookingStep.tailor => (
    d.stitching ? 'Select a Tailor' : 'Select Alteration Tailor',
    d.stitching ? 'Choose a tailor for your stitching.' : 'Choose a tailor who specializes in alterations.',
  ),
  BookingStep.pickup => ('Pickup Preference', 'How do you want to give your garment or fabric?'),
  BookingStep.address => ('Select Pickup Address', 'Choose where we should pick up from.'),
  BookingStep.slot => ('Schedule Pickup', 'Select a convenient date and time for pickup.'),
  BookingStep.review => (
    d.stitching ? 'Review Your Order' : 'Review Your Alteration',
    'Please review all details before confirming.',
  ),
};

/// The body of every step except the review.
class BookingStepBody extends ConsumerWidget {
  const BookingStepBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(bookingProvider.select((d) => d.step));
    // A key per step gives each its own widget state.
    return KeyedSubtree(
      key: ValueKey(step),
      child: switch (step) {
        BookingStep.category => const _Category(),
        BookingStep.garmentType => const _GarmentType(),
        BookingStep.fabric => const _Fabric(),
        BookingStep.design => const _Design(),
        BookingStep.preview => const _Preview(),
        BookingStep.measurements => const _Measurements(),
        BookingStep.photos => const _Photos(),
        BookingStep.alterationType => const _AlterationType(),
        BookingStep.describe => const _Describe(),
        BookingStep.instructions => const _Instructions(),
        BookingStep.deadline => const _Deadline(),
        BookingStep.tailor => const _Tailor(),
        BookingStep.pickup => const _Pickup(),
        BookingStep.address => const _Address(),
        BookingStep.slot => const _Slot(),
        BookingStep.review => const SizedBox.shrink(),
      },
    );
  }
}

/// Common access to the draft for step widgets.
abstract class _Step extends ConsumerWidget {
  const _Step();

  Widget content(BuildContext context, WidgetRef ref, BookingDraft draft, BookingViewModel booking);

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      content(context, ref, ref.watch(bookingProvider), ref.read(bookingProvider.notifier));
}

class _Category extends _Step {
  const _Category();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) => QueryView(
    Queries.garments(d.orderType),
    builder: (context, data) => SlGrid(
      minWidth: 100,
      spacing: SlSpace.xs,
      children: [
        for (final g in asRows(data))
          PickTile(
            label: g.text('name'),
            imageId: g['image_file_id'] as String?,
            icon: garmentIcon(g.text('slug')),
            selected: d.garment?['id'] == g['id'],
            onTap: () => booking.chooseGarment(g),
          ),
      ],
    ),
  );
}

/// The options offered for the chosen garment, grouped as the server groups them.
Map<String, List<JsonMap>> optionGroups(Object? data) {
  final groups = <String, List<JsonMap>>{};
  for (final option in asRows(data)) {
    groups.putIfAbsent('${option['group_code']}', () => []).add(option);
  }
  return groups;
}

bool _isStyleGroup(String group) => group.endsWith('_style');

class _GarmentType extends _Step {
  const _GarmentType();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    final garmentId = '${d.garment?['id']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QueryView(
          Queries.services(d.orderType, garmentId),
          builder: (context, data) {
            final services = asRows(data);
            if (services.isEmpty) return const SlMessageState(title: 'No service for this garment yet');
            // With one service there is nothing to ask.
            if (services.length == 1 && d.service == null) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => booking.update((x) => x.copyWith(service: services.single)),
              );
            }
            return SlTiles([
              for (final s in services)
                SlTile(
                  title: s.text('name'),
                  subtitle: 'From ${money(s['base_price'])} • ${s['min_days']}–${s['max_days']} days',
                  icon: Icons.checkroom,
                  selected: d.service?['id'] == s['id'],
                  onTap: () => booking.update((x) => x.copyWith(service: s)),
                ),
            ]);
          },
        ),
        QueryView(
          Queries.options(d.orderType, garmentId),
          skeletonRows: 1,
          builder: (context, data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final MapEntry(key: group, value: options) in optionGroups(data).entries)
                if (_isStyleGroup(group)) ...[
                  SectionTitle(SlFormat.title(group)),
                  SlTiles([
                    for (final o in options)
                      SlTile(
                        title: o.text('name'),
                        subtitle: o.number('extra_price') > 0 ? '+ ${money(o['extra_price'])}' : null,
                        selected: d.options.containsKey(o['id']),
                        onTap: () => booking.toggleOption(o, multiple: false),
                      ),
                  ]),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Fabric extends ConsumerStatefulWidget {
  const _Fabric();

  @override
  ConsumerState<_Fabric> createState() => _FabricState();
}

class _FabricState extends ConsumerState<_Fabric> {
  late final _color = TextEditingController(text: ref.read(bookingProvider).fabricColor);

  @override
  void dispose() {
    _color.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(bookingProvider);
    final booking = ref.read(bookingProvider.notifier);
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlTile(
          title: 'My Fabric',
          subtitle: 'I will provide it',
          icon: Icons.checkroom,
          selected: d.fabricSource == 'customer',
          onTap: () => booking.update((x) => x.copyWith(fabricSource: 'customer')),
        ),
        const Gap(SlSpace.xs),
        SlTile(
          title: 'Buy Fabric',
          subtitle: 'From the tailor',
          icon: Icons.shopping_cart_outlined,
          selected: d.fabricSource == 'tailor',
          onTap: () => booking.update((x) => x.copyWith(fabricSource: 'tailor')),
        ),
        const Gap(SlSpace.md),
        QueryView(
          Queries.fabrics(),
          skeletonRows: 1,
          builder: (context, data) {
            final fabrics = asRows(data);
            return DropdownButtonFormField<String>(
              initialValue: d.fabricType?['id'] as String?,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Fabric Type'),
              items: [
                for (final f in fabrics)
                  DropdownMenuItem(
                    value: '${f['id']}',
                    child: Text(
                      d.fabricSource == 'tailor' ? '${f['name']} — ${money(f['price_per_meter'])}/m' : '${f['name']}',
                    ),
                  ),
              ],
              onChanged: (id) =>
                  booking.update((x) => x.copyWith(fabricType: fabrics.firstWhere((f) => f['id'] == id))),
            );
          },
        ),
        const Gap(),
        TextField(
          controller: _color,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Fabric Color', counterText: ''),
          onChanged: (v) => booking.update((x) => x.copyWith(fabricColor: v.trim())),
        ),
        const Gap(),
        Text('Fabric Quantity', style: theme.titleSmall),
        Row(
          children: [
            IconButton.outlined(
              tooltip: 'Less fabric',
              onPressed: d.fabricMeters <= 0.5
                  ? null
                  : () => booking.update((x) => x.copyWith(fabricMeters: x.fabricMeters - 0.5)),
              icon: const SlGlyph(Icons.remove),
            ),
            Expanded(child: Text('${d.fabricMeters} meters', textAlign: TextAlign.center)),
            IconButton.outlined(
              tooltip: 'More fabric',
              onPressed: d.fabricMeters >= 50
                  ? null
                  : () => booking.update((x) => x.copyWith(fabricMeters: x.fabricMeters + 0.5)),
              icon: const SlGlyph(Icons.add),
            ),
          ],
        ),
        const Gap(),
        Text('Fabric Photo (Optional)', style: theme.titleSmall),
        const Gap(SlSpace.xs),
        UploadStrip(
          fileIds: d.fabricPhotos,
          purpose: 'reference',
          max: 3,
          onChanged: (ids) => booking.update((x) => x.copyWith(fabricPhotos: ids)),
        ),
      ],
    );
  }
}

class _Design extends ConsumerStatefulWidget {
  const _Design();

  @override
  ConsumerState<_Design> createState() => _DesignState();
}

class _DesignState extends ConsumerState<_Design> {
  String? _group;

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(bookingProvider);
    final booking = ref.read(bookingProvider.notifier);
    return QueryView(
      Queries.options(d.orderType, '${d.garment?['id']}'),
      builder: (context, data) {
        final groups = optionGroups(data)..removeWhere((g, _) => _isStyleGroup(g));
        final extras = groups.remove('extras') ?? const <JsonMap>[];
        // The design's order; groups added later follow.
        const order = ['neck', 'sleeves', 'collar', 'fit'];
        int rank(String g) => order.contains(g) ? order.indexOf(g) : order.length;
        final names = groups.keys.toList()..sort((a, b) => rank(a).compareTo(rank(b)));
        final selected = names.contains(_group) ? _group : names.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (selected != null) ...[
              SlChoices<String>(
                row: true,
                options: {for (final g in names) g: SlFormat.title(g)},
                value: selected,
                onChanged: (g) => setState(() => _group = g),
              ),
              SectionTitle('Select ${SlFormat.title(selected)} Style'),
              SlGrid(
                minWidth: 100,
                spacing: SlSpace.xs,
                children: [
                  for (final o in groups[selected]!)
                    PickTile(
                      label: o.text('name'),
                      caption: o.number('extra_price') > 0 ? '+ ${money(o['extra_price'])}' : null,
                      imageId: o['image_file_id'] as String?,
                      selected: d.options.containsKey(o['id']),
                      onTap: () => booking.toggleOption(o, multiple: false),
                    ),
                ],
              ),
            ],
            if (extras.isNotEmpty) const SectionTitle('Additional Preferences'),
            for (final o in extras)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(o.text('name')),
                secondary: Text('+ ${money(o['extra_price'])}'),
                value: d.options.containsKey(o['id']),
                onChanged: (_) => booking.toggleOption(o, multiple: true),
              ),
            if (selected == null && extras.isEmpty)
              const SlMessageState(title: 'No style options', message: 'Continue to the next step.'),
          ],
        );
      },
    );
  }
}

/// Readable list of the chosen style, fabric and extras.
String designSummary(BookingDraft d) => [
  if (d.service != null) d.service!['name'],
  for (final o in d.options.values) o['name'],
  if (d.stitching && d.fabricType != null)
    '${d.fabricType!['name']}${d.fabricColor.isEmpty ? '' : ' (${d.fabricColor})'}',
].join(' • ');

class _Preview extends _Step {
  const _Preview();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: StoredImage(
          d.fabricPhotos.firstOrNull ?? d.garment?['image_file_id'] as String?,
          width: 220,
          height: 260,
          placeholder: garmentIcon('${d.garment?['slug']}'),
          openOnTap: true,
        ),
      ),
      const Gap(),
      SlTile(
        title: 'Selected Design',
        subtitle: designSummary(d),
        trailing: IconButton(
          tooltip: 'Edit design',
          onPressed: () => booking.update((x) => x.copyWith(step: BookingStep.design)),
          icon: const SlGlyph(Icons.edit_outlined),
        ),
      ),
    ],
  );
}

class _Measurements extends _Step {
  const _Measurements();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    final garmentId = '${d.garment?['id']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlTiles([
          SlTile(
            title: 'AI Camera Measurement',
            subtitle: 'Estimate body measurements using your phone camera',
            icon: Icons.photo_camera_outlined,
            onTap: () => context.push('/measurements/ai?garment=$garmentId'),
          ),
          SlTile(
            title: 'Enter Manually',
            subtitle: 'Add measurements yourself',
            icon: Icons.straighten,
            onTap: () => context.push('/measurements/new?garment=$garmentId'),
          ),
        ]),
        const SectionTitle('Your Saved Profiles'),
        QueryView(
          Queries.measurementProfiles(garmentId),
          builder: (context, data) {
            final profiles = asRows(data);
            if (profiles.isEmpty) {
              return Text('No saved profile for this garment yet. Create one above.');
            }
            return SlTiles([
              for (final p in profiles)
                SlTile(
                  title: p.text('name'),
                  subtitle: p.flag('current.approved')
                      ? '${p.text('garment_name')} • Updated ${SlFormat.date(p['updated_at'])}'
                      : 'Needs your approval before it can be used',
                  icon: Icons.accessibility_new,
                  selected: d.profile?['id'] == p['id'],
                  onTap: () => p.flag('current.approved')
                      ? booking.update((x) => x.copyWith(profile: p))
                      : context.push('/measurements/${p['id']}'),
                ),
            ]);
          },
        ),
      ],
    );
  }
}

class _Photos extends _Step {
  const _Photos();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    Widget view(String label, String? id, BookingDraft Function(BookingDraft, String?) set) => Column(
      children: [
        UploadStrip(
          fileIds: [?id],
          purpose: 'garment',
          max: 1,
          label: 'Add',
          onChanged: (ids) => booking.update((x) => set(x, ids.firstOrNull)),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: SlSpace.xs,
          children: [
            view('Front View', d.frontPhoto, (x, id) => x.copyWith(frontPhoto: id)),
            view('Back View', d.backPhoto, (x, id) => x.copyWith(backPhoto: id)),
            view('Detail View', d.detailPhoto, (x, id) => x.copyWith(detailPhoto: id)),
          ],
        ),
        const SectionTitle('Add More Photos (Optional)'),
        UploadStrip(
          fileIds: d.morePhotos,
          purpose: 'garment',
          onChanged: (ids) => booking.update((x) => x.copyWith(morePhotos: ids)),
        ),
        const Gap(),
        const SlTile(
          title: 'Photo Tips',
          subtitle: 'Use good lighting • Capture the full garment • Add a close-up of the area to be altered',
          icon: Icons.lightbulb_outline,
        ),
      ],
    );
  }
}

class _AlterationType extends _Step {
  const _AlterationType();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    final garmentId = '${d.garment?['id']}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QueryView(
          Queries.services('alteration', garmentId),
          skeletonRows: 1,
          builder: (context, data) {
            final services = asRows(data);
            if (services.isEmpty) return const SlMessageState(title: 'No alteration for this garment yet');
            if (d.service == null) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => booking.update((x) => x.copyWith(service: services.first)),
              );
            }
            if (services.length == 1) return const SizedBox.shrink();
            return SlTiles([
              for (final s in services)
                SlTile(
                  title: s.text('name'),
                  subtitle: 'From ${money(s['base_price'])}',
                  selected: d.service?['id'] == s['id'],
                  onTap: () => booking.update((x) => x.copyWith(service: s)),
                ),
            ]);
          },
        ),
        QueryView(
          Queries.options('alteration', garmentId),
          builder: (context, data) => SlTiles([
            for (final o in asRows(data))
              SlTile(
                title: o.text('name'),
                subtitle: o.number('extra_price') > 0 ? '+ ${money(o['extra_price'])}' : 'Included',
                icon: Icons.content_cut,
                selected: d.options.containsKey(o['id']),
                onTap: () => booking.toggleOption(o, multiple: true),
              ),
          ]),
        ),
      ],
    );
  }
}

/// A multi line note bound to one field of the draft.
class _Note extends ConsumerStatefulWidget {
  const _Note({required this.label, required this.read, required this.write, this.maxLength = 300});

  final String label;
  final String Function(BookingDraft) read;
  final BookingDraft Function(BookingDraft, String) write;
  final int maxLength;

  @override
  ConsumerState<_Note> createState() => _NoteState();
}

class _NoteState extends ConsumerState<_Note> {
  late final _text = TextEditingController(text: widget.read(ref.read(bookingProvider)));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    minLines: 3,
    maxLines: 6,
    maxLength: widget.maxLength,
    decoration: InputDecoration(labelText: widget.label, alignLabelWithHint: true),
    onChanged: (v) => ref.read(bookingProvider.notifier).update((x) => widget.write(x, v)),
  );
}

class _Describe extends _Step {
  const _Describe();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Note(
        label: 'Changes you need',
        read: (x) => x.designNotes,
        write: (x, v) => x.copyWith(designNotes: v),
      ),
      const SectionTitle('Reference Photo (Optional)'),
      UploadStrip(
        fileIds: d.referencePhotos,
        purpose: 'reference',
        onChanged: (ids) => booking.update((x) => x.copyWith(referencePhotos: ids)),
      ),
      const Gap(),
      const SlTile(
        title: 'Examples',
        subtitle: 'Shorten by 1–2 inches • Make the waist more fitted • Repair the collar stitching',
        icon: Icons.lightbulb_outline,
      ),
    ],
  );
}

class _Instructions extends _Step {
  const _Instructions();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Note(
        label: 'Special instructions',
        read: (x) => x.instructions,
        write: (x, v) => x.copyWith(instructions: v),
      ),
      const SectionTitle('Reference Images (Optional)'),
      UploadStrip(
        fileIds: d.referencePhotos,
        purpose: 'reference',
        onChanged: (ids) => booking.update((x) => x.copyWith(referencePhotos: ids)),
      ),
      const Gap(),
      const SlTile(
        title: 'Examples',
        subtitle: 'Fit preference • Stitching or finishing instructions • Special design references',
        icon: Icons.lightbulb_outline,
      ),
    ],
  );
}

class _Deadline extends _Step {
  const _Deadline();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    final quote = ref.watch(quoteProvider);
    final earliest = quote.hasValue ? DateTime.tryParse('${quote.value?['earliest_due_date']}') : null;
    final estimated = quote.hasValue ? DateTime.tryParse('${quote.value?['estimated_due_date']}') : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Urgency', style: Theme.of(context).textTheme.titleSmall),
        const Gap(SlSpace.xs),
        QueryView(
          Queries.urgency(d.orderType),
          skeletonRows: 1,
          builder: (context, data) => SlGrid(
            minWidth: 100,
            spacing: SlSpace.xs,
            children: [
              for (final u in asRows(data))
                PickTile(
                  label: SlFormat.title(u['code']),
                  caption: u['max_days'] == 0 ? 'Same day' : '${u['min_days']}–${u['max_days']} days',
                  icon: Icons.schedule,
                  selected: d.urgency == u['code'],
                  onTap: () => booking.update((x) => x.copyWith(urgency: '${u['code']}', dueDate: null)),
                ),
            ],
          ),
        ),
        const Gap(),
        if (earliest == null)
          quote.hasError ? errorState(quote.error!, () => ref.invalidate(quoteProvider)) : const SlSkeleton(rows: 3)
        else ...[
          Card(
            child: CalendarDatePicker(
              key: ValueKey('${d.urgency} $earliest'),
              initialDate: d.dueDate != null && !d.dueDate!.isBefore(earliest)
                  ? d.dueDate
                  : (estimated != null && !estimated.isBefore(earliest) ? estimated : earliest),
              firstDate: earliest,
              lastDate: earliest.add(const Duration(days: 90)),
              onDateChanged: (day) => booking.update((x) => x.copyWith(dueDate: day)),
            ),
          ),
          const Gap(),
          SlTile(
            title: 'Estimated ${d.stitching ? 'delivery' : 'completion'}',
            subtitle: SlFormat.date(isoDate(d.dueDate ?? estimated ?? earliest)),
            icon: Icons.event_available_outlined,
          ),
        ],
      ],
    );
  }
}

class _Tailor extends ConsumerStatefulWidget {
  const _Tailor();

  @override
  ConsumerState<_Tailor> createState() => _TailorState();
}

class _TailorState extends ConsumerState<_Tailor> {
  String _sort = 'recommended';

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(bookingProvider);
    final booking = ref.read(bookingProvider.notifier);
    final at = ref.watch(locationProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlChoices<String>(
          row: true,
          options: const {'recommended': 'Recommended', 'nearby': 'Nearby', 'top_rated': 'Top Rated'},
          value: _sort,
          onChanged: (v) async {
            if (v == 'nearby' && at == null) {
              final problem = await ref.read(locationProvider.notifier).request();
              if (!context.mounted) return;
              if (problem != null) return showMessage(context, problem, error: true);
            }
            setState(() => _sort = v);
          },
        ),
        const Gap(),
        SlTile(
          title: 'Auto Assign a Best Tailor',
          subtitle: 'Let StitchLink choose for you',
          icon: Icons.auto_awesome_outlined,
          selected: d.workshop == null,
          onTap: () => booking.update((x) => x.copyWith(workshop: null)),
        ),
        const Gap(),
        PagedView(
          Queries.workshops({
            'garment_type_id': ?d.garment?['id'] as String?,
            'sort': _sort,
            'lat': ?at?.$1,
            'lng': ?at?.$2,
          }),
          empty: const SlMessageState(
            title: 'No tailors for this garment yet',
            message: 'Auto assign will notify you when one is available.',
            icon: Icons.storefront_outlined,
          ),
          itemBuilder: (context, row) {
            final chosen = d.workshop?['id'] == row['id'];
            return TailorCard(
              row,
              selected: chosen,
              onTap: () => booking.update((x) => x.copyWith(workshop: row)),
              trailing: IconButton(
                tooltip: 'View profile',
                onPressed: () => context.push('/tailors/${row['id']}'),
                icon: SlGlyph(chosen ? Icons.check_circle : Icons.info_outline, color: SlColors.primary),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Pickup extends _Step {
  const _Pickup();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    final noPickup = d.stitching && d.fabricSource == 'tailor';
    return SlTiles([
      SlTile(
        title: 'Doorstep Pickup',
        subtitle: "We'll pick up from your location.",
        icon: Icons.delivery_dining_outlined,
        selected: d.pickupMethod == 'doorstep',
        onTap: () => booking.update((x) => x.copyWith(pickupMethod: 'doorstep')),
      ),
      SlTile(
        title: 'Self Drop-off',
        subtitle: "You'll drop it at the tailor's shop.",
        icon: Icons.storefront_outlined,
        selected: d.pickupMethod == 'self',
        onTap: () => booking.update((x) => x.copyWith(pickupMethod: 'self')),
      ),
      if (noPickup)
        SlTile(
          title: 'No Pickup Needed',
          subtitle: 'The tailor supplies the fabric.',
          icon: Icons.inventory_2_outlined,
          selected: d.pickupMethod == 'not_required',
          onTap: () => booking.update((x) => x.copyWith(pickupMethod: 'not_required')),
        ),
      const SlTile(
        title: 'Safe & secure handling',
        subtitle: 'Choose a convenient time and follow the rider in real time.',
        icon: Icons.verified_user_outlined,
      ),
    ]);
  }
}

class _Address extends _Step {
  const _Address();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      QueryView(
        Queries.addresses(),
        builder: (context, data) {
          final rows = asRows(data);
          final preferred = rows.where((a) => a.flag('is_default')).firstOrNull;
          if (d.pickupAddress == null && preferred != null) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => booking.update((x) => x.copyWith(pickupAddress: preferred)),
            );
          }
          return SlTiles([
            for (final a in rows)
              SlTile(
                title: a.text('title'),
                subtitle: addressText(a),
                icon: addressIcon(a['label']),
                selected: d.pickupAddress?['id'] == a['id'],
                onTap: () => booking.update((x) => x.copyWith(pickupAddress: a)),
              ),
          ]);
        },
      ),
      const Gap(),
      OutlinedButton.icon(
        onPressed: () => context.push('/addresses/new'),
        icon: const SlGlyph(Icons.add),
        label: const Text('Add New Address'),
      ),
    ],
  );
}

class _Slot extends _Step {
  const _Slot();

  @override
  Widget content(BuildContext context, WidgetRef ref, BookingDraft d, BookingViewModel booking) {
    final today = DateUtils.dateOnly(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlTile(
          title: 'Pickup Date',
          subtitle: d.pickupDate == null ? 'Select a date' : SlFormat.date(isoDate(d.pickupDate!)),
          icon: Icons.calendar_today_outlined,
          onTap: () async {
            final day = await showDatePicker(
              context: context,
              initialDate: d.pickupDate ?? today.add(const Duration(days: 1)),
              firstDate: today,
              lastDate: today.add(const Duration(days: 30)),
            );
            if (day != null) booking.update((x) => x.copyWith(pickupDate: day));
          },
        ),
        const SectionTitle('Pickup Time Slot'),
        SlChoices<String>(
          options: {for (final (start, end) in pickupSlots) start: slotText(start, end)},
          value: d.slotStart,
          onChanged: (v) => booking.update((x) => x.copyWith(slotStart: v)),
        ),
        const SectionTitle('Pickup Notes (Optional)'),
        _Note(
          label: 'Notes for the rider',
          maxLength: 200,
          read: (x) => x.pickupNotes,
          write: (x, v) => x.copyWith(pickupNotes: v),
        ),
      ],
    );
  }
}
