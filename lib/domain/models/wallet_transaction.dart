import 'package:flutter/foundation.dart';

import 'money.dart';

/// Every way money moves through a SafeDeal account.
///
/// Note that `escrowHold` and `escrowRelease` are *not* deposits and
/// withdrawals. Money entering escrow leaves the buyer's spendable balance but
/// has not left the platform, and a ledger that collapses those two ideas can
/// never answer "how much of my money is actually protected right now".
enum TransactionType {
  deposit('Money in', 'Added to your wallet'),
  withdrawal('Withdrawal', 'Sent to your bank'),
  escrowHold('Held in escrow', 'Locked for a deal'),
  escrowRelease('Payment received', 'Released from escrow'),
  refund('Refunded', 'Returned to your wallet'),
  fee('Platform fee', 'SafeDeal service fee');

  const TransactionType(this.label, this.subtitle);
  final String label;
  final String subtitle;

  /// Whether this increases the user's spendable balance.
  bool get isCredit => switch (this) {
        deposit || escrowRelease || refund => true,
        withdrawal || escrowHold || fee => false,
      };
}

enum TransactionStatus {
  pending('Pending'),
  completed('Completed'),
  failed('Failed');

  const TransactionStatus(this.label);
  final String label;
}

@immutable
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.dealReference,
    this.note,
  });

  final String id;
  final TransactionType type;

  /// Always a positive magnitude. Direction lives in [TransactionType.isCredit]
  /// so a negative amount can never sneak into a sum and silently flip a sign.
  final Money amount;

  final TransactionStatus status;
  final DateTime createdAt;

  /// The deal this movement belongs to, e.g. `SD-7K2M9P`.
  final String? dealReference;

  final String? note;

  /// `+₦50,000` or `−₦50,000`. Uses U+2212 minus, not a hyphen: at small sizes
  /// a hyphen is easy to miss, and missing it inverts the meaning.
  String get signedAmount =>
      '${type.isCredit ? '+' : '−'}${amount.formatTidy()}';
}
