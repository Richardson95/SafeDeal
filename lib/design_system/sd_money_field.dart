import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../domain/models/money.dart';

/// Groups digits as the user types: `1250000` -> `1,250,000`.
///
/// Formatting on every keystroke is worth the effort here. `4750000` and
/// `475000` are one glance apart; `4,750,000` and `475,000` are not. The user
/// is about to hand this figure to a stranger.
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return newValue.copyWith(text: '');

    // Cap at 12 digits (₦999bn). Beyond this the field is being fuzzed, and an
    // int overflow in Money would be a genuinely dangerous way to find out.
    final capped = digits.length > 12 ? digits.substring(0, 12) : digits;

    final buffer = StringBuffer();
    for (var i = 0; i < capped.length; i++) {
      if (i > 0 && (capped.length - i) % 3 == 0) buffer.write(',');
      buffer.write(capped[i]);
    }
    final text = buffer.toString();

    // Keep the caret pinned to the end. Preserving its logical position across
    // inserted separators is a well-known source of off-by-one jitter, and
    // amount fields are almost always typed left-to-right in one go.
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// The amount input. Whole naira only — kobo precision is meaningless when
/// negotiating a price, and a decimal point is one fat-thumb away from a
/// hundredfold error.
class SdMoneyField extends StatefulWidget {
  const SdMoneyField({
    required this.controller,
    required this.onChanged,
    this.label = 'Amount',
    this.helper,
    this.errorText,
    this.autofocus = false,
    this.maximum,
    super.key,
  });

  final TextEditingController controller;

  /// Emits null while the field is empty or unparseable.
  final ValueChanged<Money?> onChanged;

  final String label;
  final String? helper;
  final String? errorText;
  final bool autofocus;

  /// The user's verification ceiling. Shown inline, checked as they type.
  final Money? maximum;

  @override
  State<SdMoneyField> createState() => _SdMoneyFieldState();
}

class _SdMoneyFieldState extends State<SdMoneyField> {
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() => setState(() => _focused = _focusNode.hasFocus));
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _handleChanged(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return widget.onChanged(null);
    final major = int.tryParse(digits);
    widget.onChanged(major == null ? null : Money.fromMajor(major));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasError = widget.errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: SdType.titleSmall.copyWith(color: c.textPrimary),
        ),
        Gap.h8,
        AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: Radii.rMd,
            border: Border.all(
              color: hasError
                  ? c.error
                  : _focused
                      ? c.focusRing
                      : c.border,
              width: _focused || hasError ? 1.6 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '₦',
                style: SdType.amountLarge.copyWith(
                  color: hasError ? c.error : c.textSecondary,
                ),
              ),
              Gap.w8,
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  autofocus: widget.autofocus,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: false,
                    signed: false,
                  ),
                  inputFormatters: [_ThousandsFormatter()],
                  onChanged: _handleChanged,
                  style: SdType.amountLarge.copyWith(
                    color: hasError ? c.error : c.textPrimary,
                  ),
                  cursorColor: c.primaryEmphasis,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '0',
                    hintStyle: SdType.amountLarge.copyWith(
                      color: c.textTertiary,
                    ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: Gap.lg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError || widget.helper != null || widget.maximum != null) ...[
          Gap.h8,
          Row(
            children: [
              if (hasError) ...[
                Icon(Icons.error_outline_rounded, size: 14, color: c.error),
                Gap.w4,
              ],
              Expanded(
                child: Text(
                  widget.errorText ??
                      widget.helper ??
                      'Your limit is ${widget.maximum!.formatTidy()} per deal',
                  style: SdType.bodySmall.copyWith(
                    color: hasError ? c.error : c.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Quick-pick amount chips. Speeds up the common round figures without
/// preventing an exact one.
class SdAmountPresets extends StatelessWidget {
  const SdAmountPresets({required this.onPick, super.key});

  final ValueChanged<Money> onPick;

  static final _presets = [
    Money.fromMajor(10000),
    Money.fromMajor(50000),
    Money.fromMajor(100000),
    Money.fromMajor(500000),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: Gap.sm,
      children: [
        for (final amount in _presets)
          ActionChip(
            onPressed: () => onPick(amount),
            label: Text(amount.formatCompact()),
            labelStyle: SdType.labelMedium.copyWith(color: c.textPrimary),
            backgroundColor: c.surface,
            side: BorderSide(color: c.border),
            shape: const RoundedRectangleBorder(borderRadius: Radii.rFull),
          ),
      ],
    );
  }
}
