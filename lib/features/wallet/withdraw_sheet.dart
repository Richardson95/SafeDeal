import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/security/biometric_gate.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/money.dart';
import '../../domain/models/payment_method.dart';
import '../../domain/repositories/wallet_repository.dart';

/// Send money out of SafeDeal to a bank account.
///
/// Money leaving the platform is the one action an attacker with a stolen,
/// unlocked phone actually wants. So it is gated by biometrics, exactly like a
/// fund release, and it can only ever reach a pre-registered account.
class WithdrawSheet extends ConsumerStatefulWidget {
  const WithdrawSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const WithdrawSheet(),
      );

  @override
  ConsumerState<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends ConsumerState<WithdrawSheet> {
  final _controller = TextEditingController();
  Money? _amount;
  String? _error;
  String? _bankId;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit(Money available, List<BankAccount> banks) async {
    final amount = _amount;
    if (amount == null || amount.isZero) {
      setState(() => _error = 'Enter an amount');
      return;
    }
    if (amount > available) {
      setState(
        () => _error = 'You only have ${available.formatTidy()} available.',
      );
      return;
    }

    final bankId = _bankId ?? banks.firstOrNull?.id;
    if (bankId == null) {
      SdSnack.error(context, 'Add a bank account first.');
      return;
    }
    final bank = banks.firstWhere((b) => b.id == bankId);

    final ok = await SdConfirmSheet.show(
      context,
      title: 'Withdraw ${amount.formatTidy()}?',
      message: 'The money leaves SafeDeal and goes to your bank.',
      confirmLabel: 'Withdraw',
      icon: Icons.arrow_outward_rounded,
      details: [
        ('To', '${bank.bankName} ${bank.masked}'),
        ('Amount', amount.formatTidy()),
        ('Arrives', 'Within 24 hours'),
      ],
    );
    if (!ok || !mounted) return;

    final gate = ref.read(biometricGateProvider);
    if (await gate.isAvailable) {
      final result = await gate.authenticate(
        reason: 'Confirm it is you before withdrawing '
            '${amount.formatTidy()}',
      );
      if (result != UnlockResult.success) {
        if (mounted && result != UnlockResult.cancelled) {
          SdSnack.error(context, 'We could not verify you. Nothing was sent.');
        }
        return;
      }
    }

    setState(() => _busy = true);
    try {
      await ref.read(walletRepositoryProvider).withdraw(amount, bankId);
      if (!mounted) return;
      Navigator.of(context).pop();
      SdSnack.success(context, 'Withdrawal on its way to ${bank.bankName}.');
    } on WalletFailure catch (e) {
      if (!mounted) return;
      switch (e) {
        case AmountTooSmall(:final minimum):
          setState(() => _error = 'The minimum is ${minimum.formatTidy()}.');
        case NotEnoughFunds(:final available):
          setState(
            () => _error = 'You only have ${available.formatTidy()} available.',
          );
        case NoBankAccount():
        case WalletNetworkFailure():
          SdSnack.error(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final available =
        ref.watch(availableBalanceProvider).valueOrNull ?? Money.zero;
    final banks = ref.watch(bankAccountsProvider).valueOrNull ?? const [];
    final selected = _bankId ?? banks.firstOrNull?.id;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Withdraw',
                style: SdType.headlineSmall.copyWith(color: c.textPrimary),
              ),
              Gap.h8,
              Text(
                '${available.formatTidy()} available. Money held in escrow '
                'cannot be withdrawn.',
                style: SdType.bodyMedium.copyWith(color: c.textSecondary),
              ),
              Gap.h24,
              SdMoneyField(
                controller: _controller,
                autofocus: true,
                errorText: _error,
                helper:
                    'Minimum ${WalletRepository.minimumWithdrawal.formatTidy()}',
                onChanged: (m) => setState(() {
                  _amount = m;
                  _error = null;
                }),
              ),
              Gap.h20,
              Text(
                'TO WHICH ACCOUNT',
                style: SdType.labelSmall.copyWith(color: c.textTertiary),
              ),
              Gap.h12,
              if (banks.isEmpty)
                SdBanner.warning(
                  context,
                  'Add a bank account before you can withdraw.',
                )
              else
                for (final bank in banks) ...[
                  SdSelectCard(
                    title: bank.bankName,
                    subtitle: '${bank.accountName} · ${bank.masked}',
                    icon: Icons.account_balance_rounded,
                    selected: selected == bank.id,
                    onTap: () => setState(() => _bankId = bank.id),
                  ),
                  Gap.h8,
                ],
              Gap.h20,
              SdButton(
                label: 'Withdraw',
                icon: Icons.arrow_outward_rounded,
                isLoading: _busy,
                onPressed: banks.isEmpty
                    ? null
                    : () => _submit(available, banks),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
