import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/security/biometric_gate.dart';
import '../../core/security/session_manager.dart';
import '../../design_system/design_system.dart';

/// Shown over the whole app whenever the session is locked.
///
/// Rendered as an overlay rather than a route, deliberately. A route can be
/// popped, deep-linked past, or missed by a redirect; an overlay that owns the
/// top of the widget tree cannot. It also means the underlying navigation stack
/// survives the lock, so a user returning after 4 minutes lands back exactly
/// where they left off.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({required this.reason, super.key});

  final LockReason reason;

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _authenticating = false;
  String? _error;
  String _method = 'biometrics';

  @override
  void initState() {
    super.initState();
    _loadMethodLabel();
    // Prompt immediately. Making the user tap "Unlock" before the OS sheet
    // appears is a pointless extra step on every single app resume.
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _loadMethodLabel() async {
    final label = await ref.read(biometricGateProvider).methodLabel;
    if (mounted) setState(() => _method = label);
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    setState(() {
      _authenticating = true;
      _error = null;
    });

    final gate = ref.read(biometricGateProvider);

    // A device with no biometrics and no passcode cannot be gated. Refusing to
    // open would strand the user permanently; the keystore is only as strong as
    // the device credential anyway, so there is nothing left to protect here.
    if (!await gate.isAvailable) {
      if (mounted) ref.read(appLockProvider.notifier).unlock();
      return;
    }

    final result = await gate.authenticate(
      reason: 'Unlock SafeDeal to view your deals and balances',
    );

    if (!mounted) return;
    setState(() => _authenticating = false);

    switch (result) {
      case UnlockResult.success:
        ref.read(appLockProvider.notifier).unlock();
      case UnlockResult.cancelled:
        // Not an error. The user chose to stay locked.
        break;
      case UnlockResult.lockedOut:
        setState(
          () => _error =
              'Too many failed attempts. Unlock your phone, then try again.',
        );
      case UnlockResult.notEnrolled:
      case UnlockResult.unavailable:
        ref.read(appLockProvider.notifier).unlock();
      case UnlockResult.failed:
        setState(() => _error = 'We could not verify you. Try again.');
    }
  }

  Future<void> _signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    await ref.read(secureStoreProvider).wipeSession();
    if (mounted) ref.read(appLockProvider.notifier).unlock();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = ref.watch(currentUserProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SdOverlay.onNavy,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: c.heroGradient),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: Column(
                children: [
                  const Spacer(),
                  SdLogoMark(
                    size: 64,
                    shieldColor: Colors.white,
                    checkColor: c.primary,
                  ),
                  Gap.h32,
                  if (user != null) ...[
                    Text(
                      'Hello, ${user.fullName.split(' ').first}',
                      style: SdType.headlineMedium.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    Gap.h8,
                  ],
                  Text(
                    widget.reason.message,
                    textAlign: TextAlign.center,
                    style: SdType.bodyLarge.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                  if (_error != null) ...[
                    Gap.h24,
                    Container(
                      padding: const EdgeInsets.all(Gap.md),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: Radii.rMd,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Colors.white,
                            size: Sizes.iconMd,
                          ),
                          Gap.w12,
                          Expanded(
                            child: Text(
                              _error!,
                              style: SdType.bodySmall.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  SdButton(
                    label: 'Unlock with $_method',
                    icon: Icons.fingerprint_rounded,
                    isLoading: _authenticating,
                    onPressed: _unlock,
                    variant: SdButtonVariant.release,
                  ),
                  Gap.h12,
                  TextButton(
                    onPressed: _signOut,
                    child: Text(
                      'Sign out',
                      style: SdType.labelLarge.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
