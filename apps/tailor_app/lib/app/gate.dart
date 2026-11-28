/// An unverified workshop stays in registration until an administrator approves it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../domain/tailor_api.dart';

/// The signed-in tailor's own record, reloaded after every change.
final tailorProvider = FutureProvider<JsonMap?>((ref) async {
  if (!ref.watch(signedInProvider)) return null;
  ref.watch(dataVersionProvider);
  return asMap(await ref.watch(dataRepositoryProvider).read(Queries.me()));
});

/// `draft`, `submitted`, `rejected` or `approved`; null while unknown.
final verificationProvider = Provider<String?>(
  (ref) => ref.watch(tailorProvider.select((value) => value.value?['verification_status'] as String?)),
);

bool _always(String path) =>
    path.startsWith('/settings') || path.startsWith('/help') || path.startsWith('/notifications');

/// Where a signed-in tailor must go for [path]; null keeps it.
String? verificationGate(String? status, String path) {
  if (_always(path)) return null;
  String? within(String target, [bool Function(String)? also]) =>
      path == target || (also?.call(path) ?? false) ? null : target;
  return switch (status) {
    null => within('/loading'),
    'draft' => within('/registration'),
    'submitted' => within('/pending'),
    // A rejected application can be corrected and sent again.
    'rejected' => within('/pending', (p) => p == '/registration'),
    _ => const {'/loading', '/pending', '/registration'}.contains(path) ? '/home' : null,
  };
}

class LoadingPage extends ConsumerWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tailor = ref.watch(tailorProvider);
    return Scaffold(
      body: tailor.hasError
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                errorState(tailor.error!, () => ref.invalidate(tailorProvider)),
                TextButton(onPressed: () => confirmLogout(context, ref), child: const Text('Log Out')),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
