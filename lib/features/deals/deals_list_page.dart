import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/deal_status.dart';

/// Which side of the market the user wants to look at.
enum DealSide { all, buying, selling }

/// Coarse lifecycle buckets. Users think in "what needs me" and "what's done",
/// not in eleven enum cases.
enum DealFilter {
  needsAction('Needs you'),
  inEscrow('In escrow'),
  disputed('Disputed'),
  closed('Closed');

  const DealFilter(this.label);
  final String label;

  bool matches(Deal d) => switch (this) {
        needsAction => switch (d.status) {
            DealStatus.pendingAcceptance ||
            DealStatus.awaitingFunding ||
            DealStatus.delivered =>
              true,
            _ => false,
          },
        inEscrow => d.status == DealStatus.funded,
        disputed => d.status == DealStatus.disputed,
        closed => d.status.isTerminal,
      };
}

final _sideProvider = StateProvider<DealSide>((_) => DealSide.all);
final _filterProvider = StateProvider<DealFilter?>((_) => null);

class DealsListPage extends ConsumerWidget {
  const DealsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final side = ref.watch(_sideProvider);
    final filter = ref.watch(_filterProvider);
    final dealsAsync = ref.watch(dealsProvider);

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your deals'),
          actions: [
            IconButton(
              tooltip: 'Find a deal by reference',
              onPressed: () => context.push(SdRoute.searchDeal.path),
              icon: Icon(Icons.search_rounded, color: c.textSecondary),
            ),
            Gap.w4,
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.md),
                child: SdSegmented<DealSide>(
                  selected: side,
                  onChanged: (v) =>
                      ref.read(_sideProvider.notifier).state = v,
                  segments: const {
                    DealSide.all: 'All',
                    DealSide.buying: 'Buying',
                    DealSide.selling: 'Selling',
                  },
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                  children: [
                    for (final f in DealFilter.values) ...[
                      _FilterChip(
                        label: f.label,
                        selected: filter == f,
                        // Tapping the active chip clears it. A filter you can
                        // enter but not leave is a trap.
                        onTap: () => ref.read(_filterProvider.notifier).state =
                            filter == f ? null : f,
                      ),
                      Gap.w8,
                    ],
                  ],
                ),
              ),
              Gap.h12,
              Expanded(
                child: dealsAsync.when(
                  loading: () => const _LoadingList(),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.all(Gap.xl),
                    child: SdBanner.danger(
                      context,
                      'We could not load your deals. Pull down to try again.',
                    ),
                  ),
                  data: (all) {
                    final deals = all.where((d) {
                      final sideOk = switch (side) {
                        DealSide.all => true,
                        DealSide.buying => d.currentUserIsBuyer,
                        DealSide.selling => !d.currentUserIsBuyer,
                      };
                      return sideOk && (filter?.matches(d) ?? true);
                    }).toList();

                    if (deals.isEmpty) {
                      return _EmptyDeals(
                        filtered: filter != null || side != DealSide.all,
                        onClear: () {
                          ref.read(_filterProvider.notifier).state = null;
                          ref.read(_sideProvider.notifier).state = DealSide.all;
                        },
                      );
                    }

                    return RefreshIndicator(
                      color: c.primaryEmphasis,
                      onRefresh: () async => ref.invalidate(dealsProvider),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.xl,
                          0,
                          Gap.xl,
                          // Clear the docked FAB.
                          Gap.giant + Gap.xxl,
                        ),
                        itemCount: deals.length,
                        separatorBuilder: (_, _) => Gap.h12,
                        itemBuilder: (context, i) => SdDealCard(
                          deal: deals[i],
                          onTap: () => context.push(
                            SdRoute.dealDetail.forDeal(deals[i].id),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.symmetric(horizontal: Gap.md),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surface,
          borderRadius: Radii.rFull,
          border: Border.all(color: selected ? c.primary : c.border),
        ),
        child: Text(
          label,
          style: SdType.labelMedium.copyWith(
            color: selected ? c.onPrimary : c.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _EmptyDeals extends StatelessWidget {
  const _EmptyDeals({required this.filtered, required this.onClear});

  final bool filtered;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (filtered) {
      return SdEmptyState(
        icon: Icons.filter_alt_off_rounded,
        title: 'Nothing matches',
        message: 'No deals fit the filters you have applied.',
        actionLabel: 'Clear filters',
        onAction: onClear,
      );
    }

    return SdEmptyState(
      icon: Icons.handshake_rounded,
      title: 'No deals yet',
      message:
          'Create your first deal and we will hold the money until both sides '
          'are happy.',
      actionLabel: 'Create a deal',
      onAction: () => context.push(SdRoute.newDeal.path),
    );
  }
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
      itemCount: 4,
      separatorBuilder: (_, _) => Gap.h12,
      itemBuilder: (_, _) => const SdSkeleton(height: 148, radius: Radii.lg),
    );
  }
}
