import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/app_notification.dart';

extension _KindVisuals on NotificationKind {
  IconData get icon => switch (this) {
        NotificationKind.security => Icons.shield_rounded,
        NotificationKind.money => Icons.account_balance_wallet_rounded,
        NotificationKind.dispute => Icons.gavel_rounded,
        NotificationKind.deal => Icons.handshake_rounded,
        NotificationKind.announcement => Icons.campaign_rounded,
      };

  /// Security and disputes are red-adjacent on purpose. A user must be able to
  /// pick the one notification that matters out of a list of twenty.
  (Color, Color) tones(SdColors c) => switch (this) {
        NotificationKind.security => (c.error, c.errorSubtle),
        NotificationKind.money => (c.secondaryEmphasis, c.secondarySubtle),
        NotificationKind.dispute => (c.onWarningSubtle, c.warningSubtle),
        NotificationKind.deal => (c.primaryEmphasis, c.primarySubtle),
        NotificationKind.announcement => (c.aiEmphasis, c.aiSubtle),
      };
}

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final async = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Notifications'),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: () =>
                  ref.read(notificationRepositoryProvider).markAllRead(),
              child: const Text('Mark all read'),
            ),
          Gap.w4,
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(Gap.xl),
          child: SdBanner.danger(context, 'We could not load notifications.'),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const SdEmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Nothing new',
              message: 'Updates about your deals and money will appear here.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.xxxl),
            itemCount: items.length,
            separatorBuilder: (_, _) => Gap.h8,
            itemBuilder: (context, i) => _NotificationCard(
              notification: items[i],
              onTap: () async {
                final n = items[i];
                await ref
                    .read(notificationRepositoryProvider)
                    .markRead(n.id);
                if (!context.mounted) return;
                if (n.dealId != null) {
                  context.push(SdRoute.dealDetail.forDeal(n.dealId!));
                }
              },
            ),
          );
        },
      ),
      backgroundColor: c.background,
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = notification;
    final (tone, toneBg) = n.kind.tones(c);

    return SdCard(
      onTap: onTap,
      // Unread items get a tinted border, not a bold font. Bolding half a list
      // makes the whole list harder to scan.
      borderColor: n.read ? null : c.primaryBorder,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: toneBg, borderRadius: Radii.rXs),
            child: Icon(n.kind.icon, size: 18, color: tone),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        n.title,
                        style: SdType.titleSmall.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    if (!n.read) ...[
                      Gap.w8,
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: c.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                Gap.h4,
                Text(
                  n.body,
                  style: SdType.bodySmall.copyWith(
                    color: c.textSecondary,
                    height: 1.45,
                  ),
                ),
                Gap.h8,
                Row(
                  children: [
                    Text(
                      Fmt.relative(n.createdAt),
                      style: SdType.bodySmall.copyWith(
                        fontSize: 11,
                        color: c.textTertiary,
                      ),
                    ),
                    if (n.dealReference != null) ...[
                      Text(
                        '  •  ',
                        style: SdType.bodySmall.copyWith(
                          fontSize: 11,
                          color: c.textTertiary,
                        ),
                      ),
                      Text(
                        n.dealReference!,
                        style: SdType.bodySmall.copyWith(
                          fontSize: 11,
                          color: c.primaryEmphasis,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
