/// Address book and address form (13, 14, 105–107).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';

const _labels = {'home': 'Home', 'office': 'Office', 'other': 'Other'};

IconData addressIcon(Object? label) => switch (label) {
  'home' => Icons.home_outlined,
  'office' => Icons.work_outline,
  _ => Icons.location_on_outlined,
};

/// 105.
class AddressBookPage extends StatelessWidget {
  const AddressBookPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Address Book',
    bottom: FilledButton.icon(
      onPressed: () => context.push('/addresses/new'),
      icon: const SlGlyph(Icons.add),
      label: const Text('Add New Address'),
    ),
    children: [
      const Text('Manage your pickup and delivery addresses.', textAlign: TextAlign.center),
      const Gap(SlSpace.md),
      QueryView(
        Queries.addresses(),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) {
            return const SlMessageState(
              title: 'No addresses yet',
              message: 'Add an address so a rider can collect and deliver your garments.',
              icon: Icons.location_off_outlined,
            );
          }
          return SlTiles([
            for (final a in rows)
              SlTile(
                title: a.text('title'),
                subtitle: '${addressText(a)}\n${a.text('recipient_name')} • ${a.text('phone')}',
                icon: addressIcon(a['label']),
                trailing: a.flag('is_default') ? const SlStatusBadge('active', label: 'Default') : null,
                onTap: () => context.push('/addresses/${a['id']}'),
              ),
          ]);
        },
      ),
    ],
  );
}

/// 13, 106 and 107. [onSaved] replaces the usual return to the previous screen.
class AddressFormPage extends ConsumerWidget {
  const AddressFormPage({super.key, this.addressId, this.setup = false});

  final String? addressId;

  /// Part of the first-run flow: saving shows the confirmation sheet.
  final bool setup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = addressId;
    if (id == null) return _AddressForm(setup: setup);
    final list = ref.watch(queryProvider(Queries.addresses()));
    final row = list.hasValue ? asRows(list.value).where((a) => a['id'] == id).firstOrNull : null;
    if (row != null) return _AddressForm(key: ValueKey(id), existing: row);
    return SlPage(
      title: 'Edit Address',
      children: [
        if (list.hasError)
          errorState(list.error!, () => ref.invalidate(queryProvider(Queries.addresses())))
        else if (list.hasValue)
          const SlMessageState(title: 'Address not found')
        else
          const SlSkeleton(),
      ],
    );
  }
}

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm({super.key, this.existing, this.setup = false});

  final JsonMap? existing;
  final bool setup;

  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  final _form = GlobalKey<FormState>();
  late final _fields = {
    for (final key in ['title', 'recipient_name', 'phone', 'city', 'area', 'line1', 'landmark', 'instructions'])
      key: TextEditingController(text: '${widget.existing?[key] ?? ''}'),
  };
  late String _label = '${widget.existing?['label'] ?? 'home'}';
  late bool _default = widget.existing?['is_default'] == true;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) return;
    _fields['title']!.text = _labels[_label]!;
    final session = ref.read(sessionProvider);
    if (session is SignedIn) {
      _fields['recipient_name']!.text = session.user.fullName;
      _fields['phone']!.text = session.user.phone ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    String? value(String key) {
      final text = _fields[key]!.text.trim();
      return text.isEmpty ? null : text;
    }

    final position = ref.read(locationProvider);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveAddress({
        for (final key in _fields.keys) key: value(key),
        'label': _label,
        'is_default': _default,
        'latitude': widget.existing?['latitude'] ?? position?.$1,
        'longitude': widget.existing?['longitude'] ?? position?.$2,
      }, widget.existing?['id'] as String?),
      success: widget.setup ? null : 'Address saved',
    );
    if (!ok || !mounted) return;
    if (!widget.setup) return context.leave();
    await showSlSheet<void>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SlResult(title: 'Address Saved!', message: 'Your address has been added successfully.'),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Continue to Home')),
        ],
      ),
    );
    if (mounted) context.go('/home');
  }

  Future<void> _delete() async {
    final yes = await confirmSheet(
      context,
      title: 'Delete Address?',
      message: 'This address will be removed from your address book.',
      action: 'Delete',
      icon: Icons.delete_outline,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final (ok, _) = await perform(
      context,
      ref,
      Commands.deleteAddress(widget.existing!['id'] as String),
      success: 'Address deleted',
    );
    if (ok && mounted) context.leave();
  }

  Widget _field(String key, String label, IconData icon, {int min = 0, int lines = 1, TextInputType? keyboard}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: SlSpace.sm),
        child: TextFormField(
          controller: _fields[key],
          keyboardType: keyboard,
          minLines: 1,
          maxLines: lines,
          maxLength: lines > 1 ? 200 : null,
          decoration: InputDecoration(labelText: label, prefixIcon: SlGlyph(icon)),
          validator: (v) => (v ?? '').trim().length < min ? 'Enter ${label.toLowerCase()}' : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final busy = ref.watch(actionProvider);
    return SlPage(
      title: editing ? 'Edit Address' : (widget.setup ? 'Add Address' : 'Add New Address'),
      actions: editing
          ? [IconButton(tooltip: 'Delete address', onPressed: _delete, icon: const SlGlyph(Icons.delete_outline))]
          : null,
      bottom: SlSubmitButton(editing ? 'Update Address' : 'Save Address', busy: busy, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<String>(
                options: _labels,
                value: _label,
                onChanged: (v) => setState(() {
                  if (_fields['title']!.text == _labels[_label]) _fields['title']!.text = _labels[v]!;
                  _label = v;
                }),
              ),
              const Gap(),
              _field('title', 'Address Label', Icons.bookmark_outline, min: 1),
              _field('recipient_name', 'Full Name', Icons.person_outline, min: 2),
              _field('phone', 'Phone Number', Icons.phone_outlined, min: 7, keyboard: TextInputType.phone),
              _field('city', 'City', Icons.location_city_outlined, min: 2),
              _field('area', 'Area / Locality', Icons.my_location, min: 2),
              _field('line1', 'House / Building / Street', Icons.home_outlined, min: 3),
              _field('landmark', 'Landmark (Optional)', Icons.flag_outlined),
              _field('instructions', 'Delivery Instructions (Optional)', Icons.notes, lines: 3),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Set as Default Address'),
                value: _default,
                onChanged: (v) => setState(() => _default = v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
