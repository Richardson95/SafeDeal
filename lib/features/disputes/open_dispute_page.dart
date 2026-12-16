import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/dispute.dart';
import '../../domain/repositories/escrow_repository.dart';
import 'dispute_detail_view.dart';
import 'evidence_picker.dart';

/// One route serves both purposes: if a dispute already exists on this deal,
/// show it; otherwise offer to open one.
///
/// Splitting these into two routes would let a user deep-link into "open a
/// dispute" on an already-disputed deal, and the only sensible response would
/// be to redirect them here anyway.
class OpenDisputePage extends ConsumerWidget {
  const OpenDisputePage({required this.dealId, super.key});

  final String dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dealAsync = ref.watch(dealProvider(dealId));
    final disputeAsync = ref.watch(dealDisputeProvider(dealId));

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: Text(
            disputeAsync.valueOrNull != null ? 'Dispute' : 'Report a problem',
          ),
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
            data: (dispute) => dispute != null
                ? DisputeDetailView(deal: deal, dispute: dispute)
                : _OpenDisputeForm(deal: deal),
          ),
        ),
      ),
    );
  }
}

class _OpenDisputeForm extends ConsumerStatefulWidget {
  const _OpenDisputeForm({required this.deal});

  final Deal deal;

  @override
  ConsumerState<_OpenDisputeForm> createState() => _OpenDisputeFormState();
}

class _OpenDisputeFormState extends ConsumerState<_OpenDisputeForm> {
  DisputeReason? _reason;
  final _description = TextEditingController();
  String? _descriptionError;

  /// Evidence attached before the dispute exists. Files are already in private
  /// storage; if the user abandons the form we delete them again.
  final List<EvidenceDraft> _evidence = [];

  bool _busy = false;
  bool _submitted = false;

  @override
  void dispose() {
    _description.dispose();
    // Abandoned drafts must not leave 25MB videos on the user's phone forever.
    if (!_submitted) {
      final storage = ref.read(evidenceStorageProvider);
      for (final draft in _evidence) {
        final file = draft.file;
        if (file != null) storage.delete(file);
      }
    }
    super.dispose();
  }

  Future<void> _attach() async {
    final drafts =
        await EvidencePicker.show(context, ref, dealId: widget.deal.id);
    if (drafts.isEmpty || !mounted) return;
    setState(() => _evidence.addAll(drafts));
  }

  Future<void> _remove(EvidenceDraft draft) async {
    final file = draft.file;
    if (file != null) await ref.read(evidenceStorageProvider).delete(file);
    if (mounted) setState(() => _evidence.remove(draft));
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null) {
      SdSnack.error(context, 'Choose what went wrong.');
      return;
    }

    final desc = _description.text.trim();
    if (desc.length < 30) {
      setState(
        () => _descriptionError =
            'Explain what happened in at least 30 characters. An agent decides '
            'where the money goes based on this.',
      );
      return;
    }

    final ok = await SdConfirmSheet.show(
      context,
      title: 'Open a dispute?',
      message:
          'The funds freeze immediately. Neither you nor '
          '${widget.deal.counterparty.displayName} can move them until our '
          'team rules on the evidence.',
      confirmLabel: 'Open dispute',
      icon: Icons.gavel_rounded,
      variant: SdButtonVariant.danger,
      details: [
        ('Deal', widget.deal.reference),
        ('Amount frozen', widget.deal.amountInEscrow.formatTidy()),
        ('Reason', reason.label),
        ('Evidence', '${_evidence.length} attached'),
      ],
      warning:
          'Opening a dispute in bad faith counts against your Trust Score.',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = ref.read(escrowRepositoryProvider);
      await repo.openDispute(
        widget.deal.id,
        DisputeDraft(reason: reason, description: desc),
      );

      // Evidence is attached after the dispute exists, so each upload lands in
      // the timeline as its own auditable event rather than vanishing into the
      // dispute's creation.
      for (final draft in _evidence) {
        await repo.addEvidence(widget.deal.id, draft);
      }

      _submitted = true;
      if (!mounted) return;
      SdSnack.info(context, 'Dispute opened. The funds are frozen.');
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

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding:
                const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
            children: [
              SdBanner.warning(
                context,
                'Your money stays frozen while we review. Most problems are '
                'solved faster by messaging the other party first.',
                title: 'Before you open a dispute',
              ),
              Gap.h24,
              Text(
                'What went wrong?',
                style: SdType.headlineSmall.copyWith(color: c.textPrimary),
              ),
              Gap.h16,
              for (final reason in DisputeReason.values) ...[
                SdSelectCard(
                  title: reason.label,
                  subtitle: reason.hint,
                  selected: _reason == reason,
                  onTap: () => setState(() => _reason = reason),
                ),
                Gap.h8,
              ],
              Gap.h24,
              SdTextField(
                label: 'Tell us exactly what happened',
                hint: 'Dates, what was promised, what arrived, what you have '
                    'already tried…',
                controller: _description,
                errorText: _descriptionError,
                maxLines: 6,
                maxLength: 1500,
                onChanged: (_) {
                  if (_descriptionError != null) {
                    setState(() => _descriptionError = null);
                  }
                },
              ),
              Gap.h24,
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'EVIDENCE (${_evidence.length})',
                      style: SdType.labelSmall.copyWith(color: c.textTertiary),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : _attach,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Attach'),
                  ),
                ],
              ),
              Gap.h8,
              if (_evidence.isEmpty)
                _EmptyEvidence(onTap: _attach)
              else
                for (final draft in _evidence) ...[
                  SdEvidenceTile(
                    evidence: _previewOf(draft),
                    onRemove: () => _remove(draft),
                  ),
                  Gap.h8,
                ],
              Gap.h24,
              SdCard(
                child: Row(
                  children: [
                    Icon(Icons.lock_rounded, size: 18, color: c.escrowHeld),
                    Gap.w12,
                    Expanded(
                      child: Text(
                        '${deal.amountInEscrow.formatTidy()} will stay frozen '
                        'until this is resolved.',
                        style: SdType.bodySmall.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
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
              padding:
                  const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.sm),
              child: SdButton(
                label: 'Open dispute',
                variant: SdButtonVariant.danger,
                icon: Icons.gavel_rounded,
                isLoading: _busy,
                onPressed: _submit,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The tile renders [Evidence], but nothing has been submitted yet. Wrap the
  /// draft in a throwaway so the pending attachment looks exactly like the
  /// submitted one it is about to become.
  Evidence _previewOf(EvidenceDraft draft) => Evidence(
        id: 'draft',
        kind: draft.kind,
        label: draft.label,
        submittedBy: 'You',
        submittedByIsBuyer: widget.deal.currentUserIsBuyer,
        submittedAt: DateTime.now(),
        file: draft.file,
        note: draft.note,
        platform: draft.platform,
      );
}

class _EmptyEvidence extends StatelessWidget {
  const _EmptyEvidence({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Gap.xl),
        decoration: BoxDecoration(
          color: c.surfaceSunken,
          borderRadius: Radii.rMd,
          border: Border.all(color: c.border),
        ),
        child: Column(
          children: [
            Icon(Icons.upload_file_rounded, color: c.textTertiary, size: 28),
            Gap.h8,
            Text(
              'Photos, videos, receipts, tracking numbers',
              textAlign: TextAlign.center,
              style: SdType.bodySmall.copyWith(color: c.textTertiary),
            ),
            Gap.h4,
            Text(
              'Disputes with evidence resolve far faster.',
              textAlign: TextAlign.center,
              style: SdType.bodySmall.copyWith(
                color: c.textTertiary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
