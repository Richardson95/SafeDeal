import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';


/// The disputes waiting for a ruling, oldest first.
///
/// Oldest first is a policy, not an accident: whoever has been waiting longest
/// for their money gets seen next. Sorting by amount would quietly serve the
/// rich, and sorting by newest would let old claims rot.
class AdjudicationQueuePage extends ConsumerWidget {
  const AdjudicationQueuePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;

    // Belt and braces. The router already blocks non-agents; if that ever
    // regresses, this screen still refuses to render a queue.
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

    final queueAsync = ref.watch(adjudicationQueueProvider);
    final deals = ref.watch(dealsProvider).valueOrNull ?? const [];

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Dispute queue'),
        ),
        body: queueAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: SdBanner.danger(context, 'We could not load the queue.'),
          ),
          data: (queue) {
            if (queue.isEmpty) {
              return const SdEmptyState(
                icon: Icons.task_alt_rounded,
                title: 'Nothing to review',
                message: 'Every open dispute has been ruled on.',
              );
            }

            return ListView.separated(
              padding:
                  const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.xxxl),
              itemCount: queue.length,
              separatorBuilder: (_, _) => Gap.h12,
              itemBuilder: (context, i) {
                final dispute = queue[i];
                final deal =
                    deals.where((d) => d.id == dispute.dealId).firstOrNull;

                return SdCard(
                  onTap: () => context.push(
                    SdRoute.adjudicate.forDeal(dispute.dealId),
                  ),
                  borderColor: dispute.isOneSided ? c.warningBorder : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              deal?.title ?? 'Deal ${dispute.dealId}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SdType.titleMedium
                                  .copyWith(color: c.textPrimary),
                            ),
                          ),
                          Gap.w8,
                          _AgeChip(openedAt: dispute.openedAt),
                        ],
                      ),
                      Gap.h4,
                      Text(
                        '${deal?.reference ?? ''}  •  ${dispute.reason.label}',
                        style:
                            SdType.bodySmall.copyWith(color: c.textTertiary),
                      ),
                      Gap.h12,
                      Row(
                        children: [
                          if (deal != null) ...[
                            Icon(
                              Icons.ac_unit_rounded,
                              size: 14,
                              color: c.escrowHeld,
                            ),
                            Gap.w4,
                            Text(
                              '${deal.amountInEscrow.formatTidy()} frozen',
                              style: SdType.labelSmall
                                  .copyWith(color: c.onEscrowHeldSubtle),
                            ),
                            Gap.w12,
                          ],
                          Icon(
                            Icons.attach_file_rounded,
                            size: 14,
                            color: c.textTertiary,
                          ),
                          Gap.w4,
                          Text(
                            '${dispute.evidence.length}',
                            style: SdType.labelSmall
                                .copyWith(color: c.textTertiary),
                          ),
                          const Spacer(),
                          if (dispute.isOneSided)
                            // A dispute only one party has spoken to is one an
                            // agent should be slower to rule on.
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Gap.sm,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.warningSubtle,
                                borderRadius: Radii.rFull,
                              ),
                              child: Text(
                                'ONE SIDE ONLY',
                                style: SdType.labelSmall
                                    .copyWith(color: c.onWarningSubtle),
                              ),
                            )
                          else
                            SdStatusPill(deal!.status, compact: true),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// How long this claimant has been waiting. Turns amber, then red.
class _AgeChip extends StatelessWidget {
  const _AgeChip({required this.openedAt});

  final DateTime openedAt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final days = DateTime.now().difference(openedAt).inDays;

    final (fg, bg) = switch (days) {
      < 3 => (c.textSecondary, c.surfaceSunken),
      < 7 => (c.onWarningSubtle, c.warningSubtle),
      _ => (c.onErrorSubtle, c.errorSubtle),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: Radii.rFull),
      child: Text(
        days == 0 ? 'TODAY' : '${days}D OLD',
        style: SdType.labelSmall.copyWith(color: fg),
      ),
    );
  }
}
