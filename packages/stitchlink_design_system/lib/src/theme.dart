import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Builds the app theme. Tests pass `useGoogleFonts: false` to avoid network font loading.
ThemeData buildStitchLinkTheme({
  Brightness brightness = Brightness.light,
  bool useGoogleFonts = true,
  bool compact = false,
}) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? const Color(0xFF211A1C) : SlColors.surface;
  final background = dark ? const Color(0xFF151012) : SlColors.background;
  final border = dark ? const Color(0xFF3B2C30) : SlColors.border;
  final text = dark ? const Color(0xFFF4ECEE) : SlColors.textPrimary;
  final subtle = dark ? const Color(0xFFB9A8AC) : SlColors.textSecondary;
  final primary = dark ? const Color(0xFFD9667F) : SlColors.primary;

  final scheme = ColorScheme.fromSeed(seedColor: SlColors.primary, brightness: brightness).copyWith(
    primary: primary,
    onPrimary: SlColors.onPrimary,
    secondary: SlColors.primaryLight,
    surface: surface,
    onSurface: text,
    onSurfaceVariant: subtle,
    outline: border,
    outlineVariant: border,
    error: SlColors.error,
  );

  final base = ThemeData(brightness: brightness, useMaterial3: true).textTheme;
  final themed = (useGoogleFonts ? GoogleFonts.poppinsTextTheme(base) : base).apply(
    bodyColor: text,
    displayColor: text,
  );
  TextStyle? size(TextStyle? style, double value, [FontWeight? weight]) =>
      style?.copyWith(fontSize: value, fontWeight: weight);
  final textTheme = themed.copyWith(
    displaySmall: size(themed.displaySmall, compact ? 28 : 32, FontWeight.w700),
    headlineMedium: size(themed.headlineMedium, compact ? 24 : 28, FontWeight.w700),
    headlineSmall: size(themed.headlineSmall, compact ? 20 : 24, FontWeight.w600),
    titleLarge: size(themed.titleLarge, compact ? 18 : 20, FontWeight.w600),
    titleMedium: size(themed.titleMedium, compact ? 15 : 16, FontWeight.w600),
    titleSmall: size(themed.titleSmall, 14, FontWeight.w600),
    bodyLarge: size(themed.bodyLarge, compact ? 14 : 16),
    bodyMedium: size(themed.bodyMedium, compact ? 13 : 14),
    bodySmall: size(themed.bodySmall, 12)?.copyWith(color: subtle),
    labelLarge: size(themed.labelLarge, 14, FontWeight.w600),
  );

  OutlineInputBorder input(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(SlRadius.medium),
        borderSide: BorderSide(color: color, width: width),
      );
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(SlRadius.medium));
  final buttonHeight = compact ? 42.0 : 50.0;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: background,
    dividerColor: border,
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: !compact,
      titleTextStyle: textTheme.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SlRadius.large),
        side: BorderSide(color: border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      isDense: compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: SlSpace.md, vertical: SlSpace.sm + 2),
      border: input(border),
      enabledBorder: input(border),
      focusedBorder: input(primary, 1.5),
      errorBorder: input(SlColors.error),
      focusedErrorBorder: input(SlColors.error, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(64, buttonHeight),
        shape: buttonShape,
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(64, buttonHeight),
        shape: buttonShape,
        side: BorderSide(color: border),
        textStyle: textTheme.labelLarge,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: primary,
      side: BorderSide(color: border),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: textTheme.bodySmall?.copyWith(color: text),
      secondaryLabelStyle: textTheme.bodySmall?.copyWith(color: SlColors.onPrimary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SlRadius.large)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SlRadius.xlarge)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
