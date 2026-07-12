import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import 'sd_button.dart';

/// The last thing between a user and an irreversible action.
///
/// Deliberately not an `AlertDialog`. A dialog is what apps use to ask whether
/// you'd like to rate them, so users have been trained to dismiss them without
/// reading. A sheet that names the amount, names the counterparty, and states
/// plainly that the action cannot be undone earns the half-second of attention
/// that releasing ₦1m deserves.
class SdConfirmSheet extends StatelessWidget {
  const SdConfirmSheet({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.icon,
    this.details = const [],
    this.warning,
    this.variant = SdButtonVariant.primary,
    super.key,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final IconData icon;

  /// Label/value pairs restated for the user. The amount goes here.
  final List<(String, String)> details;

  /// The consequence, in one sentence. Rendered in the destructive tone.
  final String? warning;

  final SdButtonVariant variant;

  /// Returns true only if the user explicitly confirmed.
  ///
  /// Dismissing by tapping the scrim or swiping down resolves to `null`, which
  /// this normalises to `false`. An accidental swipe must never release funds.
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required IconData icon,
    List<(String, String)> details = const [],
    String? warning,
    SdButtonVariant variant = SdButtonVariant.primary,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      builder: (_) => SdConfirmSheet(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        icon: icon,
        details: details,
        warning: warning,
        variant: variant,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final (tint, tintBg) = switch (variant) {
      SdButtonVariant.release => (c.secondaryEmphasis, c.secondarySubtle),
      SdButtonVariant.danger => (c.error, c.errorSubtle),
      _ => (c.primaryEmphasis, c.primarySubtle),
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: tintBg,
                borderRadius: Radii.rMd,
              ),
              child: Icon(icon, color: tint, size: Sizes.iconLg),
            ),
            Gap.h20,
            Text(
              title,
              style: SdType.headlineSmall.copyWith(color: c.textPrimary),
            ),
            Gap.h8,
            Text(
              message,
              style: SdType.bodyMedium.copyWith(
                color: c.textSecondary,
                height: 1.5,
              ),
            ),
            if (details.isNotEmpty) ...[
              Gap.h20,
              Container(
                padding: const EdgeInsets.all(Gap.lg),
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  borderRadius: Radii.rMd,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < details.length; i++) ...[
                      if (i > 0) Gap.h12,
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            details[i].$1,
                            style: SdType.bodySmall.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              details[i].$2,
                              textAlign: TextAlign.right,
                              style: SdType.titleSmall.copyWith(
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (warning != null) ...[
              Gap.h16,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: c.warning),
                  Gap.w8,
                  Expanded(
                    child: Text(
                      warning!,
                      style: SdType.bodySmall.copyWith(
                        color: c.onWarningSubtle,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            Gap.h24,
            SdButton(
              label: confirmLabel,
              variant: variant,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            Gap.h8,
            SdButton(
              label: 'Cancel',
              variant: SdButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}
