import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../core/security/session_manager.dart';
import '../../core/utils/validators.dart';
import '../../data/fake/fake_auth_repository.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/auth_repository.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _email = TextEditingController(text: FakeAuthRepository.demoEmail);
  final _password =
      TextEditingController(text: FakeAuthRepository.demoPassword);

  String? _emailError;
  String? _passwordError;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final emailError = Validate.email(_email.text);
    // Deliberately not running the strength validator on sign-in. An existing
    // account may predate today's rules; blocking their own password at the
    // door would be absurd. We only check it isn't empty.
    final passwordError =
        _password.text.isEmpty ? 'Enter your password' : null;

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    if (emailError != null || passwordError != null) return;

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signInWithEmail(
            email: _email.text,
            password: _password.text,
          );
      if (!mounted) return;

      // The user just proved who they are; don't immediately demand a
      // fingerprint on top of it.
      ref.read(appLockProvider.notifier).unlock();
      context.go(SdRoute.home.path);
    } on AuthFailure catch (e) {
      if (!mounted) return;

      // Exhaustive over the sealed hierarchy: a new failure type added to the
      // repository will fail to compile here until it is handled.
      switch (e) {
        case InvalidCredentials():
          setState(() => _passwordError = e.message);
        case TooManyAttempts():
          SdSnack.error(context, e.message);
        case NetworkFailure():
          SdSnack.error(context, e.message);
        case EmailAlreadyRegistered():
        case WeakPassword():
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

    // Credentials on screen. Blocks the screenshot on Android and keeps the
    // field out of the iOS app-switcher snapshot.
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
                    'Welcome back',
                    style: SdType.displayMedium.copyWith(color: c.textPrimary),
                  ),
                  Gap.h8,
                  Text(
                    'Sign in to check on your deals.',
                    style: SdType.bodyLarge.copyWith(color: c.textSecondary),
                  ),
                  Gap.h32,
                  SdTextField.email(
                    controller: _email,
                    errorText: _emailError,
                    onChanged: (_) {
                      if (_emailError != null) {
                        setState(() => _emailError = null);
                      }
                    },
                  ),
                  Gap.h20,
                  SdTextField(
                    label: 'Password',
                    hint: 'Your password',
                    controller: _password,
                    errorText: _passwordError,
                    obscure: true,
                    prefixIcon: Icons.lock_outline_rounded,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                    onChanged: (_) {
                      if (_passwordError != null) {
                        setState(() => _passwordError = null);
                      }
                    },
                  ),
                  Gap.h12,
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () =>
                          context.push(SdRoute.forgotPassword.path),
                      child: const Text('Forgot password?'),
                    ),
                  ),
                  Gap.h16,
                  SdButton(
                    label: 'Sign in',
                    onPressed: _submit,
                    isLoading: _busy,
                  ),
                  Gap.h24,
                  Center(
                    // The whole line is the tap target, not just the word.
                    // Previously "Sign up" was styled like a link but carried
                    // no gesture, so on a real phone it read as a dead button.
                    child: TextButton(
                      onPressed: () => context.push(SdRoute.signUp.path),
                      child: Text.rich(
                        TextSpan(
                          text: "Don't have an account?  ",
                          children: [
                            TextSpan(
                              text: 'Sign up',
                              style: TextStyle(
                                color: c.primaryEmphasis,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        style: SdType.bodyMedium.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  Gap.h24,
                  SdBanner(
                    message:
                        'Demo build. Member: ${FakeAuthRepository.demoEmail} / '
                        '${FakeAuthRepository.demoPassword}\n'
                        'Dispute agent: ${FakeAuthRepository.agentEmail} / '
                        '${FakeAuthRepository.agentPassword}',
                    title: 'Development mode',
                    icon: Icons.science_rounded,
                    background: c.aiSubtle,
                    foreground: c.onAiSubtle,
                    borderColor: c.aiBorder,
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
