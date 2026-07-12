
import 'package:flutter/material.dart';

import 'app_palette.dart';

/// Semantic color tokens for SafeDeal.
///
/// Widgets read these — never [Ramp] directly. Every token is defined for both
/// light and dark, so a widget written once is correct in both themes.
///
/// ## Naming contract
/// * `x`          — a filled brand/status surface (button fill, solid badge).
/// * `onX`        — the guaranteed-legible foreground on top of `x`.
/// * `xSubtle`    — a tinted background for chips, banners, soft callouts.
/// * `onXSubtle`  — the foreground on top of `xSubtle`.
/// * `xBorder`    — the hairline that pairs with `xSubtle`.
/// * `xEmphasis`  — the brand hue as *text or icon* directly on `background`.
///
/// ## Contrast policy
/// Every `onX` / `x` pair clears WCAG AA (4.5:1) for normal-size text.
/// `xEmphasis` clears AA against `background`.
/// This is why filled green surfaces use a deeper emerald than the brand's
/// `#16A34A`: white on `#16A34A` is only 3.3:1 and fails AA for button labels.
/// `#16A34A` remains the brand green for icons, rings, and charts, where the
/// non-text threshold of 3:1 applies and it passes comfortably.
@immutable
class SdColors extends ThemeExtension<SdColors> {
  const SdColors({
    required this.brightness,
    // Canvas
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceSunken,
    required this.surfaceInverse,
    // Lines
    required this.border,
    required this.borderStrong,
    required this.focusRing,
    // Text
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.textInverse,
    required this.textLink,
    // Primary — Deep Navy
    required this.primary,
    required this.onPrimary,
    required this.primaryPressed,
    required this.primarySubtle,
    required this.onPrimarySubtle,
    required this.primaryBorder,
    required this.primaryEmphasis,
    // Secondary — Emerald
    required this.secondary,
    required this.onSecondary,
    required this.secondaryPressed,
    required this.secondarySubtle,
    required this.onSecondarySubtle,
    required this.secondaryBorder,
    required this.secondaryEmphasis,
    // Accent — Gold
    required this.accent,
    required this.onAccent,
    required this.accentSubtle,
    required this.onAccentSubtle,
    required this.accentBorder,
    required this.accentEmphasis,
    // AI — Royal Purple
    required this.ai,
    required this.onAi,
    required this.aiSubtle,
    required this.onAiSubtle,
    required this.aiBorder,
    required this.aiEmphasis,
    // Status
    required this.success,
    required this.onSuccess,
    required this.successSubtle,
    required this.onSuccessSubtle,
    required this.successBorder,
    required this.error,
    required this.onError,
    required this.errorSubtle,
    required this.onErrorSubtle,
    required this.errorBorder,
    required this.warning,
    required this.onWarning,
    required this.warningSubtle,
    required this.onWarningSubtle,
    required this.warningBorder,
    required this.info,
    required this.onInfo,
    required this.infoSubtle,
    required this.onInfoSubtle,
    required this.infoBorder,
    // Escrow-specific
    required this.escrowHeld,
    required this.escrowHeldSubtle,
    required this.onEscrowHeldSubtle,
    // Trust tiers
    required this.trustBasic,
    required this.trustVerified,
    required this.trustBusiness,
    required this.trustPremium,
    // Effects
    required this.scrim,
    required this.skeleton,
    required this.skeletonShine,
    required this.shadowColor,
    required this.heroGradientStart,
    required this.heroGradientEnd,
  });

  final Brightness brightness;

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceSunken;
  final Color surfaceInverse;

  final Color border;
  final Color borderStrong;
  final Color focusRing;

  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color textInverse;
  final Color textLink;

  final Color primary;
  final Color onPrimary;
  final Color primaryPressed;
  final Color primarySubtle;
  final Color onPrimarySubtle;
  final Color primaryBorder;
  final Color primaryEmphasis;

  final Color secondary;
  final Color onSecondary;
  final Color secondaryPressed;
  final Color secondarySubtle;
  final Color onSecondarySubtle;
  final Color secondaryBorder;
  final Color secondaryEmphasis;

  final Color accent;
  final Color onAccent;
  final Color accentSubtle;
  final Color onAccentSubtle;
  final Color accentBorder;
  final Color accentEmphasis;

  final Color ai;
  final Color onAi;
  final Color aiSubtle;
  final Color onAiSubtle;
  final Color aiBorder;
  final Color aiEmphasis;

  final Color success;
  final Color onSuccess;
  final Color successSubtle;
  final Color onSuccessSubtle;
  final Color successBorder;

  final Color error;
  final Color onError;
  final Color errorSubtle;
  final Color onErrorSubtle;
  final Color errorBorder;

  final Color warning;
  final Color onWarning;
  final Color warningSubtle;
  final Color onWarningSubtle;
  final Color warningBorder;

  final Color info;
  final Color onInfo;
  final Color infoSubtle;
  final Color onInfoSubtle;
  final Color infoBorder;

  /// Money that is locked in escrow. Deliberately navy, not green: funds are
  /// *held and safe*, not *released*. Green is reserved for money that has
  /// actually moved. Conflating the two is how escrow UIs mislead people.
  final Color escrowHeld;
  final Color escrowHeldSubtle;
  final Color onEscrowHeldSubtle;

  final Color trustBasic;
  final Color trustVerified;
  final Color trustBusiness;
  final Color trustPremium;

  final Color scrim;
  final Color skeleton;
  final Color skeletonShine;
  final Color shadowColor;
  final Color heroGradientStart;
  final Color heroGradientEnd;

  bool get isDark => brightness == Brightness.dark;

  /// The signature navy wash used behind hero surfaces (balance card, splash,
  /// onboarding). Diagonal so the lighter corner catches the eye first.
  LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [heroGradientStart, heroGradientEnd],
      );

  static const light = SdColors(
    brightness: Brightness.light,
    background: Ramp.neutral50,
    surface: Ramp.white,
    surfaceElevated: Ramp.white,
    surfaceSunken: Ramp.neutral100,
    surfaceInverse: Ramp.navy900,
    border: Ramp.neutral200,
    borderStrong: Ramp.neutral300,
    focusRing: Ramp.navy500,
    textPrimary: Ramp.neutral900,
    textSecondary: Ramp.neutral500,
    textTertiary: Ramp.neutral400,
    textDisabled: Ramp.neutral400,
    textInverse: Ramp.white,
    textLink: Ramp.blue600,
    primary: Ramp.navy700,
    onPrimary: Ramp.white,
    primaryPressed: Ramp.navy800,
    primarySubtle: Ramp.navy50,
    onPrimarySubtle: Ramp.navy700,
    primaryBorder: Ramp.navy200,
    primaryEmphasis: Ramp.navy700,
    // Filled green uses emerald700 (5.0:1 with white). See contrast policy.
    secondary: Ramp.emerald700,
    onSecondary: Ramp.white,
    secondaryPressed: Ramp.emerald800,
    secondarySubtle: Ramp.emerald50,
    onSecondarySubtle: Ramp.emerald700,
    secondaryBorder: Ramp.emerald200,
    secondaryEmphasis: Ramp.emerald700,
    accent: Ramp.gold400,
    onAccent: Ramp.neutral900,
    accentSubtle: Ramp.gold50,
    onAccentSubtle: Ramp.gold700,
    accentBorder: Ramp.gold200,
    accentEmphasis: Ramp.gold700,
    ai: Ramp.purple700,
    onAi: Ramp.white,
    aiSubtle: Ramp.purple50,
    onAiSubtle: Ramp.purple700,
    aiBorder: Ramp.purple200,
    aiEmphasis: Ramp.purple700,
    success: Ramp.emerald700,
    onSuccess: Ramp.white,
    successSubtle: Ramp.emerald50,
    onSuccessSubtle: Ramp.emerald700,
    successBorder: Ramp.emerald200,
    error: Ramp.red600,
    onError: Ramp.white,
    errorSubtle: Ramp.red50,
    onErrorSubtle: Ramp.red700,
    errorBorder: Ramp.red200,
    warning: Ramp.amber500,
    onWarning: Ramp.neutral900,
    warningSubtle: Ramp.amber50,
    onWarningSubtle: Ramp.amber700,
    warningBorder: Ramp.amber200,
    info: Ramp.blue600,
    onInfo: Ramp.white,
    infoSubtle: Ramp.blue50,
    onInfoSubtle: Ramp.blue700,
    infoBorder: Ramp.blue200,
    escrowHeld: Ramp.navy700,
    escrowHeldSubtle: Ramp.navy50,
    onEscrowHeldSubtle: Ramp.navy700,
    trustBasic: Ramp.neutral500,
    trustVerified: Ramp.emerald600,
    trustBusiness: Ramp.navy700,
    trustPremium: Ramp.gold400,
    scrim: Color(0x8C0B1220),
    skeleton: Ramp.neutral200,
    skeletonShine: Ramp.neutral100,
    shadowColor: Color(0x140B1220),
    heroGradientStart: Ramp.navy700,
    heroGradientEnd: Ramp.navy900,
  );

  static const dark = SdColors(
    brightness: Brightness.dark,
    background: Ramp.ink900,
    surface: Ramp.ink800,
    surfaceElevated: Ramp.ink700,
    surfaceSunken: Ramp.ink600,
    surfaceInverse: Ramp.neutral50,
    border: Ramp.ink500,
    borderStrong: Ramp.ink400,
    focusRing: Ramp.navy300,
    textPrimary: Ramp.neutral50,
    textSecondary: Ramp.neutral400,
    textTertiary: Ramp.neutral500,
    textDisabled: Ramp.neutral600,
    textInverse: Ramp.neutral900,
    textLink: Ramp.blue400,
    // Navy700 is too dim to read as a CTA on a near-black canvas; the dark
    // theme lifts the fill two rungs to navy500 (6.7:1 with white) so the
    // button still reads unmistakably navy without disappearing.
    primary: Ramp.navy500,
    onPrimary: Ramp.white,
    primaryPressed: Ramp.navy600,
    primarySubtle: Color(0xFF15243F),
    onPrimarySubtle: Ramp.navy200,
    primaryBorder: Color(0xFF244070),
    primaryEmphasis: Ramp.navy300,
    secondary: Ramp.emerald600,
    onSecondary: Ramp.white,
    secondaryPressed: Ramp.emerald700,
    secondarySubtle: Color(0xFF0C2A1B),
    onSecondarySubtle: Ramp.emerald300,
    secondaryBorder: Color(0xFF17452E),
    secondaryEmphasis: Ramp.emerald400,
    accent: Ramp.gold400,
    onAccent: Ramp.neutral900,
    accentSubtle: Color(0xFF2C2410),
    onAccentSubtle: Ramp.gold300,
    accentBorder: Color(0xFF4A3C18),
    accentEmphasis: Ramp.gold300,
    ai: Ramp.purple600,
    onAi: Ramp.white,
    aiSubtle: Color(0xFF211540),
    onAiSubtle: Ramp.purple300,
    aiBorder: Color(0xFF3A2470),
    aiEmphasis: Ramp.purple400,
    success: Ramp.emerald600,
    onSuccess: Ramp.white,
    successSubtle: Color(0xFF0C2A1B),
    onSuccessSubtle: Ramp.emerald300,
    successBorder: Color(0xFF17452E),
    error: Ramp.red500,
    onError: Ramp.white,
    errorSubtle: Color(0xFF3A1414),
    onErrorSubtle: Ramp.red300,
    errorBorder: Color(0xFF5E1F1F),
    warning: Ramp.amber500,
    onWarning: Ramp.neutral900,
    warningSubtle: Color(0xFF33240A),
    onWarningSubtle: Ramp.amber300,
    warningBorder: Color(0xFF553C10),
    info: Ramp.blue500,
    onInfo: Ramp.white,
    infoSubtle: Color(0xFF11244A),
    onInfoSubtle: Ramp.blue300,
    infoBorder: Color(0xFF1D3A73),
    escrowHeld: Ramp.navy400,
    escrowHeldSubtle: Color(0xFF15243F),
    onEscrowHeldSubtle: Ramp.navy200,
    trustBasic: Ramp.neutral400,
    trustVerified: Ramp.emerald400,
    trustBusiness: Ramp.navy300,
    trustPremium: Ramp.gold400,
    scrim: Color(0xB3000000),
    skeleton: Ramp.ink700,
    skeletonShine: Ramp.ink600,
    shadowColor: Color(0x66000000),
    heroGradientStart: Ramp.navy700,
    heroGradientEnd: Ramp.navy950,
  );

  @override
  SdColors copyWith({Brightness? brightness}) =>
      brightness == Brightness.dark ? dark : light;

  /// Cross-fades every token so a light<->dark switch animates smoothly rather
  /// than snapping. `brightness` flips at the midpoint.
  @override
  SdColors lerp(covariant SdColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return SdColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceElevated: c(surfaceElevated, other.surfaceElevated),
      surfaceSunken: c(surfaceSunken, other.surfaceSunken),
      surfaceInverse: c(surfaceInverse, other.surfaceInverse),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      focusRing: c(focusRing, other.focusRing),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      textDisabled: c(textDisabled, other.textDisabled),
      textInverse: c(textInverse, other.textInverse),
      textLink: c(textLink, other.textLink),
      primary: c(primary, other.primary),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryPressed: c(primaryPressed, other.primaryPressed),
      primarySubtle: c(primarySubtle, other.primarySubtle),
      onPrimarySubtle: c(onPrimarySubtle, other.onPrimarySubtle),
      primaryBorder: c(primaryBorder, other.primaryBorder),
      primaryEmphasis: c(primaryEmphasis, other.primaryEmphasis),
      secondary: c(secondary, other.secondary),
      onSecondary: c(onSecondary, other.onSecondary),
      secondaryPressed: c(secondaryPressed, other.secondaryPressed),
      secondarySubtle: c(secondarySubtle, other.secondarySubtle),
      onSecondarySubtle: c(onSecondarySubtle, other.onSecondarySubtle),
      secondaryBorder: c(secondaryBorder, other.secondaryBorder),
      secondaryEmphasis: c(secondaryEmphasis, other.secondaryEmphasis),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      accentSubtle: c(accentSubtle, other.accentSubtle),
      onAccentSubtle: c(onAccentSubtle, other.onAccentSubtle),
      accentBorder: c(accentBorder, other.accentBorder),
      accentEmphasis: c(accentEmphasis, other.accentEmphasis),
      ai: c(ai, other.ai),
      onAi: c(onAi, other.onAi),
      aiSubtle: c(aiSubtle, other.aiSubtle),
      onAiSubtle: c(onAiSubtle, other.onAiSubtle),
      aiBorder: c(aiBorder, other.aiBorder),
      aiEmphasis: c(aiEmphasis, other.aiEmphasis),
      success: c(success, other.success),
      onSuccess: c(onSuccess, other.onSuccess),
      successSubtle: c(successSubtle, other.successSubtle),
      onSuccessSubtle: c(onSuccessSubtle, other.onSuccessSubtle),
      successBorder: c(successBorder, other.successBorder),
      error: c(error, other.error),
      onError: c(onError, other.onError),
      errorSubtle: c(errorSubtle, other.errorSubtle),
      onErrorSubtle: c(onErrorSubtle, other.onErrorSubtle),
      errorBorder: c(errorBorder, other.errorBorder),
      warning: c(warning, other.warning),
      onWarning: c(onWarning, other.onWarning),
      warningSubtle: c(warningSubtle, other.warningSubtle),
      onWarningSubtle: c(onWarningSubtle, other.onWarningSubtle),
      warningBorder: c(warningBorder, other.warningBorder),
      info: c(info, other.info),
      onInfo: c(onInfo, other.onInfo),
      infoSubtle: c(infoSubtle, other.infoSubtle),
      onInfoSubtle: c(onInfoSubtle, other.onInfoSubtle),
      infoBorder: c(infoBorder, other.infoBorder),
      escrowHeld: c(escrowHeld, other.escrowHeld),
      escrowHeldSubtle: c(escrowHeldSubtle, other.escrowHeldSubtle),
      onEscrowHeldSubtle: c(onEscrowHeldSubtle, other.onEscrowHeldSubtle),
      trustBasic: c(trustBasic, other.trustBasic),
      trustVerified: c(trustVerified, other.trustVerified),
      trustBusiness: c(trustBusiness, other.trustBusiness),
      trustPremium: c(trustPremium, other.trustPremium),
      scrim: c(scrim, other.scrim),
      skeleton: c(skeleton, other.skeleton),
      skeletonShine: c(skeletonShine, other.skeletonShine),
      shadowColor: c(shadowColor, other.shadowColor),
      heroGradientStart: c(heroGradientStart, other.heroGradientStart),
      heroGradientEnd: c(heroGradientEnd, other.heroGradientEnd),
    );
  }
}
