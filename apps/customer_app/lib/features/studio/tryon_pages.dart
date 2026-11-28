/// Virtual try-on (75–84).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';

enum _Stage { intro, photo, review, outfit, details }

/// 75–79: choose a photo and an outfit.
class TryOnPage extends ConsumerStatefulWidget {
  const TryOnPage({super.key});

  @override
  ConsumerState<TryOnPage> createState() => _TryOnPageState();
}

class _TryOnPageState extends ConsumerState<TryOnPage> {
  _Stage _stage = _Stage.intro;
  String? _person;
  String? _garment;
  JsonMap? _outfit;
  bool _consent = false;
  String _category = '';

  void _go(_Stage stage) => setState(() => _stage = stage);

  Future<void> _photo() async {
    final id = await pickAndUpload(context, ref, 'tryon');
    if (id == null || !mounted) return;
    setState(() {
      _person = id;
      _stage = _Stage.review;
    });
  }

  Future<void> _ownGarment() async {
    // The server accepts garment pictures only under a garment or reference purpose.
    final id = await pickAndUpload(context, ref, 'reference');
    if (id == null || !mounted) return;
    setState(() {
      _garment = id;
      _outfit = null;
    });
    await _start();
  }

  Future<void> _start() async {
    final (ok, data) = await perform(
      context,
      ref,
      Commands.startTryOn(
        personFileId: _person!,
        outfitId: _outfit?['id'] as String?,
        garmentFileId: _outfit == null ? _garment : null,
      ),
    );
    if (ok && mounted) await context.push('/tryon/jobs/${asMap(data)['id']}');
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(actionProvider);
    final (title, bottom, children) = switch (_stage) {
      _Stage.intro => (
        'Virtual Try-On',
        SlSubmitButton('Try Virtual Outfit', icon: Icons.arrow_forward, onPressed: () => _go(_Stage.photo)),
        <Widget>[
          const Text('See how outfits look on you before stitching.', textAlign: TextAlign.center),
          const Gap(SlSpace.lg),
          const CircleAvatar(
            radius: 72,
            backgroundColor: SlColors.blush,
            child: Icon(Icons.checkroom, size: 72, color: SlColors.primary),
          ),
          const Gap(SlSpace.lg),
          const SlTiles([
            SlTile(title: 'Try any design virtually on your photo', icon: Icons.photo_outlined),
            SlTile(title: 'Explore styles, colors & fabrics', icon: Icons.auto_fix_high),
            SlTile(title: 'Make better stitching decisions', icon: Icons.checkroom),
          ]),
          OutlinedButton.icon(
            onPressed: () => context.push('/tryon/looks'),
            icon: const Icon(Icons.favorite_border),
            label: const Text('My Try-On Looks'),
          ),
        ],
      ),
      _Stage.photo => (
        'Upload Your Photo',
        SlSubmitButton('Upload Photo', icon: Icons.add_a_photo, busy: busy, onPressed: _consent ? _photo : null),
        <Widget>[
          const Text('Add a clear photo to try outfits virtually.', textAlign: TextAlign.center),
          const Gap(),
          const SlTiles([
            SlTile(title: 'Stand straight', icon: Icons.accessibility_new),
            SlTile(title: 'Good lighting', icon: Icons.wb_sunny_outlined),
            SlTile(title: 'Plain background', icon: Icons.wallpaper),
            SlTile(title: 'No baggy clothes', icon: Icons.checkroom),
          ]),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: (v) => setState(() => _consent = v!),
            title: const Text('I agree that my photo is uploaded and processed to create the try-on.'),
          ),
        ],
      ),
      _Stage.review => (
        'Review Your Photo',
        SlSubmitButton('Continue', onPressed: () => _go(_Stage.outfit)),
        <Widget>[
          const Text('Check that your full outfit area is visible.', textAlign: TextAlign.center),
          const Gap(),
          StoredImage(_person, width: double.infinity, height: 360, fit: BoxFit.contain, openOnTap: true),
          const Gap(),
          OutlinedButton.icon(
            onPressed: _photo,
            icon: const Icon(Icons.refresh),
            label: const Text('Choose Another Photo'),
          ),
        ],
      ),
      _Stage.outfit => (
        'Select Outfit',
        OutlinedButton.icon(
          onPressed: busy ? null : _ownGarment,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Use My Own Garment Photo'),
        ),
        <Widget>[
          const Text('Choose a design to try on virtually.', textAlign: TextAlign.center),
          const Gap(),
          QueryView(
            Queries.outfits(),
            builder: (context, data) {
              final outfits = asRows(data);
              if (outfits.isEmpty) {
                return const SlMessageState(
                  title: 'No catalogue outfits yet',
                  message: 'Use a photo of your own garment instead.',
                  icon: Icons.checkroom,
                );
              }
              final categories = {for (final o in outfits) o.text('category')};
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SlChoices<String>(
                    options: {'': 'All', for (final c in categories) c: SlFormat.title(c)},
                    value: _category,
                    onChanged: (v) => setState(() => _category = v),
                  ),
                  const Gap(),
                  SlGrid(
                    minWidth: 150,
                    spacing: SlSpace.xs,
                    children: [
                      for (final o in outfits.where((o) => _category.isEmpty || o['category'] == _category))
                        PickTile(
                          label: o.text('name'),
                          imageId: o['image_file_id'] as String?,
                          selected: _outfit?['id'] == o['id'],
                          onTap: () => setState(() {
                            _outfit = o;
                            _stage = _Stage.details;
                          }),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
      _Stage.details => (
        'Garment Details',
        SlSubmitButton('Try This Outfit', icon: Icons.arrow_forward, busy: busy, onPressed: _start),
        <Widget>[
          StoredImage(_outfit?['image_file_id'] as String?, width: double.infinity, height: 240, openOnTap: true),
          const Gap(),
          Text(_outfit?.text('name') ?? '', style: Theme.of(context).textTheme.titleLarge),
          const Gap(),
          SlInfoRow('Fabric', _outfit?.text('fabric') ?? '—'),
          SlInfoRow('Color', _outfit?.text('colors') ?? '—'),
          SlInfoRow('Work', _outfit?.text('work') ?? '—'),
          SlInfoRow('Style', _outfit?.text('style') ?? '—'),
        ],
      ),
    };
    return PopScope(
      canPop: _stage == _Stage.intro,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_Stage.values[_stage.index - 1]);
      },
      child: SlPage(
        title: title,
        onBack: () => _stage == _Stage.intro ? context.leave() : _go(_Stage.values[_stage.index - 1]),
        bottom: bottom,
        children: children,
      ),
    );
  }
}

/// 80–82 and 84: one job from processing to result.
class TryOnJobPage extends ConsumerStatefulWidget {
  const TryOnJobPage(this.jobId, {super.key});

  final String jobId;

  @override
  ConsumerState<TryOnJobPage> createState() => _TryOnJobPageState();
}

class _TryOnJobPageState extends ConsumerState<TryOnJobPage> {
  Timer? _poll;
  bool _compare = false;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) {
      final value = ref.read(queryProvider(Queries.tryOnJob(widget.jobId)));
      final status = value.hasValue ? asMap(value.value)['status'] : null;
      if (status == 'pending' || status == 'processing') {
        ref.invalidate(queryProvider(Queries.tryOnJob(widget.jobId)));
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _delete() async {
    final yes = await confirmSheet(
      context,
      title: 'Delete This Look?',
      message: 'The look and the photo you uploaded for it will be removed.',
      action: 'Delete',
      icon: Icons.delete_outline,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final (ok, _) = await perform(context, ref, Commands.deleteTryOn(widget.jobId), success: 'Look deleted');
    if (ok && mounted) context.leave();
  }

  @override
  Widget build(BuildContext context) {
    final query = Queries.tryOnJob(widget.jobId);
    final value = ref.watch(queryProvider(query));
    final job = value.hasValue ? asMap(value.value) : null;
    final status = job?['status'];
    final done = status == 'succeeded';
    return SlPage(
      title: _compare ? 'Compare Look' : 'Virtual Try-On',
      actions: job == null
          ? null
          : [IconButton(tooltip: 'Delete look', onPressed: _delete, icon: const Icon(Icons.delete_outline))],
      bottom: !done
          ? null
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.leave(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Another'),
                  ),
                ),
                const Gap(),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => perform(
                      context,
                      ref,
                      Commands.saveLook(widget.jobId, !job.flag('is_saved')),
                      success: job.flag('is_saved') ? 'Removed from your looks' : 'Look saved',
                    ),
                    icon: Icon(job!.flag('is_saved') ? Icons.bookmark : Icons.bookmark_border),
                    label: Text(job.flag('is_saved') ? 'Saved' : 'Save Look'),
                  ),
                ),
              ],
            ),
      children: [
        if (job == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else if (status == 'failed') ...[
          const SlResult(success: false, icon: Icons.broken_image_outlined, title: "Couldn't Create Your Try-On"),
          Text(job.text('error', 'Please try again with a clearer image.'), textAlign: TextAlign.center),
          const Gap(),
          const SlTile(
            title: 'Tips for a better result',
            subtitle: 'Clear front facing photo • Good lighting • Avoid loose clothing • Plain background',
            icon: Icons.lightbulb_outline,
          ),
          const Gap(),
          OutlinedButton(onPressed: () => context.leave(), child: const Text('Choose Another Photo')),
          const Gap(SlSpace.xs),
          FilledButton(
            onPressed: () => perform(context, ref, Commands.retryTryOn(widget.jobId)),
            child: const Text('Try Again'),
          ),
        ] else if (!done) ...[
          const Gap(SlSpace.xxl),
          const Icon(Icons.checkroom, size: 80, color: SlColors.primary),
          const Gap(),
          Text('Creating Your Look...', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const Gap(),
          LinearProgressIndicator(value: job.number('progress') / 100, semanticsLabel: 'Progress'),
          Text('${job['progress']}%', textAlign: TextAlign.center),
        ] else ...[
          if (job.flag('is_demo'))
            const SlTile(
              title: 'Demo preview',
              subtitle: 'No try-on provider is connected, so this is not a real AI result.',
              icon: Icons.info_outline,
            ),
          const Gap(SlSpace.xs),
          SlChoices<bool>(
            options: const {false: 'Result', true: 'Before & After'},
            value: _compare,
            onChanged: (v) => setState(() => _compare = v),
          ),
          const Gap(),
          if (_compare)
            Row(
              children: [
                for (final (label, id) in [('Before', job['person_file_id']), ('After', job['result_file_id'])])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Column(
                        children: [
                          StoredImage(id as String?, width: double.infinity, height: 320, openOnTap: true),
                          Text(label),
                        ],
                      ),
                    ),
                  ),
              ],
            )
          else
            StoredImage(
              job['result_file_id'] as String?,
              width: double.infinity,
              height: 380,
              fit: BoxFit.contain,
              openOnTap: true,
            ),
          const Gap(),
          OutlinedButton.icon(
            onPressed: () async {
              final link = await ref.read(actionProvider.notifier).read(fileLinkQuery('${job['result_file_id']}'));
              if (context.mounted && link is ActionSuccess) {
                await useDevice(
                  context,
                  () => ref.read(deviceProvider).shareText('My StitchLink look: ${asMap(link.data)['url']}'),
                );
              }
            },
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share'),
          ),
          const Gap(SlSpace.xs),
          OutlinedButton.icon(
            onPressed: () => context.push('/book/stitching'),
            icon: const Icon(Icons.content_cut),
            label: const Text('Continue with a Stitching Order'),
          ),
        ],
      ],
    );
  }
}

/// 83.
class SavedLooksPage extends StatefulWidget {
  const SavedLooksPage({super.key});

  @override
  State<SavedLooksPage> createState() => _SavedLooksPageState();
}

class _SavedLooksPageState extends State<SavedLooksPage> {
  bool _saved = true;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'My Try-On Looks',
    children: [
      SlChoices<bool>(
        options: const {true: 'Saved', false: 'All Looks'},
        value: _saved,
        onChanged: (v) => setState(() => _saved = v),
      ),
      const Gap(),
      PagedView(
        Queries.tryOnJobs(saved: _saved ? true : null),
        empty: SlMessageState(
          title: 'No looks yet',
          icon: Icons.checkroom,
          actionLabel: 'Try an Outfit',
          onAction: () => context.push('/tryon'),
        ),
        itemBuilder: (context, job) => SlTile(
          leading: StoredImage((job['result_file_id'] ?? job['person_file_id']) as String?, height: 72),
          title: SlFormat.dateTime(job['created_at']),
          subtitle: job.flag('is_saved') ? 'Saved look' : null,
          trailing: StatusBadge(job['status']),
          onTap: () => context.push('/tryon/jobs/${job['id']}'),
        ),
      ),
    ],
  );
}
