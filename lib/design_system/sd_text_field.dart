import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';

/// The standard text input.
///
/// The label sits *above* the field rather than floating inside it. Floating
/// labels save vertical space and cost legibility: once filled, the label
/// shrinks to 11px, and a user re-checking their bank details before sending
/// ₦4m should not have to squint at what field they're in.
class SdTextField extends StatefulWidget {
  const SdTextField({
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.prefixIcon,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.obscure = false,
    this.autofillHints,
    this.inputFormatters,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    super.key,
  });

  /// Email address, with the right keyboard and autofill contract.
  factory SdTextField.email({
    required TextEditingController controller,
    String? errorText,
    ValueChanged<String>? onChanged,
    TextInputAction textInputAction = TextInputAction.next,
  }) =>
      SdTextField(
        label: 'Email address',
        hint: 'you@example.com',
        controller: controller,
        errorText: errorText,
        onChanged: onChanged,
        prefixIcon: Icons.alternate_email_rounded,
        keyboardType: TextInputType.emailAddress,
        textInputAction: textInputAction,
        autofillHints: const [AutofillHints.email],
      );

  /// Nigerian mobile number.
  factory SdTextField.phone({
    required TextEditingController controller,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) =>
      SdTextField(
        label: 'Phone number',
        hint: '0803 123 4567',
        controller: controller,
        errorText: errorText,
        onChanged: onChanged,
        prefixIcon: Icons.phone_rounded,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: 11,
      );

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscure;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final int? maxLength;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;

  @override
  State<SdTextField> createState() => _SdTextFieldState();
}

class _SdTextFieldState extends State<SdTextField> {
  late bool _hidden = widget.obscure;
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(
      () => setState(() => _focused = _focusNode.hasFocus),
    );
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasError = widget.errorText != null;

    final borderColor = hasError
        ? c.error
        : _focused
            ? c.focusRing
            : c.border;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: SdType.titleSmall.copyWith(
            color: widget.enabled ? c.textPrimary : c.textDisabled,
          ),
        ),
        Gap.h8,
        AnimatedContainer(
          duration: Motion.fast,
          curve: Motion.easeOut,
          decoration: BoxDecoration(
            color: widget.enabled ? c.surfaceSunken : c.surfaceSunken,
            borderRadius: Radii.rMd,
            border: Border.all(
              color: borderColor,
              width: _focused || hasError ? 1.6 : 1,
            ),
            boxShadow: _focused && !hasError
                ? [
                    BoxShadow(
                      color: c.focusRing.withValues(alpha: 0.12),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: TextFormField(
            controller: widget.controller,
            focusNode: _focusNode,
            enabled: widget.enabled,
            autofocus: widget.autofocus,
            obscureText: _hidden,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            inputFormatters: widget.inputFormatters,
            maxLines: widget.obscure ? 1 : widget.maxLines,
            maxLength: widget.maxLength,
            onChanged: widget.onChanged,
            onFieldSubmitted: widget.onSubmitted,
            validator: widget.validator,
            style: SdType.bodyLarge.copyWith(
              color: widget.enabled ? c.textPrimary : c.textDisabled,
            ),
            cursorColor: c.primaryEmphasis,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: SdType.bodyLarge.copyWith(color: c.textTertiary),
              counterText: '',
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: Gap.lg,
                vertical: Gap.lg,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              // The outer container renders the error border and message, so
              // suppress the built-in ones rather than drawing two.
              errorStyle: const TextStyle(height: 0, fontSize: 0),
              prefixIcon: widget.prefixIcon != null
                  ? Icon(
                      widget.prefixIcon,
                      size: Sizes.iconMd,
                      color: _focused ? c.primaryEmphasis : c.textTertiary,
                    )
                  : null,
              suffixIcon: widget.obscure
                  ? IconButton(
                      onPressed: () => setState(() => _hidden = !_hidden),
                      icon: Icon(
                        _hidden
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: Sizes.iconMd,
                      ),
                      color: c.textTertiary,
                      tooltip: _hidden ? 'Show password' : 'Hide password',
                    )
                  : widget.suffix,
            ),
          ),
        ),
        if (hasError || widget.helper != null) ...[
          Gap.h8,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasError) ...[
                Icon(Icons.error_outline_rounded, size: 14, color: c.error),
                Gap.w4,
              ],
              Expanded(
                child: Text(
                  widget.errorText ?? widget.helper!,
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

/// Six-box one-time-code entry.
///
/// A single hidden [TextField] drives six painted boxes. The naive approach —
/// six real fields with focus-hopping listeners — breaks SMS autofill, breaks
/// paste, and breaks backspace across box boundaries. One field with
/// `AutofillHints.oneTimeCode` gets all three for free from the OS.
class SdOtpField extends StatefulWidget {
  const SdOtpField({
    required this.onCompleted,
    this.length = 6,
    this.hasError = false,
    this.controller,
    super.key,
  });

  final ValueChanged<String> onCompleted;
  final int length;
  final bool hasError;
  final TextEditingController? controller;

  @override
  State<SdOtpField> createState() => _SdOtpFieldState();
}

class _SdOtpFieldState extends State<SdOtpField> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  void _onChanged() {
    setState(() {});
    if (_controller.text.length == widget.length) {
      FocusScope.of(context).unfocus();
      widget.onCompleted(_controller.text);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    if (widget.controller == null) _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final value = _controller.text;

    return GestureDetector(
      onTap: () => _focusNode.requestFocus(),
      child: Stack(
        children: [
          // Off-screen but focusable and autofillable. Zero opacity would still
          // let the caret blink over the boxes.
          Positioned(
            left: -400,
            child: SizedBox(
              width: 200,
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: widget.length,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(counterText: ''),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(widget.length, (i) {
              final filled = i < value.length;
              final isNext = i == value.length && _focusNode.hasFocus;

              return AnimatedContainer(
                duration: Motion.fast,
                curve: Motion.easeOut,
                width: 48,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: filled ? c.primarySubtle : c.surfaceSunken,
                  borderRadius: Radii.rSm,
                  border: Border.all(
                    color: widget.hasError
                        ? c.error
                        : isNext
                            ? c.focusRing
                            : filled
                                ? c.primaryBorder
                                : c.border,
                    width: isNext || widget.hasError ? 1.8 : 1,
                  ),
                ),
                child: Text(
                  filled ? value[i] : '',
                  style: SdType.code.copyWith(
                    color: widget.hasError ? c.error : c.textPrimary,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
