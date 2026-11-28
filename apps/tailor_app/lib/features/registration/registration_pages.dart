/// Workshop registration and verification (08, 09, 11–20).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/gate.dart';
import '../../domain/tailor_api.dart';
import '../workshop/editors.dart';

const _titles = [
  'Set Up Your Tailor Profile',
  'Personal Information',
  'Workshop Information',
  'Workshop Address & Location',
  'Tailoring Specializations',
  'Services & Pricing Setup',
  'Working Hours & Availability',
  'Portfolio & Previous Work',
  'Verification Documents',
  'Registration Review',
];

class RegistrationPage extends ConsumerStatefulWidget {
  const RegistrationPage({super.key});

  @override
  ConsumerState<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends ConsumerState<RegistrationPage> {
  int _step = 0;

  /// Set while one step is being corrected from the review.
  bool _editing = false;

  void _next() => setState(() {
    _step = _editing ? _titles.length - 1 : _step + 1;
    _editing = false;
  });

  void _back() => setState(() {
    _step = _editing ? _titles.length - 1 : _step - 1;
    _editing = false;
  });

  Future<void> _submit() async {
    await perform(context, ref, Commands.submitRegistration(), success: 'Submitted for verification');
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(tailorProvider);
    final tailor = value.value;
    if (tailor == null) return const LoadingPage();
    final action = _editing ? 'Save' : 'Next';
    final Widget body = switch (_step) {
      0 => _Intro(onStart: _next),
      1 => QueryView(
        SharedQueries.profile(),
        builder: (context, data) => ProfileForm(asMap(data), action: action, onSaved: () async => _next()),
      ),
      2 => WorkshopEditor(tailor: tailor, action: action, onSaved: _next),
      3 => AddressEditor(tailor: tailor, action: action, onSaved: _next),
      4 => SpecializationEditor(tailor: tailor, action: action, onSaved: _next),
      5 => ServicesEditor(tailor: tailor, action: action, onSaved: _next),
      6 => HoursEditor(tailor: tailor, action: action, onSaved: _next),
      7 => PortfolioEditor(tailor: tailor, action: action, onSaved: _next),
      8 => DocumentsEditor(tailor: tailor, action: action, onSaved: _next),
      _ => _Review(
        tailor: tailor,
        onEdit: (step) => setState(() {
          _step = step;
          _editing = true;
        }),
        onSubmit: _submit,
      ),
    };
    // Later steps need the workshop that step 3 creates.
    final needsWorkshop = _step > 2 && tailor['workshop'] == null;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: SlPage(
        title: 'Step ${_step + 1} of ${_titles.length}',
        onBack: _step == 0 ? null : _back,
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
        children: [
          LinearProgressIndicator(value: (_step + 1) / _titles.length, semanticsLabel: 'Registration progress'),
          const Gap(SlSpace.md),
          Text(_titles[_step], style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
          const Gap(),
          // Each step keeps its own form state.
          KeyedSubtree(
            key: ValueKey(_step),
            child: needsWorkshop
                ? SlMessageState(
                    title: 'Add your workshop first',
                    actionLabel: 'Workshop Information',
                    onAction: () => setState(() => _step = 2),
                  )
                : body,
          ),
        ],
      ),
    );
  }
}

/// 11.
class _Intro extends StatelessWidget {
  const _Intro({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const CircleAvatar(
        radius: 64,
        backgroundColor: SlColors.blush,
        child: Icon(Icons.content_cut, size: 64, color: SlColors.primary),
      ),
      const Gap(),
      const Text(
        "Let's set up your profile, workshop and services to start receiving stitching orders.",
        textAlign: TextAlign.center,
      ),
      const Gap(),
      const SlTiles([
        SlTile(title: 'Add personal details', icon: Icons.person_outline),
        SlTile(title: 'Set up your workshop', icon: Icons.storefront_outlined),
        SlTile(title: 'Add services & pricing', icon: Icons.sell_outlined),
      ]),
      const Gap(),
      SlSubmitButton('Get Started', icon: Icons.arrow_forward, onPressed: onStart),
    ],
  );
}

/// 20.
class _Review extends ConsumerWidget {
  const _Review({required this.tailor, required this.onEdit, required this.onSubmit});

  final JsonMap tailor;
  final ValueChanged<int> onEdit;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workshop = tailor.child('workshop');
    final missing = tailor.strings('missing');
    final documents = tailor.rows('documents').map((d) => d['doc_type']).toSet();
    final rows = <(String, int, bool)>[
      ('Personal Information', 1, true),
      ('Workshop Information', 2, tailor['workshop'] != null),
      ('Address & Location', 3, workshop.text('address', '').isNotEmpty),
      (
        'Specializations (${workshop.strings('specializations').length} Selected)',
        4,
        workshop.strings('specializations').isNotEmpty,
      ),
      ('Services & Pricing (${workshop.rows('services').length} Services)', 5, workshop.rows('services').isNotEmpty),
      ('Working Hours', 6, workshop.rows('hours').any((h) => h.flag('is_open'))),
      ('Portfolio (${tailor.number('portfolio_count')} Photos)', 7, true),
      ('Verification Documents', 8, requiredDocuments.keys.every(documents.contains)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Review your details before submitting for verification.', textAlign: TextAlign.center),
        const Gap(),
        SlTile(
          leading: PersonAvatar(tailor.text('user.full_name')),
          title: tailor.text('user.full_name'),
          subtitle: workshop.text('name', 'No workshop yet'),
        ),
        const Gap(),
        SlTiles([
          for (final (title, step, done) in rows)
            SlTile(
              title: title,
              trailing: Icon(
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
          onPressed: missing.isEmpty ? onSubmit : null,
        ),
      ],
    );
  }
}

/// 08 and 09.
class PendingPage extends ConsumerWidget {
  const PendingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tailor = ref.watch(tailorProvider).value;
    if (tailor == null) return const LoadingPage();
    final rejected = tailor['verification_status'] == 'rejected';
    return SlPage(
      title: 'Verification',
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: () => context.push('/settings'),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
      onRefresh: () async => ref.invalidate(tailorProvider),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rejected)
            FilledButton(onPressed: () => context.push('/registration'), child: const Text('Update & Resubmit'))
          else
            FilledButton(onPressed: () => ref.invalidate(tailorProvider), child: const Text('Check Status')),
          const Gap(SlSpace.xs),
          OutlinedButton(onPressed: () => context.push('/help'), child: const Text('Contact Support')),
        ],
      ),
      children: [
        SlResult(
          success: !rejected,
          icon: rejected ? Icons.close : Icons.hourglass_top,
          title: rejected ? 'Application Not Approved' : 'Verification Pending',
          message: rejected
              ? tailor.text('rejection_reason', 'Please review your details and submit again.')
              : 'Our team is reviewing your details. We will notify you once your workshop is verified.',
        ),
        SlInfoRow('Application', '#${tailor.text('code')}'),
        SlInfoRow('Submitted', SlFormat.dateTime(tailor['submitted_at'])),
        const Gap(),
        for (final d in tailor.rows('documents'))
          SlInfoRow(SlFormat.title(d['doc_type']), d.text('review_note', SlFormat.title(d['status']))),
      ],
    );
  }
}
