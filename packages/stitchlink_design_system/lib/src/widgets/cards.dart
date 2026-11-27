import 'package:flutter/material.dart';

import '../tokens.dart';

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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SlSpace.md),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                padding: const EdgeInsets.all(SlSpace.xs + 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(SlRadius.medium),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: SlSpace.sm),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: theme.textTheme.titleLarge)),
                  Text(label, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (change != null)
                    Text(
                      '${change! >= 0 ? '▲ +' : '▼ '}$change%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: change! >= 0 ? SlColors.success : SlColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
            child: trailing ??
                Text(value, textAlign: TextAlign.end, style: emphasise ? theme.titleSmall : theme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
