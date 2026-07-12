import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../domain/models/money.dart';
import 'sd_logo.dart';

enum SdAmountSize { small, medium, large, hero }

/// Renders a [Money] with tabular figures and an optional sign.
///
/// Always goes through this widget rather than `Text(money.format())`, so that
/// every figure in the product shares one alignment, one weight, and one rule
/// about how the currency symbol is sized.
class SdAmount extends StatelessWidget {
  const SdAmount(
    this.amount, {
    this.size = SdAmountSize.medium,
    this.color,
    this.signed = false,
    this.obscured = false,
    super.key,
  });

  final Money amount;
  final SdAmountSize size;
  final Color? color;

  /// Prefix a `+` or `-`. For ledger rows, never for a balance.
  final bool signed;

  /// Replace the digits with dots. The figure's width is preserved so the
  /// layout doesn't jump when the user unhides it.
  final bool obscured;

  TextStyle get _style => switch (size) {
        SdAmountSize.small => SdType.amountSmall,
        SdAmountSize.medium => SdType.amountMedium,
        SdAmountSize.large => SdType.amountLarge,
        SdAmountSize.hero => SdType.amountHero,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = color ?? c.textPrimary;

    if (obscured) {
      return Text(
        '${amount.currency.symbol}••••••',
        style: _style.copyWith(color: tone),
      );
    }

    final sign = signed && amount.isPositive ? '+' : '';
    return Text(
      '$sign${amount.formatTidy()}',
      style: _style.copyWith(color: tone),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// The dashboard hero: navy gradient, escrow balance foremost.
///
/// Escrow balance is the headline, not the wallet balance. The number a user
/// opens this app to check is "how much of my money is currently protected" —
/// the spendable balance is secondary, and putting it first would make SafeDeal
/// look like a bank account rather than a guarantee.
class SdBalanceCard extends StatelessWidget {
  const SdBalanceCard({
    required this.escrowBalance,
    required this.availableBalance,
    required this.dealsHoldingFunds,
    required this.activeDeals,
    required this.obscured,
    required this.onToggleObscured,
    this.onTapEscrow,
    super.key,
  });

  final Money escrowBalance;
  final Money availableBalance;

  /// How many deals make up [escrowBalance]. Distinct from [activeDeals]:
  /// a deal awaiting acceptance is active but holds no money, and captioning
  /// the escrow figure with the active count would overstate what is protected.
  final int dealsHoldingFunds;

  /// Deals still needing someone to act. Shown as its own statistic.
  final int activeDeals;

  final bool obscured;
  final VoidCallback onToggleObscured;
  final VoidCallback? onTapEscrow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Gap.xl),
      decoration: BoxDecoration(
        gradient: c.heroGradient,
        borderRadius: Radii.rXl,
        boxShadow: Shadows.brand(c.primary.withValues(alpha: 0.30)),
      ),
      child: Stack(
        children: [
          // A faint oversized mark bleeding off the corner. Brand presence
          // without a logo competing with the number.
          Positioned(
            right: -28,
            top: -24,
            child: Opacity(
              opacity: 0.07,
              child: SdLogoMark(
                size: 132,
                shieldColor: Colors.white,
                checkColor: c.primary,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.lock_rounded,
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                  Gap.w8,
                  Text(
                    'PROTECTED IN ESCROW',
                    style: SdType.labelSmall.copyWith(
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                  const Spacer(),
                  _EyeButton(obscured: obscured, onTap: onToggleObscured),
                ],
              ),
              Gap.h12,
              SdAmount(
                escrowBalance,
                size: SdAmountSize.hero,
                color: Colors.white,
                obscured: obscured,
              ),
              Gap.h8,
              Text(
                dealsHoldingFunds == 0
                    ? 'Nothing held in escrow right now'
                    : 'Held across $dealsHoldingFunds '
                        '${dealsHoldingFunds == 1 ? 'deal' : 'deals'}',
                style: SdType.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.70),
                ),
              ),
              Gap.h20,
              Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
              Gap.h16,
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: 'Available to spend',
                      value: availableBalance,
                      obscured: obscured,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 32,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  Gap.w16,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Active deals',
                          style: SdType.bodySmall.copyWith(
                            color: Colors.white.withValues(alpha: 0.65),
                          ),
                        ),
                        Gap.h4,
                        Text(
                          '$activeDeals',
                          style: SdType.amountMedium.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.obscured,
  });

  final String label;
  final Money value;
  final bool obscured;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: SdType.bodySmall.copyWith(
            color: Colors.white.withValues(alpha: 0.65),
          ),
        ),
        Gap.h4,
        SdAmount(
          value,
          size: SdAmountSize.medium,
          color: Colors.white,
          obscured: obscured,
        ),
      ],
    );
  }
}

class _EyeButton extends StatelessWidget {
  const _EyeButton({required this.obscured, required this.onTap});

  final bool obscured;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: obscured ? 'Show balances' : 'Hide balances',
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.rFull,
        child: Padding(
          padding: const EdgeInsets.all(Gap.xs),
          child: Icon(
            obscured
                ? Icons.visibility_off_rounded
                : Icons.visibility_rounded,
            size: Sizes.iconMd,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ),
    );
  }
}
