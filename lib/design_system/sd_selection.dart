import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// A tappable card that behaves like a radio button.
///
/// Used wherever a choice carries consequences — payment channel, dispute
/// reason, who pays the fee. A native radio row is too small a target and gives
/// no room to explain the trade-off; here every option can carry its own
/// sentence of consequence.
class SdSelectCard extends StatelessWidget {
  const SdSelectCard({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.trailing,
    this.enabled = true,
    this.disabledReason,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool enabled;

  /// Shown instead of [subtitle] when disabled. Always explain the refusal —
  /// a greyed-out option with no reason is a dead end.
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final active = selected && enabled;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      enabled: enabled,
      button: true,
      child: GestureDetector(
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onTap();
              }
            : null,
        child: AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.easeOut,
          padding: const EdgeInsets.all(Gap.lg),
          decoration: BoxDecoration(
            color: active ? c.primarySubtle : c.surface,
            borderRadius: Radii.rMd,
            border: Border.all(
              color: active ? c.primary : c.border,
              width: active ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: Sizes.iconLg,
                  color: !enabled
                      ? c.textDisabled
                      : active
                          ? c.primaryEmphasis
                          : c.textSecondary,
                ),
                Gap.w12,
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SdType.titleMedium.copyWith(
                        color: enabled ? c.textPrimary : c.textDisabled,
                      ),
                    ),
                    if (subtitle != null || disabledReason != null) ...[
                      Gap.h2,
                      Text(
                        enabled ? subtitle! : (disabledReason ?? subtitle!),
                        style: SdType.bodySmall.copyWith(
                          color: enabled ? c.textSecondary : c.textDisabled,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[Gap.w8, trailing!],
              Gap.w12,
              _Radio(selected: active, enabled: enabled),
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected, required this.enabled});

  final bool selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: Motion.fast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? c.primary : Colors.transparent,
        border: Border.all(
          color: !enabled
              ? c.border
              : selected
                  ? c.primary
                  : c.borderStrong,
          width: 1.6,
        ),
      ),
      child: selected
          ? Icon(Icons.check_rounded, size: 14, color: c.onPrimary)
          : null,
    );
  }
}

/// A settings row: icon, label, optional value, chevron.
class SdTile extends StatelessWidget {
  const SdTile({
    required this.title,
    this.subtitle,
    this.icon,
    this.value,
    this.onTap,
    this.trailing,
    this.destructive = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Red text and icon. For sign out, delete account, open dispute.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = destructive ? c.error : c.textPrimary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.rSm,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.md,
            vertical: Gap.md,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: destructive ? c.errorSubtle : c.surfaceSunken,
                    borderRadius: Radii.rXs,
                  ),
                  child: Icon(
                    icon,
                    size: Sizes.iconMd,
                    color: destructive ? c.error : c.textSecondary,
                  ),
                ),
                Gap.w12,
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SdType.titleSmall.copyWith(color: tone),
                    ),
                    if (subtitle != null) ...[
                      Gap.h2,
                      Text(
                        subtitle!,
                        style: SdType.bodySmall.copyWith(
                          color: c.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (value != null) ...[
                Gap.w8,
                Text(
                  value!,
                  style: SdType.bodyMedium.copyWith(color: c.textSecondary),
                ),
              ],
              if (trailing != null)
                trailing!
              else if (onTap != null) ...[
                Gap.w4,
                Icon(
                  Icons.chevron_right_rounded,
                  size: Sizes.iconMd,
                  color: c.textTertiary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Groups tiles into a bordered card with hairline dividers between.
class SdTileGroup extends StatelessWidget {
  const SdTileGroup({required this.children, this.header, super.key});

  final List<Widget> children;
  final String? header;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (header != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: Gap.xs, bottom: Gap.sm),
            child: Text(
              header!.toUpperCase(),
              style: SdType.labelSmall.copyWith(color: c.textTertiary),
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: Radii.rMd,
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(vertical: Gap.xs),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i != children.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 60, right: Gap.md),
                    child: Divider(height: 1, color: c.border),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A sliding segmented control. Used for the deals filter (All / Buying /
/// Selling) and the dispute evidence sides.
class SdSegmented<T> extends StatelessWidget {
  const SdSegmented({
    required this.segments,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final keys = segments.keys.toList();
    final index = keys.indexOf(selected);

    return LayoutBuilder(
      builder: (context, constraints) {
        final segmentWidth =
            (constraints.maxWidth - Gap.xs * 2) / segments.length;

        return Container(
          height: 44,
          padding: const EdgeInsets.all(Gap.xs),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: Radii.rFull,
          ),
          child: Stack(
            children: [
              // The thumb slides rather than the labels recolouring instantly,
              // so the eye can follow which segment it landed on.
              AnimatedPositioned(
                duration: Motion.normal,
                curve: Motion.easeOut,
                left: index * segmentWidth,
                child: Container(
                  width: segmentWidth,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: Radii.rFull,
                    boxShadow: Shadows.sm(c.shadowColor),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final key in keys)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (key != selected) {
                            HapticFeedback.selectionClick();
                            onChanged(key);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: Motion.fast,
                            style: SdType.labelMedium.copyWith(
                              color: key == selected
                                  ? c.textPrimary
                                  : c.textSecondary,
                            ),
                            child: Text(segments[key]!),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Progress through a multi-step wizard: `Step 2 of 4` plus a filling bar.
class SdWizardProgress extends StatelessWidget {
  const SdWizardProgress({
    required this.step,
    required this.total,
    required this.label,
    super.key,
  });

  /// Zero-based.
  final int step;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: SdType.labelSmall.copyWith(color: c.primaryEmphasis),
            ),
            const Spacer(),
            Text(
              'Step ${step + 1} of $total',
              style: SdType.labelSmall.copyWith(color: c.textTertiary),
            ),
          ],
        ),
        Gap.h8,
        ClipRRect(
          borderRadius: Radii.rFull,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (step + 1) / total),
            duration: Motion.normal,
            curve: Motion.easeOut,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 4,
              backgroundColor: c.surfaceSunken,
              valueColor: AlwaysStoppedAnimation(c.primary),
            ),
          ),
        ),
      ],
    );
  }
}
