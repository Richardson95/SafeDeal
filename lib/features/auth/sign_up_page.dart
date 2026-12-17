import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../core/utils/validators.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/auth_repository.dart';
import '../legal/legal_links.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  bool _busy = false;
  bool _acceptedTerms = false;

  /// Null until the user picks. There is no default on purpose: a vendor who
  /// skims past a pre-selected "buyer" would land without the BVN step and
  /// discover it only when their first buyer is waiting.
  ///
  /// This is not stored as an account type. What a user may do is decided by
  /// their verification level alone, so a buyer can become a vendor later by
  /// verifying, and a vendor can always buy.
  bool? _asVendor;
  bool _roleError = false;

  PasswordStrength _strength = PasswordStrength.none;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nameError = Validate.fullName(_name.text);
    final emailError = Validate.email(_email.text);
    final phoneError = Validate.nigerianPhone(_phone.text);
    final passwordError = Validate.password(_password.text);

    setState(() {
      _nameError = nameError;
      _emailError = emailError;
      _phoneError = phoneError;
      _passwordError = passwordError;
      _roleError = _asVendor == null;
    });

    if ([nameError, emailError, phoneError, passwordError]
        .any((e) => e != null)) {
      return;
    }
    if (_asVendor == null) {
      SdSnack.error(context, 'Tell us whether you are buying or selling.');
      return;
    }
    if (!_acceptedTerms) {
      SdSnack.error(context, 'Please accept the terms to continue.');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signUp(
            fullName: _name.text,
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
          );
      if (!mounted) return;

      // Sign-up does not sign you in. The account exists but is unverified
      // until the OTP clears, so we route to /verify rather than /dashboard.
      // A vendor goes on to BVN + selfie straight after the OTP.
      context.push(
        '${SdRoute.verifyOtp.path}?to=${Uri.encodeComponent(_phone.text)}'
        '${_asVendor! ? '&vendor=1' : ''}',
      );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      switch (e) {
        case EmailAlreadyRegistered():
          setState(() => _emailError = e.message);
        case WeakPassword():
          setState(() => _passwordError = e.message);
        case InvalidCredentials():
        case TooManyAttempts():
        case NetworkFailure():
        case InvalidOtp():
        case OtpExpired():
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
    final c = context.colors;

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
                  Text(
                    'Create your\naccount',
                    style: SdType.displayMedium.copyWith(color: c.textPrimary),
                  ),
                  Gap.h8,
                  Text(
                    _asVendor ?? false
                        ? 'It takes about two minutes. Vendors verify with '
                            'their BVN and a selfie right after sign-up.'
                        : 'It takes about a minute.',
                    style: SdType.bodyLarge.copyWith(color: c.textSecondary),
                  ),
                  Gap.h32,
                  Text(
                    'HOW WILL YOU USE SAFEDEAL?',
                    style: SdType.labelSmall.copyWith(
                      color: _roleError ? c.error : c.textTertiary,
                    ),
                  ),
                  Gap.h12,
                  SdSelectCard(
                    title: "I'm buying",
                    subtitle: 'Pay safely for things you buy. Nothing to '
                        'verify for deals up to ₦100,000.',
                    icon: Icons.shopping_bag_outlined,
                    selected: _asVendor == false,
                    onTap: () => setState(() {
                      _asVendor = false;
                      _roleError = false;
                    }),
                  ),
                  Gap.h12,
                  SdSelectCard(
                    title: "I'm a vendor",
                    subtitle: 'Sell and get paid. Needs your BVN and a selfie. '
                        'You can still buy too.',
                    icon: Icons.storefront_outlined,
                    selected: _asVendor == true,
                    onTap: () => setState(() {
                      _asVendor = true;
                      _roleError = false;
                    }),
                  ),
                  Gap.h32,
                  SdTextField(
                    label: 'Full name',
                    hint: 'Adaeze Okonkwo',
                    controller: _name,
                    errorText: _nameError,
                    prefixIcon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    onChanged: (_) => _clear(() => _nameError = null, _nameError),
                  ),
                  Gap.h20,
                  SdTextField.email(
                    controller: _email,
                    errorText: _emailError,
                    onChanged: (_) =>
                        _clear(() => _emailError = null, _emailError),
                  ),
                  Gap.h20,
                  SdTextField.phone(
                    controller: _phone,
                    errorText: _phoneError,
                    onChanged: (_) =>
                        _clear(() => _phoneError = null, _phoneError),
                  ),
                  Gap.h20,
                  SdTextField(
                    label: 'Password',
                    hint: 'At least 8 characters',
                    controller: _password,
                    errorText: _passwordError,
                    obscure: true,
                    prefixIcon: Icons.lock_outline_rounded,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => _submit(),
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
                  _TermsCheckbox(
                    value: _acceptedTerms,
                    onChanged: (v) => setState(() => _acceptedTerms = v),
                  ),
                  Gap.h24,
                  SdButton(
                    label: 'Create account',
                    onPressed: _submit,
                    isLoading: _busy,
                  ),
                  Gap.h16,
                  Center(
                    child: TextButton(
                      onPressed: () => context.pop(),
                      child: Text(
                        'I already have an account',
                        style: SdType.labelLarge.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Clear a field error the moment the user starts fixing it. Leaving red
  /// text under a field they're actively correcting reads as nagging.
  void _clear(VoidCallback clear, String? current) {
    if (current != null) setState(clear);
  }
}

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
              curve: Motion.easeOut,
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

class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    // The box and the sentence are separate tap targets on purpose.
    //
    // Previously the whole row toggled acceptance, and the links were dead. Now
    // that they are live, a single row-wide InkWell would put "open the Terms"
    // and "accept the Terms" in the same gesture arena — and the user who taps
    // the word *because they want to read it* is exactly the user who must not
    // accidentally agree to it.
    return Semantics(
      checked: value,
      label: 'I agree to the Terms of Service and Privacy Policy',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(!value),
            child: Padding(
              // Pads a 22px box out to a 48px thumb-sized target.
              padding: const EdgeInsets.all(13),
              child: AnimatedContainer(
                duration: Motion.fast,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: value ? c.primary : Colors.transparent,
                  borderRadius: Radii.rXs,
                  border: Border.all(
                    color: value ? c.primary : c.borderStrong,
                    width: 1.6,
                  ),
                ),
                child: value
                    ? Icon(Icons.check_rounded, size: 15, color: c.onPrimary)
                    : null,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SdLegalLinks(
                leading: 'I agree to the ',
                textAlign: TextAlign.start,
                style: SdType.bodySmall.copyWith(
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
