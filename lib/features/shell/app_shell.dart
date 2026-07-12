import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';

/// The persistent frame around the four main tabs.
///
/// The centre "New deal" button is not a tab — it opens a full-screen task
/// above the shell. Escrow's primary verb deserves a permanent, unmissable
/// affordance, and burying it in a menu is how a marketplace ends up with a
/// beautiful dashboard nobody transacts from.
class AppShell extends ConsumerWidget {
  const AppShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  static const _destinations = [
    (icon: Icons.home_outlined, active: Icons.home_rounded, label: 'Home'),
    (
      icon: Icons.receipt_long_outlined,
      active: Icons.receipt_long_rounded,
      label: 'Deals',
    ),
    (
      icon: Icons.account_balance_wallet_outlined,
      active: Icons.account_balance_wallet_rounded,
      label: 'Wallet',
    ),
    (
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    shell.goBranch(
      index,
      // Tapping the tab you're already on pops that branch to its root — the
      // platform convention on both iOS and Android.
      initialLocation: index == shell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;

    return Scaffold(
      body: shell,
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          HapticFeedback.mediumImpact();
          context.push(SdRoute.newDeal.path);
        },
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 2,
        shape: const RoundedRectangleBorder(borderRadius: Radii.rMd),
        tooltip: 'Create a new deal',
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _BottomBar(
        currentIndex: shell.currentIndex,
        onTap: _onTap,
      ),
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < AppShell._destinations.length; i++) ...[
                // A gap in the middle for the docked FAB to sit in.
                if (i == 2) const SizedBox(width: 72),
                Expanded(
                  child: _NavItem(
                    destination: AppShell._destinations[i],
                    selected: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final ({IconData icon, IconData active, String label}) destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = selected ? c.primaryEmphasis : c.textTertiary;

    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.rSm,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: Motion.fast,
              child: Icon(
                selected ? destination.active : destination.icon,
                key: ValueKey(selected),
                size: Sizes.iconLg,
                color: tone,
              ),
            ),
            Gap.h4,
            Text(
              destination.label,
              style: SdType.labelSmall.copyWith(
                fontSize: 10,
                letterSpacing: 0.2,
                color: tone,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The bell with an unread badge. Shared by Home and Deals.
class SdNotificationBell extends ConsumerWidget {
  const SdNotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.push(SdRoute.notifications.path),
          icon: Icon(Icons.notifications_none_rounded, color: c.textSecondary),
        ),
        if (unread > 0)
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              constraints: const BoxConstraints(minWidth: 18),
              decoration: BoxDecoration(
                color: c.error,
                borderRadius: Radii.rFull,
                // A ring in the surface colour so the badge reads as sitting
                // *on* the bell rather than behind it.
                border: Border.all(color: c.background, width: 1.5),
              ),
              child: Text(
                unread > 9 ? '9+' : '$unread',
                textAlign: TextAlign.center,
                style: SdType.labelSmall.copyWith(
                  color: c.onError,
                  fontSize: 9.5,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
