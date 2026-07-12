import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/secure_store.dart';
import '../../design_system/design_system.dart';

class _Slide {
  const _Slide({
    required this.icon,
    required this.title,
    required this.body,
    required this.tint,
  });

  final IconData icon;
  final String title;
  final String body;

  /// Resolves against the current theme, so the illustration is correct in
  /// dark mode without a second set of assets.
  final Color Function(SdColors) tint;
}

/// The pitch, in three screens.
///
/// Written around the reader's fear rather than our feature list. Nobody wants
/// "escrow"; they want to not get scammed by a stranger on Instagram.
const _slides = <_Slide>[
  _Slide(
    icon: Icons.lock_rounded,
    title: 'Pay without\nthe fear',
    body:
        'Your money goes into a secure SafeDeal account — not to the seller. '
        'It stays there until you confirm you got exactly what you agreed on.',
    tint: _navy,
  ),
  _Slide(
    icon: Icons.verified_rounded,
    title: 'Know who\nyou\'re dealing with',
    body:
        'Every account carries a Trust Score built from real completed deals, '
        'verified identity, and dispute history. No more guessing.',
    tint: _emerald,
  ),
  _Slide(
    icon: Icons.gavel_rounded,
    title: 'If it goes wrong,\nyou\'re not alone',
    body:
        'Chats, photos, receipts and tracking numbers are all kept with the '
        'deal. If there\'s a dispute, our team reviews the evidence and '
        'decides where the money goes.',
    tint: _gold,
  ),
];

Color _navy(SdColors c) => c.primary;
Color _emerald(SdColors c) => c.trustVerified;
Color _gold(SdColors c) => c.accent;

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _pageController = PageController();
  int _index = 0;

  bool get _isLast => _index == _slides.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    // Persist before navigating. If the write fails the user sees onboarding
    // again — mildly annoying, and strictly better than a router that thinks
    // they've onboarded when the flag never landed.
    await ref
        .read(secureStoreProvider)
        .writeFlag(SecureKey.onboardingComplete, value: true);
    if (!mounted) return;
    context.go(SdRoute.welcome.path);
  }

  void _next() {
    if (_isLast) {
      _finish();
    } else {
      _pageController.nextPage(duration: Motion.normal, curve: Motion.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
              child: Row(
                children: [
                  const SdLogo(size: 26),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: Text(
                      'Skip',
                      style: SdType.labelLarge.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _slides.length,
                      (i) => AnimatedContainer(
                        duration: Motion.normal,
                        curve: Motion.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 6,
                        // The active dot elongates rather than merely
                        // recolouring — readable at a glance, and it hints at
                        // horizontal travel.
                        width: i == _index ? 24 : 6,
                        decoration: BoxDecoration(
                          color: i == _index ? c.primary : c.borderStrong,
                          borderRadius: Radii.rFull,
                        ),
                      ),
                    ),
                  ),
                  Gap.h24,
                  SdButton(
                    label: _isLast ? 'Get started' : 'Continue',
                    onPressed: _next,
                    trailingIcon:
                        _isLast ? null : Icons.arrow_forward_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = slide.tint(c);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Halo(tint: tint, icon: slide.icon),
          Gap.h48,
          Text(
            slide.title,
            style: SdType.displayMedium.copyWith(color: c.textPrimary),
          ),
          Gap.h16,
          Text(
            slide.body,
            style: SdType.bodyLarge.copyWith(
              color: c.textSecondary,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// Concentric rings around a tinted icon. Cheap to draw, reads as "protected",
/// and avoids the cartoon illustrations the brand explicitly rules out.
class _Halo extends StatelessWidget {
  const _Halo({required this.tint, required this.icon});

  final Color tint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      width: 168,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _ring(168, tint.withValues(alpha: 0.06)),
          _ring(128, tint.withValues(alpha: 0.10)),
          _ring(88, tint.withValues(alpha: 0.16)),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _ring(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
