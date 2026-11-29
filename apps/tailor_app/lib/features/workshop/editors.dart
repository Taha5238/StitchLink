/// The workshop's details as editable forms. Registration (13–19) walks through them; workshop
/// management (53, 54, 79) opens them one at a time.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/tailor_api.dart';

const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

const specializations = {
  'mens_wear': ("Men's Wear", Icons.man),
  'womens_wear': ("Women's Wear", Icons.woman),
  'kids_wear': ("Kids' Wear", Icons.child_care),
  'formal_wear': ('Formal Wear', Icons.business_center_outlined),
  'party_wear': ('Party Wear', Icons.celebration_outlined),
  'bridal_wear': ('Bridal Wear', Icons.favorite_outline),
  'casual_wear': ('Casual Wear', Icons.checkroom),
  'uniforms': ('Uniforms', Icons.badge_outlined),
  'custom_stitching': ('Custom Stitching', Icons.design_services_outlined),
  'alterations': ('Alterations', Icons.content_cut),
};

/// Every editor takes the current record, a button label and what to do once saved.
abstract class Editor extends ConsumerStatefulWidget {
  const Editor({super.key, required this.tailor, required this.action, required this.onSaved});

  final JsonMap tailor;
  final String action;
  final VoidCallback onSaved;

  JsonMap get workshop => tailor.child('workshop');
}

mixin _Saves<T extends Editor> on ConsumerState<T> {
  Future<void> save(Command command) async {
    final (ok, _) = await perform(context, ref, command);
    if (ok && mounted) widget.onSaved();
  }

  void warn(String text) => showMessage(context, text, error: true);

  Widget submit(VoidCallback onPressed) => Padding(
    padding: const EdgeInsets.only(top: SlSpace.lg),
    child: SlSubmitButton(widget.action, busy: ref.watch(actionProvider), onPressed: onPressed),
  );
}

/// 13.
class WorkshopEditor extends Editor {
  const WorkshopEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<WorkshopEditor> createState() => _WorkshopEditorState();
}

class _WorkshopEditorState extends ConsumerState<WorkshopEditor> with _Saves {
  static const _types = ['Tailor Shop / Workshop', 'Boutique', 'Home-based Tailor', 'Design Studio'];

  late final _name = TextEditingController(text: widget.workshop.text('name', ''));
  late final _description = TextEditingController(text: widget.workshop.text('description', ''));
  late final _phone = TextEditingController(text: widget.workshop.text('phone', widget.tailor.text('user.phone', '')));
  late final _years = TextEditingController(text: '${widget.tailor.number('experience_years')}');
  late String _type = widget.workshop.text('business_type', _types.first);
  late String? _cover = widget.workshop['cover_file_id'] as String?;
  late String? _logo = widget.workshop['logo_file_id'] as String?;
  late bool _homeFitting = widget.workshop.flag('home_fitting');

  @override
  void dispose() {
    for (final c in [_name, _description, _phone, _years]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final years = int.tryParse(_years.text.trim());
    if (_name.text.trim().length < 2) return warn('Enter your workshop name.');
    if (years == null || years > 70) return warn('Enter your experience in years.');
    save(
      Commands.saveWorkshop({
        'name': _name.text.trim(),
        'business_type': _type,
        'experience_years': years,
        'description': _description.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        'home_fitting': _homeFitting,
        'cover_file_id': ?_cover,
        'logo_file_id': ?_logo,
      }),
    );
  }

  Widget _photo(String label, String? id, ValueChanged<String?> set) => Column(
    children: [
      UploadStrip(
        fileIds: [?id],
        purpose: 'workshop',
        max: 1,
        label: 'Add',
        onChanged: (ids) => setState(() => set(ids.firstOrNull)),
      ),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceEvenly,
        children: [_photo('Shop photo', _cover, (v) => _cover = v), _photo('Logo', _logo, (v) => _logo = v)],
      ),
      const Gap(),
      TextField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Workshop Name', prefixIcon: SlGlyph(Icons.storefront_outlined)),
      ),
      const Gap(),
      DropdownButtonFormField<String>(
        initialValue: _type,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Business Type'),
        items: [
          for (final t in {..._types, _type}) DropdownMenuItem(value: t, child: Text(t)),
        ],
        onChanged: (v) => setState(() => _type = v!),
      ),
      const Gap(),
      TextField(
        controller: _years,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: 'Experience (Years)'),
      ),
      const Gap(),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Workshop Phone'),
      ),
      const Gap(),
      TextField(
        controller: _description,
        minLines: 3,
        maxLines: 5,
        maxLength: 500,
        decoration: const InputDecoration(labelText: 'About your workshop'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Offer home fittings'),
        value: _homeFitting,
        onChanged: (v) => setState(() => _homeFitting = v),
      ),
      submit(_submit),
    ],
  );
}

/// 14.
class AddressEditor extends Editor {
  const AddressEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends ConsumerState<AddressEditor> with _Saves {
  late final _address = TextEditingController(text: widget.workshop.text('address', ''));
  late final _city = TextEditingController(text: widget.workshop.text('city', ''));
  late final _area = TextEditingController(text: widget.workshop.text('area', ''));
  late (double, double)? _at = _saved();

  (double, double)? _saved() {
    final lat = double.tryParse(widget.workshop.text('latitude', ''));
    final lng = double.tryParse(widget.workshop.text('longitude', ''));
    return lat == null || lng == null ? null : (lat, lng);
  }

  @override
  void dispose() {
    for (final c in [_address, _city, _area]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _locate() => useDevice(context, () async {
    final position = await ref.read(deviceProvider).position();
    if (mounted) setState(() => _at = position);
  });

  void _submit() {
    if (_address.text.trim().length < 3 || _city.text.trim().length < 2 || _area.text.trim().length < 2) {
      return warn('Enter the address, city and area.');
    }
    save(
      Commands.saveAddress({
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'area': _area.text.trim(),
        'latitude': _at?.$1,
        'longitude': _at?.$2,
      }),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: _locate,
        icon: const SlGlyph(Icons.my_location),
        label: const Text('Use My Current Location'),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: SlSpace.xs),
        child: Text(
          _at == null
              ? 'Add your location so nearby customers can find you.'
              : 'Location saved: ${_at!.$1.toStringAsFixed(5)}, ${_at!.$2.toStringAsFixed(5)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      TextField(
        controller: _address,
        decoration: const InputDecoration(labelText: 'Address'),
      ),
      const Gap(),
      TextField(
        controller: _city,
        decoration: const InputDecoration(labelText: 'City'),
      ),
      const Gap(),
      TextField(
        controller: _area,
        decoration: const InputDecoration(labelText: 'Area / Locality'),
      ),
      submit(_submit),
    ],
  );
}

/// 15.
class SpecializationEditor extends Editor {
  const SpecializationEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<SpecializationEditor> createState() => _SpecializationEditorState();
}

class _SpecializationEditorState extends ConsumerState<SpecializationEditor> with _Saves {
  late final _chosen = {...widget.workshop.strings('specializations')};

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Select the categories you are specialized in.', textAlign: TextAlign.center),
      const Gap(),
      SlTiles([
        for (final MapEntry(:key, value: (label, icon)) in specializations.entries)
          SlTile(
            title: label,
            icon: icon,
            selected: _chosen.contains(key),
            onTap: () => setState(() => _chosen.contains(key) ? _chosen.remove(key) : _chosen.add(key)),
          ),
      ]),
      submit(() => _chosen.isEmpty ? warn('Choose at least one.') : save(Commands.saveSpecializations([..._chosen]))),
    ],
  );
}

/// 16.
class ServicesEditor extends Editor {
  const ServicesEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<ServicesEditor> createState() => _ServicesEditorState();
}

class _ServicesEditorState extends ConsumerState<ServicesEditor> with _Saves {
  /// The offered services by service id.
  late final Map<String, JsonMap> _offered = {
    for (final s in widget.workshop.rows('services')) '${s['service_id']}': {...s},
  };

  Future<void> _edit(JsonMap service) async {
    final id = '${service['id']}';
    final result = await showSlSheet<JsonMap>(context, (_) => _PriceForm(service: service, current: _offered[id]));
    if (result == null || !mounted) return;
    setState(() => result.isEmpty ? _offered.remove(id) : _offered[id] = result);
  }

  void _submit() {
    if (!_offered.values.any((s) => s['is_active'] != false)) return warn('Add at least one service.');
    save(
      Commands.saveServices([
        for (final MapEntry(:key, :value) in _offered.entries)
          {
            'service_id': key,
            'price': num.parse('${value['price']}'),
            'min_days': value['min_days'],
            'max_days': value['max_days'],
            'is_active': value['is_active'] != false,
          },
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Add the services you offer and set your prices.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.services(),
        builder: (context, data) {
          final services = asRows(data)
            ..sort((a, b) {
              final offered = (_offered.containsKey(b['id']) ? 1 : 0) - (_offered.containsKey(a['id']) ? 1 : 0);
              return offered != 0 ? offered : '${a['name']}'.compareTo('${b['name']}');
            });
          return SlTiles([
            for (final s in services)
              SlTile(
                title: s.text('name'),
                subtitle: _offered.containsKey(s['id'])
                    ? '${money(_offered['${s['id']}']!['price'])} • ${SlFormat.title(s['order_type'])}'
                    : 'Suggested from ${money(s['base_price'])}',
                icon: s['order_type'] == 'alteration' ? Icons.content_cut : Icons.checkroom,
                selected: _offered.containsKey(s['id']),
                onTap: () => _edit(s),
              ),
          ]);
        },
      ),
      submit(_submit),
    ],
  );
}

/// Price and turnaround of one service. Returns an empty map to remove it.
class _PriceForm extends StatefulWidget {
  const _PriceForm({required this.service, required this.current});

  final JsonMap service;
  final JsonMap? current;

  @override
  State<_PriceForm> createState() => _PriceFormState();
}

class _PriceFormState extends State<_PriceForm> {
  late final _price = TextEditingController(
    text: '${widget.current?['price'] ?? widget.service['base_price']}'.replaceAll('.00', ''),
  );
  late final _min = TextEditingController(text: '${widget.current?['min_days'] ?? widget.service['min_days']}');
  late final _max = TextEditingController(text: '${widget.current?['max_days'] ?? widget.service['max_days']}');
  String? _error;

  @override
  void dispose() {
    for (final c in [_price, _min, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final price = num.tryParse(_price.text.trim());
    final min = int.tryParse(_min.text.trim()), max = int.tryParse(_max.text.trim());
    if (price == null || price < 0 || min == null || max == null || max < min) {
      return setState(() => _error = 'Enter a price and a valid number of days.');
    }
    Navigator.pop<JsonMap>(context, {'price': price, 'min_days': min, 'max_days': max, 'is_active': true});
  }

  @override
  Widget build(BuildContext context) {
    TextField number(TextEditingController c, String label) => TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.service.text('name'), style: Theme.of(context).textTheme.titleLarge),
        const Gap(),
        number(_price, 'Price (PKR)'),
        const Gap(),
        Row(
          children: [
            Expanded(child: number(_min, 'Minimum days')),
            const Gap(),
            Expanded(child: number(_max, 'Maximum days')),
          ],
        ),
        if (_error != null) Text(_error!, style: const TextStyle(color: SlColors.error)),
        const Gap(),
        FilledButton(onPressed: _save, child: const Text('Save Service')),
        if (widget.current != null)
          TextButton(onPressed: () => Navigator.pop<JsonMap>(context, const {}), child: const Text('Remove Service')),
      ],
    );
  }
}

/// 17 and 54.
class HoursEditor extends Editor {
  const HoursEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<HoursEditor> createState() => _HoursEditorState();
}

class _HoursEditorState extends ConsumerState<HoursEditor> with _Saves {
  late final Set<int> _open;

  /// Opening and closing time of each weekday, kept while a day is switched off.
  late final List<(TimeOfDay, TimeOfDay)> _hours;

  @override
  void initState() {
    super.initState();
    final saved = {for (final h in widget.workshop.rows('hours')) h.number('weekday').toInt(): h};
    final open = {
      for (final MapEntry(key: day, value: h) in saved.entries)
        if (h.flag('is_open')) day,
    };
    _open = open.isEmpty ? {0, 1, 2, 3, 4, 5} : open;
    // A day without its own times starts from the first open day's.
    final usual = open.isEmpty ? null : saved[open.first];
    _hours = [
      for (var day = 0; day < 7; day++)
        (_time(saved[day]?['opens'] ?? usual?['opens'], 10), _time(saved[day]?['closes'] ?? usual?['closes'], 19)),
    ];
  }

  TimeOfDay _time(Object? value, int fallback) {
    final parts = '$value'.split(':');
    final hour = int.tryParse(parts.first);
    return TimeOfDay(
      hour: hour ?? fallback,
      minute: hour == null ? 0 : int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
    );
  }

  String _text(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  Future<void> _pick(int day) async {
    final (opens, closes) = _hours[day];
    final from = await showTimePicker(context: context, initialTime: opens, helpText: 'Opening time');
    if (from == null || !mounted) return;
    final to = await showTimePicker(context: context, initialTime: closes, helpText: 'Closing time');
    if (to != null && mounted) setState(() => _hours[day] = (from, to));
  }

  void _submit() {
    if (_open.isEmpty) return warn('Choose at least one working day.');
    if (_open.any((day) => _minutes(_hours[day].$2) <= _minutes(_hours[day].$1))) {
      return warn('The closing time must be after the opening time.');
    }
    save(
      Commands.saveHours([
        for (var day = 0; day < 7; day++)
          {
            'weekday': day,
            'is_open': _open.contains(day),
            if (_open.contains(day)) ...{'opens': _text(_hours[day].$1), 'closes': _text(_hours[day].$2)},
          },
      ]),
    );
  }

  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Set your regular working hours.', style: Theme.of(context).textTheme.titleSmall),
      const Gap(SlSpace.xs),
      SlSection(
        padding: const EdgeInsets.symmetric(horizontal: SlSpace.sm, vertical: SlSpace.xs),
        child: Column(
          children: [
            for (var day = 0; day < 7; day++)
              Row(
                children: [
                  Expanded(flex: 2, child: Text(weekdays[day], style: Theme.of(context).textTheme.titleSmall)),
                  Expanded(
                    flex: 3,
                    child: _open.contains(day)
                        ? OutlinedButton(
                            onPressed: () => _pick(day),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
                            ),
                            // Shrinks instead of wrapping on narrow phones.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('${_hours[day].$1.format(context)} – ${_hours[day].$2.format(context)}'),
                            ),
                          )
                        : Text('Closed', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  ),
                  const Gap(SlSpace.xxs),
                  Semantics(
                    label: weekdays[day],
                    child: Switch(
                      value: _open.contains(day),
                      onChanged: (on) => setState(() => on ? _open.add(day) : _open.remove(day)),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      submit(_submit),
    ],
  );
}

/// 18 and 79.
class PortfolioEditor extends Editor {
  const PortfolioEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<PortfolioEditor> createState() => _PortfolioEditorState();
}

class _PortfolioEditorState extends ConsumerState<PortfolioEditor> with _Saves {
  Future<void> _add() async {
    final id = await pickAndUpload(context, ref, 'portfolio');
    if (id != null && mounted) await perform(context, ref, Commands.addPortfolio(id, ''), success: 'Photo added');
  }

  Future<void> _remove(String id) async {
    final yes = await confirmSheet(
      context,
      title: 'Remove Photo?',
      message: 'Customers will no longer see it.',
      action: 'Remove',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (yes && mounted) await perform(context, ref, Commands.deletePortfolio(id), success: 'Photo removed');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Upload clear images of your stitching work to build trust with customers.',
        textAlign: TextAlign.center,
      ),
      const Gap(),
      QueryView(
        Queries.portfolio(),
        builder: (context, data) => Wrap(
          spacing: SlSpace.xs,
          runSpacing: SlSpace.xs,
          children: [
            for (final item in asRows(data))
              Stack(
                children: [
                  StoredImage('${item['file_id']}', width: 104, height: 104, openOnTap: true),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton.filled(
                      tooltip: 'Remove photo',
                      visualDensity: VisualDensity.compact,
                      iconSize: 14,
                      onPressed: () => _remove('${item['id']}'),
                      icon: const SlGlyph(Icons.close),
                    ),
                  ),
                ],
              ),
            SizedBox(
              width: 104,
              height: 104,
              child: OutlinedButton(
                onPressed: ref.watch(actionProvider) ? null : _add,
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [SlGlyph(Icons.add_photo_alternate_outlined), Text('Add More')],
                ),
              ),
            ),
          ],
        ),
      ),
      submit(widget.onSaved),
    ],
  );
}

const requiredDocuments = {'cnic_front': 'CNIC (Front Side)', 'cnic_back': 'CNIC (Back Side)'};
const optionalDocuments = {'business_proof': 'Business Proof (Optional)', 'shop_photo': 'Shop Photo (Optional)'};

/// 19.
class DocumentsEditor extends Editor {
  const DocumentsEditor({super.key, required super.tailor, required super.action, required super.onSaved});

  @override
  ConsumerState<DocumentsEditor> createState() => _DocumentsEditorState();
}

class _DocumentsEditorState extends ConsumerState<DocumentsEditor> with _Saves {
  Future<void> _upload(String type) async {
    final id = await pickAndUpload(context, ref, 'document', cameraFirst: true);
    if (id != null && mounted) {
      await perform(context, ref, Commands.saveDocument(type, id), success: 'Document uploaded');
    }
  }

  @override
  Widget build(BuildContext context) {
    final documents = {for (final d in widget.tailor.rows('documents')) d['doc_type']: d};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Upload valid documents for your verification.', textAlign: TextAlign.center),
        const Gap(),
        SlTiles([
          for (final MapEntry(key: type, value: label) in {...requiredDocuments, ...optionalDocuments}.entries)
            SlTile(
              leading: StoredImage(
                documents[type]?['file_id'] as String?,
                height: 48,
                placeholder: Icons.badge_outlined,
              ),
              title: label,
              subtitle: documents[type] == null
                  ? 'Tap to upload'
                  : documents[type]!.text('review_note', SlFormat.title(documents[type]!['status'])),
              selected: documents[type] != null,
              onTap: () => _upload(type),
            ),
        ]),
        submit(
          () => requiredDocuments.keys.any((t) => !documents.containsKey(t))
              ? warn('Upload both sides of your CNIC.')
              : widget.onSaved(),
        ),
      ],
    );
  }
}
