import 'package:flutter/material.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

const _maxWidth = 560.0;

/// A mobile screen: centred title, scrolling body and an optional pinned bottom area.
class SlPage extends StatelessWidget {
  const SlPage({
    super.key,
    this.title,
    this.titleWidget,
    this.actions,
    required this.children,
    this.bottom,
    this.onRefresh,
    this.onBack,
    this.floating,
    this.controller,
    this.leading,
    this.titleAtStart = false,
    this.backgroundGradient,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final List<Widget> children;

  /// Optional background gradient (e.g. SlGradients.background).
  final Gradient? backgroundGradient;

  /// Pinned under the body, usually the primary button.
  final Widget? bottom;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onBack;
  final Widget? floating;
  final ScrollController? controller;

  /// A menu button in place of the back arrow, on dashboards.
  final Widget? leading;

  /// The customer dashboard puts its logo at the left.
  final bool titleAtStart;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      controller: controller,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(SlSpace.md, SlSpace.xs, SlSpace.md, SlSpace.xl),
      children: [
        for (final child in children)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
      ],
    );
    final hasBar = title != null || titleWidget != null || actions != null || onBack != null;
    return Scaffold(
      appBar: hasBar
          ? AppBar(
              title: titleWidget ?? (title == null ? null : Text(title!)),
              actions: actions,
              centerTitle: titleAtStart ? false : null,
              leading: leading ?? (onBack == null ? null : BackButton(onPressed: onBack)),
            )
          : null,
      floatingActionButton: floating,
      body: Container(
        decoration: backgroundGradient != null ? BoxDecoration(gradient: backgroundGradient) : null,
        child: SafeArea(
          bottom: bottom == null,
          child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list),
        ),
      ),
      bottomNavigationBar: bottom == null ? null : SlBottomBar(child: bottom!),
    );
  }
}

class SlBottomBar extends StatelessWidget {
  const SlBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    // Rises with the keyboard.
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(SlSpace.md, SlSpace.xs, SlSpace.md, SlSpace.sm),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    ),
  );
}

/// Vertical spacing between blocks of a page.
class Gap extends StatelessWidget {
  const Gap([this.size = SlSpace.sm, Key? key]) : super(key: key);

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}

/// "Explore Categories ... See All".
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: SlSpace.sm, bottom: SlSpace.xs),
    child: Row(
      children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

/// A card row: leading icon, title, subtitle and a trailing widget or chevron.
class SlTile extends StatelessWidget {
  const SlTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.destructive = false,
    this.iconColor,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool destructive;

  /// Colours the round icon when it carries a meaning, such as money in or out.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = destructive ? SlColors.error : theme.colorScheme.primary;
    return Semantics(
      selected: selected,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SlRadius.large),
          side: BorderSide(color: selected ? accent : theme.colorScheme.outlineVariant, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(SlSpace.sm),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const Gap()],
                if (leading == null && icon != null) ...[
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: (iconColor ?? accent).withValues(alpha: 0.08),
                    child: SlGlyph(icon, size: 20, color: iconColor ?? accent),
                  ),
                  const Gap(),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall?.copyWith(color: destructive ? accent : null)),
                      if (subtitle != null) Text(subtitle!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const Gap(SlSpace.xs),
                // A long badge or price shrinks instead of pushing the row off a narrow screen.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.32),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child:
                        trailing ??
                        (selected
                            ? SlGlyph(Icons.check_circle, color: accent)
                            : onTap == null
                            ? const SizedBox.shrink()
                            : const SlGlyph(Icons.chevron_right, color: SlColors.muted)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A list of tiles with the usual spacing.
class SlTiles extends StatelessWidget {
  const SlTiles(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final child in children)
        Padding(
          padding: const EdgeInsets.only(bottom: SlSpace.xs),
          child: child,
        ),
    ],
  );
}

/// The numbered progress line at the top of multi step flows.
class SlSteps extends StatelessWidget {
  const SlSteps(this.labels, {super.key, required this.current});

  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Step ${current + 1} of ${labels.length}: ${labels[current]}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: SlSpace.md),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _line(i == 0 ? null : i <= current, theme)),
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: i <= current ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                          child: i < current
                              ? const SlGlyph(Icons.check, size: 14, color: SlColors.onPrimary)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: i == current ? SlColors.onPrimary : theme.colorScheme.onSurface,
                                  ),
                                ),
                        ),
                        Expanded(child: _line(i == labels.length - 1 ? null : i < current, theme)),
                      ],
                    ),
                    const Gap(SlSpace.xxs),
                    Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: i == current ? theme.colorScheme.primary : null,
                        fontWeight: i == current ? FontWeight.w600 : null,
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

  Widget _line(bool? done, ThemeData theme) => done == null
      ? const SizedBox.shrink()
      : Container(height: 2, color: done ? theme.colorScheme.primary : theme.colorScheme.outlineVariant);
}

/// Single choice chips.
class SlChoices<T> extends StatelessWidget {
  const SlChoices({super.key, required this.options, required this.value, required this.onChanged, this.row = false});

  /// Value to label.
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T> onChanged;

  /// Filters and tabs stay on one line and scroll sideways, as drawn. Pickers wrap so that every
  /// choice is visible.
  final bool row;

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final MapEntry(key: option, value: label) in options.entries)
        ChoiceChip(label: Text(label), selected: value == option, onSelected: (_) => onChanged(option)),
    ];
    if (!row) return Wrap(spacing: SlSpace.xs, runSpacing: SlSpace.xs, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final chip in chips)
            Padding(
              padding: const EdgeInsets.only(right: SlSpace.xs),
              child: chip,
            ),
        ],
      ),
    );
  }
}

/// A vertical progress timeline.
class SlTimeline extends StatelessWidget {
  const SlTimeline(this.steps, {super.key});

  /// (title, subtitle, done)
  final List<(String, String?, bool)> steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    SlGlyph(
                      steps[i].$3 ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 22,
                      color: steps[i].$3 ? theme.colorScheme.primary : SlColors.muted,
                      semanticLabel: steps[i].$3 ? 'Done' : 'Pending',
                    ),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: steps[i + 1].$3 ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                        ),
                      ),
                  ],
                ),
                const Gap(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: SlSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(steps[i].$1, style: steps[i].$3 ? theme.textTheme.titleSmall : theme.textTheme.bodyMedium),
                        if (steps[i].$2 != null) Text(steps[i].$2!, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The large tick (or cross) of success and failure screens.
class SlResult extends StatelessWidget {
  const SlResult({super.key, required this.title, this.message, this.success = true, this.icon});

  final String title;
  final String? message;
  final bool success;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final color = success ? SlColors.success : SlColors.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SlSpace.md),
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
            child: CircleAvatar(
              radius: 40,
              backgroundColor: color,
              child: SlGlyph(icon ?? (success ? Icons.check : Icons.close), size: 44, color: SlColors.onPrimary),
            ),
          ),
          const Gap(SlSpace.md),
          Text(title, style: theme.headlineSmall, textAlign: TextAlign.center),
          if (message != null) ...[
            const Gap(SlSpace.xs),
            Text(message!, style: theme.bodyMedium, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
