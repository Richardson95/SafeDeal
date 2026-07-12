import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/money.dart';
import '../../domain/models/payment_method.dart';
import '../../domain/models/wallet_transaction.dart';
import '../../domain/repositories/wallet_repository.dart';

/// Top up the spendable balance.
class DepositSheet extends ConsumerStatefulWidget {
  const DepositSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const DepositSheet(),
      );

  @override
  ConsumerState<DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends ConsumerState<DepositSheet> {
  final _controller = TextEditingController();
  Money? _amount;
  String? _error;
  PaymentChannel _channel = PaymentChannel.card;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = _amount;
    if (amount == null || amount.isZero) {
      setState(() => _error = 'Enter an amount');
      return;
    }

    setState(() => _busy = true);
    try {
      final txn = await ref
          .read(walletRepositoryProvider)
          .deposit(amount, _channel);
      if (!mounted) return;
      Navigator.of(context).pop();

      // A pending deposit must not be announced as though the money arrived.
      if (txn.status == TransactionStatus.pending) {
        SdSnack.info(
          context,
          'We are waiting for your transfer. It will show once it clears.',
        );
      } else {
        SdSnack.success(context, '${amount.formatTidy()} added to your wallet.');
      }
    } on WalletFailure catch (e) {
      if (!mounted) return;
      switch (e) {
        case AmountTooSmall(:final minimum):
          setState(() => _error = 'The minimum is ${minimum.formatTidy()}.');
        case NotEnoughFunds():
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
    final fee = _amount == null
        ? Money.zero
        : _channel.processingFeeOn(_amount!);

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
                'Add money',
                style: SdType.headlineSmall.copyWith(color: c.textPrimary),
              ),
              Gap.h8,
              Text(
                'Top up your spendable balance so you can fund deals instantly.',
                style: SdType.bodyMedium.copyWith(color: c.textSecondary),
              ),
              Gap.h24,
              SdMoneyField(
                controller: _controller,
                autofocus: true,
                errorText: _error,
                helper:
                    'Minimum ${WalletRepository.minimumDeposit.formatTidy()}',
                onChanged: (m) => setState(() {
                  _amount = m;
                  _error = null;
                }),
              ),
              Gap.h20,
              for (final channel in [
                PaymentChannel.card,
                PaymentChannel.bankTransfer,
                PaymentChannel.ussd,
              ]) ...[
                SdSelectCard(
                  title: channel.label,
                  subtitle: channel.description,
                  selected: _channel == channel,
                  onTap: () => setState(() => _channel = channel),
                  trailing: channel.hasProcessingFee
                      ? Text(
                          '${channel.feeBasisPoints / 100}%',
                          style: SdType.labelSmall.copyWith(
                            color: c.textTertiary,
                          ),
                        )
                      : Text(
                          'Free',
                          style: SdType.labelSmall.copyWith(
                            color: c.secondaryEmphasis,
                          ),
                        ),
                ),
                Gap.h8,
              ],
              if (fee.isPositive) ...[
                Gap.h8,
                Text(
                  '${_channel.label} fee: ${fee.formatTidy()}. '
                  'You will be charged ${(_amount! + fee).formatTidy()}.',
                  style: SdType.bodySmall.copyWith(color: c.textTertiary),
                ),
              ],
              Gap.h20,
              SdButton(
                label: 'Continue',
                isLoading: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
