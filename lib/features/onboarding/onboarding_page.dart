import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/secure_store.dart';
import '../../design_system/design_system.dart';

class _Slide {
  const _Slide({
    required this.photo,
    required this.title,
    required this.body,
    this.focus = Alignment.center,
  });

  final String photo;
  final String title;
  final String body;

  /// Which part of the photo to keep when it is cropped to the screen.
  final Alignment focus;
}

const _slides = <_Slide>[
  _Slide(
    photo: SdImages.onboardingPay,
    title: 'Pay without\nthe fear',
    body: 'Your money waits with us until you get what you ordered.',
    focus: Alignment(0, -0.2),
  ),
  _Slide(
    photo: SdImages.onboardingVendor,
    title: 'Sell to anyone.\nGet paid, always.',
    body: 'Buyers pay upfront. You get paid the moment they confirm.',
    focus: Alignment(-0.45, 0),
  ),
  _Slide(
    photo: SdImages.onboardingDelivered,
    title: 'Check it first,\nthen release',
    body: 'Not what you ordered? Raise a dispute and we step in.',
    focus: Alignment(0, -0.3),
  ),
];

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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SdOverlay.onNavy,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
                child: Row(
                  children: [
                    const SdLogo(size: 26, inverse: true),
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      child: Text(
                        'Skip',
                        style: SdType.labelLarge.copyWith(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.xl,
                    0,
                    Gap.xl,
                    Gap.xl,
                  ),
                  child: Row(
                    children: [
                      Row(
                        children: List.generate(
                          _slides.length,
                          (i) => AnimatedContainer(
                            duration: Motion.normal,
                            curve: Motion.easeOut,
                            margin: const EdgeInsets.only(right: 6),
                            height: 6,
                            width: i == _index ? 24 : 6,
                            decoration: BoxDecoration(
                              color: i == _index
                                  ? c.accent
                                  : Colors.white.withValues(alpha: 0.4),
                              borderRadius: Radii.rFull,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 160,
                        child: SdButton(
                          label: _isLast ? 'Get started' : 'Next',
                          variant: SdButtonVariant.onDark,
                          onPressed: _next,
                          trailingIcon:
                              _isLast ? null : Icons.arrow_forward_rounded,
                        ),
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

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        SdPhoto(
          slide.photo,
          alignment: slide.focus,
          scrim: true,
          scrimStrength: 0.9,
          topScrim: true,
        ),
        SafeArea(
          child: Padding(
            // Clears the dots and button row pinned below.
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, 104),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slide.title,
                  style: SdType.displayMedium.copyWith(
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                Gap.h12,
                Text(
                  slide.body,
                  style: SdType.bodyLarge.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
