import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../design_system/design_system.dart';

/// First frame. Navy, still, and brief.
///
/// Does two things while the mark settles: resolves the auth stream's first
/// value and reads the onboarding flag. Both must finish before we can route
/// without flashing the wrong screen at the user.
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final _markScale = Tween<double>(
    begin: 0.72,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Motion.emphasized));

  late final _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.15, 1, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _decideDestination();
  }

  Future<void> _decideDestination() async {
    // A deliberate floor on the splash. Not decoration: without it, a warm
    // start resolves in ~10ms and the brand mark strobes. The wait runs in
    // parallel with the real work, so it costs nothing on a cold start.
    final minimumDwell = Future<void>.delayed(
      const Duration(milliseconds: 1100),
    );

    final seenOnboarding = await ref.read(onboardingSeenProvider.future);
    if (!mounted) return;

    // Decode the welcome and onboarding photos while the mark animates.
    // Started after the first await: initState is too early to read the
    // screen's pixel ratio. Failure only means a photo fades in later.
    final photos = SdImages.precache(context).catchError((_) => <void>[]);

    // Force the auth stream to produce its first value before we route.
    final user = await ref.read(authStateProvider.future);

    await minimumDwell;
    await photos.timeout(const Duration(seconds: 1), onTimeout: () => []);
    if (!mounted) return;

    final destination = switch ((user != null, seenOnboarding)) {
      (true, _) => SdRoute.home,
      (false, true) => SdRoute.welcome,
      (false, false) => SdRoute.onboarding,
    };

    context.go(destination.path);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SdOverlay.onNavy,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: c.heroGradient),
          child: Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _markScale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SdLogoMark(
                      size: 88,
                      shieldColor: Colors.white,
                      checkColor: c.primary,
                    ),
                    Gap.h24,
                    Text(
                      'SafeDeal',
                      style: SdType.displayMedium.copyWith(color: Colors.white),
                    ),
                    Gap.h8,
                    Text(
                      'Trade with strangers, safely.',
                      style: SdType.bodyMedium.copyWith(
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
