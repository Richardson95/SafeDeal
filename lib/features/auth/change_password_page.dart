import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../core/utils/validators.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/auth_repository.dart';

/// Change the password of the signed-in user.
///
/// Asks for the current password before it will set a new one — proving it is
/// the account owner at the keyboard, not someone who found the phone unlocked.
/// On success the user stays signed in but must use the new password next time.
class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  String? _currentError;
  String? _passwordError;
  String? _confirmError;
  PasswordStrength _strength = PasswordStrength.none;

  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final currentError =
        _current.text.isEmpty ? 'Enter your current password' : null;
    final passwordError = Validate.password(_password.text);
    final confirmError =
        Validate.confirmPassword(_confirm.text, _password.text);

    setState(() {
      _currentError = currentError;
      _passwordError = passwordError;
      _confirmError = confirmError;
    });
    if (currentError != null || passwordError != null || confirmError != null) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _password.text,
          );
      if (!mounted) return;
      context.pop();
      SdSnack.success(context, 'Password changed. Use it next time you sign in.');
    } on AuthFailure catch (e) {
      if (!mounted) return;
      // Exhaustive over the sealed hierarchy — a new failure type becomes a
      // compile error here until it is handled.
      switch (e) {
        case InvalidCredentials():
          setState(() {
            _currentError = 'That is not your current password.';
            _current.clear();
          });
        case WeakPassword():
          setState(() => _passwordError = e.message);
        case SessionExpired():
        case TooManyAttempts():
        case NetworkFailure():
        case EmailAlreadyRegistered():
        case InvalidOtp():
        case OtpExpired():
        case VerificationRejected():
          SdSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    // New credentials on screen — keep them off the screenshot and out of the
    // app-switcher snapshot, exactly like sign-in and reset.
    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(leading: const BackButton()),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxl),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: c.primarySubtle,
                      borderRadius: Radii.rMd,
                    ),
                    child: Icon(
                      Icons.password_rounded,
                      color: c.onPrimarySubtle,
                      size: Sizes.iconLg,
                    ),
                  ),
                  Gap.h24,
                  Text(
                    'Change your\npassword',
                    style: SdType.displayMedium.copyWith(color: c.textPrimary),
                  ),
                  Gap.h8,
                  Text(
                    'Enter your current password, then choose a new one. You '
                    'stay signed in on this device.',
                    style: SdType.bodyLarge.copyWith(color: c.textSecondary),
                  ),
                  Gap.h32,
                  SdTextField(
                    label: 'Current password',
                    hint: 'Your current password',
                    controller: _current,
                    errorText: _currentError,
                    obscure: true,
                    prefixIcon: Icons.lock_outline_rounded,
                    autofillHints: const [AutofillHints.password],
                    onChanged: (_) {
                      if (_currentError != null) {
                        setState(() => _currentError = null);
                      }
                    },
                  ),
                  Gap.h20,
                  SdTextField(
                    label: 'New password',
                    hint: 'At least 8 characters',
                    controller: _password,
                    errorText: _passwordError,
                    obscure: true,
                    prefixIcon: Icons.lock_reset_rounded,
                    autofillHints: const [AutofillHints.newPassword],
                    onChanged: (v) => setState(() {
                      _strength = PasswordStrength.of(v);
                      _passwordError = null;
                    }),
                  ),
                  if (_strength != PasswordStrength.none) ...[
                    Gap.h12,
                    _StrengthMeter(strength: _strength),
                  ],
                  Gap.h20,
                  SdTextField(
                    label: 'Confirm new password',
                    hint: 'Re-enter your new password',
                    controller: _confirm,
                    errorText: _confirmError,
                    obscure: true,
                    prefixIcon: Icons.lock_outline_rounded,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => _submit(),
                    onChanged: (_) {
                      if (_confirmError != null) {
                        setState(() => _confirmError = null);
                      }
                    },
                  ),
                  Gap.h32,
                  SdButton(
                    label: 'Change password',
                    isLoading: _busy,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A four-segment strength meter. Mirrors the one on sign-up and reset, so the
/// bar reads the same everywhere a password is chosen.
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
