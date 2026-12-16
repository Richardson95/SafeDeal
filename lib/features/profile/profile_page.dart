import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/deal_status.dart';

/// The user's own reputation, laid open.
///
/// The trust score is shown with its full breakdown, not as a bare number.
/// A score that cannot be interrogated is a score that will be argued with.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final user = ref.watch(currentUserProvider);
    final deals = ref.watch(dealsProvider).valueOrNull ?? const [];
    final payout = ref.watch(defaultPayoutAccountProvider);

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final completed =
        deals.where((d) => d.status == DealStatus.completed).length;
    final active = deals.where((d) => d.status.isActionable).length;

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Profile'),
          actions: [
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.push(SdRoute.settings.path),
              icon: Icon(Icons.settings_outlined, color: c.textSecondary),
            ),
            Gap.w4,
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            Gap.xl,
            0,
            Gap.xl,
            Gap.giant + Gap.xxl,
          ),
          children: [
            Center(
              child: Column(
                children: [
                  SdAvatar(
                    initials: user.initials,
                    size: Sizes.avatarLg,
                    level: user.verification,
                  ),
                  Gap.h12,
                  Text(
                    user.displayName,
                    style: SdType.headlineSmall.copyWith(color: c.textPrimary),
                  ),
                  Gap.h4,
                  Text(
                    'Member since ${Fmt.dayLabel(user.joinedAt)}',
                    style: SdType.bodySmall.copyWith(color: c.textTertiary),
                  ),
                  Gap.h12,
                  SdTrustBadge(user.verification),
                ],
              ),
            ),
            Gap.h32,
            SdCard(
              child: Column(
                children: [
                  SdTrustRing(score: user.trustScore, size: 112),
                  Gap.h16,
                  Text(
                    user.trustScore.band.label,
                    style: SdType.titleLarge.copyWith(color: c.textPrimary),
                  ),
                  Gap.h4,
                  Text(
                    user.trustScore.band.summary,
                    textAlign: TextAlign.center,
                    style: SdType.bodySmall.copyWith(color: c.textSecondary),
                  ),
                  Gap.h24,
                  Divider(color: c.border, height: 1),
                  Gap.h20,
                  SdTrustBreakdown(user.trustScore),
                ],
              ),
            ),
            Gap.h16,
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    label: 'Completed',
                    value: '$completed',
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: _Stat(
                    label: 'Active',
                    value: '$active',
                    icon: Icons.pending_actions_rounded,
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: _Stat(
                    label: 'Disputes',
                    value: '${user.trustScore.disputesLost + user.trustScore.disputesWon}',
                    icon: Icons.gavel_rounded,
                  ),
                ),
              ],
            ),
            Gap.h24,
            if (user.verification.next != null)
              SdCard(
                borderColor: c.accentBorder,
                child: Row(
                  children: [
                    Icon(
                      Icons.workspace_premium_rounded,
                      color: c.accent,
                      size: Sizes.iconLg,
                    ),
                    Gap.w12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reach ${user.verification.next!.title}',
                            style: SdType.titleSmall.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          Gap.h2,
                          Text(
                            user.verification.next!.requirement,
                            style: SdType.bodySmall.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Gap.w8,
                    SdButton(
                      label: 'Verify',
                      size: SdButtonSize.small,
                      fullWidth: false,
                      onPressed: () => context.push(SdRoute.verification.path),
                    ),
                  ],
                ),
              ),
            // Agents reach the console from their own profile. It is not a tab:
            // adjudication is a job, not a thing members do, and it must never
            // sit one mis-tap away from a buyer's deal list.
            if (ref.watch(canAdjudicateProvider)) ...[
              Gap.h24,
              SdTileGroup(
                header: 'SafeDeal staff',
                children: [
                  SdTile(
                    title: 'Dispute queue',
                    subtitle: 'Review evidence and rule on open disputes',
                    icon: Icons.gavel_rounded,
                    value: '${ref.watch(adjudicationQueueProvider).valueOrNull?.length ?? 0}',
                    onTap: () => context.push(SdRoute.disputeQueue.path),
                  ),
                ],
              ),
            ],

            Gap.h24,
            SdTileGroup(
              header: 'Account',
              children: [
                SdTile(
                  title: 'Email',
                  icon: Icons.alternate_email_rounded,
                  value: user.maskedEmail,
                  onTap: () => _copy(context, user.email, 'Email'),
                ),
                SdTile(
                  title: 'Phone',
                  icon: Icons.phone_rounded,
                  value: user.maskedPhone,
                  onTap: () => _copy(context, user.phone, 'Phone number'),
                ),
                SdTile(
                  title: 'Verification',
                  icon: Icons.verified_user_outlined,
                  value: user.verification.title,
                  onTap: () => context.push(SdRoute.verification.path),
                ),
                SdTile(
                  title: 'Payout account',
                  icon: Icons.account_balance_rounded,
                  value: payout != null
                      ? '${payout.bankName} ${payout.masked}'
                      : user.verification.canSell
                      ? 'Not added'
                      : 'For sellers',
                  onTap: () => context.push(SdRoute.payoutAccounts.path),
                ),
                SdTile(
                  title: 'Transaction limit',
                  icon: Icons.speed_rounded,
                  value: user.verification.singleDealLimit?.formatCompact() ??
                      'No preset limit',
                ),
              ],
            ),
            Gap.h16,
            SdTileGroup(
              header: 'Support',
              children: [
                SdTile(
                  title: 'How escrow works',
                  icon: Icons.help_outline_rounded,
                  onTap: () => SdSnack.info(context, 'Help centre coming soon.'),
                ),
                SdTile(
                  title: 'Contact support',
                  icon: Icons.support_agent_rounded,
                  onTap: () => SdSnack.info(context, 'Support chat coming soon.'),
                ),
                SdTile(
                  title: 'Settings',
                  icon: Icons.settings_outlined,
                  onTap: () => context.push(SdRoute.settings.path),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static void _copy(BuildContext context, String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    SdSnack.info(context, '$label copied.');
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Gap.lg),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: Radii.rMd,
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: Sizes.iconMd, color: c.textTertiary),
          Gap.h8,
          Text(
            value,
            style: SdType.amountMedium.copyWith(color: c.textPrimary),
          ),
          Gap.h2,
          Text(
            label,
            style: SdType.bodySmall.copyWith(
              fontSize: 11,
              color: c.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
