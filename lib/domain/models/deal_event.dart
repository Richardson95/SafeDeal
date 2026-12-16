import 'package:flutter/foundation.dart';

import 'money.dart';

/// What happened to a deal, and who caused it.
///
/// The dispute team reads this. So the audit trail is append-only by
/// construction: there is no `copyWith`, no mutable field, and nothing in the
/// app deletes an event. If a seller later claims they delivered on time, the
/// timeline either shows it or it does not.
enum DealEventType {
  created('Deal created'),
  sent('Terms sent to counterparty'),
  accepted('Terms accepted'),
  declined('Terms declined'),
  funded('Funds deposited into escrow'),
  delivered('Seller marked as delivered'),
  lateDeliveryReported('Buyer reported late delivery'),
  confirmed('Buyer confirmed delivery'),
  released('Payment released to seller'),
  disputeOpened('Dispute opened'),
  evidenceAdded('Evidence submitted'),
  disputeResolved('Dispute resolved'),
  refunded('Funds returned to buyer'),
  cancelled('Deal cancelled'),
  expired('Deal expired'),
  message('Message sent');

  const DealEventType(this.label);
  final String label;

  /// Events that moved money. Rendered with emphasis, and the only ones that
  /// must reconcile against the partner bank's ledger.
  bool get isLedgerEvent => switch (this) {
        funded || released || refunded => true,
        _ => false,
      };
}

@immutable
class DealEvent {
  const DealEvent({
    required this.id,
    required this.type,
    required this.at,
    required this.actorName,
    this.detail,
    this.amount,
  });

  final String id;
  final DealEventType type;
  final DateTime at;

  /// Who did it. `SafeDeal` for platform-initiated events (auto-release,
  /// expiry, dispute rulings) — never blame a user for the system's action.
  final String actorName;

  final String? detail;

  /// Present only on ledger events.
  final Money? amount;

  bool get isSystem => actorName == 'SafeDeal';
}
