import 'package:flutter/foundation.dart';

import 'money.dart';

/// How a buyer gets money into escrow.
///
/// SafeDeal never touches card numbers or bank credentials. Each of these
/// hands off to a licensed payment provider, which is both a regulatory
/// necessity and the reason none of these enum cases carry a PAN or an account
/// number — there is nothing sensitive here to leak.
///
/// There is deliberately no wallet. Money enters escrow for one deal and leaves
/// to a bank account when that deal ends; SafeDeal never keeps a stored balance
/// for anyone, because that is e-money and needs a CBN licence.
enum PaymentChannel {
  bankTransfer(
    'Bank transfer',
    'Transfer to a one-time account number. Confirms in minutes.',
    feeBasisPoints: 0,
  ),
  card(
    'Debit card',
    'Instant. Verve, Mastercard, Visa.',
    // Card acquirers charge; passing it through is honest, hiding it is not.
    feeBasisPoints: 150,
  );

  const PaymentChannel(
    this.label,
    this.description, {
    required this.feeBasisPoints,
  });

  final String label;
  final String description;

  /// The processor's cut, on top of SafeDeal's platform fee.
  final int feeBasisPoints;

  bool get hasProcessingFee => feeBasisPoints > 0;

  Money processingFeeOn(Money amount) => amount.percentageOf(feeBasisPoints);
}

/// A vendor's bank account, which escrow pays into when a deal completes.
@immutable
class BankAccount {
  const BankAccount({
    required this.id,
    required this.bankName,
    required this.accountName,
    required this.last4,
    this.isDefault = false,
  });

  final String id;
  final String bankName;
  final String accountName;

  /// Only ever the last four digits. The full number lives with the payment
  /// partner, never in this app's memory or on this device.
  final String last4;

  final bool isDefault;

  String get masked => '•••• $last4';

  BankAccount copyWith({bool? isDefault}) => BankAccount(
        id: id,
        bankName: bankName,
        accountName: accountName,
        last4: last4,
        isDefault: isDefault ?? this.isDefault,
      );
}
