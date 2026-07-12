import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// The SafeDeal mark: a shield enclosing a checkmark.
///
/// Drawn rather than shipped as a raster. A vector mark stays crisp on every
/// density, recolours per surface (navy on white, white on navy), and can
/// animate its check stroke — none of which a PNG can do.
///
/// Semantics: shield = protection, check = the deal completed. Together they
/// say "safe transaction" without a word of copy, which is the whole brief.
class SdLogoMark extends StatelessWidget {
  const SdLogoMark({
    this.size = 40,
    this.shieldColor,
    this.checkColor,
    this.gradient,
    super.key,
  });

  /// White shield on a navy surface — for the splash and hero cards.
  const SdLogoMark.inverse({double size = 40, Key? key})
      : this(size: size, shieldColor: Colors.white, key: key);

  final double size;

  /// Defaults to the brand navy.
  final Color? shieldColor;

  /// Defaults to the shield's background, punched out of the shield.
  final Color? checkColor;

  /// Overrides [shieldColor] with a fill gradient.
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ShieldPainter(
          shieldColor: shieldColor ?? c.primary,
          checkColor: checkColor ?? c.onPrimary,
          gradient: gradient,
        ),
        // Screen readers announce the brand once; the check is decorative.
        isComplex: false,
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter({
    required this.shieldColor,
    required this.checkColor,
    this.gradient,
  });

  final Color shieldColor;
  final Color checkColor;
  final Gradient? gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // A heraldic shield: straight shoulders, then the two lower edges sweep
    // into a single point. The cubic control points sit at 0.78h to keep the
    // curve full rather than teardrop.
    final shield = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w * 0.93, h * 0.17)
      ..lineTo(w * 0.93, h * 0.49)
      ..cubicTo(w * 0.93, h * 0.78, w * 0.75, h * 0.94, w * 0.5, h)
      ..cubicTo(w * 0.25, h * 0.94, w * 0.07, h * 0.78, w * 0.07, h * 0.49)
      ..lineTo(w * 0.07, h * 0.17)
      ..close();

    final fill = Paint()..isAntiAlias = true;
    if (gradient != null) {
      fill.shader = gradient!.createShader(Offset.zero & size);
    } else {
      fill.color = shieldColor;
    }
    canvas.drawPath(shield, fill);

    // Checkmark. Stroke width scales with the mark so the logo reads the same
    // at 24px in an app bar and at 96px on the splash.
    final check = Path()
      ..moveTo(w * 0.30, h * 0.49)
      ..lineTo(w * 0.44, h * 0.63)
      ..lineTo(w * 0.72, h * 0.35);

    canvas.drawPath(
      check,
      Paint()
        ..color = checkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_ShieldPainter old) =>
      old.shieldColor != shieldColor ||
      old.checkColor != checkColor ||
      old.gradient != gradient;
}

/// Mark plus wordmark. The lockup used on the splash, auth screens, and
/// anywhere the product introduces itself.
class SdLogo extends StatelessWidget {
  const SdLogo({
    this.size = 32,
    this.inverse = false,
    this.showWordmark = true,
    super.key,
  });

  final double size;

  /// For navy backgrounds.
  final bool inverse;

  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onDark = inverse;

    return Semantics(
      label: 'SafeDeal',
      // The mark and wordmark together are one label; don't announce twice.
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SdLogoMark(
            size: size,
            shieldColor: onDark ? Colors.white : c.primary,
            checkColor: onDark ? c.primary : c.onPrimary,
          ),
          if (showWordmark) ...[
            SizedBox(width: size * 0.28),
            Text(
              'SafeDeal',
              style: SdType.headlineSmall.copyWith(
                fontSize: size * 0.62,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: onDark ? Colors.white : c.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The mark inside a rounded-square tile, the way it appears as an app icon or
/// as an avatar for the platform itself in a chat thread.
class SdLogoTile extends StatelessWidget {
  const SdLogoTile({this.size = 56, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: c.heroGradient,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: Shadows.brand(c.primary.withValues(alpha: 0.28)),
      ),
      alignment: Alignment.center,
      child: SdLogoMark(
        size: size * 0.52,
        shieldColor: Colors.white,
        checkColor: c.primary,
      ),
    );
  }
}
