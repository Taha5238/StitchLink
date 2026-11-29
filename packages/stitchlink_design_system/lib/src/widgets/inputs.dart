import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';
import 'glyph.dart';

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
          child: Row(
            children: [
              SlGlyph(
                met ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 18,
                color: met ? SlColors.success : SlColors.muted,
              ),
              const SizedBox(width: SlSpace.xs),
              Expanded(child: Text(rule, style: Theme.of(context).textTheme.bodySmall)),
            ],
          ),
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
      prefixIcon: const SlGlyph(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _hidden = !_hidden),
        icon: SlGlyph(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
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

/// Full-width primary button with Burgundy Gradient and pill shape matching reference designs.
class SlSubmitButton extends StatelessWidget {
  const SlSubmitButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.busy = false,
    this.icon,
    this.iconFirst = false,
    this.gradient,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  /// Puts the icon before the label, as on permission and share buttons.
  final bool iconFirst;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final activeGradient = gradient ?? SlGradients.primary;
    final borderRadius = BorderRadius.circular(SlRadius.xlarge);

    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: enabled ? activeGradient : null,
        color: enabled ? null : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.12),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: SlColors.primary.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: enabled ? onPressed : null,
          child: Center(
            child: busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: SlColors.onPrimary),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: SlSpace.md),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null && iconFirst) ...[
                          SlGlyph(icon, size: 20, color: enabled ? SlColors.onPrimary : SlColors.muted),
                          const SizedBox(width: SlSpace.xs),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: enabled ? SlColors.onPrimary : SlColors.muted,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (icon != null && !iconFirst) ...[
                          const SizedBox(width: SlSpace.xs),
                          SlGlyph(icon, size: 20, color: enabled ? SlColors.onPrimary : SlColors.muted),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Secondary outlined pill button matching the reference designs (white/ivory fill, burgundy border & text).
class SlSecondaryButton extends StatelessWidget {
  const SlSecondaryButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.iconFirst = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool iconFirst;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(SlRadius.xlarge);
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: SlColors.primary, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: borderRadius),
          foregroundColor: SlColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: SlSpace.md),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null && iconFirst) ...[
              SlGlyph(icon, size: 20, color: SlColors.primary),
              const SizedBox(width: SlSpace.xs),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            if (icon != null && !iconFirst) ...[
              const SizedBox(width: SlSpace.xs),
              SlGlyph(icon, size: 20, color: SlColors.primary),
            ],
          ],
        ),
      ),
    );
  }
}

/// Page position markers of an onboarding carousel: active dot is an elongated burgundy pill.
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
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            width: i == index ? 24 : 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: i == index ? SlGradients.burgundy : null,
              color: i == index ? null : SlColors.border,
            ),
          ),
      ],
    ),
  );
}

/// An underlined link that sits inside a sentence.
class SlLink extends StatelessWidget {
  const SlLink(this.label, {super.key, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: SlSpace.xxs),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// "By continuing, you agree to our Terms & Conditions and Privacy Policy".
class SlLegalLine extends StatelessWidget {
  const SlLegalLine({
    super.key,
    required this.lead,
    required this.onTerms,
    required this.onPrivacy,
    this.alignment = WrapAlignment.center,
  });

  final String lead;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Wrap(
      alignment: alignment,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: SlSpace.xxs,
      children: [
        Text(lead, style: style),
        SlLink('Terms & Conditions', onTap: onTerms),
        Text('and', style: style),
        SlLink('Privacy Policy', onTap: onPrivacy),
      ],
    );
  }
}

/// The consent box above "Create Account".
class SlAgreement extends StatelessWidget {
  const SlAgreement({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onTerms,
    required this.onPrivacy,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Checkbox(value: value, onChanged: (v) => onChanged(v ?? false), semanticLabel: 'I agree to the terms'),
      Expanded(
        child: SlLegalLine(
          lead: 'I agree to the',
          alignment: WrapAlignment.start,
          onTerms: onTerms,
          onPrivacy: onPrivacy,
        ),
      ),
    ],
  );
}
