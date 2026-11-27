/// TEMPORARY: stands in until the home dashboard (screen 15) is built. See CHECKLIST.md, Phase 03.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../presentation/view_models.dart';

class HomePlaceholder extends ConsumerWidget {
  const HomePlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = session is SignedIn ? session.user.fullName : '';
    return Scaffold(
      appBar: AppBar(title: const SlLogo(height: 24)),
      body: SlMessageState(
        title: 'Signed in as $name',
        message: 'The rest of the customer app is still being built.',
        icon: Icons.construction,
        actionLabel: 'Sign out',
        onAction: () => ref.read(sessionProvider.notifier).signOut(),
      ),
    );
  }
}
