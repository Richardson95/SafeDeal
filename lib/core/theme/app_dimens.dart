import 'package:flutter/widgets.dart';

/// Spacing scale. A 4pt grid — every gap in the app is one of these.
///
/// Using named steps instead of raw numbers is what stops a codebase drifting
/// into 13px / 15px / 17px paddings that nobody chose on purpose.
abstract final class Gap {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
  static const huge = 40.0;
  static const giant = 48.0;

  /// Horizontal breathing room at the edge of every screen.
  static const screenPadding = EdgeInsets.symmetric(horizontal: 20);

  // Prebuilt spacers — cheaper to read than SizedBox(height: Gap.lg).
  static const h2 = SizedBox(height: xxs);
  static const h4 = SizedBox(height: xs);
  static const h8 = SizedBox(height: sm);
  static const h12 = SizedBox(height: md);
  static const h16 = SizedBox(height: lg);
  static const h20 = SizedBox(height: xl);
  static const h24 = SizedBox(height: xxl);
  static const h32 = SizedBox(height: xxxl);
  static const h40 = SizedBox(height: huge);
  static const h48 = SizedBox(height: giant);

  static const w4 = SizedBox(width: xs);
  static const w8 = SizedBox(width: sm);
  static const w12 = SizedBox(width: md);
  static const w16 = SizedBox(width: lg);
  static const w20 = SizedBox(width: xl);
  static const w24 = SizedBox(width: xxl);
}

/// Corner radii. Rounded, never pill-shaped for containers — the brand asks
/// for "rounded and professional", and fully-round cards read as playful.
abstract final class Radii {
  static const xs = 6.0;
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 18.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// For pills and avatars only.
  static const full = 999.0;

  static const rXs = BorderRadius.all(Radius.circular(xs));
  static const rSm = BorderRadius.all(Radius.circular(sm));
  static const rMd = BorderRadius.all(Radius.circular(md));
  static const rLg = BorderRadius.all(Radius.circular(lg));
  static const rXl = BorderRadius.all(Radius.circular(xl));
  static const rXxl = BorderRadius.all(Radius.circular(xxl));
  static const rFull = BorderRadius.all(Radius.circular(full));

  /// Bottom sheets and the top edge of raised panels.
  static const rSheet = BorderRadius.vertical(top: Radius.circular(xl));
}

/// Motion. Short, confident, never bouncy.
///
/// Playful springs undermine the "this is a bank" read. Everything here is a
/// decelerating ease — fast to start, gentle to settle.
abstract final class Motion {
  static const instant = Duration(milliseconds: 90);
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 380);
  static const deliberate = Duration(milliseconds: 600);

  /// Default for size/position changes.
  static const easeOut = Curves.easeOutCubic;

  /// Entering elements.
  static const enter = Curves.easeOutQuart;

  /// Exiting elements — quicker than they entered.
  static const exit = Curves.easeInCubic;

  /// Emphasis without overshoot. Used on success confirmations.
  static const emphasized = Curves.easeInOutCubicEmphasized;
}

/// Fixed sizes that recur across components.
abstract final class Sizes {
  /// Minimum tappable square. Below this, real thumbs miss.
  static const minTapTarget = 48.0;

  static const buttonHeightSm = 40.0;
  static const buttonHeightMd = 48.0;
  static const buttonHeightLg = 56.0;

  static const inputHeight = 56.0;
  static const appBarHeight = 60.0;
  static const iconSm = 16.0;
  static const iconMd = 20.0;
  static const iconLg = 24.0;
  static const iconXl = 32.0;

  static const avatarSm = 32.0;
  static const avatarMd = 44.0;
  static const avatarLg = 64.0;

  static const hairline = 1.0;
}

/// Elevation via soft, low-opacity shadows rather than Material's default
/// grays. Two stacked shadows (a tight contact shadow plus a wide ambient
/// one) is what separates a card that looks *placed* from one that looks
/// *stuck on*.
abstract final class Shadows {
  static List<BoxShadow> sm(Color c) => [
        BoxShadow(color: c, blurRadius: 2, offset: const Offset(0, 1)),
      ];

  static List<BoxShadow> md(Color c) => [
        BoxShadow(color: c, blurRadius: 3, offset: const Offset(0, 1)),
        BoxShadow(color: c, blurRadius: 12, offset: const Offset(0, 4)),
      ];

  static List<BoxShadow> lg(Color c) => [
        BoxShadow(color: c, blurRadius: 6, offset: const Offset(0, 2)),
        BoxShadow(color: c, blurRadius: 24, offset: const Offset(0, 10)),
      ];

  /// For the navy hero card — tinted with the brand, not neutral black.
  static List<BoxShadow> brand(Color c) => [
        BoxShadow(color: c, blurRadius: 24, offset: const Offset(0, 12)),
      ];
}
