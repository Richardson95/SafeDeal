import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../shell/app_shell.dart';

/// The home screen.
///
/// Ordered by what a returning user came to check: is my money safe, what needs
/// me, then everything else. The marketplace is nowhere to be seen — per the
/// brand brief, this must read as a financial platform, not a shop.
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  /// Balances start hidden is tempting, but a balance you must tap to read is
  /// one people stop checking. Default visible; the toggle is one tap.
  bool _obscured = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = ref.watch(currentUserProvider);
    final dealsAsync = ref.watch(dealsProvider);
    final escrow = ref.watch(escrowBalanceProvider);
    final active = ref.watch(activeDealsProvider);
    final escrowed = ref.watch(escrowedDealsProvider);

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return SecureScreen(
      child: Scaffold(
        body: SafeArea(
          child: RefreshIndicator(
            color: c.primaryEmphasis,
            onRefresh: () async => ref.invalidate(dealsProvider),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.xl,
                      Gap.md,
                      Gap.md,
                      Gap.lg,
                    ),
                    child: Row(
                      children: [
                        SdAvatar(
                          initials: user.initials,
                          level: user.verification,
                        ),
                        Gap.w12,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _greeting(),
                                style: SdType.bodySmall.copyWith(
                                  color: c.textTertiary,
                                ),
                              ),
                              Text(
                                user.fullName.split(' ').first,
                                style: SdType.titleLarge.copyWith(
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Toggle theme',
                          onPressed: () =>
                              ref.read(themeModeProvider.notifier).toggle(),
                          icon: Icon(
                            context.isDarkMode
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            color: c.textSecondary,
                          ),
                        ),
                        const SdNotificationBell(),
                      ],
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                  sliver: SliverToBoxAdapter(
                    child: SdBalanceCard(
                      escrowBalance: escrow,
                      dealsHoldingFunds: escrowed.length,
                      activeDeals: active.length,
                      obscured: _obscured,
                      onToggleObscured: () =>
                          setState(() => _obscured = !_obscured),
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        _QuickAction(
                          icon: Icons.add_rounded,
                          label: 'New deal',
                          primary: true,
                          onTap: () => context.push(SdRoute.newDeal.path),
                        ),
                        Gap.w12,
                        _QuickAction(
                          icon: Icons.search_rounded,
                          label: 'Find deal',
                          onTap: () => context.push(SdRoute.searchDeal.path),
                        ),
                        Gap.w12,
                        _QuickAction(
                          icon: Icons.verified_user_outlined,
                          label: 'Verify',
                          onTap: () => context.push(SdRoute.verification.path),
                        ),
                      ],
                    ),
                  ),
                ),

                if (user.verification.next != null)
                  SliverPadding(
                    padding:
                        const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, 0),
                    sliver: SliverToBoxAdapter(
                      child: GestureDetector(
                        onTap: () => context.push(SdRoute.verification.path),
                        child: SdBanner.escrow(
                          context,
                          // limitDescription already reads "Up to ₦2M per
                          // deal"; do not prefix it, and do not lowercase it —
                          // that turns the compact "₦2M" into "₦2m".
                          user.verification.canSell
                              ? '${user.verification.limitDescription}. Upgrade '
                                    'to ${user.verification.next!.title} to raise '
                                    'your limit.'
                              : '${user.verification.limitDescription}. Verify '
                                    'with your BVN to sell, or to buy more.',
                        ),
                      ),
                    ),
                  ),

                SliverPadding(
                  padding:
                      const EdgeInsets.fromLTRB(Gap.xl, Gap.xxxl, Gap.xl, 0),
                  sliver: SliverToBoxAdapter(
                    child: SdSection(
                      title: 'Your deals',
                      subtitle: active.isEmpty
                          ? null
                          : '${active.length} need your attention',
                      actionLabel: 'See all',
                      onAction: () => context.go(SdRoute.deals.path),
                      child: const SizedBox.shrink(),
                    ),
                  ),
                ),

                dealsAsync.when(
                  loading: () => const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, 0),
                      child: Column(
                        children: [
                          SdSkeleton(height: 148, radius: Radii.lg),
                          Gap.h12,
                          SdSkeleton(height: 148, radius: Radii.lg),
                        ],
                      ),
                    ),
                  ),
                  error: (e, _) => SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(Gap.xl),
                      child: SdBanner.danger(
                        context,
                        'We could not load your deals. Pull to try again.',
                      ),
                    ),
                  ),
                  data: (deals) {
                    if (deals.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.only(top: Gap.xxxl),
                          child: SdEmptyState(
                            icon: Icons.handshake_rounded,
                            title: 'No deals yet',
                            message:
                                'Create your first deal and we will hold the '
                                'money until both sides are happy.',
                            actionLabel: 'Create a deal',
                            onAction: () => context.push(SdRoute.newDeal.path),
                          ),
                        ),
                      );
                    }

                    // The dashboard is a summary, not the archive. Three deals,
                    // then "See all".
                    final preview = deals.take(3).toList();

                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.xl,
                        Gap.md,
                        Gap.xl,
                        Gap.giant + Gap.xxl,
                      ),
                      sliver: SliverList.separated(
                        itemCount: preview.length,
                        separatorBuilder: (_, _) => Gap.h12,
                        itemBuilder: (context, i) => SdDealCard(
                          deal: preview[i],
                          onTap: () => context.push(
                            SdRoute.dealDetail.forDeal(preview[i].id),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.rMd,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: Gap.lg),
          decoration: BoxDecoration(
            color: primary ? c.primary : c.surface,
            borderRadius: Radii.rMd,
            border: Border.all(color: primary ? c.primary : c.border),
            boxShadow: Shadows.sm(c.shadowColor),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: Sizes.iconLg,
                color: primary ? c.onPrimary : c.primaryEmphasis,
              ),
              Gap.h8,
              Text(
                label,
                style: SdType.labelMedium.copyWith(
                  color: primary ? c.onPrimary : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
