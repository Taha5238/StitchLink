/// Global confirmations of the "Mobile UI States" collage (138–144, 147).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/view_models.dart';

/// 138.
Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider.notifier);
  final yes = await confirmSheet(
    context,
    title: 'Logout from StitchLink?',
    message: "You'll need to log in again to access your account and orders.",
    action: 'Logout',
    icon: Icons.logout,
  );
  if (yes) await session.signOut();
}

/// 139.
Future<void> confirmExit(BuildContext context) async {
  final yes = await confirmSheet(
    context,
    title: 'Exit Application?',
    message: 'Are you sure you want to close StitchLink?',
    action: 'Exit App',
    icon: Icons.exit_to_app,
  );
  if (yes) await SystemNavigator.pop();
}

/// 142.
Future<bool> confirmDiscard(BuildContext context) => confirmSheet(
  context,
  title: 'Discard Changes?',
  message: 'You have unsaved changes. Do you want to discard them?',
  action: 'Discard Changes',
  cancel: 'Keep Editing',
  icon: Icons.edit_off_outlined,
  destructive: true,
);

/// Asks before leaving a screen with unsaved work.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      if (await confirmDiscard(context)) navigator.pop();
    },
    child: child,
  );
}

/// 140. Deletion needs the password; the server refuses while orders are open.
Future<void> confirmDeleteAccount(BuildContext context, WidgetRef ref, {bool permanent = true}) async {
  final session = ref.read(sessionProvider.notifier);
  final done = await showSlSheet<bool>(context, (_) => _AccountEndForm(permanent: permanent));
  if (done == true) {
    await session.ended(permanent ? 'Your account has been deleted.' : 'Your account has been deactivated.');
  }
}

class _AccountEndForm extends ConsumerStatefulWidget {
  const _AccountEndForm({required this.permanent});

  final bool permanent;

  @override
  ConsumerState<_AccountEndForm> createState() => _AccountEndFormState();
}

class _AccountEndFormState extends ConsumerState<_AccountEndForm> {
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final command = widget.permanent ? Commands.deleteAccount(_password.text) : Commands.deactivate(_password.text);
    final result = await ref.read(actionProvider.notifier).run(command, refresh: false);
    if (!mounted) return;
    switch (result) {
      case ActionSuccess():
        Navigator.pop(context, true);
      case ActionFailure(:final message):
        setState(() => _error = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final busy = ref.watch(actionProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SlGlyph(Icons.delete_forever_outlined, size: 56, color: SlColors.error),
        const Gap(),
        Text(
          widget.permanent ? 'Delete Your Account?' : 'Deactivate Account?',
          style: theme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.xs),
        Text(
          widget.permanent
              ? 'This action is permanent. Your profile, measurements, saved designs and preferences will be removed.'
              : 'Your account is switched off and you are signed out. Contact support to reactivate it.',
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.md),
        SlPasswordField(controller: _password, label: 'Password', onChanged: (_) => setState(() {})),
        if (_error != null) ...[const Gap(SlSpace.xs), Text(_error!, style: const TextStyle(color: SlColors.error))],
        const Gap(SlSpace.md),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: SlColors.error),
          onPressed: busy || _password.text.isEmpty ? null : _submit,
          child: Text(widget.permanent ? 'Delete Account' : 'Deactivate Account'),
        ),
        const Gap(SlSpace.xs),
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      ],
    );
  }
}

const issueTypes = {
  'design': 'Stitching is not as per design',
  'fit': 'Size/fit is incorrect',
  'quality': 'Poor finishing quality',
  'delay': 'Delivery is delayed',
  'other': 'Other',
};

/// 91 and 144: the same form as a screen body or a sheet.
class IssueForm extends ConsumerStatefulWidget {
  const IssueForm(this.orderId, {super.key, required this.onDone});

  final String orderId;
  final VoidCallback onDone;

  @override
  ConsumerState<IssueForm> createState() => _IssueFormState();
}

class _IssueFormState extends ConsumerState<IssueForm> {
  final _description = TextEditingController();
  String _type = issueTypes.keys.first;
  List<String> _photos = const [];

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_description.text.trim().length < 5) {
      return showMessage(context, 'Describe the issue in a few words.', error: true);
    }
    final (ok, _) = await perform(
      context,
      ref,
      Commands.reportIssue(widget.orderId, _type, _description.text.trim(), _photos),
      success: 'Issue reported. Our team will review it.',
    );
    if (ok && mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text("What's the issue?", style: theme.titleSmall),
        RadioGroup<String>(
          groupValue: _type,
          onChanged: (v) => setState(() => _type = v!),
          child: Column(
            children: [
              for (final MapEntry(:key, :value) in issueTypes.entries)
                RadioListTile<String>(dense: true, contentPadding: EdgeInsets.zero, value: key, title: Text(value)),
            ],
          ),
        ),
        const Gap(SlSpace.xs),
        TextField(
          controller: _description,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'Describe the issue'),
        ),
        Text('Add Photos (Optional)', style: theme.titleSmall),
        const Gap(SlSpace.xs),
        UploadStrip(fileIds: _photos, purpose: 'issue', max: 5, onChanged: (ids) => setState(() => _photos = ids)),
        const Gap(SlSpace.md),
        SlSubmitButton('Submit Issue', busy: ref.watch(actionProvider), onPressed: _submit),
      ],
    );
  }
}

/// 144.
Future<void> reportIssueSheet(BuildContext context, String orderId) => showSlSheet<void>(
  context,
  (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Report an Issue', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
      const Gap(SlSpace.xxs),
      const Text('Let us know what went wrong. Our team will review it.', textAlign: TextAlign.center),
      const Gap(),
      IssueForm(orderId, onDone: () => Navigator.pop(context)),
    ],
  ),
);

/// 147.
Future<void> showSessionExpired(BuildContext context) => showSlSheet<void>(
  context,
  (context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SlGlyph(Icons.lock_clock_outlined, size: 64, color: SlColors.primary),
      const Gap(),
      Text('Session Expired', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
      const Gap(SlSpace.xs),
      const Text(
        'Your session has expired for security reasons. Please log in again to continue.',
        textAlign: TextAlign.center,
      ),
      const Gap(SlSpace.xl),
      FilledButton(onPressed: () => Navigator.pop(context, null), child: const Text('Log In Again')),
    ],
  ),
);
