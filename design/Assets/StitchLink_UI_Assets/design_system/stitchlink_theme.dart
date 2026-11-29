import 'package:flutter/material.dart';

abstract final class StitchLinkColors {
  static const primary = Color(0xFF7A0D2C);
  static const primaryDark = Color(0xFF5A0820);
  static const primaryLight = Color(0xFFB83A56);
  static const background = Color(0xFFFFF8F4);
  static const surface = Color(0xFFFFFFFF);
  static const ivory = Color(0xFFF9EDE6);
  static const textPrimary = Color(0xFF1F1F1F);
  static const textSecondary = Color(0xFF6B6B6B);
  static const border = Color(0xFFE7D6D6);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFDC2626);
  static const info = Color(0xFF2563EB);
  static const goldAccent = Color(0xFFD4AF37);
}

abstract final class StitchLinkSpacing {
  static const xxs = 4.0, xs = 8.0, sm = 12.0, md = 16.0;
  static const lg = 20.0, xl = 24.0, xxl = 32.0, xxxl = 40.0;
}

abstract final class StitchLinkRadius {
  static const small = 8.0, medium = 12.0, large = 16.0, xlarge = 24.0;
}

ThemeData buildStitchLinkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: StitchLinkColors.primary,
    brightness: Brightness.light,
    surface: StitchLinkColors.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme.copyWith(
      primary: StitchLinkColors.primary,
      secondary: StitchLinkColors.primaryLight,
      surface: StitchLinkColors.surface,
      error: StitchLinkColors.error,
    ),
    scaffoldBackgroundColor: StitchLinkColors.background,
    fontFamily: 'Poppins',
    appBarTheme: const AppBarTheme(
      backgroundColor: StitchLinkColors.background,
      foregroundColor: StitchLinkColors.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: StitchLinkColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(StitchLinkRadius.large),
        side: const BorderSide(color: StitchLinkColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: StitchLinkColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(StitchLinkRadius.medium),
        borderSide: const BorderSide(color: StitchLinkColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(StitchLinkRadius.medium),
        borderSide: const BorderSide(color: StitchLinkColors.border),
      ),
    ),
  );
}
