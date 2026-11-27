import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';

/// Password rules shown under "new password" fields; the server enforces them.
List<(String, bool)> slPasswordRules(String value) => [
      ('At least 8 characters', value.length >= 8),
      ('One uppercase letter (A-Z)', value.contains(RegExp('[A-Z]'))),
      ('One lowercase letter (a-z)', value.contains(RegExp('[a-z]'))),
      ('One number (0-9)', value.contains(RegExp('[0-9]'))),
    ];

class SlPasswordChecklist extends StatelessWidget {
  const SlPasswordChecklist(this.value, {super.key});

  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (rule, met) in slPasswordRules(value))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: SlSpace.xxs / 2),
              child: Row(children: [
                Icon(met ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 18, color: met ? SlColors.success : SlColors.muted),
                const SizedBox(width: SlSpace.xs),
                Expanded(child: Text(rule, style: Theme.of(context).textTheme.bodySmall)),
              ]),
            ),
        ],
      );
}

class SlPasswordField extends StatefulWidget {
  const SlPasswordField({super.key, required this.controller, this.label = 'Password', this.validator, this.onChanged});

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;

  @override
  State<SlPasswordField> createState() => _SlPasswordFieldState();
}

class _SlPasswordFieldState extends State<SlPasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        autofillHints: const [AutofillHints.password],
        validator: widget.validator,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Show password' : 'Hide password',
            onPressed: () => setState(() => _hidden = !_hidden),
            icon: Icon(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          ),
        ),
      );
}

/// One-time code boxes backed by a single hidden text field, so paste and SMS autofill work.
class SlCodeField extends StatefulWidget {
  const SlCodeField({super.key, required this.length, required this.onChanged, this.onCompleted});

  final int length;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<SlCodeField> createState() => _SlCodeFieldState();
}

class _SlCodeFieldState extends State<SlCodeField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String value) {
    setState(() {});
    widget.onChanged(value);
    if (value.length == widget.length) widget.onCompleted?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text;
    final theme = Theme.of(context);
    return Stack(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.length; i++)
              Flexible(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 48),
                  height: 54,
                  margin: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(SlRadius.medium),
                    border: Border.all(
                      color: i == text.length ? theme.colorScheme.primary : theme.colorScheme.outline,
                      width: i == text.length ? 1.5 : 1,
                    ),
                  ),
                  child: Text(i < text.length ? text[i] : '', style: theme.textTheme.titleLarge),
                ),
              ),
          ],
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              showCursor: false,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.length),
              ],
              decoration: const InputDecoration(counterText: '', labelText: 'Verification code'),
              onChanged: _changed,
            ),
          ),
        ),
      ],
    );
  }
}

/// Full-width primary button that shows progress and ignores taps while busy.
class SlSubmitButton extends StatelessWidget {
  const SlSubmitButton(this.label, {super.key, required this.onPressed, this.busy = false, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : onPressed,
          child: busy
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                  if (icon != null) ...[const SizedBox(width: SlSpace.xs), Icon(icon, size: 18)],
                ]),
        ),
      );
}

/// Page position markers of an onboarding carousel.
class SlPageDots extends StatelessWidget {
  const SlPageDots({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Page ${index + 1} of $count',
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == index ? SlColors.primary : Colors.transparent,
                  border: Border.all(color: i == index ? SlColors.primary : SlColors.muted),
                ),
              ),
          ],
        ),
      );
}
