import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';
import '../legal/legal_links.dart';

/// The front door: one photo, one promise, two buttons.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SdOverlay.onNavy,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const SdPhoto(
              SdImages.welcomeHero,
              alignment: Alignment(0, -0.4),
              scrim: true,
              scrimStrength: 0.92,
              topScrim: true,
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.xl,
                  Gap.lg,
                  Gap.xl,
                  Gap.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SdLogo(size: 28, inverse: true),
                    const Spacer(),
                    Text(
                      'Never get\nscammed again.',
                      style: SdType.displayLarge.copyWith(
                        color: Colors.white,
                        height: 1.05,
                      ),
                    ),
                    Gap.h12,
                    Text(
                      'We hold the money until both sides are happy.',
                      style: SdType.bodyLarge.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    Gap.h32,
                    SdButton(
                      label: 'Create an account',
                      variant: SdButtonVariant.onDark,
                      onPressed: () => context.push(SdRoute.signUp.path),
                    ),
                    Gap.h12,
                    SdButton(
                      label: 'Sign in',
                      variant: SdButtonVariant.outlineOnDark,
                      onPressed: () => context.push(SdRoute.signIn.path),
                    ),
                    Gap.h16,
                    SdLegalLinks(
                      leading: 'By continuing you agree to our ',
                      linkColor: Colors.white,
                      style: SdType.bodySmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.7),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
