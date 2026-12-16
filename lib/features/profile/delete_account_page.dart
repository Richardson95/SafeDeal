import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/screen_guard.dart';
import '../../core/security/session_manager.dart';
import '../../design_system/design_system.dart';
import '../../domain/repositories/auth_repository.dart';

/// Permanently delete the account. Required by Apple and Google.
///
/// Blocked while any deal is open: deleting mid-deal would strand money in
/// escrow and leave the other side with no one to deal with. Otherwise it asks
/// for the password and a typed DELETE, because it cannot be undone.
class DeleteAccountPage extends ConsumerStatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  ConsumerState<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends ConsumerState<DeleteAccountPage> {
  static const _confirmWord = 'DELETE';

  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _passwordError;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _ready =>
      _password.text.isNotEmpty && _confirm.text.trim() == _confirmWord;

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .deleteAccount(password: _password.text);
      // Nothing of the account stays on this phone: tokens, settings and
      // cached evidence files.
      await ref.read(secureStoreProvider).wipeAll();
      await ref.read(evidenceStorageProvider).clearAll();
      if (!mounted) return;
      ref.read(appLockProvider.notifier).unlock();
      context.go(SdRoute.welcome.path);
      SdSnack.info(context, 'Your account has been deleted.');
    } on AuthFailure catch (e) {
      if (!mounted) return;
      switch (e) {
        case InvalidCredentials():
          setState(() {
            _passwordError = 'That is not your password.';
            _password.clear();
          });
        case SessionExpired():
        case TooManyAttempts():
        case NetworkFailure():
        case EmailAlreadyRegistered():
        case InvalidOtp():
        case OtpExpired():
        case VerificationRejected():
        case WeakPassword():
          SdSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final open = ref.watch(activeDealsProvider);

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Delete account'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
          children: [
            Text(
              'Delete your\nSafeDeal account',
              style: SdType.displayMedium.copyWith(color: c.textPrimary),
            ),
            Gap.h16,
            _Section(
              title: 'What we delete',
              lines: const [
                'Your profile, phone number and email',
                'Your login: you will not be able to sign in again',
                'Your payout bank accounts',
                'Your settings and anything saved on this phone',
              ],
            ),
            Gap.h16,
            _Section(
              title: 'What the law makes us keep',
              lines: const [
                'Records of completed deals, payments and refunds',
                'Dispute decisions and the evidence behind them',
                'Results of your identity checks',
              ],
              footer: 'Nigerian anti-money-laundering law requires these for '
                  'at least 5 years. They are used for nothing else and are '
                  'deleted when that period ends.',
            ),
            Gap.h24,
            if (open.isNotEmpty) ...[
              SdBanner.warning(
                context,
                'You have ${open.length} open '
                '${open.length == 1 ? 'deal' : 'deals'}. Finish, cancel or '
                'decline ${open.length == 1 ? 'it' : 'them'} first, so no '
                'money is left in escrow and no one is left waiting.',
                title: 'You cannot delete your account yet',
              ),
              Gap.h12,
              for (final d in open.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.sm),
                  child: SdTile(
                    title: d.title,
                    subtitle: '${d.reference} · ${d.status.label}',
                    icon: Icons.receipt_long_outlined,
                    onTap: () =>
                        context.push(SdRoute.dealDetail.forDeal(d.id)),
                  ),
                ),
            ] else ...[
              SdTextField(
                label: 'Your password',
                controller: _password,
                obscure: true,
                errorText: _passwordError,
                prefixIcon: Icons.lock_outline_rounded,
                onChanged: (_) => setState(() => _passwordError = null),
              ),
              Gap.h16,
              SdTextField(
                label: 'Type $_confirmWord to confirm',
                hint: _confirmWord,
                controller: _confirm,
                prefixIcon: Icons.warning_amber_rounded,
                onChanged: (_) => setState(() {}),
              ),
              Gap.h24,
              SdButton(
                label: 'Delete my account',
                variant: SdButtonVariant.danger,
                isLoading: _busy,
                onPressed: _ready ? _delete : null,
              ),
              Gap.h12,
              Text(
                'This cannot be undone.',
                textAlign: TextAlign.center,
                style: SdType.bodySmall.copyWith(color: c.textTertiary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.lines, this.footer});

  final String title;
  final List<String> lines;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: SdType.titleMedium.copyWith(color: c.textPrimary)),
          Gap.h12,
          for (final line in lines) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: SdType.bodyMedium.copyWith(color: c.textSecondary)),
                Expanded(
                  child: Text(
                    line,
                    style: SdType.bodyMedium.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ),
            Gap.h4,
          ],
          if (footer != null) ...[
            Gap.h8,
            Text(
              footer!,
              style: SdType.bodySmall.copyWith(color: c.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}
