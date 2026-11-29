import 'package:flutter/material.dart';

import '../tokens.dart';
import 'glyph.dart';

/// Empty, error and similar full-area states from the design: icon, title, message, actions.
class SlMessageState extends StatelessWidget {
  const SlMessageState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  const SlMessageState.error({super.key, required this.message, this.onAction})
    : title = 'Something Went Wrong',
      icon = Icons.error_outline,
      actionLabel = 'Try Again';

  const SlMessageState.offline({super.key, this.onAction})
    : title = 'No Internet Connection',
      message = 'Please check your connection and try again.',
      icon = Icons.wifi_off,
      actionLabel = 'Try Again';

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SlSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.08),
              child: SlGlyph(icon, size: 36, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: SlSpace.md),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: SlSpace.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(message!, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
              ),
            ],
            if (onAction != null) ...[
              const SizedBox(height: SlSpace.md),
              OutlinedButton.icon(
                onPressed: onAction,
                icon: const SlGlyph(Icons.refresh, size: 18),
                label: Text(actionLabel ?? 'Refresh'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pulsing placeholder rows shown while data loads. Still when animations are disabled.
class SlSkeleton extends StatefulWidget {
  const SlSkeleton({super.key, this.rows = 4, this.height = 64});

  final int rows;
  final double height;

  @override
  State<SlSkeleton> createState() => _SlSkeletonState();
}

class _SlSkeletonState extends State<SlSkeleton> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 0.5;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      label: 'Loading',
      child: FadeTransition(
        opacity: Tween(begin: 0.35, end: 0.85).animate(_pulse),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.rows; i++)
              Container(
                height: widget.height,
                margin: const EdgeInsets.only(bottom: SlSpace.sm),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(SlRadius.medium)),
              ),
          ],
        ),
      ),
    );
  }
}
