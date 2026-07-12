import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/money.dart';
import '../../domain/models/payment_method.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Deposit the buyer's money into escrow.
///
/// The screen's whole job is to make one thing unmistakable: this money is not
/// going to the seller. It is going into a holding account that neither party
/// controls. Users who misunderstand that will not use the product twice.
class FundDealPage extends ConsumerStatefulWidget {
  const FundDealPage({required this.dealId, super.key});

  final String dealId;

  @override
  ConsumerState<FundDealPage> createState() => _FundDealPageState();
}

class _FundDealPageState extends ConsumerState<FundDealPage> {
  /// Null until the user picks. The default is computed from what they can
  /// actually afford — landing on a screen whose only button is disabled,
  /// because we pre-selected a wallet that cannot cover the deal, is a dead
  /// end the user has to diagnose for us.
  PaymentChannel? _chosen;

  bool _busy = false;

  PaymentChannel _effectiveChannel({required bool walletCanCover}) =>
      _chosen ??
      (walletCanCover ? PaymentChannel.wallet : PaymentChannel.bankTransfer);

  Future<void> _fund(Deal deal, Money total, PaymentChannel channel) async {
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Deposit into escrow?',
      message:
          'SafeDeal will hold this money. ${deal.seller.displayName} cannot '
          'touch it until you confirm you received what you agreed on.',
      confirmLabel: 'Deposit ${total.formatTidy()}',
      icon: Icons.lock_rounded,
      details: [
        ('Deal', deal.reference),
        ('Paying with', channel.label),
        ('Total', total.formatTidy()),
      ],
    );
    if (!ok) return;

    setState(() => _busy = true);
    try {
      await ref.read(escrowRepositoryProvider).fundDeal(deal.id, channel);
      if (!mounted) return;
      context.pop();
      SdSnack.success(context, 'Your money is now protected in escrow.');
    } on EscrowFailure catch (e) {
      if (!mounted) return;
      // InsufficientFunds is the one failure the user can act on right here.
      switch (e) {
        case InsufficientFunds(:final shortfall):
          SdSnack.error(
            context,
            'You need ${shortfall.formatTidy()} more. Top up your wallet or '
            'pay another way.',
          );
        case DealNotFound():
        case IllegalTransition():
        case LimitExceeded():
        case DisputeNotAllowed():
        case NotAuthorisedToAdjudicate():
        case EscrowNetworkFailure():
          SdSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dealAsync = ref.watch(dealProvider(widget.dealId));
    final available =
        ref.watch(availableBalanceProvider).valueOrNull ?? Money.zero;

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Fund this deal'),
        ),
        body: dealAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: SdBanner.danger(context, 'We could not load this deal.'),
          ),
          data: (deal) {
            final walletCanCover = deal.buyerPays <= available;
            final channel = _effectiveChannel(walletCanCover: walletCanCover);
            final processing = channel.processingFeeOn(deal.buyerPays);
            final total = deal.buyerPays + processing;
            final walletShort = channel.drawsFromWallet && total > available;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.xl,
                      Gap.sm,
                      Gap.xl,
                      Gap.xxxl,
                    ),
                    children: [
                      _EscrowHero(amount: total),
                      Gap.h24,
                      SdBanner.escrow(
                        context,
                        'This money goes to SafeDeal, not to '
                        '${deal.seller.displayName}. It is released only when '
                        'you confirm delivery — or refunded to you if the deal '
                        'falls through.',
                        // The single most important sentence on the screen.
                      ),
                      Gap.h24,
                      Text(
                        'HOW WOULD YOU LIKE TO PAY',
                        style: SdType.labelSmall.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                      Gap.h12,
                      for (final option in PaymentChannel.values) ...[
                        SdSelectCard(
                          title: option.label,
                          subtitle: option.description,
                          icon: switch (option) {
                            PaymentChannel.wallet =>
                              Icons.account_balance_wallet_rounded,
                            PaymentChannel.bankTransfer =>
                              Icons.account_balance_rounded,
                            PaymentChannel.card => Icons.credit_card_rounded,
                            PaymentChannel.ussd => Icons.dialpad_rounded,
                          },
                          selected: option == channel,
                          enabled: !(option.drawsFromWallet && !walletCanCover),
                          disabledReason:
                              'Only ${available.formatTidy()} available. '
                              'Top up, or pay another way.',
                          trailing: option.hasProcessingFee
                              ? Text(
                                  '+${option.processingFeeOn(deal.buyerPays).formatTidy()}',
                                  style: SdType.labelSmall.copyWith(
                                    color: c.textTertiary,
                                  ),
                                )
                              : Text(
                                  'Free',
                                  style: SdType.labelSmall.copyWith(
                                    color: c.secondaryEmphasis,
                                  ),
                                ),
                          onTap: () => setState(() => _chosen = option),
                        ),
                        Gap.h8,
                      ],
                      Gap.h16,
                      SdCard(
                        child: Column(
                          children: [
                            _Row(
                              label: 'Deal amount',
                              value: deal.amount.formatTidy(),
                            ),
                            Gap.h12,
                            _Row(
                              label: 'Platform fee',
                              value: deal.feePayer == FeePayer.seller
                                  ? 'Paid by seller'
                                  : (deal.buyerPays - deal.amount).formatTidy(),
                              muted: true,
                            ),
                            if (processing.isPositive) ...[
                              Gap.h12,
                              _Row(
                                label: '${channel.label} fee',
                                value: processing.formatTidy(),
                                muted: true,
                              ),
                            ],
                            Gap.h12,
                            Divider(color: c.border, height: 1),
                            Gap.h12,
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total to deposit',
                                  style: SdType.titleMedium.copyWith(
                                    color: c.textPrimary,
                                  ),
                                ),
                                SdAmount(total, size: SdAmountSize.medium),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.xl,
                        Gap.md,
                        Gap.xl,
                        Gap.sm,
                      ),
                      child: SdButton(
                        label: 'Deposit ${total.formatTidy()}',
                        icon: Icons.lock_rounded,
                        isLoading: _busy,
                        onPressed: walletShort
                            ? null
                            : () => _fund(deal, total, channel),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EscrowHero extends StatelessWidget {
  const _EscrowHero({required this.amount});

  final Money amount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: Gap.xxl),
      decoration: BoxDecoration(
        gradient: c.heroGradient,
        borderRadius: Radii.rXl,
      ),
      child: Column(
        children: [
          Icon(
            Icons.lock_rounded,
            color: Colors.white.withValues(alpha: 0.8),
            size: 22,
          ),
          Gap.h12,
          Text(
            'DEPOSITING INTO ESCROW',
            style: SdType.labelSmall.copyWith(
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
          Gap.h8,
          SdAmount(amount, size: SdAmountSize.hero, color: Colors.white),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.muted = false});

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: SdType.bodyMedium.copyWith(
            color: muted ? c.textTertiary : c.textSecondary,
          ),
        ),
        Text(
          value,
          style: SdType.amountSmall.copyWith(
            color: muted ? c.textTertiary : c.textPrimary,
          ),
        ),
      ],
    );
  }
}
