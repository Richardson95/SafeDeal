import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../core/utils/validators.dart';
import '../../data/fake/fake_auth_repository.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/auth_repository.dart';

/// Reset a forgotten password.
///
/// Two steps on one route: ask for the email, then take the code and a new
/// password. It never confirms whether the email is registered — the wording
/// is deliberately "if an account exists" throughout, because a screen that
/// said "no such account" would hand anyone a way to test which emails have
/// money behind them.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

enum _Step { enterEmail, enterCode }

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  _Step _step = _Step.enterEmail;

  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();

  String? _emailError;
  String? _codeError;
  String? _passwordError;
  PasswordStrength _strength = PasswordStrength.none;

  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final error = Validate.email(_email.text);
    setState(() => _emailError = error);
    if (error != null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      // Advance regardless of whether the address exists. The next screen is
      // identical either way; only a real account has a code that will work.
      setState(() => _step = _Step.enterCode);
    } on AuthFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(_email.text.trim());
      if (mounted) SdSnack.info(context, 'If that account exists, a new code is on the way.');
    } on AuthFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    }
  }

  Future<void> _resetPassword() async {
    final code = _code.text.trim();
    if (code.length < 6) {
      setState(() => _codeError = 'Enter the 6-digit code.');
      return;
    }
    final passwordError = Validate.password(_password.text);
    setState(() {
      _codeError = null;
      _passwordError = passwordError;
    });
    if (passwordError != null) return;

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).completePasswordReset(
            code: code,
            newPassword: _password.text,
          );
      if (!mounted) return;
      // Back to sign-in, not into the app. A reset proves you can read the
      // email; it does not, by itself, sign you in.
      context.pop();
      SdSnack.success(
        context,
        'Password changed. Sign in with your new password.',
      );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      switch (e) {
        case InvalidOtp():
          setState(() {
            _codeError = 'That code is not correct. Check it and try again.';
            _code.clear();
          });
        case OtpExpired():
          setState(() => _codeError =
              'That code has expired. Request a new one.');
        case WeakPassword():
          setState(() => _passwordError = e.message);
        case TooManyAttempts():
        case NetworkFailure():
        case InvalidCredentials():
        case EmailAlreadyRegistered():
        case SessionExpired():
        case VerificationRejected():
          SdSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          // Back from step two returns to the email step, not off the screen,
          // so a mistyped email is one tap to fix rather than a fresh start.
          leading: BackButton(
            onPressed: () {
              if (_step == _Step.enterCode) {
                setState(() => _step = _Step.enterEmail);
              } else {
                context.pop();
              }
            },
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxl),
            child: AnimatedSwitcher(
              duration: Motion.normal,
              child: _step == _Step.enterEmail
                  ? _emailStep(context)
                  : _codeStep(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emailStep(BuildContext context) {
    final c = context.colors;
    return Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: c.primarySubtle,
            borderRadius: Radii.rMd,
          ),
          child: Icon(Icons.lock_reset_rounded,
              color: c.onPrimarySubtle, size: Sizes.iconLg),
        ),
        Gap.h24,
        Text(
          'Reset your\npassword',
          style: SdType.displayMedium.copyWith(color: c.textPrimary),
        ),
        Gap.h8,
        Text(
          'Enter your email. If an account exists, we will send a 6-digit code '
          'to reset your password.',
          style: SdType.bodyLarge.copyWith(color: c.textSecondary),
        ),
        Gap.h32,
        SdTextField.email(
          controller: _email,
          errorText: _emailError,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_emailError != null) setState(() => _emailError = null);
          },
        ),
        Gap.h24,
        SdButton(
          label: 'Send reset code',
          isLoading: _busy,
          onPressed: _sendCode,
        ),
      ],
    );
  }

  Widget _codeStep(BuildContext context) {
    final c = context.colors;
    return Column(
      key: const ValueKey('code'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Enter the code',
          style: SdType.displayMedium.copyWith(color: c.textPrimary),
        ),
        Gap.h8,
        Text.rich(
          TextSpan(
            text: 'If an account exists for ',
            children: [
              TextSpan(
                text: _email.text.trim(),
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(text: ', a 6-digit code is on its way.'),
            ],
          ),
          style: SdType.bodyLarge.copyWith(color: c.textSecondary),
        ),
        Gap.h32,
        SdOtpField(
          controller: _code,
          hasError: _codeError != null,
          onCompleted: (_) {
            // Move focus to the password rather than auto-submitting: the user
            // still has to choose a new password before anything can happen.
            FocusScope.of(context).nextFocus();
          },
        ),
        if (_codeError != null) ...[
          Gap.h8,
          Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 14, color: c.error),
              Gap.w4,
              Text(
                _codeError!,
                style: SdType.bodySmall.copyWith(color: c.error),
              ),
            ],
          ),
        ],
        Gap.h24,
        SdTextField(
          label: 'New password',
          hint: 'At least 8 characters',
          controller: _password,
          errorText: _passwordError,
          obscure: true,
          prefixIcon: Icons.lock_outline_rounded,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: (_) => _resetPassword(),
          onChanged: (v) => setState(() {
            _strength = PasswordStrength.of(v);
            _passwordError = null;
          }),
        ),
        if (_strength != PasswordStrength.none) ...[
          Gap.h12,
          _StrengthMeter(strength: _strength),
        ],
        Gap.h24,
        SdButton(
          label: 'Reset password',
          isLoading: _busy,
          onPressed: _resetPassword,
        ),
        Gap.h16,
        Center(
          child: TextButton(
            onPressed: _busy ? null : _resend,
            child: const Text('Resend code'),
          ),
        ),
        Gap.h16,
        SdBanner(
          message: 'Demo build — the reset code is '
              '${FakeAuthRepository.devOtp}, and it only works for a real '
              'account such as ${FakeAuthRepository.demoEmail}.',
          icon: Icons.science_rounded,
          background: c.aiSubtle,
          foreground: c.onAiSubtle,
          borderColor: c.aiBorder,
        ),
      ],
    );
  }
}

/// A four-segment password strength meter. Mirrors the one on sign-up, so the
/// bar a user learned to read when creating the password reads the same when
/// replacing it.
class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.strength});

  final PasswordStrength strength;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = switch (strength) {
      PasswordStrength.none => c.border,
      PasswordStrength.weak => c.error,
      PasswordStrength.fair => c.warning,
      PasswordStrength.good => c.info,
      PasswordStrength.strong => c.secondaryEmphasis,
    };

    return Row(
      children: [
        ...List.generate(4, (i) {
          final active = i < strength.level;
          return Expanded(
            child: AnimatedContainer(
              duration: Motion.fast,
              height: 4,
              margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
              decoration: BoxDecoration(
                color: active ? tone : c.surfaceSunken,
                borderRadius: Radii.rFull,
              ),
            ),
          );
        }),
        Gap.w12,
        SizedBox(
          width: 44,
          child: Text(
            strength.label,
            textAlign: TextAlign.right,
            style: SdType.labelSmall.copyWith(color: tone),
          ),
        ),
      ],
    );
  }
}
