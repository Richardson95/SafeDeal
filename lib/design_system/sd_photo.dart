import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// Every photo the app ships. Credits are in `docs/PHOTO_CREDITS.md`.
abstract final class SdImages {
  static const welcomeHero = 'assets/images/welcome_hero.jpg';
  static const onboardingPay = 'assets/images/onboarding_pay.jpg';
  static const onboardingVendor = 'assets/images/onboarding_vendor.jpg';
  static const onboardingDelivered = 'assets/images/onboarding_delivered.jpg';
  static const vendorBoxes = 'assets/images/vendor_boxes.jpg';
  static const deliveryHandover = 'assets/images/delivery_handover.jpg';
  static const verifyPortrait = 'assets/images/verify_portrait.jpg';

  static const all = [
    welcomeHero,
    onboardingPay,
    onboardingVendor,
    onboardingDelivered,
    vendorBoxes,
    deliveryHandover,
    verifyPortrait,
  ];

  /// Decode the first screens' photos during the splash, so they appear with
  /// the page instead of popping in a frame later.
  static Future<void> precache(BuildContext context) => Future.wait([
        for (final path in const [
          welcomeHero,
          onboardingPay,
          onboardingVendor,
          onboardingDelivered,
        ])
          precacheImage(AssetImage(path), context),
      ]);
}

/// A bundled photo, cropped to fill its box.
///
/// [scrim] darkens the bottom so white text placed over it stays readable on
/// any photo. [alignment] picks which part survives the crop, usually the face.
class SdPhoto extends StatelessWidget {
  const SdPhoto(
    this.asset, {
    this.radius = BorderRadius.zero,
    this.alignment = Alignment.center,
    this.scrim = false,
    this.scrimStrength = 0.75,
    this.topScrim = false,
    this.height,
    this.width,
    super.key,
  });

  final String asset;
  final BorderRadius radius;
  final Alignment alignment;
  final bool scrim;
  final double scrimStrength;

  /// Also darken the top edge, for a logo or status bar laid over the photo.
  final bool topScrim;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dpr = MediaQuery.devicePixelRatioOf(context);

    Widget image = Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      height: height,
      width: width,
      // Decode at display size, not the file's, to keep memory down.
      cacheWidth: width == null ? null : (width! * dpr).round(),
      // Decorative: the text around every photo says what it means.
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, wasSync) => wasSync
          ? child
          : AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: Motion.normal,
              curve: Motion.easeOut,
              child: child,
            ),
      errorBuilder: (_, _, _) => ColoredBox(color: c.surfaceSunken),
    );

    if (scrim || topScrim) {
      image = Stack(
        fit: StackFit.passthrough,
        children: [
          image,
          if (topScrim)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 180,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          if (scrim)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.35, 1],
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: scrimStrength),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }

    return ClipRRect(borderRadius: radius, child: image);
  }
}

/// A rounded photo card with a headline over it, for promos and prompts.
///
/// Tapping anywhere runs [onTap]. Keep [title] to a few words and [subtitle]
/// to one line: the photo does the talking.
class SdPhotoCard extends StatelessWidget {
  const SdPhotoCard({
    required this.asset,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onTap,
    this.height = 168,
    this.alignment = Alignment.center,
    super.key,
  });

  final String asset;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onTap;
  final double height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      button: onTap != null,
      label: [title, ?subtitle].join('. '),
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: Radii.rLg,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SdPhoto(
                  asset,
                  alignment: alignment,
                  scrim: true,
                  scrimStrength: 0.85,
                ),
                Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        title,
                        style: SdType.headlineSmall.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      if (subtitle != null) ...[
                        Gap.h4,
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: SdType.bodyMedium.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                      if (actionLabel != null) ...[
                        Gap.h12,
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Gap.md,
                            vertical: Gap.sm,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: Radii.rFull,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                actionLabel!,
                                style: SdType.labelMedium.copyWith(
                                  color: c.onAccent,
                                ),
                              ),
                              Gap.w4,
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: Sizes.iconSm,
                                color: c.onAccent,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
