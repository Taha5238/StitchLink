import 'package:flutter/painting.dart';

/// Values from `design/Assets/StitchLink_UI_Assets/design_system/design_tokens.json`.
abstract final class SlColors {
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
  static const muted = Color(0xFFA78899);
  static const gold = Color(0xFFD4AF37);
  static const onPrimary = Color(0xFFFFFFFF);

  /// Soft tint behind selected rows, chips and icon tiles.
  static const blush = Color(0xFFFBE9EC);

  /// Categorical series for charts, brand first.
  static const series = [primary, success, warning, info, primaryLight, gold, muted, error];
}

/// Centralized gradient tokens matching approved StitchLink reference designs.
abstract final class SlGradients {
  /// Primary rich Burgundy gradient (Header bars, primary buttons, banners).
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [SlColors.primaryDark, SlColors.primary, Color(0xFF880D2E)],
    stops: [0.0, 0.55, 1.0],
  );

  /// Deep burgundy gradient for splash, hero cards and sidebar.
  static const burgundy = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5A0820), Color(0xFF7A0D2C)],
  );

  /// Softer burgundy gradient for badges and active chips.
  static const burgundySoft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7A0D2C), Color(0xFFB83A56)],
  );

  /// Light cream and ivory scaffold/page gradient background.
  static const background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF8F4), Color(0xFFF9EDE6)],
  );

  /// Card surface gradient with warm ivory tint.
  static const card = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), Color(0xFFFDF8F6)],
  );

  /// Premium gold accent gradient for ratings, top tailors, VIP badges.
  static const gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD4AF37), Color(0xFFF5E6B3)],
  );

  /// Dark vignette/overlay for illustrations and image banners.
  static const overlay = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x005A0820), Color(0xCC5A0820)],
  );

  /// Soft blush gradient for active selection and highlighted tiles.
  static const blush = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF0F2), Color(0xFFFBE9EC)],
  );
}

abstract final class SlSpace {
  static const xxs = 4.0, xs = 8.0, sm = 12.0, md = 16.0;
  static const lg = 20.0, xl = 24.0, xxl = 32.0, xxxl = 40.0;
}

abstract final class SlRadius {
  static const small = 8.0, medium = 12.0, large = 16.0, xlarge = 24.0;
}

abstract final class SlBreakpoints {
  static const mobile = 600.0, tablet = 900.0, desktop = 1200.0;
}
