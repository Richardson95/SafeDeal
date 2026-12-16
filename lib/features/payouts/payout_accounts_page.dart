import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/biometric_gate.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/payment_method.dart';
import '../../domain/repositories/payout_repository.dart';

/// The bank accounts SafeDeal pays a vendor into when a deal completes.
///
/// Money never sits here; it goes straight from escrow to the default account.
/// Buyers need none: a refund goes back to the account they paid from.
class PayoutAccountsPage extends ConsumerWidget {
  const PayoutAccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final accountsAsync = ref.watch(payoutAccountsProvider);
    final canSell =
        ref.watch(currentUserProvider)?.verification.canSell ?? false;

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Payout account'),
        ),
        body: accountsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: SdBanner.danger(context, 'We could not load your accounts.'),
          ),
          data: (accounts) => !canSell
              ? SdEmptyState(
                  icon: Icons.verified_user_outlined,
                  title: 'Only needed if you sell',
                  message:
                      'Buying needs no bank account: if a deal is '
                      'refunded, the money goes back to the account you paid '
                      'from. To sell and get paid, verify with your BVN first.',
                  actionLabel: 'Verify with BVN',
                  onAction: () => context.push(SdRoute.verification.path),
                )
              : accounts.isEmpty
              ? SdEmptyState(
                  icon: Icons.account_balance_rounded,
                  title: 'Add where you get paid',
                  message:
                      'When a deal completes, SafeDeal sends the money '
                      'straight to this account. It must be in the name on '
                      'your BVN.',
                  actionLabel: 'Add bank account',
                  onAction: () => context.push(SdRoute.addPayoutAccount.path),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.xl,
                    Gap.sm,
                    Gap.xl,
                    Gap.xxxl,
                  ),
                  children: [
                    Text(
                      'When a deal completes, SafeDeal pays the money straight '
                      'into your default account.',
                      style: SdType.bodyMedium.copyWith(color: c.textSecondary),
                    ),
                    Gap.h20,
                    SdTileGroup(
                      children: [
                        for (final a in accounts)
                          SdTile(
                            title: a.bankName,
                            subtitle: '${a.accountName} · ${a.masked}',
                            icon: Icons.account_balance_rounded,
                            value: a.isDefault ? 'Default' : null,
                            onTap: () => _showActions(context, ref, a),
                          ),
                      ],
                    ),
                    Gap.h20,
                    SdButton(
                      label: 'Add another account',
                      icon: Icons.add_rounded,
                      variant: SdButtonVariant.outline,
                      onPressed: () =>
                          context.push(SdRoute.addPayoutAccount.path),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _showActions(
    BuildContext context,
    WidgetRef ref,
    BankAccount account,
  ) async {
    final action = await showModalBottomSheet<_Action>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('${account.bankName} ${account.masked}'),
              subtitle: Text(account.accountName),
            ),
            if (!account.isDefault)
              ListTile(
                leading: const Icon(Icons.check_circle_outline_rounded),
                title: const Text('Make default'),
                onTap: () => Navigator.of(sheet).pop(_Action.makeDefault),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: sheet.colors.error,
              ),
              title: Text(
                'Remove',
                style: TextStyle(color: sheet.colors.error),
              ),
              onTap: () => Navigator.of(sheet).pop(_Action.remove),
            ),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;

    final repo = ref.read(payoutRepositoryProvider);
    try {
      switch (action) {
        case _Action.makeDefault:
          // Changing where money goes is what a thief with an unlocked phone
          // wants, so it is gated like adding an account.
          if (!await confirmIdentity(
            context,
            ref,
            'Confirm it is you before changing where you get paid',
          )) {
            return;
          }
          await repo.setDefault(account.id);
          if (context.mounted) {
            SdSnack.success(context, 'Payouts now go to ${account.bankName}.');
          }
        case _Action.remove:
          final ok = await SdConfirmSheet.show(
            context,
            title: 'Remove this account?',
            message:
                'SafeDeal will stop paying into '
                '${account.bankName} ${account.masked}.',
            confirmLabel: 'Remove',
            icon: Icons.delete_outline_rounded,
            variant: SdButtonVariant.danger,
          );
          if (!ok) return;
          await repo.removeAccount(account.id);
          if (context.mounted) SdSnack.success(context, 'Account removed.');
      }
    } on PayoutFailure catch (e) {
      if (context.mounted) SdSnack.error(context, e.message);
    }
  }
}

enum _Action { makeDefault, remove }

/// Biometric check before a change to where money is paid. Returns true when
/// the user passed, or when the device has no biometrics to check.
Future<bool> confirmIdentity(
  BuildContext context,
  WidgetRef ref,
  String reason,
) async {
  final gate = ref.read(biometricGateProvider);
  if (!await gate.isAvailable) return true;
  final result = await gate.authenticate(reason: reason);
  if (result == UnlockResult.success) return true;
  if (context.mounted && result != UnlockResult.cancelled) {
    SdSnack.error(context, 'We could not verify you. Nothing was changed.');
  }
  return false;
}
