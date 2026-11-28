import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../presentation/view_models.dart';
import 'router.dart';

class CustomerApp extends ConsumerWidget {
  const CustomerApp({super.key, this.useGoogleFonts = true});

  /// Tests turn this off so they never fetch fonts.
  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'StitchLink',
    debugShowCheckedModeBanner: false,
    theme: buildStitchLinkTheme(useGoogleFonts: useGoogleFonts),
    darkTheme: buildStitchLinkTheme(useGoogleFonts: useGoogleFonts, brightness: Brightness.dark),
    themeMode: switch (ref.watch(themeProvider)) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    },
    routerConfig: ref.watch(routerProvider),
  );
}
