import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/money.dart';
import '../../domain/models/wallet_transaction.dart';
import 'deposit_sheet.dart';
import 'withdraw_sheet.dart';

/// The wallet.
///
/// Two balances, side by side and never merged: what you can spend, and what is
/// locked in escrow. A single "balance" figure would be a lie to whichever of
/// the two the user was actually asking about.
class WalletPage extends ConsumerStatefulWidget {
  const WalletPage({super.key});

  @override
  ConsumerState<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends ConsumerState<WalletPage> {
  bool _obscured = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final available =
        ref.watch(availableBalanceProvider).valueOrNull ?? Money.zero;
    final escrow = ref.watch(escrowBalanceProvider);
    final txnsAsync = ref.watch(transactionsProvider);

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Wallet'),
          actions: [
            IconButton(
              tooltip: _obscured ? 'Show balances' : 'Hide balances',
              onPressed: () => setState(() => _obscured = !_obscured),
              icon: Icon(
                _obscured
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: c.textSecondary,
              ),
            ),
            Gap.w4,
          ],
        ),
        body: RefreshIndicator(
          color: c.primaryEmphasis,
          onRefresh: () async => ref.invalidate(transactionsProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              Gap.xl,
              0,
              Gap.xl,
              Gap.giant + Gap.xxl,
            ),
            children: [
              _BalancePair(
                available: available,
                escrow: escrow,
                obscured: _obscured,
              ),
              Gap.h16,
              Row(
                children: [
                  Expanded(
                    child: SdButton(
                      label: 'Add money',
                      icon: Icons.add_rounded,
                      size: SdButtonSize.medium,
                      onPressed: () => DepositSheet.show(context),
                    ),
                  ),
                  Gap.w12,
                  Expanded(
                    child: SdButton(
                      label: 'Withdraw',
                      icon: Icons.arrow_outward_rounded,
                      variant: SdButtonVariant.outline,
                      size: SdButtonSize.medium,
                      onPressed: () => WithdrawSheet.show(context),
                    ),
                  ),
                ],
              ),
              Gap.h32,
              Text(
                'TRANSACTIONS',
                style: SdType.labelSmall.copyWith(color: c.textTertiary),
              ),
              Gap.h12,
              txnsAsync.when(
                loading: () => const Column(
                  children: [
                    SdSkeleton(height: 64, radius: Radii.sm),
                    Gap.h8,
                    SdSkeleton(height: 64, radius: Radii.sm),
                    Gap.h8,
                    SdSkeleton(height: 64, radius: Radii.sm),
                  ],
                ),
                error: (e, _) => SdBanner.danger(
                  context,
                  'We could not load your transactions.',
                ),
                data: (txns) {
                  if (txns.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: Gap.xxxl),
                      child: SdEmptyState(
                        icon: Icons.receipt_long_rounded,
                        title: 'No transactions yet',
                        message: 'Money moving in and out will appear here.',
                      ),
                    );
                  }
                  return Container(
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: Radii.rMd,
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < txns.length; i++) ...[
                          _TransactionRow(
                            transaction: txns[i],
                            obscured: _obscured,
                          ),
                          if (i != txns.length - 1)
                            Divider(height: 1, color: c.border, indent: 64),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BalancePair extends StatelessWidget {
  const _BalancePair({
    required this.available,
    required this.escrow,
    required this.obscured,
  });

  final Money available;
  final Money escrow;
  final bool obscured;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(Gap.xl),
          decoration: BoxDecoration(
            gradient: c.heroGradient,
            borderRadius: Radii.rXl,
            boxShadow: Shadows.brand(c.primary.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AVAILABLE TO SPEND',
                style: SdType.labelSmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              Gap.h12,
              SdAmount(
                available,
                size: SdAmountSize.hero,
                color: Colors.white,
                obscured: obscured,
              ),
              Gap.h8,
              Text(
                'Yours to withdraw or spend on a deal.',
                style: SdType.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
        Gap.h12,
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(Gap.lg),
          decoration: BoxDecoration(
            color: c.escrowHeldSubtle,
            borderRadius: Radii.rMd,
            border: Border.all(color: c.primaryBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.lock_rounded, size: 20, color: c.escrowHeld),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Held in escrow',
                      style: SdType.bodySmall.copyWith(
                        color: c.onEscrowHeldSubtle,
                      ),
                    ),
                    Gap.h2,
                    SdAmount(
                      escrow,
                      size: SdAmountSize.medium,
                      color: c.onEscrowHeldSubtle,
                      obscured: obscured,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Text(
                  'Not spendable\nuntil deals close',
                  textAlign: TextAlign.right,
                  style: SdType.bodySmall.copyWith(
                    fontSize: 11,
                    color: c.onEscrowHeldSubtle.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction, required this.obscured});

  final WalletTransaction transaction;
  final bool obscured;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = transaction;

    final icon = switch (t.type) {
      TransactionType.deposit => Icons.arrow_downward_rounded,
      TransactionType.withdrawal => Icons.arrow_upward_rounded,
      TransactionType.escrowHold => Icons.lock_rounded,
      TransactionType.escrowRelease => Icons.lock_open_rounded,
      TransactionType.refund => Icons.undo_rounded,
      TransactionType.fee => Icons.percent_rounded,
    };

    // Pending money is not yours yet, so it is never rendered in the
    // credit colour — only settled money gets to look like money.
    final amountTone = t.status != TransactionStatus.completed
        ? c.textTertiary
        : t.type.isCredit
            ? c.secondaryEmphasis
            : c.textPrimary;

    return Padding(
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: t.type.isCredit ? c.secondarySubtle : c.surfaceSunken,
              borderRadius: Radii.rXs,
            ),
            child: Icon(
              icon,
              size: 18,
              color: t.type.isCredit ? c.onSecondarySubtle : c.textSecondary,
            ),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.type.label,
                  style: SdType.titleSmall.copyWith(color: c.textPrimary),
                ),
                Gap.h2,
                Text(
                  [
                    Fmt.relative(t.createdAt),
                    if (t.dealReference != null) t.dealReference!,
                    if (t.note != null) t.note!,
                  ].join('  •  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SdType.bodySmall.copyWith(color: c.textTertiary),
                ),
              ],
            ),
          ),
          Gap.w8,
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                obscured ? '₦••••' : t.signedAmount,
                style: SdType.amountSmall.copyWith(color: amountTone),
              ),
              if (t.status != TransactionStatus.completed) ...[
                Gap.h2,
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: t.status == TransactionStatus.pending
                        ? c.warningSubtle
                        : c.errorSubtle,
                    borderRadius: Radii.rFull,
                  ),
                  child: Text(
                    t.status.label.toUpperCase(),
                    style: SdType.labelSmall.copyWith(
                      fontSize: 8.5,
                      color: t.status == TransactionStatus.pending
                          ? c.onWarningSubtle
                          : c.onErrorSubtle,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
