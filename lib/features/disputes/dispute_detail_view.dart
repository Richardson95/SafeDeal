import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/dispute.dart';
import '../../domain/repositories/escrow_repository.dart';
import 'evidence_picker.dart';

/// Which side's evidence is on screen.
enum _Side { mine, theirs }

/// An open or resolved dispute, from a party's point of view.
///
/// Shows both sides' evidence, not just the viewer's. Concealing what the other
/// party submitted would make the eventual ruling feel arbitrary — and a trust
/// platform that cannot show its working has lost the user regardless of who
/// was right.
class DisputeDetailView extends ConsumerStatefulWidget {
  const DisputeDetailView({
    required this.deal,
    required this.dispute,
    super.key,
  });

  final Deal deal;
  final Dispute dispute;

  @override
  ConsumerState<DisputeDetailView> createState() => _DisputeDetailViewState();
}

class _DisputeDetailViewState extends ConsumerState<DisputeDetailView> {
  _Side _side = _Side.mine;
  bool _busy = false;

  /// The viewer opened this dispute, so they alone may withdraw it.
  bool get _isClaimant =>
      widget.dispute.openedByIsBuyer == widget.deal.currentUserIsBuyer;

  Future<void> _addEvidence() async {
    final drafts =
        await EvidencePicker.show(context, ref, dealId: widget.deal.id);
    if (drafts.isEmpty || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = ref.read(escrowRepositoryProvider);
      for (final draft in drafts) {
        await repo.addEvidence(widget.deal.id, draft);
      }
      if (mounted) {
        SdSnack.success(
          context,
          drafts.length == 1
              ? 'Evidence added.'
              : '${drafts.length} pieces of evidence added.',
        );
      }
    } on EscrowFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw() async {
    final resumesAs = widget.deal.preDisputeStatus;
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Withdraw your dispute?',
      message:
          'The funds unfreeze and the deal continues from where it left off. '
          'You can open a new dispute later if you need to.',
      confirmLabel: 'Withdraw dispute',
      icon: Icons.undo_rounded,
      variant: SdButtonVariant.danger,
      details: [
        ('Deal', widget.deal.reference),
        if (resumesAs != null) ('Resumes as', resumesAs.label),
      ],
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(escrowRepositoryProvider).withdrawDispute(widget.deal.id);
      if (mounted) SdSnack.success(context, 'Dispute withdrawn.');
    } on EscrowFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dispute = widget.dispute;
    final deal = widget.deal;

    final myEvidence =
        dispute.evidenceFrom(buyer: deal.currentUserIsBuyer);
    final theirEvidence =
        dispute.evidenceFrom(buyer: !deal.currentUserIsBuyer);
    final shown = _side == _Side.mine ? myEvidence : theirEvidence;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding:
                const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
            children: [
              _StatusHeader(dispute: dispute),

              if (dispute.resolution != null) ...[
                Gap.h16,
                _RulingCard(deal: deal, resolution: dispute.resolution!),
              ],

              Gap.h16,
              _FrozenFunds(deal: deal, resolved: dispute.status.isResolved),

              Gap.h24,
              Text(
                'THE CLAIM',
                style: SdType.labelSmall.copyWith(color: c.textTertiary),
              ),
              Gap.h12,
              SdCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SdAvatar(initials: _initials(dispute.openedByName), size: 28),
                        Gap.w8,
                        Expanded(
                          child: Text(
                            '${dispute.openedByName} · '
                            '${dispute.openedByIsBuyer ? 'buyer' : 'seller'}',
                            style: SdType.titleSmall.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          Fmt.relative(dispute.openedAt),
                          style: SdType.bodySmall.copyWith(
                            color: c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    Gap.h12,
                    Text(
                      dispute.description,
                      style: SdType.bodyMedium.copyWith(
                        color: c.textSecondary,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),

              Gap.h24,
              Text(
                'EVIDENCE',
                style: SdType.labelSmall.copyWith(color: c.textTertiary),
              ),
              Gap.h12,
              SdSegmented<_Side>(
                selected: _side,
                onChanged: (v) => setState(() => _side = v),
                segments: {
                  _Side.mine: 'Yours (${myEvidence.length})',
                  _Side.theirs:
                      '${deal.counterparty.displayName.split(' ').first}'
                          ' (${theirEvidence.length})',
                },
              ),
              Gap.h16,
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.xl),
                  child: Text(
                    _side == _Side.mine
                        ? 'You have not submitted any evidence yet.'
                        : 'They have not submitted any evidence yet.',
                    textAlign: TextAlign.center,
                    style: SdType.bodySmall.copyWith(color: c.textTertiary),
                  ),
                )
              else
                for (final e in shown) ...[
                  SdEvidenceTile(
                    evidence: e,
                    onTap: e.file == null
                        ? null
                        : () => SdEvidenceViewer.open(context, e),
                  ),
                  Gap.h8,
                ],

              Gap.h24,
              SdBanner.ai(
                context,
                'Our team reads the deal description, every message, and every '
                'file both sides submitted. Rulings usually land within 3 '
                'working days of the evidence window closing.',
                title: 'How this gets decided',
              ),

              if (_isClaimant && !dispute.status.isResolved) ...[
                Gap.h16,
                SdButton(
                  label: 'Withdraw my dispute',
                  variant: SdButtonVariant.ghost,
                  isLoading: _busy,
                  onPressed: _withdraw,
                ),
              ],
            ],
          ),
        ),
        if (dispute.status.acceptsEvidence)
          Container(
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding:
                    const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.sm),
                child: SdButton(
                  label: 'Add evidence',
                  variant: SdButtonVariant.outline,
                  icon: Icons.upload_file_rounded,
                  isLoading: _busy,
                  onPressed: _addEvidence,
                ),
              ),
            ),
          ),
      ],
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.dispute});

  final Dispute dispute;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final (tone, background) = switch (dispute.status) {
      DisputeStatus.awaitingEvidence => (c.onWarningSubtle, c.warningSubtle),
      DisputeStatus.underReview => (c.onInfoSubtle, c.infoSubtle),
      DisputeStatus.resolvedForBuyer ||
      DisputeStatus.resolvedForSeller =>
        (c.onSuccessSubtle, c.successSubtle),
      DisputeStatus.withdrawn => (c.textSecondary, c.surfaceSunken),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(color: background, borderRadius: Radii.rMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.gavel_rounded, size: 18, color: tone),
              Gap.w8,
              Text(
                dispute.status.label.toUpperCase(),
                style: SdType.labelSmall.copyWith(color: tone),
              ),
            ],
          ),
          Gap.h12,
          Text(
            dispute.reason.label,
            style: SdType.titleLarge.copyWith(color: tone),
          ),
          if (dispute.status.acceptsEvidence) ...[
            Gap.h8,
            Text(
              'Both sides have '
              '${Fmt.countdown(dispute.timeLeftForEvidence)} left to submit '
              'evidence.',
              style: SdType.bodySmall.copyWith(color: tone),
            ),
          ],
          if (dispute.status == DisputeStatus.underReview) ...[
            Gap.h8,
            Text(
              'The evidence window has closed. An agent is reading it now.',
              style: SdType.bodySmall.copyWith(color: tone),
            ),
          ],
        ],
      ),
    );
  }
}

/// The agent's decision, shown to both parties verbatim.
class _RulingCard extends StatelessWidget {
  const _RulingCard({required this.deal, required this.resolution});

  final Deal deal;
  final DisputeResolution resolution;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final outcome = resolution.outcome;

    // "Won" and "lost" are relative to who is reading. The card must not
    // congratulate a buyer on a ruling that went to the seller.
    final wentMyWay = (outcome == DisputeOutcome.forBuyer) ==
        deal.currentUserIsBuyer;

    return SdCard(
      borderColor: wentMyWay ? c.secondaryBorder : c.borderStrong,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                wentMyWay ? Icons.check_circle_rounded : Icons.balance_rounded,
                size: Sizes.iconMd,
                color: wentMyWay ? c.secondaryEmphasis : c.textSecondary,
              ),
              Gap.w8,
              Expanded(
                child: Text(
                  outcome.label,
                  style: SdType.titleMedium.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          Gap.h12,
          Text(
            resolution.rationale,
            style: SdType.bodyMedium.copyWith(
              color: c.textSecondary,
              height: 1.6,
            ),
          ),
          Gap.h16,
          Divider(color: c.border, height: 1),
          Gap.h12,
          Text(
            'Decided by ${resolution.agentName} · '
            '${Fmt.absolute(resolution.decidedAt)}',
            style: SdType.bodySmall.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _FrozenFunds extends StatelessWidget {
  const _FrozenFunds({required this.deal, required this.resolved});

  final Deal deal;
  final bool resolved;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    if (resolved) {
      return SdCard(
        child: Row(
          children: [
            Icon(Icons.lock_open_rounded, size: 18, color: c.textSecondary),
            Gap.w12,
            Expanded(
              child: Text(
                'The funds are no longer frozen.',
                style: SdType.bodySmall.copyWith(color: c.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    return SdCard(
      child: Row(
        children: [
          Icon(Icons.ac_unit_rounded, size: 18, color: c.escrowHeld),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${deal.amountInEscrow.formatTidy()} is frozen',
                  style: SdType.titleSmall.copyWith(color: c.textPrimary),
                ),
                Gap.h2,
                Text(
                  'Neither party can move this money.',
                  style: SdType.bodySmall.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
