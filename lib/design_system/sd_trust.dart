import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../domain/models/trust_score.dart';
import '../domain/models/verification_level.dart';

/// Presentation for the KYC ladder. An ascending prestige gradient:
/// grey (nothing proven) -> navy -> emerald -> gold (a registered business).
extension VerificationVisuals on VerificationLevel {
  Color tone(SdColors c) => switch (this) {
        VerificationLevel.unverified => c.trustBasic,
        VerificationLevel.basic => c.trustBusiness,
        VerificationLevel.identity => c.trustVerified,
        VerificationLevel.business => c.trustPremium,
      };

  IconData get icon => switch (this) {
        VerificationLevel.unverified => Icons.shield_outlined,
        VerificationLevel.basic => Icons.verified_user_outlined,
        VerificationLevel.identity => Icons.verified_rounded,
        VerificationLevel.business => Icons.workspace_premium_rounded,
      };

  /// What a *counterparty* should read, phrased from their point of view.
  String get badgeLabel => switch (this) {
        VerificationLevel.unverified => 'Unverified',
        VerificationLevel.basic => 'Basic',
        VerificationLevel.identity => 'ID verified',
        VerificationLevel.business => 'Verified business',
      };
}

/// The badge shown beside a counterparty's name.
///
/// Gold is used only at the business tier, per the brand rule that gold means
/// premium. Spending it anywhere else would devalue it everywhere.
class SdTrustBadge extends StatelessWidget {
  const SdTrustBadge(this.level, {this.compact = false, super.key});

  final VerificationLevel level;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = level.tone(c);

    if (compact) {
      return Tooltip(
        message: level.badgeLabel,
        child: Icon(level.icon, size: Sizes.iconSm, color: tone),
      );
    }

    return Semantics(
      label: 'Verification: ${level.badgeLabel}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.sm,
          vertical: Gap.xxs + 1,
        ),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.10),
          borderRadius: Radii.rFull,
          border: Border.all(color: tone.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(level.icon, size: 12, color: tone),
            const SizedBox(width: 4),
            Text(
              level.badgeLabel,
              style: SdType.labelSmall.copyWith(
                color: tone,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Initials avatar with an optional verification ring.
class SdAvatar extends StatelessWidget {
  const SdAvatar({
    required this.initials,
    this.size = Sizes.avatarMd,
    this.level,
    this.imageUrl,
    super.key,
  });

  final String initials;
  final double size;

  /// When set, draws a ring in the tier colour around the avatar.
  final VerificationLevel? level;

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ring = level?.tone(c);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primarySubtle,
        shape: BoxShape.circle,
        border: ring != null ? Border.all(color: ring, width: 2) : null,
        image: imageUrl != null
            ? DecorationImage(
                image: NetworkImage(imageUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: imageUrl != null
          ? null
          : Text(
              initials,
              style: SdType.titleSmall.copyWith(
                color: c.onPrimarySubtle,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

/// The Trust Score ring: an arc that sweeps to the score on first paint.
///
/// The colour is derived from the band, not the raw number, so a 69 and a 71
/// look meaningfully different — which is the point of having bands at all.
class SdTrustRing extends StatelessWidget {
  const SdTrustRing({
    required this.score,
    this.size = 96,
    this.strokeWidth = 8,
    this.showLabel = true,
    super.key,
  });

  final TrustScore score;
  final double size;
  final double strokeWidth;
  final bool showLabel;

  static Color bandColor(TrustBand band, SdColors c) => switch (band) {
        TrustBand.atRisk => c.error,
        TrustBand.building => c.warning,
        TrustBand.reliable => c.info,
        TrustBand.excellent => c.trustVerified,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = bandColor(score.band, c);

    return Semantics(
      label: 'Trust score ${score.value} out of 100, ${score.band.label}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: score.fraction),
          duration: Motion.deliberate,
          curve: Motion.emphasized,
          builder: (context, value, _) => CustomPaint(
            painter: _RingPainter(
              fraction: value,
              color: tone,
              track: c.surfaceSunken,
              strokeWidth: strokeWidth,
            ),
            child: showLabel
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          // Count up alongside the arc.
                          '${(value * 100).round()}',
                          style: SdType.amountLarge.copyWith(
                            color: c.textPrimary,
                            fontSize: size * 0.28,
                          ),
                        ),
                        Text(
                          'TRUST',
                          style: SdType.labelSmall.copyWith(
                            color: c.textTertiary,
                            fontSize: size * 0.09,
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.color,
    required this.track,
    required this.strokeWidth,
  });

  final double fraction;
  final Color color;
  final Color track;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..isAntiAlias = true,
    );

    if (fraction <= 0) return;

    // Start at 12 o'clock and sweep clockwise — the direction people read a
    // dial. Rounded cap so the arc's leading edge doesn't look chopped.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// The score broken into its contributing factors. Shown on the profile so the
/// number is never a mystery the user has to argue with support about.
class SdTrustBreakdown extends StatelessWidget {
  const SdTrustBreakdown(this.score, {super.key});

  final TrustScore score;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        for (final f in score.factors) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  f.label,
                  style: SdType.bodyMedium.copyWith(color: c.textPrimary),
                ),
              ),
              Text(
                '${f.earned}/${f.available}',
                style: SdType.amountSmall.copyWith(color: c.textSecondary),
              ),
            ],
          ),
          Gap.h8,
          ClipRRect(
            borderRadius: Radii.rFull,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: f.ratio),
              duration: Motion.slow,
              curve: Motion.easeOut,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: c.surfaceSunken,
                valueColor: AlwaysStoppedAnimation(c.primaryEmphasis),
              ),
            ),
          ),
          Gap.h4,
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              f.detail,
              style: SdType.bodySmall.copyWith(color: c.textTertiary),
            ),
          ),
          Gap.h16,
        ],
      ],
    );
  }
}
