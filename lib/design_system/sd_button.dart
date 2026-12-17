import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

enum SdButtonVariant {
  /// Navy. The default action on any screen. Exactly one per view.
  primary,

  /// Emerald. Reserved for actions that *move money to someone*:
  /// "Release payment", "Confirm delivery". Green must mean money changed
  /// hands, never merely "submit" — otherwise the one moment that deserves a
  /// jolt of significance looks like every other tap.
  release,

  /// Bordered. Secondary actions of equal weight to primary.
  outline,

  /// Text only. Tertiary, low-commitment actions.
  ghost,

  /// Red. Destructive and irreversible: "Open dispute", "Cancel deal".
  danger,

  /// Gold. The main action over a photo or the navy hero, where navy would
  /// disappear into the dark.
  onDark,

  /// White outline. The second action over a photo or the navy hero.
  outlineOnDark,
}

enum SdButtonSize { small, medium, large }

/// SafeDeal's button.
///
/// Handles the states real apps forget: a loading state that cannot be
/// double-tapped, a disabled state that still meets contrast, haptics on press,
/// and a press animation that never lets the label reflow.
class SdButton extends StatefulWidget {
  const SdButton({
    required this.label,
    required this.onPressed,
    this.variant = SdButtonVariant.primary,
    this.size = SdButtonSize.large,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.fullWidth = true,
    super.key,
  });

  const SdButton.release({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    Key? key,
  }) : this(
          label: label,
          onPressed: onPressed,
          variant: SdButtonVariant.release,
          icon: Icons.lock_open_rounded,
          isLoading: isLoading,
          key: key,
        );

  final String label;

  /// Null disables the button. There is no separate `enabled` flag — a button
  /// with nothing to do is disabled by construction.
  final VoidCallback? onPressed;

  final SdButtonVariant variant;
  final SdButtonSize size;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool fullWidth;

  @override
  State<SdButton> createState() => _SdButtonState();
}

class _SdButtonState extends State<SdButton> {
  bool _pressed = false;

  /// Loading counts as disabled. Without this, a slow network lets an anxious
  /// user tap "Release payment" three times — and in an escrow product a
  /// duplicated fund movement is the single worst bug we could ship.
  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  double get _height => switch (widget.size) {
        SdButtonSize.small => Sizes.buttonHeightSm,
        SdButtonSize.medium => Sizes.buttonHeightMd,
        SdButtonSize.large => Sizes.buttonHeightLg,
      };

  TextStyle get _labelStyle => switch (widget.size) {
        SdButtonSize.small => SdType.labelMedium,
        _ => SdType.labelLarge,
      };

  _Palette _palette(SdColors c) => switch (widget.variant) {
        SdButtonVariant.primary => _Palette(
            fill: c.primary,
            pressedFill: c.primaryPressed,
            foreground: c.onPrimary,
          ),
        SdButtonVariant.release => _Palette(
            fill: c.secondary,
            pressedFill: c.secondaryPressed,
            foreground: c.onSecondary,
          ),
        SdButtonVariant.outline => _Palette(
            fill: Colors.transparent,
            pressedFill: c.surfaceSunken,
            foreground: c.textPrimary,
            border: c.borderStrong,
          ),
        SdButtonVariant.ghost => _Palette(
            fill: Colors.transparent,
            pressedFill: c.surfaceSunken,
            foreground: c.primaryEmphasis,
          ),
        SdButtonVariant.danger => _Palette(
            fill: c.error,
            pressedFill: c.error,
            foreground: c.onError,
          ),
        SdButtonVariant.onDark => _Palette(
            fill: c.accent,
            pressedFill: c.accentEmphasis,
            foreground: c.onAccent,
          ),
        SdButtonVariant.outlineOnDark => _Palette(
            fill: Colors.white.withValues(alpha: 0.08),
            pressedFill: Colors.white.withValues(alpha: 0.18),
            foreground: Colors.white,
            border: Colors.white.withValues(alpha: 0.6),
          ),
      };

  void _onTap() {
    if (!_enabled) return;
    // A release of funds is consequential; the phone should acknowledge it.
    if (widget.variant == SdButtonVariant.release ||
        widget.variant == SdButtonVariant.danger) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = _palette(c);

    final fill = _pressed ? p.pressedFill : p.fill;
    final foreground = _enabled ? p.foreground : c.textDisabled;
    final background = _enabled
        ? fill
        : (p.fill == Colors.transparent ? Colors.transparent : c.surfaceSunken);

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTap: _onTap,
        child: AnimatedScale(
          // 2% — perceptible as a press, small enough that neighbouring pixels
          // don't visibly shift.
          scale: _pressed ? 0.98 : 1.0,
          duration: Motion.instant,
          curve: Motion.easeOut,
          child: AnimatedContainer(
            duration: Motion.fast,
            curve: Motion.easeOut,
            height: _height,
            width: widget.fullWidth ? double.infinity : null,
            padding: EdgeInsets.symmetric(
              horizontal: widget.fullWidth ? Gap.lg : Gap.xxl,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: Radii.rMd,
              border: p.border != null
                  ? Border.all(color: _enabled ? p.border! : c.border)
                  : null,
              boxShadow: _enabled &&
                      !_pressed &&
                      (widget.variant == SdButtonVariant.primary ||
                          widget.variant == SdButtonVariant.release)
                  ? Shadows.sm(c.shadowColor)
                  : null,
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: Motion.fast,
                child: widget.isLoading
                    ? SizedBox.square(
                        key: const ValueKey('loading'),
                        dimension: Sizes.iconMd,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor: AlwaysStoppedAnimation(p.foreground),
                        ),
                      )
                    : Row(
                        key: const ValueKey('label'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(widget.icon,
                                size: Sizes.iconMd, color: foreground),
                            Gap.w8,
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _labelStyle.copyWith(color: foreground),
                            ),
                          ),
                          if (widget.trailingIcon != null) ...[
                            Gap.w8,
                            Icon(widget.trailingIcon,
                                size: Sizes.iconMd, color: foreground),
                          ],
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

class _Palette {
  const _Palette({
    required this.fill,
    required this.pressedFill,
    required this.foreground,
    this.border,
  });

  final Color fill;
  final Color pressedFill;
  final Color foreground;
  final Color? border;
}
