import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import 'sd_button.dart';
import 'sd_photo.dart';

/// Transient messages.
///
/// Always routed through here so tone, haptics, and duration stay consistent.
/// A failure to release ₦4m should not look like "Copied to clipboard".
abstract final class SdSnack {
  static void _show(
    BuildContext context, {
    required String message,
    required IconData icon,
    required Color background,
    required Color foreground,
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    // Replace rather than queue. Stacked snackbars mean the user reads the
    // stale one and misses the current.
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        backgroundColor: background,
        action: action,
        content: Row(
          children: [
            Icon(icon, size: Sizes.iconMd, color: foreground),
            Gap.w12,
            Expanded(
              child: Text(
                message,
                style: SdType.bodyMedium.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void success(BuildContext context, String message) {
    HapticFeedback.lightImpact();
    final c = context.colors;
    _show(
      context,
      message: message,
      icon: Icons.check_circle_rounded,
      background: c.secondary,
      foreground: c.onSecondary,
    );
  }

  static void error(BuildContext context, String message) {
    // Heavier than success: an error should register in the hand as well as
    // the eye, because a user mid-transaction may be looking at their wallet.
    HapticFeedback.heavyImpact();
    final c = context.colors;
    _show(
      context,
      message: message,
      icon: Icons.error_rounded,
      background: c.error,
      foreground: c.onError,
      duration: const Duration(seconds: 6),
    );
  }

  static void info(BuildContext context, String message) {
    final c = context.colors;
    _show(
      context,
      message: message,
      icon: Icons.info_rounded,
      background: c.surfaceInverse,
      foreground: c.textInverse,
    );
  }
}

/// What a list shows when it has nothing to show.
///
/// Empty states are a first impression, not an edge case: a brand-new user's
/// very first screen of the product is empty by definition.
class SdEmptyState extends StatelessWidget {
  const SdEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.photo,
    super.key,
  });

  final IconData icon;

  /// A photo from [SdImages] shown in place of [icon].
  final String? photo;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (photo != null)
              SdPhoto(
                photo!,
                width: 200,
                height: 150,
                radius: Radii.rXl,
                alignment: const Alignment(0, -0.3),
              )
            else
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: c.primarySubtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 30, color: c.onPrimarySubtle),
              ),
            Gap.h20,
            Text(
              title,
              textAlign: TextAlign.center,
              style: SdType.titleLarge.copyWith(color: c.textPrimary),
            ),
            Gap.h8,
            Text(
              message,
              textAlign: TextAlign.center,
              style: SdType.bodyMedium.copyWith(color: c.textSecondary),
            ),
            if (actionLabel != null && onAction != null) ...[
              Gap.h24,
              SdButton(
                label: actionLabel!,
                onPressed: onAction,
                fullWidth: false,
                size: SdButtonSize.medium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shimmering placeholder used while deals load. Sized to the real card so the
/// layout never jumps when content arrives.
class SdSkeleton extends StatefulWidget {
  const SdSkeleton({
    this.height = 16,
    this.width = double.infinity,
    this.radius = Radii.xs,
    super.key,
  });

  final double height;
  final double width;
  final double radius;

  @override
  State<SdSkeleton> createState() => _SdSkeletonState();
}

class _SdSkeletonState extends State<SdSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return Container(
            height: widget.height,
            width: widget.width,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                // Sweep a highlight from left to right across the block.
                begin: Alignment(-1 - 2 * (1 - t), 0),
                end: Alignment(1 + 2 * t, 0),
                colors: [c.skeleton, c.skeletonShine, c.skeleton],
                stops: const [0.35, 0.5, 0.65],
              ),
            ),
          );
        },
      ),
    );
  }
}
