import 'package:flutter/material.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

/// A scrolling mobile page with a back arrow and a centred heading, as in the designs.
class FormPage extends StatelessWidget {
  const FormPage({super.key, required this.title, this.subtitle, required this.children, this.onBack});

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: onBack == null ? null : BackButton(onPressed: onBack),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: SlGradients.background),
        child: SafeArea(
          // The designs start at the top, under the back arrow.
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SlSpace.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: theme.headlineSmall?.copyWith(color: SlColors.primaryDark, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: SlSpace.xs),
                      Text(subtitle!, style: theme.bodySmall?.copyWith(color: SlColors.textSecondary), textAlign: TextAlign.center),
                    ],
                    const SizedBox(height: SlSpace.xl),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs one submission at a time and keeps the server's message for display.
mixin Submitting<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  Future<bool> submit(Future<void> Function() work) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
      return true;
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.fullMessage);
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget get errorText => error == null
      ? const SizedBox(height: SlSpace.sm)
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: SlSpace.sm),
          child: Semantics(
            liveRegion: true,
            child: Text(error!, style: const TextStyle(color: SlColors.error)),
          ),
        );
}
