/// Rider profile setup and verification (11–20, 57–59, 75).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/gate.dart';
import '../../domain/rider_api.dart';

const vehicleTypes = {
  'motorcycle': ('Motorcycle', Icons.two_wheeler),
  'scooter': ('Scooter', Icons.electric_scooter),
  'car': ('Car', Icons.directions_car),
  'van': ('Loader / Van', Icons.local_shipping),
};

const requiredDocuments = {
  'cnic_front': 'CNIC (Front Side)',
  'cnic_back': 'CNIC (Back Side)',
  'vehicle_registration': 'Vehicle Registration Book / Card',
};

const optionalDocuments = {
  'driving_license': 'Driving License',
  'vehicle_photo': 'Vehicle Photo',
  'insurance': 'Insurance',
};

/// A labelled date chooser.
class DateTile extends StatelessWidget {
  const DateTile({super.key, required this.label, required this.value, required this.onPicked, this.past = false});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPicked;

  /// Birth dates look back; expiry dates look forward.
  final bool past;

  @override
  Widget build(BuildContext context) => SlTile(
    title: label,
    subtitle: value == null ? 'Select a date' : SlFormat.date(isoDate(value!)),
    icon: Icons.calendar_today_outlined,
    onTap: () async {
      final today = DateUtils.dateOnly(DateTime.now());
      // A document that expires today is already unusable.
      final first = past ? DateTime(1940) : today.add(const Duration(days: 1));
      final last = past ? DateTime(today.year - 18, today.month, today.day) : DateTime(today.year + 30);
      final current = value;
      final picked = await showDatePicker(
        context: context,
        initialDate: current != null && !current.isBefore(first) && !current.isAfter(last)
            ? current
            : (past ? DateTime(today.year - 25) : first),
        firstDate: first,
        lastDate: last,
      );
      if (picked != null) onPicked(picked);
    },
  );
}

/// Each editor takes the current record, a button label and what to do once saved.
abstract class Editor extends ConsumerStatefulWidget {
  const Editor({super.key, required this.rider, required this.action, required this.onSaved});

  final JsonMap rider;
  final String action;
  final VoidCallback onSaved;
}

mixin _Saves<T extends Editor> on ConsumerState<T> {
  Future<bool> send(Command command) async => (await perform(context, ref, command)).$1;

  Future<void> save(List<Command> commands) async {
    for (final command in commands) {
      if (!await send(command) || !mounted) return;
    }
    widget.onSaved();
  }

  void warn(String text) => showMessage(context, text, error: true);

  Widget submit(VoidCallback onPressed) => Padding(
    padding: const EdgeInsets.only(top: SlSpace.lg),
    child: SlSubmitButton(widget.action, busy: ref.watch(actionProvider), onPressed: onPressed),
  );
}

/// 12 and 59.
class PhotoEditor extends Editor {
  const PhotoEditor({super.key, required super.rider, required super.action, required super.onSaved});

  @override
  ConsumerState<PhotoEditor> createState() => _PhotoEditorState();
}

class _PhotoEditorState extends ConsumerState<PhotoEditor> with _Saves {
  late String? _photo = widget.rider.at('user.avatar_file_id') as String?;

  Future<void> _pick(bool camera) async {
    final id = await pickAndUpload(context, ref, 'avatar', cameraFirst: camera);
    if (id != null && mounted) setState(() => _photo = id);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(child: StoredImage(_photo, height: 160, radius: 80, placeholder: Icons.person)),
      const Gap(),
      const Text('Add a clear photo of yourself. Your face should be clearly visible.', textAlign: TextAlign.center),
      const Gap(),
      SlTiles([
        SlTile(title: 'Take Photo', icon: Icons.photo_camera_outlined, onTap: () => _pick(true)),
        SlTile(title: 'Choose from Gallery', icon: Icons.photo_library_outlined, onTap: () => _pick(false)),
      ]),
      submit(
        () => _photo == null
            ? warn('Add your photo.')
            : save([
                SharedCommands.updateProfile({'avatar_file_id': _photo}),
              ]),
      ),
    ],
  );
}

/// 13 and 57.
class PersonalEditor extends Editor {
  const PersonalEditor({super.key, required super.rider, required super.action, required super.onSaved});

  @override
  ConsumerState<PersonalEditor> createState() => _PersonalEditorState();
}

class _PersonalEditorState extends ConsumerState<PersonalEditor> with _Saves {
  late final _name = TextEditingController(text: widget.rider.text('user.full_name', ''));
  late final _city = TextEditingController(text: widget.rider.text('city', ''));
  late final _address = TextEditingController(text: widget.rider.text('address', ''));
  late String? _gender = widget.rider.at('user.gender') as String?;
  late DateTime? _born = DateTime.tryParse('${widget.rider.at('user.date_of_birth')}');

  @override
  void dispose() {
    for (final c in [_name, _city, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_name.text.trim().length < 2 || _city.text.trim().length < 2) return warn('Enter your name and city.');
    if (_born == null || _gender == null) return warn('Choose your date of birth and gender.');
    save([
      SharedCommands.updateProfile({
        'full_name': _name.text.trim(),
        'gender': _gender,
        'date_of_birth': isoDate(_born!),
      }),
      Commands.saveDetails({'city': _city.text.trim(), 'address': _address.text.trim()}),
    ]);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Full Name'),
      ),
      const Gap(),
      if (widget.rider.at('user.phone') != null) SlInfoRow('Phone Number', widget.rider.text('user.phone')),
      if (widget.rider.at('user.email') != null) SlInfoRow('Email', widget.rider.text('user.email')),
      DateTile(label: 'Date of Birth', value: _born, past: true, onPicked: (d) => setState(() => _born = d)),
      const Gap(),
      SlChoices<String>(
        options: const {'male': 'Male', 'female': 'Female', 'other': 'Other'},
        value: _gender,
        onChanged: (v) => setState(() => _gender = v),
      ),
      const Gap(),
      TextField(
        controller: _city,
        decoration: const InputDecoration(labelText: 'City'),
      ),
      const Gap(),
      TextField(
        controller: _address,
        decoration: const InputDecoration(labelText: 'Address'),
      ),
      submit(_submit),
    ],
  );
}

/// 14–16 and 58: vehicle type, details and registration, saved together.
class VehicleEditor extends Editor {
  const VehicleEditor({super.key, required super.rider, required super.action, required super.onSaved});

  @override
  ConsumerState<VehicleEditor> createState() => _VehicleEditorState();
}

class _VehicleEditorState extends ConsumerState<VehicleEditor> with _Saves {
  late final JsonMap _vehicle = widget.rider.child('vehicle');
  late String _type = _vehicle.text('vehicle_type', 'motorcycle');
  late String _registrationType = _vehicle.text('registration_type', 'personal');
  late DateTime? _expiry = DateTime.tryParse('${_vehicle['registration_expiry']}');
  late final _fields = {
    for (final key in ['brand', 'model', 'year', 'color', 'registration_number'])
      key: TextEditingController(text: _vehicle.text(key, '')),
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    String value(String key) => _fields[key]!.text.trim();
    final year = int.tryParse(value('year'));
    if (value('brand').isEmpty || value('model').isEmpty || value('color').isEmpty) {
      return warn('Enter the brand, model and colour.');
    }
    if (year == null || year < 1980 || year > DateTime.now().year + 1) return warn('Enter a valid year.');
    if (value('registration_number').length < 3) return warn('Enter the registration number.');
    save([
      Commands.saveVehicle({
        'vehicle_type': _type,
        'brand': value('brand'),
        'model': value('model'),
        'year': year,
        'color': value('color'),
        'registration_number': value('registration_number'),
        'registration_type': _registrationType,
        if (_expiry != null) 'registration_expiry': isoDate(_expiry!),
      }),
    ]);
  }

  Widget _field(String key, String label, [TextInputType? keyboard]) => Padding(
    padding: const EdgeInsets.only(bottom: SlSpace.sm),
    child: TextField(
      controller: _fields[key],
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle('Select Vehicle Type'),
      SlTiles([
        for (final MapEntry(:key, value: (label, icon)) in vehicleTypes.entries)
          SlTile(title: label, icon: icon, selected: _type == key, onTap: () => setState(() => _type = key)),
      ]),
      const SectionTitle('Vehicle Details'),
      _field('brand', 'Vehicle Brand'),
      _field('model', 'Vehicle Model'),
      _field('year', 'Manufacturing Year', TextInputType.number),
      _field('color', 'Vehicle Color'),
      const SectionTitle('Vehicle Registration Information'),
      _field('registration_number', 'Registration Number'),
      SlChoices<String>(
        options: const {'personal': 'Personal', 'commercial': 'Commercial'},
        value: _registrationType,
        onChanged: (v) => setState(() => _registrationType = v),
      ),
      const Gap(),
      DateTile(label: 'Registration Expiry Date', value: _expiry, onPicked: (d) => setState(() => _expiry = d)),
      submit(_submit),
    ],
  );
}

/// 17.
class IdentityEditor extends Editor {
  const IdentityEditor({super.key, required super.rider, required super.action, required super.onSaved});

  @override
  ConsumerState<IdentityEditor> createState() => _IdentityEditorState();
}

class _IdentityEditorState extends ConsumerState<IdentityEditor> with _Saves {
  final _number = TextEditingController();
  late DateTime? _expiry = DateTime.tryParse('${widget.rider['cnic_expiry']}');

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _submit() {
    final number = _number.text.trim();
    final saved = widget.rider['cnic_masked'] != null;
    if (number.isEmpty && !saved) return warn('Enter your CNIC number.');
    if (number.isNotEmpty && !RegExp(r'^\d{5}-?\d{7}-?\d$').hasMatch(number)) {
      return warn('Enter the CNIC as 35202-1234567-8.');
    }
    if (_expiry == null) return warn('Choose the CNIC expiry date.');
    save([
      Commands.saveDetails({if (number.isNotEmpty) 'cnic_number': number, 'cnic_expiry': isoDate(_expiry!)}),
    ]);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Enter your CNIC details for verification.', textAlign: TextAlign.center),
      const Gap(),
      if (widget.rider['cnic_masked'] != null) SlInfoRow('Saved CNIC', widget.rider.text('cnic_masked')),
      TextField(
        controller: _number,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9-]'))],
        decoration: const InputDecoration(labelText: 'CNIC Number'),
      ),
      const Gap(),
      DateTile(label: 'CNIC Expiry Date', value: _expiry, onPicked: (d) => setState(() => _expiry = d)),
      submit(_submit),
    ],
  );
}

/// 18 and 75.
class DocumentsEditor extends Editor {
  const DocumentsEditor({super.key, required super.rider, required super.action, required super.onSaved});

  @override
  ConsumerState<DocumentsEditor> createState() => _DocumentsEditorState();
}

class _DocumentsEditorState extends ConsumerState<DocumentsEditor> with _Saves {
  Future<void> _upload(String type) async {
    final id = await pickAndUpload(context, ref, 'document', cameraFirst: true);
    if (id != null && mounted) await send(Commands.saveDocument(type, id));
  }

  @override
  Widget build(BuildContext context) {
    final documents = {for (final d in widget.rider.rows('documents')) d['doc_type']: d};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Upload clear and original documents for verification.', textAlign: TextAlign.center),
        const Gap(),
        SlTiles([
          for (final MapEntry(key: type, value: label) in {...requiredDocuments, ...optionalDocuments}.entries)
            SlTile(
              leading: StoredImage(
                documents[type]?['file_id'] as String?,
                height: 48,
                placeholder: Icons.badge_outlined,
              ),
              title: optionalDocuments.containsKey(type) ? '$label (Optional)' : label,
              subtitle: documents[type] == null
                  ? 'Tap to upload'
                  : documents[type]!.text('review_note', SlFormat.title(documents[type]!['status'])),
              selected: documents[type] != null,
              onTap: () => _upload(type),
            ),
        ]),
        const Gap(),
        const SlTile(title: 'All documents must be clear and valid.', icon: Icons.info_outline),
        submit(
          () => requiredDocuments.keys.any((t) => !documents.containsKey(t))
              ? warn('Upload the required documents.')
              : widget.onSaved(),
        ),
      ],
    );
  }
}

const _relations = ['Brother', 'Sister', 'Father', 'Mother', 'Spouse', 'Friend', 'Other'];

/// 19.
class EmergencyEditor extends Editor {
  const EmergencyEditor({super.key, required super.rider, required super.action, required super.onSaved});

  @override
  ConsumerState<EmergencyEditor> createState() => _EmergencyEditorState();
}

class _EmergencyEditorState extends ConsumerState<EmergencyEditor> with _Saves {
  late final _name = TextEditingController(text: widget.rider.text('emergency_name', ''));
  late final _phone = TextEditingController(text: widget.rider.text('emergency_phone', ''));
  late String _relation = widget.rider.text('emergency_relation', _relations.first);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (_name.text.trim().length < 2 || _phone.text.trim().length < 10) {
      return warn('Enter the contact name and mobile number.');
    }
    save([
      Commands.saveDetails({
        'emergency_name': _name.text.trim(),
        'emergency_relation': _relation,
        'emergency_phone': _phone.text.trim(),
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Add an emergency contact who can be reached if needed.', textAlign: TextAlign.center),
      const Gap(),
      TextField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Contact Name'),
      ),
      const Gap(),
      DropdownButtonFormField<String>(
        initialValue: _relation,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Relationship'),
        items: [
          for (final r in {..._relations, _relation}) DropdownMenuItem(value: r, child: Text(r)),
        ],
        onChanged: (v) => setState(() => _relation = v!),
      ),
      const Gap(),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Mobile Number'),
      ),
      submit(_submit),
    ],
  );
}

const _titles = [
  'Rider Profile Setup',
  'Upload Profile Photo',
  'Personal Information',
  'Vehicle Information',
  'CNIC / Identity Verification',
  'Upload Verification Documents',
  'Emergency Contact',
  'Registration Review',
];

/// The five phases of the design, as the index of the step's phase.
const _phases = ['Profile', 'Vehicle', 'Verify', 'Contact', 'Finish'];
const _phaseOf = [0, 0, 0, 1, 2, 2, 3, 4];

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  int _step = 0;
  bool _editing = false;

  void _next() => setState(() {
    _step = _editing ? _titles.length - 1 : _step + 1;
    _editing = false;
  });

  void _back() => setState(() {
    _step = _editing ? _titles.length - 1 : _step - 1;
    _editing = false;
  });

  @override
  Widget build(BuildContext context) {
    final rider = ref.watch(riderProvider).value;
    if (rider == null) return const LoadingPage();
    final action = _editing ? 'Save' : 'Next';
    final Widget body = switch (_step) {
      0 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SlGlyph(Icons.assignment_ind_outlined, size: 96, color: SlColors.primary),
          const Gap(),
          const Text(
            "Let's set up your rider profile so you can start receiving pickup and delivery orders.",
            textAlign: TextAlign.center,
          ),
          const Gap(SlSpace.xl),
          SlSubmitButton('Start Setup', onPressed: _next),
        ],
      ),
      1 => PhotoEditor(rider: rider, action: action, onSaved: _next),
      2 => PersonalEditor(rider: rider, action: action, onSaved: _next),
      3 => VehicleEditor(rider: rider, action: action, onSaved: _next),
      4 => IdentityEditor(rider: rider, action: action, onSaved: _next),
      5 => DocumentsEditor(rider: rider, action: action, onSaved: _next),
      6 => EmergencyEditor(rider: rider, action: action, onSaved: _next),
      _ => _Review(
        rider: rider,
        onEdit: (step) => setState(() {
          _step = step;
          _editing = true;
        }),
      ),
    };
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: SlPage(
        titleWidget: const SlLogo(height: 24),
        onBack: _step == 0 ? null : _back,
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const SlGlyph(Icons.settings_outlined),
          ),
        ],
        children: [
          SlSteps(_phases, current: _phaseOf[_step]),
          Text(_titles[_step], style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
          const Gap(),
          KeyedSubtree(key: ValueKey(_step), child: body),
        ],
      ),
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review({required this.rider, required this.onEdit});

  final JsonMap rider;
  final ValueChanged<int> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = rider.strings('missing');
    final documents = rider.rows('documents').map((d) => d['doc_type']).toSet();
    final rows = <(String, int, bool)>[
      ('Profile Photo', 1, rider.at('user.avatar_file_id') != null),
      ('Personal Information', 2, rider.text('city', '').isNotEmpty),
      ('Vehicle Information', 3, rider['vehicle'] != null),
      ('CNIC Details', 4, rider['cnic_masked'] != null),
      ('Verification Documents', 5, requiredDocuments.keys.every(documents.contains)),
      ('Emergency Contact', 6, rider['emergency_phone'] != null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlTiles([
          for (final (title, step, done) in rows)
            SlTile(
              title: title,
              trailing: SlGlyph(
                done ? Icons.check_circle : Icons.error_outline,
                color: done ? SlColors.success : SlColors.warning,
                semanticLabel: done ? 'Complete' : 'Incomplete',
              ),
              onTap: () => onEdit(step),
            ),
        ]),
        if (missing.isNotEmpty)
          Text('Still needed: ${missing.join(', ')}', style: const TextStyle(color: SlColors.warning)),
        const Gap(),
        SlSubmitButton(
          'Submit for Verification',
          icon: Icons.send,
          busy: ref.watch(actionProvider),
          onPressed: missing.isEmpty
              ? () => perform(context, ref, Commands.submitRegistration(), success: 'Registration submitted')
              : null,
        ),
      ],
    );
  }
}

/// 20 and the verification status.
class PendingPage extends ConsumerWidget {
  const PendingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(riderProvider).value;
    if (rider == null) return const LoadingPage();
    final rejected = rider['verification_status'] == 'rejected';
    return SlPage(
      titleWidget: const SlLogo(height: 24),
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: () => context.push('/settings'),
          icon: const SlGlyph(Icons.settings_outlined),
        ),
      ],
      onRefresh: () async => ref.invalidate(riderProvider),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rejected)
            FilledButton(onPressed: () => context.push('/setup'), child: const Text('Update & Resubmit'))
          else
            FilledButton(onPressed: () => ref.invalidate(riderProvider), child: const Text('Check Status')),
          const Gap(SlSpace.xs),
          OutlinedButton(onPressed: () => context.push('/help'), child: const Text('Contact Support')),
        ],
      ),
      children: [
        SlResult(
          success: !rejected,
          icon: rejected ? Icons.close : Icons.check,
          title: rejected ? 'Application Not Approved' : 'Registration Submitted!',
          message: rejected
              ? rider.text('rejection_reason', 'Please review your details and submit again.')
              : "Your profile and documents are being verified. We'll notify you once your account is approved.",
        ),
        SlInfoRow('Rider ID', rider.text('code')),
        SlInfoRow('Submitted', SlFormat.dateTime(rider['submitted_at'])),
        const Gap(),
        for (final d in rider.rows('documents'))
          SlInfoRow(SlFormat.title(d['doc_type']), d.text('review_note', SlFormat.title(d['status']))),
      ],
    );
  }
}

/// 57–59 and 75: one part of the profile on its own.
class EditPage extends ConsumerWidget {
  const EditPage(this.part, {super.key});

  final String part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(riderProvider).value;
    final title = switch (part) {
      'photo' => 'Update Profile Photo',
      'vehicle' => 'Edit Vehicle Information',
      'documents' => 'Documents & Verification',
      'identity' => 'CNIC Details',
      'emergency' => 'Emergency Contact',
      _ => 'Edit Personal Profile',
    };
    if (rider == null) return SlPage(title: title, children: const [SlSkeleton()]);
    void saved() {
      showMessage(context, 'Saved');
      context.leave('/profile');
    }

    const action = 'Save Changes';
    return SlPage(
      title: title,
      children: [
        switch (part) {
          'photo' => PhotoEditor(rider: rider, action: 'Update Photo', onSaved: saved),
          'vehicle' => VehicleEditor(rider: rider, action: 'Update Vehicle', onSaved: saved),
          'documents' => DocumentsEditor(rider: rider, action: 'Done', onSaved: () => context.leave('/profile')),
          'identity' => IdentityEditor(rider: rider, action: action, onSaved: saved),
          'emergency' => EmergencyEditor(rider: rider, action: action, onSaved: saved),
          _ => PersonalEditor(rider: rider, action: action, onSaved: saved),
        },
      ],
    );
  }
}
