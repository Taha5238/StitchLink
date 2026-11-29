/// Widgets used by several customer features.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../domain/customer_api.dart';
import '../domain/repositories.dart';

extension Leave on BuildContext {
  /// Returns to the previous screen, or home when this one was opened directly from a link.
  void leave([String fallback = '/home']) => canPop() ? pop() : go(fallback);
}

String money(Object? value) => SlFormat.money(value);

/// The server's stable ids make a repeated tap safe.
String newKey() => 'app-${DateTime.now().microsecondsSinceEpoch}';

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

String addressText(JsonMap a) =>
    [a['line1'], a['area'], a['city']].where((v) => v != null && '$v'.isNotEmpty).join(', ');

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

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final Object? status;

  @override
  Widget build(BuildContext context) => SlStatusBadge(status);
}

/// Rating star, average and review count.
class Rating extends StatelessWidget {
  const Rating(this.average, this.count, {super.key});

  final Object? average;
  final Object? count;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final reviews = int.tryParse('$count') ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SlGlyph(Icons.star, size: 16, color: SlColors.warning, semanticLabel: 'Rating'),
        const Gap(SlSpace.xxs),
        Flexible(
          child: Text(
            reviews == 0 ? 'No reviews yet' : '${double.tryParse('$average')?.toStringAsFixed(1)} ($reviews reviews)',
            style: style,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.onChanged, this.size = 20});

  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        if (onChanged == null)
          SlGlyph(i <= value ? Icons.star : Icons.star_border, size: size, color: SlColors.warning)
        else
          IconButton(
            tooltip: '$i star${i == 1 ? '' : 's'}',
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged!(i),
            icon: SlGlyph(i <= value ? Icons.star : Icons.star_border, size: size, color: SlColors.warning),
          ),
    ],
  );
}

class FavoriteButton extends ConsumerStatefulWidget {
  const FavoriteButton(this.workshopId, {super.key, required this.initial});

  final String workshopId;
  final bool initial;

  @override
  ConsumerState<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends ConsumerState<FavoriteButton> {
  late bool _on = widget.initial;

  @override
  void didUpdateWidget(FavoriteButton old) {
    super.didUpdateWidget(old);
    if (old.initial != widget.initial) _on = widget.initial;
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _on ? 'Remove from favourites' : 'Add to favourites',
    onPressed: () async {
      final next = !_on;
      setState(() => _on = next);
      final (ok, _) = await perform(context, ref, Commands.favorite(widget.workshopId, next));
      if (!ok && mounted) setState(() => _on = !next);
    },
    icon: SlGlyph(_on ? Icons.favorite : Icons.favorite_border, color: SlColors.primary),
  );
}

/// The tailor card of search results, favourites and tailor selection.
class TailorCard extends StatelessWidget {
  const TailorCard(this.tailor, {super.key, this.onTap, this.trailing, this.selected = false, this.badge});

  final JsonMap tailor;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool selected;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final distance = tailor['distance_km'];
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SlRadius.large),
        side: BorderSide(
          color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap ?? () => context.push('/tailors/${tailor['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(SlSpace.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StoredImage(
                (tailor['cover_file_id'] ?? tailor['logo_file_id']) as String?,
                width: 76,
                height: 76,
                placeholder: Icons.storefront,
              ),
              const Gap(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(child: Text(tailor.text('name'), style: theme.textTheme.titleSmall)),
                        if (tailor.flag('verified')) ...[
                          const Gap(SlSpace.xxs),
                          const SlGlyph(Icons.verified, size: 16, color: SlColors.primary, semanticLabel: 'Verified'),
                        ],
                      ],
                    ),
                    if (badge != null) SlStatusBadge('approved', label: badge),
                    Rating(tailor['rating_avg'], tailor['rating_count']),
                    Text(
                      [if (distance != null) '$distance km', tailor.text('area', tailor.text('city'))].join(' • '),
                      style: theme.textTheme.bodySmall,
                    ),
                    const Gap(SlSpace.xxs),
                    Wrap(
                      spacing: SlSpace.xxs,
                      runSpacing: SlSpace.xxs,
                      children: [for (final s in tailor.strings('specializations').take(3)) Tag(specialityName(s))],
                    ),
                  ],
                ),
              ),
              trailing ?? FavoriteButton('${tailor['id']}', initial: tailor.flag('is_favorite')),
            ],
          ),
        ),
      ),
    );
  }
}

/// The server's speciality codes as the designs word them.
const specializationNames = {
  'mens_wear': "Men's Wear",
  'womens_wear': "Women's Wear",
  'kids_wear': "Kids' Wear",
  'formal_wear': 'Formal Wear',
  'party_wear': 'Party Wear',
  'bridal_wear': 'Bridal Wear',
  'casual_wear': 'Casual Wear',
  'uniforms': 'Uniforms',
  'custom_stitching': 'Custom Stitching',
  'alterations': 'Alterations',
};

String specialityName(String code) => specializationNames[code] ?? SlFormat.title(code);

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

/// An order row in lists.
class OrderCard extends StatelessWidget {
  const OrderCard(this.order, {super.key, this.onTap});

  final JsonMap order;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final progress = order.number('progress');
    return Card(
      child: InkWell(
        onTap: onTap ?? () => context.push('/orders/${order['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(SlSpace.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StoredImage(order['image_file_id'] as String?, height: 68),
              const Gap(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('#${order.text('code')}', style: theme.bodySmall),
                    Text(order.text('title'), style: theme.titleSmall),
                    Text(order.text('workshop_name', 'Tailor not assigned yet'), style: theme.bodySmall),
                    const Gap(SlSpace.xxs),
                    Wrap(
                      spacing: SlSpace.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(order['status']),
                        Text('Due ${SlFormat.date(order['due_date'])}', style: theme.bodySmall),
                      ],
                    ),
                    if (progress > 0 && progress < 100) ...[
                      const Gap(SlSpace.xs),
                      LinearProgressIndicator(value: progress / 100, semanticsLabel: 'Progress $progress%'),
                    ],
                  ],
                ),
              ),
              Text(money(order['total']), style: theme.titleSmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable square used for garments and categories.
class PickTile extends StatelessWidget {
  const PickTile({
    super.key,
    required this.label,
    this.imageId,
    this.icon = Icons.checkroom,
    this.selected = false,
    required this.onTap,
    this.caption,
  });

  final String label;
  final String? imageId;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SlRadius.medium),
          side: BorderSide(
            color: selected ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(SlSpace.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 56,
                  child: imageId != null
                      ? StoredImage(imageId, height: 56)
                      : SlGlyph(icon, size: 40, color: theme.colorScheme.primary),
                ),
                const Gap(SlSpace.xxs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface),
                ),
                if (caption != null) Text(caption!, style: theme.textTheme.bodySmall?.copyWith(fontSize: 11)),
                if (selected) SlGlyph(Icons.check_circle, size: 16, color: theme.colorScheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData garmentIcon(String slug) => switch (slug) {
  final s when s.contains('dress') || s.contains('lehenga') || s.contains('gown') => Icons.woman,
  final s when s.contains('trouser') || s.contains('pant') => Icons.straighten,
  final s when s.contains('suit') || s.contains('coat') || s.contains('blazer') => Icons.business_center_outlined,
  final s when s.contains('kids') || s.contains('uniform') => Icons.child_care,
  _ => Icons.dry_cleaning,
};
