import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../core/security/session_manager.dart';
import '../../data/fake/fake_auth_repository.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/auth_repository.dart';

/// Confirms the phone number that was just registered.
///
/// The OTP is the last gate before an account can transact, so it is worth
/// getting the details right: paste works, SMS autofill works, backspace works,
/// and a wrong code clears the boxes rather than leaving the user to delete six
/// digits by hand.
class OtpPage extends ConsumerStatefulWidget {
  const OtpPage({required this.destination, this.asVendor = false, super.key});

  /// The phone number the code was sent to. Displayed masked.
  final String destination;

  /// Chose "I'm a vendor" at sign-up: go on to BVN + selfie once the code
  /// clears, rather than dropping them on the dashboard.
  final bool asVendor;

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage> {
  final _controller = TextEditingController();
  bool _busy = false;
  bool _hasError = false;

  static const _resendCooldown = 45;
  int _secondsLeft = _resendCooldown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendCooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String get _masked {
    final d = widget.destination;
    if (d.length < 4) return d;
    return '${d.substring(0, d.length - 4).replaceAll(RegExp(r'\d'), '*')}'
        '${d.substring(d.length - 4)}';
  }

  Future<void> _verify(String code) async {
    setState(() {
      _busy = true;
      _hasError = false;
    });

    try {
      // Read before the await: signing in re-runs the router's redirect, which
      // can replace this page and leave `ref` and `context` unusable.
      final router = ref.read(routerProvider);
      final appLock = ref.read(appLockProvider.notifier);

      await ref.read(authRepositoryProvider).verifyOtp(code);

      appLock.unlock();
      if (mounted) {
        SdSnack.success(
          context,
          widget.asVendor
              ? 'Phone confirmed. Now verify your BVN to start selling.'
              : 'Your account is verified. Welcome to SafeDeal.',
        );
      }
      // Home goes underneath, so backing out of verification lands there.
      router.go(SdRoute.home.path);
      if (widget.asVendor) {
        unawaited(router.push('${SdRoute.verification.path}?start=bvn'));
      }
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _hasError = true);
      // Clear the boxes so the next attempt starts clean.
      _controller.clear();
      SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    await ref.read(authRepositoryProvider).resendOtp();
    if (!mounted) return;
    _startCooldown();
    SdSnack.info(context, 'We sent a new code.');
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
                    Icons.sms_rounded,
                    color: c.onPrimarySubtle,
                    size: Sizes.iconLg,
                  ),
                ),
                Gap.h24,
                Text(
                  'Enter the code',
                  style: SdType.displayMedium.copyWith(color: c.textPrimary),
                ),
                Gap.h8,
                Text.rich(
                  TextSpan(
                    text: 'We sent a 6-digit code to ',
                    children: [
                      TextSpan(
                        text: _masked.isEmpty ? 'your phone' : _masked,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                  style: SdType.bodyLarge.copyWith(color: c.textSecondary),
                ),
                Gap.h32,
                SdOtpField(
                  controller: _controller,
                  hasError: _hasError,
                  onCompleted: _verify,
                ),
                Gap.h24,
                if (_busy)
                  Center(
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation(c.primaryEmphasis),
                      ),
                    ),
                  )
                else
                  Center(
                    child: _secondsLeft > 0
                        ? Text(
                            'Resend code in ${_secondsLeft}s',
                            style: SdType.bodyMedium.copyWith(
                              color: c.textTertiary,
                            ),
                          )
                        : TextButton(
                            onPressed: _resend,
                            child: const Text('Resend code'),
                          ),
                  ),
                Gap.h32,
                SdBanner(
                  message:
                      'Demo build — the code is ${FakeAuthRepository.devOtp}.',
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
    );
  }
}
