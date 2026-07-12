import 'package:flutter/material.dart';

/// SafeDeal's type system, set in Plus Jakarta Sans.
///
/// Bundled as an asset rather than fetched at runtime: a financial app must
/// render correctly on first launch, offline, with no font pop-in.
abstract final class SdType {
  static const family = 'PlusJakartaSans';

  /// Digits that occupy identical widths. Non-negotiable for money.
  ///
  /// With proportional figures a live balance visibly twitches as digits
  /// change, and columns of amounts in a transaction list fail to align on
  /// the decimal. Both read as sloppy in a product asking to hold your cash.
  static const _tabular = [FontFeature.tabularFigures()];

  static TextStyle _s(
    double size,
    FontWeight weight, {
    double height = 1.4,
    double tracking = 0,
    List<FontFeature>? features,
  }) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: tracking,
        fontFeatures: features,
        // Explicit so we never inherit a decoration from an ancestor style.
        decoration: TextDecoration.none,
      );

  // --- Display: splash, onboarding, empty-state hero -----------------------
  // Large type gets negative tracking; at these sizes default spacing looks
  // loose and amateurish.
  static final displayLarge = _s(40, FontWeight.w800, height: 1.15, tracking: -1.0);
  static final displayMedium = _s(32, FontWeight.w800, height: 1.2, tracking: -0.7);

  // --- Headline: screen titles, section heroes -----------------------------
  static final headlineLarge = _s(28, FontWeight.w700, height: 1.25, tracking: -0.5);
  static final headlineMedium = _s(24, FontWeight.w700, height: 1.3, tracking: -0.4);
  static final headlineSmall = _s(20, FontWeight.w700, height: 1.35, tracking: -0.2);

  // --- Title: card headers, list group labels ------------------------------
  static final titleLarge = _s(18, FontWeight.w600, height: 1.4, tracking: -0.1);
  static final titleMedium = _s(16, FontWeight.w600, height: 1.4);
  static final titleSmall = _s(14, FontWeight.w600, height: 1.4);

  // --- Body: prose, descriptions, terms ------------------------------------
  // 1.5 line-height. Escrow terms and dispute text get read carefully, and
  // tight leading punishes exactly that.
  static final bodyLarge = _s(16, FontWeight.w400, height: 1.5);
  static final bodyMedium = _s(14, FontWeight.w400, height: 1.5);
  static final bodySmall = _s(12, FontWeight.w400, height: 1.5);

  // --- Label: buttons, tabs, badges ----------------------------------------
  static final labelLarge = _s(15, FontWeight.w600, height: 1.2, tracking: 0.1);
  static final labelMedium = _s(13, FontWeight.w600, height: 1.2, tracking: 0.1);

  /// Uppercase micro-labels (status pills, "ESCROW", "VERIFIED"). The wide
  /// tracking is what keeps all-caps from reading as shouting.
  static final labelSmall = _s(11, FontWeight.w700, height: 1.2, tracking: 0.6);

  // --- Amount: every naira figure in the product ---------------------------
  static final amountHero =
      _s(38, FontWeight.w800, height: 1.1, tracking: -1.2, features: _tabular);
  static final amountLarge =
      _s(28, FontWeight.w700, height: 1.15, tracking: -0.6, features: _tabular);
  static final amountMedium =
      _s(20, FontWeight.w700, height: 1.2, tracking: -0.2, features: _tabular);
  static final amountSmall =
      _s(15, FontWeight.w600, height: 1.2, features: _tabular);

  /// Monospaced-feel digits for OTP boxes and reference codes.
  static final code =
      _s(22, FontWeight.w700, height: 1.2, tracking: 2.0, features: _tabular);

  /// The Material [TextTheme] SafeDeal ships. Colors are applied by the theme,
  /// not baked in here, so one scale serves both light and dark.
  static TextTheme textTheme(Color primary, Color secondary) => TextTheme(
        displayLarge: displayLarge.copyWith(color: primary),
        displayMedium: displayMedium.copyWith(color: primary),
        displaySmall: headlineLarge.copyWith(color: primary),
        headlineLarge: headlineLarge.copyWith(color: primary),
        headlineMedium: headlineMedium.copyWith(color: primary),
        headlineSmall: headlineSmall.copyWith(color: primary),
        titleLarge: titleLarge.copyWith(color: primary),
        titleMedium: titleMedium.copyWith(color: primary),
        titleSmall: titleSmall.copyWith(color: primary),
        bodyLarge: bodyLarge.copyWith(color: primary),
        bodyMedium: bodyMedium.copyWith(color: primary),
        bodySmall: bodySmall.copyWith(color: secondary),
        labelLarge: labelLarge.copyWith(color: primary),
        labelMedium: labelMedium.copyWith(color: secondary),
        labelSmall: labelSmall.copyWith(color: secondary),
      );
}
