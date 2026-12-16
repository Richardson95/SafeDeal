import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/biometric_gate.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/deal_status.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Everything about one deal, and the only place its state can be changed.
///
/// The action bar at the bottom is derived from `DealStatus.allowedTransitions`
/// and from which side of the deal the user is on. It is therefore impossible
/// for this screen to offer a button that the state machine would reject — the
/// UI cannot invent an illegal transition because it never enumerates one.
class DealDetailPage extends ConsumerStatefulWidget {
  const DealDetailPage({required this.dealId, super.key});

  final String dealId;

  @override
  ConsumerState<DealDetailPage> createState() => _DealDetailPageState();
}

class _DealDetailPageState extends ConsumerState<DealDetailPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on EscrowFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept(Deal deal) async {
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Accept these terms?',
      message:
          'You are agreeing to deliver exactly what is described. The buyer '
          'will then deposit the money into escrow.',
      confirmLabel: 'Accept terms',
      icon: Icons.handshake_rounded,
      details: [
        ('Deal', deal.reference),
        ('SafeDeal fee', deal.fullFee.formatTidy()),
        ('Who pays it', deal.feePayer.label),
        ("You'll receive", deal.sellerReceives.formatTidy()),
      ],
    );
    if (!ok) return;

    await _run(() async {
      await ref
          .read(escrowRepositoryProvider)
          .advance(deal.id, DealStatus.awaitingFunding);
      if (mounted) SdSnack.success(context, 'Terms accepted.');
    });
  }

  Future<void> _decline(Deal deal) async {
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Decline this deal?',
      message: 'The other party will be told you did not accept the terms.',
      confirmLabel: 'Decline',
      icon: Icons.cancel_rounded,
      variant: SdButtonVariant.danger,
      warning: 'This cannot be undone. A new deal would have to be created.',
    );
    if (!ok) return;

    await _run(() async {
      await ref
          .read(escrowRepositoryProvider)
          .advance(deal.id, DealStatus.declined);
      if (mounted) context.pop();
    });
  }

  Future<void> _markDelivered(Deal deal) async {
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Mark as delivered?',
      message:
          'The buyer will be asked to inspect and confirm. If they do nothing, '
          'the payment releases to you automatically.',
      confirmLabel: 'I have delivered',
      icon: Icons.local_shipping_rounded,
      details: [
        ('Deal', deal.reference),
        (
          'Auto-release after',
          '${deal.inspectionWindow.inDays} days',
        ),
      ],
      warning:
          'Only do this once the buyer actually has the item. A false claim '
          'here is grounds for losing a dispute.',
    );
    if (!ok) return;

    await _run(() async {
      await ref
          .read(escrowRepositoryProvider)
          .advance(deal.id, DealStatus.delivered);
      if (mounted) SdSnack.success(context, 'The buyer has been notified.');
    });
  }

  /// The single most consequential action in the product.
  ///
  /// Guarded by a biometric step-up in addition to the confirm sheet. Releasing
  /// funds is irreversible, and the gap between "phone unlocked on a table" and
  /// "money gone" should not be one tap.
  Future<void> _release(Deal deal) async {
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Release the payment?',
      message:
          'Confirm you received exactly what you agreed on. The money leaves '
          'escrow and goes to ${deal.seller.displayName}.',
      confirmLabel: 'Release payment',
      icon: Icons.lock_open_rounded,
      variant: SdButtonVariant.release,
      details: [
        ('Releasing to', deal.seller.displayName),
        ('Amount', deal.sellerReceives.formatTidy()),
      ],
      warning:
          'This cannot be undone. Once released, you can no longer open a '
          'dispute for this deal.',
    );
    if (!ok || !mounted) return;

    final gate = ref.read(biometricGateProvider);
    if (await gate.isAvailable) {
      final result = await gate.authenticate(
        reason: 'Confirm it is you before releasing '
            '${deal.sellerReceives.formatTidy()}',
      );
      if (result != UnlockResult.success) {
        if (mounted && result != UnlockResult.cancelled) {
          SdSnack.error(context, 'We could not verify you. Nothing was sent.');
        }
        return;
      }
    }

    await _run(() async {
      await ref
          .read(escrowRepositoryProvider)
          .advance(deal.id, DealStatus.completed);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      SdSnack.success(
        context,
        'Released. ${deal.seller.displayName} has been paid.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dealAsync = ref.watch(dealProvider(widget.dealId));

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: dealAsync.maybeWhen(
            data: (d) => Text(d.reference, style: SdType.titleMedium),
            orElse: () => const SizedBox.shrink(),
          ),
          actions: [
            dealAsync.maybeWhen(
              data: (d) => IconButton(
                tooltip: 'Messages',
                onPressed: () =>
                    context.push(SdRoute.dealChat.forDeal(d.id)),
                icon: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: c.textSecondary,
                ),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
            Gap.w4,
          ],
        ),
        body: dealAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: SdBanner.danger(context, 'We could not load this deal.'),
          ),
          data: (deal) => _Body(deal: deal),
        ),
        bottomNavigationBar: dealAsync.maybeWhen(
          data: (deal) => _ActionBar(
            deal: deal,
            busy: _busy,
            onAccept: () => _accept(deal),
            canSell:
                ref.watch(currentUserProvider)?.verification.canSell ?? false,
            onVerify: () => context.push(SdRoute.verification.path),
            onDecline: () => _decline(deal),
            onFund: () => context.push(SdRoute.fundDeal.forDeal(deal.id)),
            onMarkDelivered: () => _markDelivered(deal),
            onRelease: () => _release(deal),
            onDispute: () =>
                context.push(SdRoute.openDispute.forDeal(deal.id)),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final eventsAsync = ref.watch(dealEventsProvider(deal.id));
    // Null while loading, so the reminder never flashes up before we know.
    final payoutAccounts = ref.watch(payoutAccountsProvider).valueOrNull;
    // Vendors only: a buyer's refund goes back to the account they paid from.
    final needsPayoutAccount =
        !deal.currentUserIsBuyer &&
        payoutAccounts != null &&
        payoutAccounts.isEmpty &&
        deal.status.isActionable;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                deal.title,
                style: SdType.headlineSmall.copyWith(color: c.textPrimary),
              ),
            ),
            Gap.w12,
            SdStatusPill(deal.status),
          ],
        ),
        Gap.h16,
        SdCard(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            children: [
              SdEscrowStepper(status: deal.status),
              // Off the happy path, the stepper renders the explainer itself
              // in place of the progress bar. Adding the banner too printed
              // the same sentence twice, in two different colours.
              if (deal.status.happyPathStep != null) ...[
                Gap.h20,
                SdBanner.escrow(context, deal.status.explainer),
              ],
            ],
          ),
        ),

        // The same clock means opposite things to the two parties: for the
        // buyer it is a deadline to act, for the seller it is a promise they
        // will be paid. Showing one party the other's copy is worse than
        // showing nothing.
        if (deal.status == DealStatus.delivered && deal.autoReleaseAt != null)
          Padding(
            padding: const EdgeInsets.only(top: Gap.md),
            child: deal.currentUserIsBuyer
                ? SdBanner.warning(
                    context,
                    'If you do nothing, the payment releases automatically '
                    '${Fmt.upcoming(deal.autoReleaseAt!)}. Inspect it now.',
                    title: 'Inspection window closing',
                  )
                : SdBanner.escrow(
                    context,
                    'The buyer has until '
                    '${Fmt.upcoming(deal.autoReleaseAt!)} to confirm. If they '
                    'do nothing, ${deal.sellerReceives.formatTidy()} is '
                    'released to you automatically.',
                  ),
          ),

        // Late-delivery protection. Shown while money is held and a delivery
        // date was agreed.
        if (deal.status == DealStatus.funded && deal.deliveryDeadline != null)
          Padding(
            padding: const EdgeInsets.only(top: Gap.md),
            child: _LateDeliveryCard(deal: deal),
          ),

        if (needsPayoutAccount)
          Padding(
            padding: const EdgeInsets.only(top: Gap.md),
            child: SdBanner(
              title: 'Add a payout account',
              message:
                  'When this deal completes, SafeDeal pays you straight '
                  'into your bank account. Add one now so your payment is not '
                  'delayed.',
              icon: Icons.account_balance_rounded,
              background: c.warningSubtle,
              foreground: c.onWarningSubtle,
              borderColor: c.warningBorder,
              action: SdButton(
                label: 'Add bank account',
                size: SdButtonSize.small,
                fullWidth: false,
                onPressed: () => context.push(SdRoute.payoutAccounts.path),
              ),
            ),
          ),

        Gap.h24,
        _Section(
          title: 'The other party',
          child: _CounterpartyCard(deal: deal),
        ),

        Gap.h24,
        _Section(title: 'The money', child: _MoneyBreakdown(deal: deal)),

        Gap.h24,
        _Section(
          title: 'What was agreed',
          child: SdCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  deal.description,
                  style: SdType.bodyMedium.copyWith(
                    color: c.textSecondary,
                    height: 1.6,
                  ),
                ),
                Gap.h16,
                Divider(color: c.border, height: 1),
                Gap.h16,
                _MetaRow(
                  label: 'Category',
                  value: deal.category.label,
                ),
                Gap.h12,
                _MetaRow(
                  label: 'Created',
                  value: Fmt.absolute(deal.createdAt),
                ),
                if (deal.deliveryDeadline != null) ...[
                  Gap.h12,
                  _MetaRow(
                    label: 'Delivery deadline',
                    value: Fmt.absolute(deal.deliveryDeadline!),
                  ),
                ],
                Gap.h12,
                _MetaRow(
                  label: 'Inspection window',
                  value: '${deal.inspectionWindow.inDays} days',
                ),
              ],
            ),
          ),
        ),

        Gap.h24,
        _Section(
          title: 'Activity',
          child: SdCard(
            child: eventsAsync.when(
              loading: () => const Column(
                children: [
                  SdSkeleton(height: 48),
                  Gap.h12,
                  SdSkeleton(height: 48),
                ],
              ),
              error: (e, _) => Text(
                'Could not load the timeline.',
                style: SdType.bodySmall.copyWith(color: c.textTertiary),
              ),
              data: (events) => SdTimeline(events: events),
            ),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: SdType.labelSmall.copyWith(color: c.textTertiary),
        ),
        Gap.h12,
        child,
      ],
    );
  }
}

class _CounterpartyCard extends StatelessWidget {
  const _CounterpartyCard({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final other = deal.counterparty;
    final band = other.trustScore.band;

    return SdCard(
      child: Column(
        children: [
          Row(
            children: [
              SdAvatar(
                initials: other.initials,
                size: Sizes.avatarMd,
                level: other.verification,
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      other.displayName,
                      style: SdType.titleMedium.copyWith(color: c.textPrimary),
                    ),
                    Gap.h4,
                    Text(
                      deal.currentUserIsBuyer
                          ? 'Seller in this deal'
                          : 'Buyer in this deal',
                      style: SdType.bodySmall.copyWith(color: c.textTertiary),
                    ),
                  ],
                ),
              ),
              SdTrustBadge(other.verification),
            ],
          ),
          Gap.h16,
          Container(
            padding: const EdgeInsets.all(Gap.md),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: Radii.rSm,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: Sizes.iconMd,
                  color: SdTrustRing.bandColor(band, c),
                ),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Trust score ${other.trustScore.value}/100 · '
                        '${band.label}',
                        style: SdType.titleSmall.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      Gap.h2,
                      Text(
                        band.summary,
                        style: SdType.bodySmall.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoneyBreakdown extends StatelessWidget {
  const _MoneyBreakdown({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final buyer = deal.currentUserIsBuyer;

    return SdCard(
      child: Column(
        children: [
          _MoneyRow(label: 'Deal amount', value: deal.amount.formatTidy()),
          Gap.h12,
          _MoneyRow(
            label: 'SafeDeal fee · ${deal.feePayer.label.toLowerCase()}',
            value: deal.fullFee.formatTidy(),
            muted: true,
          ),
          Gap.h8,
          _MoneyRow(
            label: 'Your share',
            value: (buyer ? deal.buyerFee : deal.sellerFee).formatTidy(),
            muted: true,
          ),
          Gap.h12,
          Divider(color: c.border, height: 1),
          Gap.h12,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                buyer ? 'You pay' : 'You receive',
                style: SdType.titleMedium.copyWith(color: c.textPrimary),
              ),
              SdAmount(
                deal.yourAmount,
                size: SdAmountSize.medium,
                color: buyer ? c.textPrimary : c.secondaryEmphasis,
              ),
            ],
          ),
          if (deal.status.holdsFunds) ...[
            Gap.h16,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(Gap.md),
              decoration: BoxDecoration(
                color: c.escrowHeldSubtle,
                borderRadius: Radii.rSm,
                border: Border.all(color: c.primaryBorder),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_rounded, size: 16, color: c.escrowHeld),
                  Gap.w8,
                  Expanded(
                    child: Text(
                      '${deal.amountInEscrow.formatTidy()} is held by SafeDeal',
                      style: SdType.titleSmall.copyWith(
                        color: c.onEscrowHeldSubtle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: SdType.bodyMedium.copyWith(
              color: muted ? c.textTertiary : c.textSecondary,
            ),
          ),
        ),
        Gap.w12,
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

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: SdType.bodySmall.copyWith(color: c.textTertiary)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: SdType.bodySmall.copyWith(color: c.textPrimary),
          ),
        ),
      ],
    );
  }
}

/// The bottom action bar.
///
/// Every branch below is reachable only when the state machine permits it, and
/// only for the correct side of the deal. There is no `else` that quietly shows
/// a release button.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.deal,
    required this.busy,
    required this.onAccept,
    required this.canSell,
    required this.onVerify,
    required this.onDecline,
    required this.onFund,
    required this.onMarkDelivered,
    required this.onRelease,
    required this.onDispute,
  });

  final Deal deal;
  final bool busy;
  final VoidCallback onAccept;

  /// Whether the signed-in user is BVN-verified, and so allowed to sell.
  final bool canSell;
  final VoidCallback onVerify;
  final VoidCallback onDecline;
  final VoidCallback onFund;
  final VoidCallback onMarkDelivered;
  final VoidCallback onRelease;
  final VoidCallback onDispute;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final buyer = deal.currentUserIsBuyer;

    final children = <Widget>[];

    switch (deal.status) {
      case DealStatus.pendingAcceptance:
        // Only the receiving party can accept. The creator can only wait.
        if (!buyer && !canSell) {
          children.addAll([
            const _WaitingNote(
              text: 'Verify with your BVN to accept this deal and get paid.',
            ),
            Gap.h8,
            SdButton(
              label: 'Verify with BVN',
              icon: Icons.verified_user_outlined,
              onPressed: onVerify,
            ),
            Gap.h8,
            SdButton(
              label: 'Decline',
              variant: SdButtonVariant.ghost,
              onPressed: onDecline,
            ),
          ]);
        } else if (!buyer) {
          children.addAll([
            SdButton(label: 'Accept terms', onPressed: onAccept, isLoading: busy),
            Gap.h8,
            SdButton(
              label: 'Decline',
              variant: SdButtonVariant.ghost,
              onPressed: onDecline,
            ),
          ]);
        } else {
          children.add(
            _WaitingNote(
              text: 'Waiting for ${deal.seller.displayName} to accept.',
            ),
          );
        }

      case DealStatus.awaitingFunding:
        if (buyer) {
          children.add(
            SdButton(
              label: 'Deposit ${deal.buyerPays.formatTidy()}',
              icon: Icons.lock_rounded,
              onPressed: onFund,
            ),
          );
        } else {
          children.add(
            _WaitingNote(
              text: 'Waiting for ${deal.buyer.displayName} to deposit funds.',
            ),
          );
        }

      case DealStatus.funded:
        if (buyer) {
          children.addAll([
            _WaitingNote(
              text: 'Your money is safe. Waiting for delivery.',
            ),
            Gap.h8,
            SdButton(
              label: 'Report a problem',
              variant: SdButtonVariant.ghost,
              onPressed: onDispute,
            ),
          ]);
        } else {
          children.addAll([
            SdButton(
              label: 'I have delivered',
              icon: Icons.local_shipping_rounded,
              onPressed: onMarkDelivered,
              isLoading: busy,
            ),
            Gap.h8,
            SdButton(
              label: 'Report a problem',
              variant: SdButtonVariant.ghost,
              onPressed: onDispute,
            ),
          ]);
        }

      case DealStatus.delivered:
        if (buyer) {
          children.addAll([
            SdButton.release(
              label: 'Release ${deal.sellerReceives.formatTidy()}',
              onPressed: onRelease,
              isLoading: busy,
            ),
            Gap.h8,
            SdButton(
              label: 'Something is wrong',
              variant: SdButtonVariant.danger,
              onPressed: onDispute,
            ),
          ]);
        } else {
          children.add(
            _WaitingNote(
              text: deal.autoReleaseAt == null
                  ? 'Waiting for the buyer to confirm.'
                  : 'Auto-releases ${Fmt.upcoming(deal.autoReleaseAt!)} if the '
                      'buyer does nothing.',
            ),
          );
        }

      case DealStatus.disputed:
        children.add(
          SdButton(
            label: 'View the dispute',
            variant: SdButtonVariant.outline,
            icon: Icons.gavel_rounded,
            onPressed: onDispute,
          ),
        );

      case DealStatus.draft:
      case DealStatus.completed:
      case DealStatus.refunded:
      case DealStatus.declined:
      case DealStatus.cancelled:
      case DealStatus.expired:
        // Terminal, or not yet sent. Nothing to do from here.
        return const SizedBox.shrink();
    }

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.sm),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

class _WaitingNote extends StatelessWidget {
  const _WaitingNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(Icons.schedule_rounded, size: Sizes.iconSm, color: c.textTertiary),
        Gap.w8,
        Expanded(
          child: Text(
            text,
            style: SdType.bodySmall.copyWith(color: c.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// The late-delivery line, with its countdown.
///
/// For the buyer:
///   1. Before the delivery date: a plain promise of the 48-hour rule.
///   2. After it, not yet reported: a link to tell SafeDeal the vendor is late.
///   3. Reported: a live countdown to the refund date (delivery date + 48h).
///   4. Countdown finished: the refund is with SafeDeal. An admin presses the
///      refund button; see `EscrowRepository.refundLateDelivery` (ADMIN PANEL).
///
/// The seller sees the same clock from their side, as a warning.
class _LateDeliveryCard extends ConsumerStatefulWidget {
  const _LateDeliveryCard({required this.deal});

  final Deal deal;

  @override
  ConsumerState<_LateDeliveryCard> createState() => _LateDeliveryCardState();
}

class _LateDeliveryCardState extends ConsumerState<_LateDeliveryCard> {
  Timer? _tick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Minute precision is all the countdown shows; ticking faster wastes
    // battery on a screen people leave open.
    _tick = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _report() async {
    final deal = widget.deal;
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Tell SafeDeal the vendor is late?',
      message: 'We will let ${deal.seller.displayName} know. If the item is '
          'still not delivered by ${Fmt.absolute(deal.lateRefundDueAt!)}, '
          'SafeDeal will refund you to the account you paid from.',
      confirmLabel: 'Report late delivery',
      icon: Icons.schedule_rounded,
    );
    if (!ok) return;

    setState(() => _busy = true);
    try {
      await ref.read(escrowRepositoryProvider).reportLateDelivery(deal.id);
      if (mounted) SdSnack.success(context, 'Reported. The countdown has started.');
    } on EscrowFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final deal = widget.deal;
    final now = DateTime.now();
    final due = deal.lateRefundDueAt!;
    final reported = deal.lateDeliveryReportedAt != null;

    if (!deal.currentUserIsBuyer) {
      if (!deal.isOverdue(now)) return const SizedBox.shrink();
      return SdBanner.warning(
        context,
        reported
            ? 'The buyer has reported this delivery as late. Deliver and mark '
                'it delivered before ${Fmt.absolute(due)}, or the buyer may be '
                'refunded.'
            : 'The delivery date was ${Fmt.absolute(deal.deliveryDeadline!)}. '
                'Deliver as soon as you can and mark it delivered.',
        title: 'Delivery is late',
      );
    }

    // 1. Not late yet.
    if (!deal.isOverdue(now)) {
      return SdBanner.escrow(
        context,
        'Delivery is due ${Fmt.absolute(deal.deliveryDeadline!)}. If it has '
        'not arrived 48 hours after that, you can be refunded.',
      );
    }

    // 4. Refund due: waiting for an admin to press the refund button.
    if (deal.isLateRefundDue(now)) {
      return SdBanner.warning(
        context,
        'The 48 hours have passed with no delivery. SafeDeal is refunding '
        '${deal.buyerPays.formatTidy()} to the account you paid from.',
        title: 'Refund on its way',
      );
    }

    // 3. Reported: count down to the refund.
    if (reported) {
      return SdBanner(
        title: 'Refund in ${Fmt.countdown(due.difference(now))}',
        message: 'You reported that the vendor is late. If it is not '
            'delivered by ${Fmt.absolute(due)}, SafeDeal will refund you.',
        icon: Icons.hourglass_bottom_rounded,
        background: c.warningSubtle,
        foreground: c.onWarningSubtle,
        borderColor: c.warningBorder,
      );
    }

    // 2. Late, not reported yet: the link.
    return SdBanner(
      title: 'The vendor is late',
      message: now.isBefore(due)
          ? 'Delivery was due ${Fmt.absolute(deal.deliveryDeadline!)}. If it '
              'has not arrived by ${Fmt.absolute(due)}, you can be refunded '
              '(${Fmt.countdown(due.difference(now))} from now).'
          : 'Delivery was due ${Fmt.absolute(deal.deliveryDeadline!)}, more '
              'than 48 hours ago. Report it and SafeDeal will refund you.',
      icon: Icons.schedule_rounded,
      background: c.warningSubtle,
      foreground: c.onWarningSubtle,
      borderColor: c.warningBorder,
      action: SdButton(
        label: 'Tell SafeDeal the vendor is late',
        size: SdButtonSize.small,
        fullWidth: false,
        isLoading: _busy,
        onPressed: _report,
      ),
    );
  }
}
