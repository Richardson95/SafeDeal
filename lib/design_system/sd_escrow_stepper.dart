import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../domain/models/deal_status.dart';
import 'sd_status_pill.dart' show DealStatusVisuals;

/// The five-step escrow journey, rendered horizontally.
///
/// This widget is the product's promise made visible. A user who can see
/// exactly where their money is, and exactly what has to happen before it
/// moves, does not need to trust a stranger — which is the entire proposition.
///
/// Off-track states (dispute, refund, expiry) deliberately do not render a
/// step; they render a warning instead. Pretending a disputed deal is "70%
/// complete" would be a lie told with a progress bar.
class SdEscrowStepper extends StatelessWidget {
  const SdEscrowStepper({required this.status, super.key});

  final DealStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final step = status.happyPathStep;

    if (step == null) {
      return Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          color: status == DealStatus.disputed ? c.errorSubtle : c.surfaceSunken,
          borderRadius: Radii.rMd,
        ),
        child: Row(
          children: [
            Icon(
              status.icon,
              size: Sizes.iconMd,
              color: status == DealStatus.disputed
                  ? c.onErrorSubtle
                  : c.textSecondary,
            ),
            Gap.w12,
            Expanded(
              child: Text(
                status.explainer,
                style: SdType.bodySmall.copyWith(
                  color: status == DealStatus.disputed
                      ? c.onErrorSubtle
                      : c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final labels = DealStatus.happyPathLabels;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          children: List.generate(labels.length * 2 - 1, (i) {
            // Even indices are nodes, odd indices are the connectors between.
            if (i.isOdd) {
              final connectorIndex = i ~/ 2;
              final done = connectorIndex < step;
              return Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: done ? 1 : 0),
                  duration: Motion.slow,
                  curve: Motion.easeOut,
                  builder: (context, t, _) => Container(
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c.secondaryEmphasis, c.border],
                        stops: [t, t],
                      ),
                    ),
                  ),
                ),
              );
            }

            final index = i ~/ 2;
            final isDone = index < step;
            final isCurrent = index == step;

            return _StepNode(
              label: labels[index],
              isDone: isDone,
              isCurrent: isCurrent,
            );
          }),
        );
      },
    );
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.label,
    required this.isDone,
    required this.isCurrent,
  });

  final String label;
  final bool isDone;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final (fill, border, iconColor) = switch ((isDone, isCurrent)) {
      (true, _) => (c.secondaryEmphasis, c.secondaryEmphasis, c.onPrimary),
      (_, true) => (c.surface, c.primary, c.primary),
      _ => (c.surface, c.border, c.textTertiary),
    };

    return SizedBox(
      width: 58,
      child: Column(
        children: [
          AnimatedContainer(
            duration: Motion.normal,
            curve: Motion.easeOut,
            width: isCurrent ? 26 : 22,
            height: isCurrent ? 26 : 22,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: Border.all(color: border, width: 2),
              boxShadow: isCurrent
                  ? [
                      BoxShadow(
                        color: c.primary.withValues(alpha: 0.16),
                        blurRadius: 0,
                        spreadRadius: 4,
                      ),
                    ]
                  : null,
            ),
            child: isDone
                ? Icon(Icons.check_rounded, size: 13, color: iconColor)
                : isCurrent
                    ? Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: c.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
          ),
          Gap.h8,
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: SdType.labelSmall.copyWith(
              fontSize: 9.5,
              letterSpacing: 0.2,
              color: isDone
                  ? c.secondaryEmphasis
                  : isCurrent
                      ? c.primaryEmphasis
                      : c.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
