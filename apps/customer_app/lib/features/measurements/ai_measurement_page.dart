/// AI camera measurement (29–38). Results are estimates the customer reviews and may correct.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../booking/booking_model.dart';
import 'measurement_pages.dart';

enum _Stage { intro, height, consent, front, side, review, job, confirm }

class AiMeasurementPage extends ConsumerStatefulWidget {
  const AiMeasurementPage({super.key, this.garmentId});

  final String? garmentId;

  @override
  ConsumerState<AiMeasurementPage> createState() => _AiMeasurementPageState();
}

class _AiMeasurementPageState extends ConsumerState<AiMeasurementPage> {
  final _height = TextEditingController();
  final _inches = TextEditingController();
  final _name = TextEditingController();
  final _edits = <String, TextEditingController>{};

  _Stage _stage = _Stage.intro;
  late String? _garment = widget.garmentId;
  String _heightUnit = 'cm';
  String? _front;
  String? _side;
  String? _jobId;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [_height, _inches, _name, ..._edits.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(_Stage stage) => setState(() => _stage = stage);

  /// Height in the unit sent to the server: centimetres, or decimal feet.
  num? get _heightValue {
    final main = num.tryParse(_height.text.trim());
    if (main == null) return null;
    if (_heightUnit == 'cm') return main;
    final inches = num.tryParse(_inches.text.trim()) ?? 0;
    return double.parse((main + inches / 12).toStringAsFixed(3));
  }

  void _checkHeight() {
    final value = _heightValue;
    final cm = value == null ? 0 : (_heightUnit == 'cm' ? value : value * 30.48);
    if (_garment == null) return showMessage(context, 'Choose a garment.', error: true);
    if (cm < 90 || cm > 230) return showMessage(context, 'Enter your height between 90 and 230 cm.', error: true);
    _go(_Stage.consent);
  }

  Future<void> _capture(bool front) async {
    final id = await pickAndUpload(context, ref, 'body_photo', cameraFirst: true);
    if (id == null || !mounted) return;
    setState(() {
      front ? _front = id : _side = id;
      _stage = front && _side == null ? _Stage.side : _Stage.review;
    });
  }

  Future<void> _submit() async {
    final (ok, data) = await perform(
      context,
      ref,
      Commands.startMeasurement({
        'garment_type_id': _garment,
        'height': _heightValue,
        'height_unit': _heightUnit,
        'front_file_id': _front,
        'side_file_id': _side,
        'consent': true,
      }),
    );
    if (!ok || !mounted) return;
    setState(() {
      _jobId = '${asMap(data)['id']}';
      _stage = _Stage.job;
    });
    _poll = Timer.periodic(const Duration(seconds: 2), (timer) {
      final value = ref.read(queryProvider(Queries.measurementJob(_jobId!, 'in')));
      final status = value.hasValue ? asMap(value.value)['status'] : null;
      if (status == 'succeeded' || status == 'failed') return timer.cancel();
      ref.invalidate(queryProvider(Queries.measurementJob(_jobId!, 'in')));
    });
  }

  Future<void> _save() async {
    final values = {for (final MapEntry(:key, :value) in _edits.entries) key: ?num.tryParse(value.text.trim())};
    if (_name.text.trim().isEmpty) return showMessage(context, 'Name this profile.', error: true);
    final (ok, data) = await perform(
      context,
      ref,
      Commands.saveMeasurement(_jobId!, {'name': _name.text.trim(), 'unit': 'in', 'values': values}),
      success: 'Measurement profile saved',
    );
    if (!ok || !mounted) return;
    final profile = asMap(data);
    if (ref.read(bookingProvider).garment?['id'] == _garment) {
      ref.read(bookingProvider.notifier).update((d) => d.copyWith(profile: profile));
      return context.leave();
    }
    context.pushReplacement('/measurements/${profile['id']}');
  }

  void _back() {
    switch (_stage) {
      case _Stage.intro:
        context.leave();
      case _Stage.job:
        _poll?.cancel();
        _go(_Stage.review);
      case _Stage.confirm:
        _go(_Stage.job);
      default:
        _go(_Stage.values[_stage.index - 1]);
    }
  }

  Widget _page({required String title, required List<Widget> children, Widget? bottom}) => PopScope(
    canPop: _stage == _Stage.intro,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: SlPage(title: title, onBack: _back, bottom: bottom, children: children),
  );

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _Stage.intro => _intro(),
    _Stage.height => _heightStage(),
    _Stage.consent => _consent(),
    _Stage.front => _captureStage(true),
    _Stage.side => _captureStage(false),
    _Stage.review => _review(),
    _Stage.job => _job(),
    _Stage.confirm => _confirm(),
  };

  Widget _intro() => _page(
    title: 'AI Camera Measurement',
    bottom: SlSubmitButton('Start Measurement', icon: Icons.arrow_forward, onPressed: () => _go(_Stage.height)),
    children: const [
      Text('Get estimated body measurements using your smartphone camera.', textAlign: TextAlign.center),
      Gap(SlSpace.lg),
      CircleAvatar(
        radius: 72,
        backgroundColor: SlColors.blush,
        child: Icon(Icons.accessibility_new, size: 80, color: SlColors.primary),
      ),
      Gap(SlSpace.lg),
      SlTiles([
        SlTile(title: 'Quick & Easy', subtitle: 'Two photos: front and side', icon: Icons.bolt),
        SlTile(title: 'AI Estimates', subtitle: 'You review them and can correct any value', icon: Icons.track_changes),
        SlTile(title: 'Private & Secure', subtitle: 'Photos are stored privately', icon: Icons.shield_outlined),
      ]),
    ],
  );

  Widget _heightStage() => _page(
    title: 'Enter Your Height',
    bottom: SlSubmitButton('Continue', onPressed: _checkHeight),
    children: [
      const Text('Your height helps us calculate accurate measurements.', textAlign: TextAlign.center),
      const Gap(SlSpace.md),
      QueryView(
        Queries.garments(),
        skeletonRows: 1,
        builder: (context, data) => DropdownButtonFormField<String>(
          initialValue: _garment,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Garment'),
          items: [for (final g in asRows(data)) DropdownMenuItem(value: '${g['id']}', child: Text('${g['name']}'))],
          onChanged: (v) => setState(() => _garment = v),
        ),
      ),
      const Gap(),
      SlChoices<String>(
        options: const {'cm': 'cm', 'ft': 'ft'},
        value: _heightUnit,
        onChanged: (v) => setState(() {
          _heightUnit = v;
          _height.clear();
          _inches.clear();
        }),
      ),
      const Gap(),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _height,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              decoration: InputDecoration(labelText: _heightUnit == 'cm' ? 'Your Height' : 'Feet'),
            ),
          ),
          if (_heightUnit == 'ft') ...[
            const Gap(),
            Expanded(
              child: TextField(
                controller: _inches,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Inches'),
              ),
            ),
          ],
        ],
      ),
      const Gap(),
      const SlTile(title: 'Use your actual height for better accuracy.', icon: Icons.info_outline),
    ],
  );

  Widget _consent() => _page(
    title: 'Allow Camera Access',
    bottom: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(onPressed: () => _go(_Stage.front), child: const Text('Allow Camera Access')),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => context.leave(), child: const Text('Not Now')),
      ],
    ),
    children: const [
      Icon(Icons.photo_camera, size: 80, color: SlColors.primary),
      Gap(),
      Text(
        'We need your front and side photos for AI measurement. By continuing you agree that they are uploaded '
        'and processed to estimate your measurements. You can delete them afterwards.',
        textAlign: TextAlign.center,
      ),
      Gap(),
      SlTiles([
        SlTile(title: 'Capture full body photos', icon: Icons.photo_camera_outlined),
        SlTile(title: 'Analyse your body shape with AI', icon: Icons.insights_outlined),
        SlTile(title: 'Your photos are private and secure', icon: Icons.lock_outline),
      ]),
    ],
  );

  Widget _captureStage(bool front) {
    final tips = front
        ? const [
            (Icons.accessibility_new, 'Stand straight'),
            (Icons.checkroom, 'Wear fitted clothes'),
            (Icons.wb_sunny_outlined, 'Good lighting'),
            (Icons.crop_free, 'Full body in frame'),
          ]
        : const [
            (Icons.switch_left, 'Side view'),
            (Icons.checkroom, 'Keep the same outfit'),
            (Icons.accessibility, 'Stand naturally'),
            (Icons.crop_free, 'Keep your entire body visible'),
          ];
    return _page(
      title: 'Capture ${front ? 'Front' : 'Side'} Photo',
      bottom: SlSubmitButton(
        'Take or Choose Photo',
        icon: Icons.photo_camera,
        busy: ref.watch(actionProvider),
        onPressed: () => _capture(front),
      ),
      children: [
        Container(
          height: 260,
          decoration: BoxDecoration(
            border: Border.all(color: SlColors.primary, width: 2),
            borderRadius: BorderRadius.circular(SlRadius.large),
          ),
          child: Icon(
            front ? Icons.accessibility_new : Icons.directions_walk,
            size: 180,
            color: SlColors.muted,
            semanticLabel: 'Pose guide',
          ),
        ),
        const Gap(),
        SlTiles([for (final (icon, text) in tips) SlTile(title: text, icon: icon)]),
      ],
    );
  }

  Widget _review() => _page(
    title: 'Review Your Photos',
    bottom: SlSubmitButton(
      'Continue',
      busy: ref.watch(actionProvider),
      onPressed: _front != null && _side != null ? _submit : null,
    ),
    children: [
      const Text('Make sure both photos are clear and your full body is visible.', textAlign: TextAlign.center),
      const Gap(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, id, front) in [('Front View', _front, true), ('Side View', _side, false)])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(SlSpace.xxs),
                child: Column(
                  children: [
                    StoredImage(id, width: double.infinity, height: 220, openOnTap: true),
                    const Gap(SlSpace.xxs),
                    Text(label),
                    OutlinedButton.icon(
                      onPressed: () => _capture(front),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Retake'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ],
  );

  /// 35, 36 and 38 depending on the job.
  Widget _job() {
    final query = Queries.measurementJob(_jobId!, 'in');
    final value = ref.watch(queryProvider(query));
    final job = value.hasValue ? asMap(value.value) : null;
    final status = job?['status'];
    if (status == 'failed') {
      return _page(
        title: 'Measurement Failed',
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              onPressed: () => setState(() {
                _front = _side = null;
                _stage = _Stage.front;
              }),
              icon: const Icon(Icons.photo_camera),
              label: const Text('Retake Photos'),
            ),
            const Gap(SlSpace.xs),
            OutlinedButton(
              onPressed: () => context.pushReplacement('/measurements/new?garment=$_garment'),
              child: const Text('Enter Manually Instead'),
            ),
          ],
        ),
        children: [
          const SlResult(
            success: false,
            icon: Icons.broken_image_outlined,
            title: "Couldn't Get Accurate Measurements",
          ),
          for (final reason in job!.strings('failure_reasons')) Text('• $reason'),
          const SectionTitle('Please make sure'),
          const Text('Your full body is visible, the lighting is good, you stand straight and wear fitted clothes.'),
        ],
      );
    }
    if (status != 'succeeded') {
      return _page(
        title: 'Analyzing',
        children: [
          if (value.hasError)
            errorState(value.error!, () => ref.invalidate(queryProvider(query)))
          else ...const [
            Gap(SlSpace.xxl),
            Center(child: SizedBox.square(dimension: 96, child: CircularProgressIndicator(strokeWidth: 6))),
            Gap(SlSpace.lg),
            Text('Analyzing Your Photos...', textAlign: TextAlign.center),
            Gap(),
            SlTimeline([
              ('Processing photos', null, true),
              ('Detecting body landmarks', null, false),
              ('Calculating measurements', null, false),
              ('Preparing results', null, false),
            ]),
          ],
        ],
      );
    }
    final estimates = job!.rows('estimates');
    for (final e in estimates) {
      _edits.putIfAbsent('${e['code']}', () => TextEditingController(text: '${e['value']}'));
    }
    final confidence = (job.number('confidence') * (job.number('confidence') <= 1 ? 100 : 1)).round();
    return _page(
      title: 'Estimated Measurements',
      bottom: SlSubmitButton('Use These Measurements', onPressed: () => _go(_Stage.confirm)),
      children: [
        Center(child: SlStatusBadge('success', label: 'AI Estimated • $confidence% confidence')),
        const Gap(),
        SlSection(
          child: Column(
            children: [
              for (final e in estimates)
                SlInfoRow(e.text('label'), '${_edits['${e['code']}']!.text} ${unitName(job['unit'])}'),
            ],
          ),
        ),
        const Gap(),
        for (final warning in job.strings('warnings')) SlTile(title: warning, icon: Icons.warning_amber),
        SlTile(title: job.text('disclaimer'), icon: Icons.info_outline),
        const Gap(),
        OutlinedButton.icon(
          onPressed: () => _go(_Stage.confirm),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit Measurements'),
        ),
        TextButton(
          onPressed: () =>
              perform(context, ref, Commands.deleteMeasurementPhotos(_jobId!), success: 'Your photos were deleted'),
          child: const Text('Delete My Photos'),
        ),
      ],
    );
  }

  /// 37.
  Widget _confirm() => _page(
    title: 'Confirm Measurements',
    bottom: SlSubmitButton('Save Measurements', busy: ref.watch(actionProvider), onPressed: _save),
    children: [
      const Text('Review and save your final measurements as a profile.', textAlign: TextAlign.center),
      const Gap(),
      TextField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Profile Name', prefixIcon: Icon(Icons.checkroom)),
      ),
      const Gap(),
      for (final MapEntry(:key, :value) in _edits.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: SlSpace.xs),
          child: TextField(
            controller: value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: SlFormat.title(key), suffixText: 'in'),
          ),
        ),
    ],
  );
}
