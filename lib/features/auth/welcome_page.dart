import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';
import '../legal/legal_links.dart';

/// The front door.
///
/// Leads with the guarantee, not with the sign-up form. A first-time visitor
/// arrived here because someone on WhatsApp asked them to pay a stranger; the
/// job of this screen is to make that feel survivable.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Navy fills the top of this screen, so the clock and battery must be
      // white. There is no AppBar here to carry the theme's overlay style.
      value: SdOverlay.navyHeader,
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(gradient: c.heroGradient),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Spacer(),
                        SdLogoMark(
                          size: 56,
                          shieldColor: Colors.white,
                          checkColor: c.primary,
                        ),
                        Gap.h32,
                        Text(
                          'Never get\nscammed again.',
                          style: SdType.displayLarge.copyWith(
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                        Gap.h16,
                        Text(
                          'SafeDeal holds the money until both sides are happy. '
                          'Buy and sell with strangers, without the risk.',
                          style: SdType.bodyLarge.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                            height: 1.55,
                          ),
                        ),
                        Gap.h32,
                        const Row(
                          children: [
                            _Proof(
                              icon: Icons.shield_rounded,
                              label: 'Funds\nprotected',
                            ),
                            _Proof(
                              icon: Icons.verified_user_rounded,
                              label: 'Identity\nverified',
                            ),
                            _Proof(
                              icon: Icons.gavel_rounded,
                              label: 'Disputes\nresolved',
                            ),
                          ],
                        ),
                        Gap.h24,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              color: c.background,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.xl,
                    Gap.xxl,
                    Gap.xl,
                    Gap.lg,
                  ),
                  child: Column(
                    children: [
                      SdButton(
                        label: 'Create a free account',
                        onPressed: () => context.push(SdRoute.signUp.path),
                      ),
                      Gap.h12,
                      SdButton(
                        label: 'I already have an account',
                        variant: SdButtonVariant.outline,
                        onPressed: () => context.push(SdRoute.signIn.path),
                      ),
                      Gap.h16,
                      const SdLegalLinks(
                        leading: 'By continuing you agree to our ',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Proof extends StatelessWidget {
  const _Proof({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: Sizes.iconMd, color: Colors.white70),
          Gap.h8,
          Text(
            label,
            style: SdType.bodySmall.copyWith(
              color: Colors.white.withValues(alpha: 0.72),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
