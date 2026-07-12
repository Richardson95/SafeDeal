import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// The surface everything sits on.
///
/// A hairline border *and* a soft shadow. In light mode the shadow does the
/// lifting; in dark mode shadows are nearly invisible against a near-black
/// canvas, so the border is what separates the card from the page. Using only
/// one of the two makes a design that works in exactly one theme.
class SdCard extends StatelessWidget {
  const SdCard({
    required this.child,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.onTap,
    this.borderColor,
    this.elevated = false,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Overrides the hairline — e.g. an error-tinted border on a disputed deal.
  final Color? borderColor;

  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: elevated ? c.surfaceElevated : c.surface,
        borderRadius: Radii.rLg,
        border: Border.all(color: borderColor ?? c.border),
        boxShadow: elevated ? Shadows.md(c.shadowColor) : Shadows.sm(c.shadowColor),
      ),
      child: child,
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.rLg,
        splashColor: c.primaryEmphasis.withValues(alpha: 0.06),
        highlightColor: c.primaryEmphasis.withValues(alpha: 0.04),
        child: content,
      ),
    );
  }
}

/// A titled section with an optional trailing action.
class SdSection extends StatelessWidget {
  const SdSection({
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: SdType.titleLarge.copyWith(color: c.textPrimary),
                  ),
                  if (subtitle != null) ...[
                    Gap.h2,
                    Text(
                      subtitle!,
                      style: SdType.bodySmall.copyWith(color: c.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(actionLabel!),
              ),
          ],
        ),
        Gap.h12,
        child,
      ],
    );
  }
}

/// A soft, tinted callout. Used for reassurance ("Your money is protected")
/// and for warnings ("This seller is new").
class SdBanner extends StatelessWidget {
  const SdBanner({
    required this.message,
    required this.icon,
    required this.background,
    required this.foreground,
    this.borderColor,
    this.title,
    this.action,
    super.key,
  });

  /// The signature reassurance banner. Navy, calm, never shouty.
  factory SdBanner.escrow(BuildContext context, String message) {
    final c = context.colors;
    return SdBanner(
      message: message,
      icon: Icons.lock_rounded,
      background: c.escrowHeldSubtle,
      foreground: c.onEscrowHeldSubtle,
      borderColor: c.primaryBorder,
    );
  }

  factory SdBanner.warning(BuildContext context, String message,
      {String? title}) {
    final c = context.colors;
    return SdBanner(
      message: message,
      title: title,
      icon: Icons.warning_amber_rounded,
      background: c.warningSubtle,
      foreground: c.onWarningSubtle,
      borderColor: c.warningBorder,
    );
  }

  factory SdBanner.danger(BuildContext context, String message,
      {String? title}) {
    final c = context.colors;
    return SdBanner(
      message: message,
      title: title,
      icon: Icons.error_outline_rounded,
      background: c.errorSubtle,
      foreground: c.onErrorSubtle,
      borderColor: c.errorBorder,
    );
  }

  /// Purple. Only for AI/fraud-detection insights, per the brand rule that
  /// purple signals machine intelligence.
  factory SdBanner.ai(BuildContext context, String message, {String? title}) {
    final c = context.colors;
    return SdBanner(
      message: message,
      title: title,
      icon: Icons.auto_awesome_rounded,
      background: c.aiSubtle,
      foreground: c.onAiSubtle,
      borderColor: c.aiBorder,
    );
  }

  final String message;
  final String? title;
  final IconData icon;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: Radii.rMd,
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: Sizes.iconMd, color: foreground),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: SdType.titleSmall.copyWith(color: foreground),
                  ),
                  Gap.h4,
                ],
                Text(
                  message,
                  style: SdType.bodySmall.copyWith(
                    color: foreground,
                    height: 1.45,
                  ),
                ),
                if (action != null) ...[Gap.h8, action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
