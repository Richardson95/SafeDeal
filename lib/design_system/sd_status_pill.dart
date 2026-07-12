import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../domain/models/deal_status.dart';

/// Maps deal state to colour and icon.
///
/// Lives in the design system, not on the enum: the domain must not know what
/// a [Color] is, or it can never be reused on a server or in a CLI.
extension DealStatusVisuals on DealStatus {
  /// The colour that carries the meaning.
  ///
  /// Note that `funded` is navy, not green. Money sitting in escrow has *not*
  /// been paid to anyone — colouring it green would tell a seller they've been
  /// paid and a buyer they've lost the money, and both would be wrong. Green is
  /// reserved for `completed`, the only state where funds actually moved.
  Color tone(SdColors c) => switch (this) {
        DealStatus.draft => c.textSecondary,
        DealStatus.pendingAcceptance => c.info,
        DealStatus.awaitingFunding => c.warning,
        DealStatus.funded => c.escrowHeld,
        DealStatus.delivered => c.info,
        DealStatus.completed => c.success,
        DealStatus.disputed => c.error,
        DealStatus.refunded => c.textSecondary,
        DealStatus.declined => c.error,
        DealStatus.cancelled => c.textSecondary,
        DealStatus.expired => c.textSecondary,
      };

  Color background(SdColors c) => switch (this) {
        DealStatus.draft => c.surfaceSunken,
        DealStatus.pendingAcceptance => c.infoSubtle,
        DealStatus.awaitingFunding => c.warningSubtle,
        DealStatus.funded => c.escrowHeldSubtle,
        DealStatus.delivered => c.infoSubtle,
        DealStatus.completed => c.successSubtle,
        DealStatus.disputed => c.errorSubtle,
        DealStatus.refunded => c.surfaceSunken,
        DealStatus.declined => c.errorSubtle,
        DealStatus.cancelled => c.surfaceSunken,
        DealStatus.expired => c.surfaceSunken,
      };

  Color foreground(SdColors c) => switch (this) {
        DealStatus.pendingAcceptance => c.onInfoSubtle,
        DealStatus.awaitingFunding => c.onWarningSubtle,
        DealStatus.funded => c.onEscrowHeldSubtle,
        DealStatus.delivered => c.onInfoSubtle,
        DealStatus.completed => c.onSuccessSubtle,
        DealStatus.disputed => c.onErrorSubtle,
        DealStatus.declined => c.onErrorSubtle,
        _ => c.textSecondary,
      };

  IconData get icon => switch (this) {
        DealStatus.draft => Icons.edit_note_rounded,
        DealStatus.pendingAcceptance => Icons.schedule_rounded,
        DealStatus.awaitingFunding => Icons.account_balance_wallet_rounded,
        DealStatus.funded => Icons.lock_rounded,
        DealStatus.delivered => Icons.local_shipping_rounded,
        DealStatus.completed => Icons.check_circle_rounded,
        DealStatus.disputed => Icons.gavel_rounded,
        DealStatus.refunded => Icons.undo_rounded,
        DealStatus.declined => Icons.cancel_rounded,
        DealStatus.cancelled => Icons.remove_circle_outline_rounded,
        DealStatus.expired => Icons.timer_off_rounded,
      };
}

/// A compact, colour-coded state indicator.
class SdStatusPill extends StatelessWidget {
  const SdStatusPill(this.status, {this.compact = false, super.key});

  final DealStatus status;

  /// Drops the icon. For dense lists.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = status.foreground(c);

    return Semantics(
      label: 'Status: ${status.label}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? Gap.sm : Gap.md,
          vertical: Gap.xs + 2,
        ),
        decoration: BoxDecoration(
          color: status.background(c),
          borderRadius: Radii.rFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact) ...[
              Icon(status.icon, size: 13, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              status.label.toUpperCase(),
              style: SdType.labelSmall.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// A pulsing dot for states where money is actively held. The only animation
/// in the status system — it draws the eye to deals that need attention.
class SdLiveDot extends StatefulWidget {
  const SdLiveDot({required this.color, this.size = 8, super.key});

  final Color color;
  final double size;

  @override
  State<SdLiveDot> createState() => _SdLiveDotState();
}

class _SdLiveDotState extends State<SdLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return SizedBox.square(
            dimension: widget.size * 2.5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Expanding halo, fading as it grows.
                Opacity(
                  opacity: (1 - t).clamp(0.0, 1.0) * 0.35,
                  child: Container(
                    width: widget.size + widget.size * 1.5 * t,
                    height: widget.size + widget.size * 1.5 * t,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
