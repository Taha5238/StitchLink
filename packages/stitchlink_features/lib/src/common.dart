import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'device.dart';

extension Leave on BuildContext {
  /// Returns to the previous screen, or home when this one was opened directly from a link.
  void leave([String fallback = '/home']) => canPop() ? pop() : go(fallback);
}

String money(Object? value) => SlFormat.money(value);

String isoDate(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// `14:00:00` becomes `2:00 PM`.
String clock(Object? value) {
  final parts = '$value'.split(':');
  final hour = int.tryParse(parts.first) ?? 0;
  final minute = parts.length > 1 ? parts[1] : '00';
  return '${hour % 12 == 0 ? 12 : hour % 12}:$minute ${hour < 12 ? 'AM' : 'PM'}';
}

String slotText(Object? start, Object? end) => start == null ? '—' : '${clock(start)} – ${clock(end)}';

/// Calls a device feature and explains a refusal.
Future<void> useDevice(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on DeviceException catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
  } catch (_) {
    if (context.mounted) showMessage(context, 'This device cannot do that.', error: true);
  }
}

/// A small tinted label.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: SlSpace.xs, vertical: 2),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11)),
  );
}

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 18});

  final num value;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value out of 5 stars',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          SlGlyph(i <= value.round() ? Icons.star : Icons.star_border, size: size, color: SlColors.warning),
      ],
    ),
  );
}

/// A number with its label, used in dashboard grids.
class Metric extends StatelessWidget {
  const Metric(this.label, this.value, {super.key, this.icon, this.onTap, this.stacked = false});

  final String label;
  final String value;
  final IconData? icon;
  final VoidCallback? onTap;

  /// Icon above a centred value and label, for three or more to a row.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glyph = icon == null ? null : SlGlyph(icon, color: theme.colorScheme.primary);
    final words = Column(
      crossAxisAlignment: stacked ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: theme.textTheme.titleLarge),
        ),
        Text(
          label,
          textAlign: stacked ? TextAlign.center : null,
          style: theme.textTheme.bodySmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(SlSpace.sm),
          child: stacked
              ? Column(children: [?glyph, const Gap(SlSpace.xxs), words])
              : Row(
                  children: [
                    if (glyph != null) ...[glyph, const Gap(SlSpace.xs)],
                    Expanded(child: words),
                  ],
                ),
        ),
      ),
    );
  }
}

/// The wine coloured card that carries a headline figure, such as earnings or a rating.
class HeadlineCard extends StatelessWidget {
  const HeadlineCard({super.key, required this.label, required this.value, required this.icon, this.note, this.onTap});

  final String label;
  final String value;
  final IconData icon;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: SlColors.onPrimary);
    return Material(
      borderRadius: BorderRadius.circular(SlRadius.large),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [SlColors.primaryDark, SlColors.primary])),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(SlSpace.lg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: white),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: SlColors.onPrimary),
                        ),
                      ),
                      if (note != null) Text(note!, style: white),
                    ],
                  ),
                ),
                const Gap(),
                SlGlyph(icon, size: 48, color: SlColors.gold),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A chat or support message.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.mine,
    required this.text,
    this.time,
    this.fileIds = const [],
    this.sender,
  });

  final bool mine;
  final String text;
  final Object? time;
  final List<String> fileIds;
  final String? sender;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = mine ? SlColors.onPrimary : scheme.onSurface;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
        margin: const EdgeInsets.only(bottom: SlSpace.xs),
        padding: const EdgeInsets.all(SlSpace.sm),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surface,
          borderRadius: BorderRadius.circular(SlRadius.large),
          border: mine ? null : Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sender != null) Tag(sender!),
            for (final id in fileIds) StoredImage(id, width: 180, height: 180, openOnTap: true),
            if (text.isNotEmpty) Text(text, style: TextStyle(color: color)),
            if (time != null)
              Text(SlFormat.dateTime(time), style: TextStyle(color: color.withValues(alpha: 0.7), fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
