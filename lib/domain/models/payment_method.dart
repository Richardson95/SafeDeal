import 'package:flutter/foundation.dart';

import 'money.dart';

/// How a buyer gets money into escrow.
///
/// SafeDeal never touches card numbers or bank credentials. Each of these
/// hands off to a licensed payment provider, which is both a regulatory
/// necessity and the reason none of these enum cases carry a PAN or an account
/// number — there is nothing sensitive here to leak.
enum PaymentChannel {
  wallet(
    'SafeDeal wallet',
    'Instant. Uses your available balance.',
    feeBasisPoints: 0,
  ),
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
  ),
  ussd(
    'USSD',
    'Dial a code from your registered phone. Works without data.',
    feeBasisPoints: 50,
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

  /// Only the wallet can fail for insufficient funds; the rest pull externally.
  bool get drawsFromWallet => this == wallet;
}

/// A saved bank account for withdrawals.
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
}
