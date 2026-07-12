import 'package:flutter/painting.dart';

/// Raw, un-themed color ramps. The single source of pigment for SafeDeal.
///
/// Nothing in the app should reference this file directly. Widgets consume
/// [SdColors] semantic tokens instead, so that swapping a ramp value or
/// retuning dark mode never requires touching a widget.
///
/// Ramps run 50 (lightest) -> 950 (darkest). The brand hexes supplied in the
/// brand guide sit at a fixed rung of each ramp and are marked `<- brand`.
abstract final class Ramp {
  // ---------------------------------------------------------------------
  // Deep Navy — trust, security, financial stability. The primary voice.
  // ---------------------------------------------------------------------
  static const navy50 = Color(0xFFEEF3FC);
  static const navy100 = Color(0xFFD9E3F7);
  static const navy200 = Color(0xFFB3C6EE);
  static const navy300 = Color(0xFF829FDF);
  static const navy400 = Color(0xFF5578CC);
  static const navy500 = Color(0xFF2F56B4);
  static const navy600 = Color(0xFF1B4699);
  static const navy700 = Color(0xFF0F3D91); // <- brand: Deep Navy
  static const navy800 = Color(0xFF0B2F72);
  static const navy900 = Color(0xFF071F4D);
  static const navy950 = Color(0xFF04122E);

  // ---------------------------------------------------------------------
  // Emerald — money movement, verified, released, completed.
  // ---------------------------------------------------------------------
  static const emerald50 = Color(0xFFF0FDF4);
  static const emerald100 = Color(0xFFDCFCE7);
  static const emerald200 = Color(0xFFBBF7D0);
  static const emerald300 = Color(0xFF86EFAC);
  static const emerald400 = Color(0xFF4ADE80);
  static const emerald500 = Color(0xFF22C55E); // <- brand: Success
  static const emerald600 = Color(0xFF16A34A); // <- brand: Emerald Green
  static const emerald700 = Color(0xFF15803D);
  static const emerald800 = Color(0xFF166534);
  static const emerald900 = Color(0xFF14532D);
  static const emerald950 = Color(0xFF052E16);

  // ---------------------------------------------------------------------
  // Gold — premium, VIP, verified business, trust tier. Used sparingly.
  // ---------------------------------------------------------------------
  static const gold50 = Color(0xFFFBF8EC);
  static const gold100 = Color(0xFFF6EFD1);
  static const gold200 = Color(0xFFEDDF9E);
  static const gold300 = Color(0xFFE1CB68);
  static const gold400 = Color(0xFFD4AF37); // <- brand: Gold
  static const gold500 = Color(0xFFBE952B);
  static const gold600 = Color(0xFF9C7822);
  static const gold700 = Color(0xFF7A5C1B);
  static const gold800 = Color(0xFF574114);
  static const gold900 = Color(0xFF35270C);

  // ---------------------------------------------------------------------
  // Royal Purple — AI, fraud detection, analytics, smart features.
  // Accent only. Never the primary experience.
  // ---------------------------------------------------------------------
  static const purple50 = Color(0xFFF5F3FF);
  static const purple100 = Color(0xFFEDE9FE);
  static const purple200 = Color(0xFFDDD6FE);
  static const purple300 = Color(0xFFC4B5FD);
  static const purple400 = Color(0xFFA78BFA);
  static const purple500 = Color(0xFF8B5CF6);
  static const purple600 = Color(0xFF7C3AED);
  static const purple700 = Color(0xFF6D28D9); // <- brand: Royal Purple
  static const purple800 = Color(0xFF5B21B6);
  static const purple900 = Color(0xFF4C1D95);

  // ---------------------------------------------------------------------
  // Neutrals — the quiet 80% of the interface.
  // ---------------------------------------------------------------------
  static const white = Color(0xFFFFFFFF); // <- brand: Surface/Card
  static const neutral50 = Color(0xFFF8FAFC); // <- brand: Background
  static const neutral100 = Color(0xFFF1F5F9);
  static const neutral200 = Color(0xFFE5E7EB);
  static const neutral300 = Color(0xFFD1D5DB);
  static const neutral400 = Color(0xFF9CA3AF);
  static const neutral500 = Color(0xFF6B7280); // <- brand: Secondary Text
  static const neutral600 = Color(0xFF4B5563);
  static const neutral700 = Color(0xFF374151);
  static const neutral800 = Color(0xFF1F2937);
  static const neutral900 = Color(0xFF111827); // <- brand: Primary Text
  static const neutral950 = Color(0xFF0B1220);

  /// Dark-mode canvas. Deliberately navy-tinted rather than neutral black —
  /// a pure #000 canvas reads as "media app"; the blue cast keeps the brand
  /// present even when no brand color is on screen.
  static const ink900 = Color(0xFF070C18); // background
  static const ink800 = Color(0xFF0E1524); // surface
  static const ink700 = Color(0xFF162032); // elevated surface
  static const ink600 = Color(0xFF1E2A40); // sunken / input fill
  static const ink500 = Color(0xFF2A3852); // border
  static const ink400 = Color(0xFF3B4C6B); // strong border

  // ---------------------------------------------------------------------
  // Feedback — semantic status hues.
  // ---------------------------------------------------------------------
  static const red50 = Color(0xFFFEF2F2);
  static const red100 = Color(0xFFFEE2E2);
  static const red200 = Color(0xFFFECACA);
  static const red300 = Color(0xFFFCA5A5);
  static const red400 = Color(0xFFF87171);
  static const red500 = Color(0xFFEF4444);
  static const red600 = Color(0xFFDC2626); // <- brand: Error
  static const red700 = Color(0xFFB91C1C);
  static const red900 = Color(0xFF7F1D1D);
  static const red950 = Color(0xFF450A0A);

  static const amber50 = Color(0xFFFFFBEB);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber200 = Color(0xFFFDE68A);
  static const amber300 = Color(0xFFFCD34D);
  static const amber400 = Color(0xFFFBBF24);
  static const amber500 = Color(0xFFF59E0B); // <- brand: Warning
  static const amber600 = Color(0xFFD97706);
  static const amber700 = Color(0xFFB45309);
  static const amber900 = Color(0xFF78350F);
  static const amber950 = Color(0xFF451A03);

  static const blue50 = Color(0xFFEFF6FF);
  static const blue100 = Color(0xFFDBEAFE);
  static const blue200 = Color(0xFFBFDBFE);
  static const blue300 = Color(0xFF93C5FD);
  static const blue400 = Color(0xFF60A5FA);
  static const blue500 = Color(0xFF3B82F6);
  static const blue600 = Color(0xFF2563EB); // <- brand: Information
  static const blue700 = Color(0xFF1D4ED8);
  static const blue900 = Color(0xFF1E3A8A);
  static const blue950 = Color(0xFF172554);
}
