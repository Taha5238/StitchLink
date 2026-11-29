import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brand.dart';
import 'glyph.dart';

/// A titled surface.
class SlSection extends StatelessWidget {
  const SlSection({super.key, this.title, this.trailing, required this.child, this.padding});

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding ?? const EdgeInsets.all(SlSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null || trailing != null)
              Padding(
                padding: const EdgeInsets.only(bottom: SlSpace.sm),
                child: Row(
                  children: [
                    Expanded(child: Text(title ?? '', style: Theme.of(context).textTheme.titleMedium)),
                    ?trailing,
                  ],
                ),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Dashboard KPI tile: icon, value, label and optional change against the previous period.
class SlStatCard extends StatelessWidget {
  const SlStatCard({super.key, required this.label, required this.value, this.icon, this.change, this.color});

  final String label;
  final String value;
  final IconData? icon;
  final num? change;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return Container(
      decoration: BoxDecoration(
        gradient: SlGradients.card,
        borderRadius: BorderRadius.circular(SlRadius.large),
        border: Border.all(color: SlColors.border),
        boxShadow: [
          BoxShadow(
            color: SlColors.primaryDark.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(SlSpace.md),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(SlRadius.medium),
                ),
                alignment: Alignment.center,
                child: SlGlyph(icon, color: accent, size: 22),
              ),
              const SizedBox(width: SlSpace.sm),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(label, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (change != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${change! >= 0 ? '+ ' : ''}$change%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: change! >= 0 ? SlColors.success : SlColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lays children in as many equal columns as fit, each at least [minWidth] wide.
class SlGrid extends StatelessWidget {
  const SlGrid({super.key, required this.children, this.minWidth = 220, this.spacing = SlSpace.md});

  final List<Widget> children;
  final double minWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = ((constraints.maxWidth + spacing) / (minWidth + spacing)).floor();
        final columns = fit.clamp(1, children.isEmpty ? 1 : children.length);
        final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final child in children) SizedBox(width: width, child: child)],
        );
      },
    );
  }
}

/// Label on the left, value on the right.
class SlInfoRow extends StatelessWidget {
  const SlInfoRow(this.label, this.value, {super.key, this.trailing, this.emphasise = false});

  final String label;
  final String value;
  final Widget? trailing;
  final bool emphasise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SlSpace.xs - 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(label, style: theme.bodySmall)),
          const SizedBox(width: SlSpace.xs),
          Expanded(
            flex: 3,
            child:
                trailing ??
                Text(value, textAlign: TextAlign.end, style: emphasise ? theme.titleSmall : theme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// The wine coloured call to action on the dashboards: a drawing, a headline and one button.
class SlBanner extends StatelessWidget {
  const SlBanner({
    super.key,
    required this.art,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onPressed,
    this.artFirst = false,
  });

  final SlArtwork art;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onPressed;

  /// Whether the drawing sits to the left of the words.
  final bool artFirst;

  @override
  Widget build(BuildContext context) {
    final drawing = SlArt(art, height: 110);
    return Container(
      padding: const EdgeInsets.all(SlSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SlRadius.large),
        gradient: SlGradients.burgundy,
        boxShadow: [
          BoxShadow(
            color: SlColors.primaryDark.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (artFirst) ...[drawing, const SizedBox(width: SlSpace.sm)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: SlColors.onPrimary)),
                const SizedBox(height: SlSpace.xxs),
                Text(subtitle, style: const TextStyle(color: SlColors.onPrimary, fontSize: 12)),
                const SizedBox(height: SlSpace.sm),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SlColors.surface,
                    foregroundColor: SlColors.primary,
                    minimumSize: const Size(64, 40),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SlRadius.xlarge)),
                    padding: const EdgeInsets.symmetric(horizontal: SlSpace.md),
                  ),
                  onPressed: onPressed,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(action, overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: SlSpace.xs),
                      const SlGlyph(Icons.arrow_forward, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!artFirst) drawing,
        ],
      ),
    );
  }
}

/// A premium card with subtle gradient background and rounded borders.
class SlGradientCard extends StatelessWidget {
  const SlGradientCard({
    super.key,
    required this.child,
    this.padding,
    this.gradient,
    this.borderRadius,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Gradient? gradient;
  final BorderRadius? borderRadius;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(SlRadius.large);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: gradient ?? SlGradients.card,
        border: border ?? Border.all(color: SlColors.border),
        boxShadow: [
          BoxShadow(
            color: SlColors.primaryDark.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(SlSpace.md),
          child: child,
        ),
      ),
    );
  }
}

/// A detail with its icon: the label above and the value below.
class SlFactRow extends StatelessWidget {
  const SlFactRow({super.key, required this.icon, required this.label, required this.value, this.note, this.trailing});

  final IconData icon;
  final String label;
  final String value;

  /// Shown after the value in the accent colour, such as the days left.
  final String? note;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SlSpace.xs),
      child: Row(
        children: [
          SlGlyph(icon, size: 22, color: theme.colorScheme.primary),
          const SizedBox(width: SlSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                Text.rich(
                  TextSpan(
                    text: value,
                    children: [
                      if (note != null)
                        TextSpan(
                          text: ' ($note)',
                          style: TextStyle(color: theme.colorScheme.primary),
                        ),
                    ],
                  ),
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
