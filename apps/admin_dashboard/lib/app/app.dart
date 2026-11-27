import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../presentation/view_models.dart';
import 'router.dart';

class AdminApp extends ConsumerWidget {
  const AdminApp({super.key, this.useGoogleFonts = true});

  /// Tests turn this off so they never fetch fonts.
  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = switch (ref.watch(currentUserProvider)?.theme) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    ThemeData theme(Brightness brightness) =>
        buildStitchLinkTheme(brightness: brightness, useGoogleFonts: useGoogleFonts, compact: true);
    return MaterialApp.router(
      title: 'StitchLink Admin',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
