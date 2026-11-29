import 'package:flutter/material.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import 'layout.dart';

/// A scrollable bottom sheet that stays above the keyboard.
Future<T?> showSlSheet<T>(BuildContext context, WidgetBuilder builder, {bool dismissible = true}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      isDismissible: dismissible,
      enableDrag: dismissible,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(SlSpace.xl, 0, SlSpace.xl, SlSpace.xl),
          child: builder(context),
        ),
      ),
    );

/// The design's confirmation sheet: icon, question, primary action and a way back.
Future<bool> confirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String cancel = 'Cancel',
  IconData icon = Icons.help_outline,
  bool destructive = false,
}) async {
  final answer = await showSlSheet<bool>(context, (context) {
    final theme = Theme.of(context);
    final accent = destructive ? SlColors.error : theme.colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: CircleAvatar(
            radius: 32,
            backgroundColor: accent.withValues(alpha: 0.1),
            child: SlGlyph(icon, size: 32, color: accent),
          ),
        ),
        const Gap(SlSpace.md),
        Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        const Gap(SlSpace.xs),
        Text(message, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
        const Gap(SlSpace.xl),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: SlColors.error) : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => Navigator.pop(context, false), child: Text(cancel)),
      ],
    );
  });
  return answer ?? false;
}

/// Picks one value from a list. Returns null when dismissed.
Future<T?> chooseSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T, String, IconData?)> options,
  T? selected,
}) => showSlSheet<T>(
  context,
  (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const Gap(),
      SlTiles([
        for (final (value, label, icon) in options)
          SlTile(title: label, icon: icon, selected: value == selected, onTap: () => Navigator.pop(context, value)),
      ]),
    ],
  ),
);

/// Collects free text, for reasons and notes. Returns null when dismissed.
Future<String?> textSheet(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  String? message,
  String initial = '',
  int minLength = 2,
  int maxLines = 3,
}) => showSlSheet<String>(
  context,
  (_) => _TextForm(
    title: title,
    label: label,
    action: action,
    message: message,
    initial: initial,
    minLength: minLength,
    maxLines: maxLines,
  ),
);

class _TextForm extends StatefulWidget {
  const _TextForm({
    required this.title,
    required this.label,
    required this.action,
    required this.message,
    required this.initial,
    required this.minLength,
    required this.maxLines,
  });

  final String title;
  final String label;
  final String action;
  final String? message;
  final String initial;
  final int minLength;
  final int maxLines;

  @override
  State<_TextForm> createState() => _TextFormState();
}

class _TextFormState extends State<_TextForm> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
      if (widget.message != null) ...[const Gap(SlSpace.xxs), Text(widget.message!)],
      const Gap(SlSpace.md),
      TextField(
        controller: _text,
        autofocus: true,
        minLines: 1,
        maxLines: widget.maxLines,
        decoration: InputDecoration(labelText: widget.label),
        onChanged: (_) => setState(() {}),
      ),
      const Gap(SlSpace.md),
      FilledButton(
        onPressed: _text.text.trim().length < widget.minLength ? null : () => Navigator.pop(context, _text.text.trim()),
        child: Text(widget.action),
      ),
    ],
  );
}
