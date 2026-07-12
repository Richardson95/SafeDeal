import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/security/session_manager.dart';
import 'core/theme/app_theme.dart';
import 'features/lock/lock_screen.dart';

class SafeDealApp extends ConsumerWidget {
  const SafeDealApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'SafeDeal',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: SdTheme.light(),
      darkTheme: SdTheme.dark(),
      themeMode: themeMode,

      builder: (context, child) {
        // Order matters. Reading outward from `child`:
        //   1. the router's page
        //   2. the lock gate, which can cover it entirely
        //   3. the activity detector, which must see pointer events even when
        //      the lock screen is what's on top (tapping "Unlock" is activity)
        //   4. the text-scale clamp, outermost so it governs everything
        return _TextScaleClamp(
          child: SessionActivityDetector(
            child: _AppLockGate(child: child ?? const SizedBox.shrink()),
          ),
        );
      },
    );
  }
}

/// Covers the app when the session locks.
///
/// Only applies to a signed-in user: a locked *and* signed-out app would trap
/// a new user behind a biometric prompt for an account they don't have.
class _AppLockGate extends ConsumerWidget {
  const _AppLockGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(isSignedInProvider);
    final lock = ref.watch(appLockProvider);

    final showLock = signedIn && lock.isLocked;

    return Stack(
      children: [
        child,
        if (showLock)
          // The lock is not animated in. A fade would briefly show the balance
          // underneath it, which is exactly what it exists to prevent.
          Positioned.fill(
            child: LockScreen(reason: lock.reason ?? LockReason.manual),
          ),
      ],
    );
  }
}

/// Clamps the OS font-scale setting.
///
/// Users with large-text accessibility settings must be served — but an
/// unbounded 2.0x scale shatters the escrow stepper and truncates amounts,
/// and a truncated amount in a financial app is a genuine hazard. 1.3x is the
/// most the layouts absorb cleanly; beyond that we would need dedicated
/// large-text layouts, which is a real task rather than a clamp.
class _TextScaleClamp extends StatelessWidget {
  const _TextScaleClamp({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: media.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.3,
        ),
      ),
      child: child,
    );
  }
}
