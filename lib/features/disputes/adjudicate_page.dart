import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/security/biometric_gate.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/dispute.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Where an agent rules on a dispute.
///
/// This screen moves other people's money, irreversibly, on one person's
/// judgement. So it is built to slow that person down: both sides' evidence
/// side by side, a rationale that must be written before the outcome can be
/// chosen, and a biometric step-up on the way out.
class AdjudicatePage extends ConsumerStatefulWidget {
  const AdjudicatePage({required this.dealId, super.key});

  final String dealId;

  @override
  ConsumerState<AdjudicatePage> createState() => _AdjudicatePageState();
}

class _AdjudicatePageState extends ConsumerState<AdjudicatePage> {
  final _rationale = TextEditingController();
  DisputeOutcome? _outcome;
  bool _busy = false;
  String? _rationaleError;

  @override
  void initState() {
    super.initState();
    _rationale.addListener(() {
      if (_rationaleError != null) setState(() => _rationaleError = null);
    });
  }

  @override
  void dispose() {
    _rationale.dispose();
    super.dispose();
  }

  bool get _rationaleIsSufficient =>
      _rationale.text.trim().length >=
      DisputeResolution.minimumRationaleLength;

  Future<void> _rule(Deal deal, Dispute dispute) async {
    final outcome = _outcome;
    if (outcome == null) {
      SdSnack.error(context, 'Choose an outcome.');
      return;
    }
    if (!_rationaleIsSufficient) {
      setState(
        () => _rationaleError =
            'Write at least ${DisputeResolution.minimumRationaleLength} '
            'characters. Both parties will read this.',
      );
      return;
    }

    final payee = outcome == DisputeOutcome.forBuyer
        ? deal.buyer.displayName
        : deal.seller.displayName;
    final amount = outcome == DisputeOutcome.forBuyer
        ? deal.buyerPays
        : deal.sellerReceives;

    final ok = await SdConfirmSheet.show(
      context,
      title: 'Rule ${outcome.label.toLowerCase()}?',
      message: outcome.consequence,
      confirmLabel: 'Confirm ruling',
      icon: Icons.gavel_rounded,
      variant: outcome == DisputeOutcome.forSeller
          ? SdButtonVariant.release
          : SdButtonVariant.danger,
      details: [
        ('Deal', deal.reference),
        ('Money goes to', payee),
        ('Amount', amount.formatTidy()),
      ],
      warning:
          'This cannot be undone. Both parties will be told immediately, and '
          'will see your reason and your name.',
    );
    if (!ok || !mounted) return;

    // Step up. The console runs on an agent's phone, and an unlocked phone on
    // a desk must not be one tap away from moving a stranger's ₦4m.
    final gate = ref.read(biometricGateProvider);
    if (await gate.isAvailable) {
      final result = await gate.authenticate(
        reason: 'Confirm it is you before ruling on ${deal.reference}',
      );
      if (result != UnlockResult.success) {
        if (mounted && result != UnlockResult.cancelled) {
          SdSnack.error(context, 'We could not verify you. Nothing was ruled.');
        }
        return;
      }
    }

    setState(() => _busy = true);
    try {
      await ref.read(escrowRepositoryProvider).resolveDispute(
            deal.id,
            outcome: outcome,
            rationale: _rationale.text,
          );
      if (!mounted) return;
      context.pop();
      SdSnack.success(context, 'Ruling recorded. Both parties notified.');
    } on EscrowFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dealAsync = ref.watch(dealProvider(widget.dealId));
    final disputeAsync = ref.watch(dealDisputeProvider(widget.dealId));

    if (!ref.watch(canAdjudicateProvider)) {
      return Scaffold(
        appBar: AppBar(leading: const BackButton()),
        body: const SdEmptyState(
          icon: Icons.lock_rounded,
          title: 'Not available',
          message: 'Only SafeDeal dispute agents can open this.',
        ),
      );
    }

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Review dispute'),
        ),
        body: dealAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: SdBanner.danger(context, 'We could not load this deal.'),
          ),
          data: (deal) => disputeAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: SdBanner.danger(context, 'We could not load the dispute.'),
            ),
            data: (dispute) {
              if (dispute == null) {
                return const SdEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No dispute',
                  message: 'This deal is not in dispute.',
                );
              }
              if (!dispute.status.isAdjudicable) {
                return _AlreadyDecided(dispute: dispute);
              }
              return _Review(
                deal: deal,
                dispute: dispute,
                rationale: _rationale,
                rationaleError: _rationaleError,
                outcome: _outcome,
                onOutcome: (o) => setState(() => _outcome = o),
                onChanged: () => setState(() {}),
              );
            },
          ),
        ),
        bottomNavigationBar: dealAsync.maybeWhen(
          data: (deal) => disputeAsync.maybeWhen(
            data: (dispute) {
              if (dispute == null || !dispute.status.isAdjudicable) {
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
                    padding: const EdgeInsets.fromLTRB(
                      Gap.xl,
                      Gap.md,
                      Gap.xl,
                      Gap.sm,
                    ),
                    child: SdButton(
                      label: 'Confirm ruling',
                      icon: Icons.gavel_rounded,
                      isLoading: _busy,
                      // Disabled until there is both a decision and a reason.
                      // An agent cannot pick an outcome and write the
                      // justification afterwards to fit it.
                      onPressed: _outcome != null && _rationaleIsSufficient
                          ? () => _rule(deal, dispute)
                          : null,
                    ),
                  ),
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
          orElse: () => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({
    required this.deal,
    required this.dispute,
    required this.rationale,
    required this.rationaleError,
    required this.outcome,
    required this.onOutcome,
    required this.onChanged,
  });

  final Deal deal;
  final Dispute dispute;
  final TextEditingController rationale;
  final String? rationaleError;
  final DisputeOutcome? outcome;
  final ValueChanged<DisputeOutcome> onOutcome;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final buyerEvidence = dispute.evidenceFrom(buyer: true);
    final sellerEvidence = dispute.evidenceFrom(buyer: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
      children: [
        if (dispute.isOneSided)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.lg),
            child: SdBanner.warning(
              context,
              'Only one side has submitted evidence. Consider waiting for the '
              'window to close before ruling.',
              title: 'One-sided',
            ),
          ),

        SdCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                deal.title,
                style: SdType.titleLarge.copyWith(color: c.textPrimary),
              ),
              Gap.h4,
              Text(
                '${deal.reference}  •  ${deal.category.label}',
                style: SdType.bodySmall.copyWith(color: c.textTertiary),
              ),
              Gap.h16,
              Divider(color: c.border, height: 1),
              Gap.h16,
              _Row(
                label: 'Frozen in escrow',
                value: deal.amountInEscrow.formatTidy(),
                emphasise: true,
              ),
              Gap.h8,
              _Row(
                label: 'Refund would return',
                value: deal.buyerPays.formatTidy(),
              ),
              Gap.h8,
              _Row(
                label: 'Release would pay',
                value: deal.sellerReceives.formatTidy(),
              ),
            ],
          ),
        ),

        Gap.h24,
        Text(
          'WHAT WAS AGREED',
          style: SdType.labelSmall.copyWith(color: c.textTertiary),
        ),
        Gap.h12,
        SdCard(
          child: Text(
            deal.description,
            style: SdType.bodyMedium.copyWith(
              color: c.textSecondary,
              height: 1.6,
            ),
          ),
        ),

        Gap.h24,
        _PartyBlock(
          title: 'BUYER',
          name: deal.buyer.displayName,
          trust: deal.buyer.trustScore.value,
          isClaimant: dispute.openedByIsBuyer,
          claim: dispute.openedByIsBuyer ? dispute.description : null,
          evidence: buyerEvidence,
        ),
        Gap.h16,
        _PartyBlock(
          title: 'SELLER',
          name: deal.seller.displayName,
          trust: deal.seller.trustScore.value,
          isClaimant: !dispute.openedByIsBuyer,
          claim: dispute.openedByIsBuyer ? null : dispute.description,
          evidence: sellerEvidence,
        ),

        Gap.h32,
        Text(
          'YOUR REASONING',
          style: SdType.labelSmall.copyWith(color: c.textTertiary),
        ),
        Gap.h12,
        SdTextField(
          label: 'Why are you ruling this way?',
          hint: 'Reference the evidence. Both parties will read this, and one '
              'of them will not like it.',
          controller: rationale,
          errorText: rationaleError,
          maxLines: 5,
          maxLength: 1200,
          onChanged: (_) => onChanged(),
          helper: '${rationale.text.trim().length}'
              '/${DisputeResolution.minimumRationaleLength} characters minimum',
        ),

        Gap.h24,
        Text(
          'OUTCOME',
          style: SdType.labelSmall.copyWith(color: c.textTertiary),
        ),
        Gap.h12,
        for (final option in DisputeOutcome.values) ...[
          SdSelectCard(
            title: option.label,
            subtitle: option.consequence,
            icon: option == DisputeOutcome.forBuyer
                ? Icons.undo_rounded
                : Icons.lock_open_rounded,
            selected: outcome == option,
            onTap: () => onOutcome(option),
          ),
          Gap.h8,
        ],

        Gap.h16,
        SdBanner.warning(
          context,
          'A partial refund is not offered. The escrow ledger holds one amount '
          'against one deal and cannot split it between two payees.',
          title: 'Why only two outcomes',
        ),
      ],
    );
  }
}

class _PartyBlock extends StatelessWidget {
  const _PartyBlock({
    required this.title,
    required this.name,
    required this.trust,
    required this.isClaimant,
    required this.claim,
    required this.evidence,
  });

  final String title;
  final String name;
  final int trust;
  final bool isClaimant;
  final String? claim;
  final List<Evidence> evidence;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: SdType.labelSmall.copyWith(color: c.textTertiary),
            ),
            if (isClaimant) ...[
              Gap.w8,
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 1),
                decoration: BoxDecoration(
                  color: c.errorSubtle,
                  borderRadius: Radii.rFull,
                ),
                child: Text(
                  'CLAIMANT',
                  style: SdType.labelSmall.copyWith(color: c.onErrorSubtle),
                ),
              ),
            ],
          ],
        ),
        Gap.h8,
        SdCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style:
                          SdType.titleMedium.copyWith(color: c.textPrimary),
                    ),
                  ),
                  Text(
                    'Trust $trust',
                    style: SdType.labelSmall.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
              if (claim != null) ...[
                Gap.h12,
                Container(
                  padding: const EdgeInsets.all(Gap.md),
                  decoration: BoxDecoration(
                    color: c.surfaceSunken,
                    borderRadius: Radii.rSm,
                  ),
                  child: Text(
                    claim!,
                    style: SdType.bodySmall.copyWith(
                      color: c.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
              Gap.h12,
              if (evidence.isEmpty)
                Text(
                  'No evidence submitted.',
                  style: SdType.bodySmall.copyWith(color: c.textTertiary),
                )
              else
                for (final e in evidence) ...[
                  SdEvidenceTile(
                    evidence: e,
                    onTap: e.file == null
                        ? null
                        : () => SdEvidenceViewer.open(context, e),
                  ),
                  Gap.h8,
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AlreadyDecided extends StatelessWidget {
  const _AlreadyDecided({required this.dispute});

  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final resolution = dispute.resolution;
    return SdEmptyState(
      icon: Icons.check_circle_rounded,
      title: dispute.status.label,
      message: resolution == null
          ? 'This dispute is closed.'
          : '${resolution.outcome.label}.\n\n"${resolution.rationale}"\n\n'
              '— ${resolution.agentName}',
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.emphasise = false,
  });

  final String label;
  final String value;
  final bool emphasise;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: SdType.bodySmall.copyWith(
            color: emphasise ? c.textPrimary : c.textSecondary,
          ),
        ),
        Text(
          value,
          style: SdType.amountSmall.copyWith(
            color: emphasise ? c.escrowHeld : c.textPrimary,
          ),
        ),
      ],
    );
  }
}
