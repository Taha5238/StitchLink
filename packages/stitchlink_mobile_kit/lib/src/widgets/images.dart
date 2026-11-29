import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../data.dart';
import '../json.dart';
import '../providers.dart';
import 'layout.dart';
import 'sheets.dart';
import 'states.dart';

/// Where the server publishes signed links for private files.
Query fileLinkQuery(String fileId) => Query('/files/$fileId/url');

/// An image stored privately, fetched through a short lived signed link.
class StoredImage extends ConsumerWidget {
  const StoredImage(
    this.fileId, {
    super.key,
    this.width,
    this.height = 72,
    this.placeholder = Icons.checkroom,
    this.radius = SlRadius.medium,
    this.fit = BoxFit.cover,
    this.openOnTap = false,
  });

  final String? fileId;
  final double? width;
  final double height;

  /// Shown when there is no image.
  final IconData placeholder;
  final double radius;
  final BoxFit fit;
  final bool openOnTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget icon(IconData data) => Center(
      child: SlGlyph(data, color: SlColors.primary, size: (height * 0.4).clamp(18, 64)),
    );
    Widget box(Widget child) => Container(
      width: width ?? height,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: SlColors.ivory, borderRadius: BorderRadius.circular(radius)),
      child: child,
    );
    final id = fileId;
    if (id == null || id.isEmpty) return box(icon(placeholder));
    final link = ref.watch(queryProvider(fileLinkQuery(id)));
    final url = link.hasValue ? asMap(link.value)['url'] as String? : null;
    if (url == null) return box(icon(link.hasError ? Icons.lock_outline : Icons.hourglass_empty));
    final image = Image.network(url, fit: fit, errorBuilder: (_, _, _) => icon(placeholder));
    if (!openOnTap) return box(image);
    return Semantics(
      button: true,
      label: 'View image',
      child: GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => Dialog(child: InteractiveViewer(child: Image.network(url))),
        ),
        child: box(image),
      ),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {super.key, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0]).join();
    return CircleAvatar(
      radius: radius,
      backgroundColor: SlColors.blush,
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(color: SlColors.primary, fontSize: radius * 0.75, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A picture chosen on the device, before upload.
typedef PickedImage = ({Uint8List bytes, String name});

/// Asks for camera or gallery, then returns the chosen picture.
typedef ImagePickerFn = Future<PickedImage?> Function(BuildContext context, {bool cameraFirst});

Future<PickedImage?> _pickWithSheet(BuildContext context, {bool cameraFirst = false}) async {
  const camera = (ImageSource.camera, 'Take a Photo', Icons.photo_camera_outlined);
  const gallery = (ImageSource.gallery, 'Choose from Gallery', Icons.photo_library_outlined);
  final source = await chooseSheet<ImageSource>(
    context,
    title: 'Add Photo',
    options: cameraFirst ? [camera, gallery] : [gallery, camera],
  );
  if (source == null) return null;
  // Downscaling keeps uploads small enough for the server limit.
  final file = await ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 90);
  if (file == null) return null;
  final name = file.name.contains('.') ? file.name : '${file.name}.jpg';
  return (bytes: await file.readAsBytes(), name: name);
}

/// Tests replace this with a fake.
final imagePickerProvider = Provider<ImagePickerFn>((ref) => _pickWithSheet);

/// Pick a picture and upload it. Returns the stored file id.
Future<String?> pickAndUpload(BuildContext context, WidgetRef ref, String purpose, {bool cameraFirst = false}) async {
  PickedImage? picked;
  try {
    picked = await ref.read(imagePickerProvider)(context, cameraFirst: cameraFirst);
  } catch (_) {
    if (context.mounted) showMessage(context, 'The photo could not be opened. Check app permissions.', error: true);
    return null;
  }
  if (picked == null) return null;
  final result = await ref.read(actionProvider.notifier).upload(purpose, picked.bytes, picked.name);
  switch (result) {
    case ActionSuccess(:final data):
      return '$data';
    case ActionFailure(:final message):
      if (context.mounted) showMessage(context, message, error: true);
      return null;
  }
}

/// Thumbnails of uploaded pictures with an add button.
class UploadStrip extends ConsumerWidget {
  const UploadStrip({
    super.key,
    required this.fileIds,
    required this.onChanged,
    required this.purpose,
    this.max = 6,
    this.label = 'Add Photo',
  });

  final List<String> fileIds;
  final ValueChanged<List<String>> onChanged;
  final String purpose;
  final int max;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(actionProvider);
    return Wrap(
      spacing: SlSpace.xs,
      runSpacing: SlSpace.xs,
      children: [
        for (final id in fileIds)
          Stack(
            children: [
              StoredImage(id, height: 84),
              Positioned(
                right: 0,
                top: 0,
                child: IconButton.filled(
                  tooltip: 'Remove photo',
                  visualDensity: VisualDensity.compact,
                  iconSize: 14,
                  onPressed: () => onChanged([...fileIds]..remove(id)),
                  icon: const SlGlyph(Icons.close),
                ),
              ),
            ],
          ),
        if (fileIds.length < max)
          SizedBox(
            width: 96,
            height: 84,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(SlSpace.xxs)),
              onPressed: busy
                  ? null
                  : () async {
                      final id = await pickAndUpload(context, ref, purpose);
                      if (id != null) onChanged([...fileIds, id]);
                    },
              child: busy
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SlGlyph(Icons.add_a_photo_outlined, size: 22),
                        const Gap(SlSpace.xxs),
                        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
                      ],
                    ),
            ),
          ),
      ],
    );
  }
}
