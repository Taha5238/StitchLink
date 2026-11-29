/// First-run profile setup (11, 12) and profile editing (122).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';

/// 11 when [setup], otherwise 122.
class ProfileFormPage extends StatelessWidget {
  const ProfileFormPage({super.key, this.setup = false});

  final bool setup;

  @override
  Widget build(BuildContext context) {
    final value = QueryView(Queries.profile(), builder: (context, data) => _ProfileForm(asMap(data), setup: setup));
    return SlPage(
      title: setup ? null : 'Edit Profile',
      actions: setup ? [TextButton(onPressed: () => context.go('/setup/location'), child: const Text('Skip'))] : null,
      children: [value],
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm(this.profile, {required this.setup});

  final JsonMap profile;
  final bool setup;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(text: '${widget.profile['full_name'] ?? ''}');
  late String? _gender = widget.profile['gender'] as String?;
  late DateTime? _born = DateTime.tryParse('${widget.profile['date_of_birth']}');
  late String? _avatar = widget.profile['avatar_file_id'] as String?;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    final id = await pickAndUpload(context, ref, 'avatar');
    if (id != null && mounted) setState(() => _avatar = id);
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _born ?? DateTime(today.year - 25),
      firstDate: DateTime(1920),
      lastDate: DateTime(today.year - 10, today.month, today.day),
    );
    if (picked != null && mounted) setState(() => _born = picked);
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) return showMessage(context, 'Enter your full name', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.updateProfile({
        'full_name': _name.text.trim(),
        'gender': ?_gender,
        if (_born != null) 'date_of_birth': isoDate(_born!),
        'avatar_file_id': ?_avatar,
      }),
      success: widget.setup ? null : 'Profile updated',
    );
    if (!ok || !mounted) return;
    widget.setup ? context.go('/setup/location') : context.leave();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final busy = ref.watch(actionProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.setup) ...[
          Text('Complete Your Profile', style: theme.headlineSmall, textAlign: TextAlign.center),
          const Gap(SlSpace.xs),
          const Text('Tell us a little about yourself to personalize your experience.', textAlign: TextAlign.center),
          const Gap(SlSpace.md),
        ],
        Center(
          child: Stack(
            children: [
              StoredImage(_avatar, height: 104, radius: 52, placeholder: Icons.person),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconButton.filled(
                  tooltip: 'Change photo',
                  onPressed: busy ? null : _photo,
                  icon: const SlGlyph(Icons.photo_camera, size: 18),
                ),
              ),
            ],
          ),
        ),
        const Gap(SlSpace.lg),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: SlGlyph(Icons.person_outline)),
        ),
        const Gap(),
        Text('Gender', style: theme.titleSmall),
        const Gap(SlSpace.xs),
        SlChoices<String>(
          options: const {'male': 'Male', 'female': 'Female', 'other': 'Other'},
          value: _gender,
          onChanged: (v) => setState(() => _gender = v),
        ),
        const Gap(),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(SlRadius.medium),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Date of Birth (Optional)',
              prefixIcon: SlGlyph(Icons.calendar_today_outlined),
            ),
            child: Text(_born == null ? 'Select date' : SlFormat.date(isoDate(_born!))),
          ),
        ),
        const Gap(SlSpace.xl),
        SlSubmitButton(widget.setup ? 'Continue' : 'Save Changes', busy: busy, onPressed: _save),
      ],
    );
  }
}

/// 12.
class LocationPage extends ConsumerStatefulWidget {
  const LocationPage({super.key});

  @override
  ConsumerState<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends ConsumerState<LocationPage> {
  bool _busy = false;

  Future<void> _allow() async {
    setState(() => _busy = true);
    final problem = await ref.read(locationProvider.notifier).request();
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) return showMessage(context, problem, error: true);
    // The position is attached to the first address.
    context.go('/setup/address');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SlPage(
      onBack: () => context.go('/setup/profile'),
      children: [
        const Gap(SlSpace.md),
        const CircleAvatar(
          radius: 72,
          backgroundColor: SlColors.blush,
          child: SlGlyph(Icons.location_on, size: 80, color: SlColors.primary),
        ),
        const Gap(SlSpace.xl),
        Text('Allow Location Access', style: theme.headlineSmall, textAlign: TextAlign.center),
        const Gap(SlSpace.xs),
        const Text(
          'Find nearby tailors, get accurate pickup & delivery, and a better personalized experience.',
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.md),
        for (final (icon, text) in const [
          (Icons.location_on_outlined, 'Discover tailors near you'),
          (Icons.local_shipping_outlined, 'Enable doorstep pickup & delivery'),
          (Icons.settings_suggest_outlined, 'Get more relevant recommendations'),
        ])
          ListTile(
            leading: SlGlyph(icon, color: SlColors.primary),
            title: Text(text),
            dense: true,
          ),
        const Gap(SlSpace.lg),
        SlSubmitButton(
          'Allow Location',
          icon: Icons.location_on_outlined,
          iconFirst: true,
          busy: _busy,
          onPressed: _allow,
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => context.go('/setup/address'), child: const Text('Enter Location Manually')),
        TextButton(onPressed: () => context.go('/home'), child: const Text('Not Now')),
      ],
    );
  }
}
