import '../models/chat_message.dart';
import '../models/deal.dart';
import '../models/deal_event.dart';
import '../models/deal_status.dart';
import '../models/dispute.dart';
import '../models/money.dart';
import '../models/payment_method.dart';

/// What can go wrong while moving money.
sealed class EscrowFailure implements Exception {
  const EscrowFailure(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class DealNotFound extends EscrowFailure {
  const DealNotFound(this.reference)
      : super('We could not find a deal with that reference.');
  final String reference;
}

/// The caller attempted a move the state machine forbids. Always a bug — a
/// correctly built UI cannot offer the user an illegal action.
class IllegalTransition extends EscrowFailure {
  const IllegalTransition(super.message);
}

/// Only BVN-verified users can sell. Payouts go to an account matched to the
/// vendor's BVN name, so an unverified seller has nowhere to be paid.
class SellerNotVerified extends EscrowFailure {
  const SellerNotVerified()
      : super('Verify with your BVN before you sell. It is how we make sure '
            'we pay the right person.');
}

/// Below the smallest deal SafeDeal takes (see `FeeSchedule.minimumDeal`).
class BelowMinimumDeal extends EscrowFailure {
  const BelowMinimumDeal(this.minimum)
      : super('The smallest deal SafeDeal can protect is ₦5,000.');
  final Money minimum;
}

/// The user's KYC tier does not permit a deal this large.
class LimitExceeded extends EscrowFailure {
  const LimitExceeded(this.limit)
      : super('This deal exceeds your current verification limit.');
  final Money limit;
}

/// A deal cannot be disputed twice, nor disputed after it closes.
class DisputeNotAllowed extends EscrowFailure {
  const DisputeNotAllowed(super.message);
}

/// The caller tried to rule on a dispute without the agent role, or on one
/// that has already been decided.
///
/// The client checks this only to avoid showing a doomed button. The server
/// must check it because it is the server.
class NotAuthorisedToAdjudicate extends EscrowFailure {
  const NotAuthorisedToAdjudicate(super.message);
}

class EscrowNetworkFailure extends EscrowFailure {
  const EscrowNetworkFailure()
      : super('We could not reach SafeDeal. Your money is safe — try again.');
}

/// The fields a user actually fills in. Kept separate from [Deal] so that a
/// half-composed form can never masquerade as a real, referenced agreement.
class DealDraft {
  DealDraft({
    required this.title,
    required this.description,
    required this.category,
    required this.amount,
    required this.counterpartyContact,
    required this.currentUserIsBuyer,
    this.feePayer = FeePayer.split,
    this.deliveryDeadline,
    this.inspectionWindow = const Duration(days: 3),
  });

  final String title;
  final String description;
  final DealCategory category;
  final Money amount;

  /// Email or phone of the other party. They may not have an account yet.
  final String counterpartyContact;

  final bool currentUserIsBuyer;
  final FeePayer feePayer;
  final DateTime? deliveryDeadline;
  final Duration inspectionWindow;
}

/// What a claimant submits when escalating.
class DisputeDraft {
  DisputeDraft({
    required this.reason,
    required this.description,
    this.evidence = const [],
  });

  final DisputeReason reason;
  final String description;
  final List<Evidence> evidence;
}

/// A piece of evidence on its way in.
///
/// Carries a [StoredFile] rather than a path: by the time a draft reaches the
/// repository the bytes must already be validated for size and type, and
/// uploaded to SafeDeal ([StoredFile.isUploaded]). Evidence that lives only on
/// a phone is lost with the phone.
class EvidenceDraft {
  EvidenceDraft({
    required this.kind,
    required this.label,
    this.file,
    this.note,
    this.platform,
  });

  final EvidenceKind kind;
  final String label;
  final StoredFile? file;
  final String? note;
  final ChatPlatform? platform;
}

/// The escrow contract.
///
/// Owns the whole deal aggregate — the deal, its timeline, its dispute, and its
/// messages. They are split across repositories only at the cost of consistency:
/// releasing funds must append a ledger event and a system message atomically,
/// and no amount of client-side orchestration makes two repositories
/// transactional.
abstract interface class EscrowRepository {
  /// All deals the signed-in user is party to, newest first. Live — a
  /// counterparty accepting terms should update the list without a pull.
  Stream<List<Deal>> watchDeals();

  /// Live view of a single deal.
  Stream<Deal> watchDeal(String dealId);

  /// Throws [DealNotFound].
  Future<Deal> dealByReference(String reference);

  /// Throws [LimitExceeded], [EscrowNetworkFailure].
  Future<Deal> createDeal(DealDraft draft);

  /// Move a deal along the state machine.
  ///
  /// The server is the authority here; the client's own `Deal.transitionTo`
  /// guard exists to keep the UI honest, not to authorise the movement of
  /// money. Never trust a client to say "release the funds" unchallenged.
  ///
  /// Throws [IllegalTransition], [DealNotFound], [EscrowNetworkFailure].
  Future<Deal> advance(String dealId, DealStatus next);

  /// Deposit the buyer's money into escrow through [channel].
  ///
  /// Separate from [advance] because funding is the one transition that leaves
  /// the app: it hands off to a payment provider and only then flips state.
  ///
  /// Throws [LimitExceeded], [EscrowNetworkFailure].
  Future<Deal> fundDeal(String dealId, PaymentChannel channel);

  /// The buyer tells SafeDeal the vendor missed the agreed delivery date.
  ///
  /// Allowed once, after the delivery date, while the money is held and
  /// nothing has been delivered. It starts nothing automatically: it records
  /// the complaint, warns the vendor, and makes the deal eligible for
  /// [refundLateDelivery] once [Deal.lateRefundDueAt] (delivery date + 48
  /// hours) has passed.
  ///
  /// Throws [IllegalTransition] if the deal cannot be reported.
  Future<Deal> reportLateDelivery(String dealId);

  /// Returns a late-delivery deal's money to the buyer. Staff only.
  ///
  /// ADMIN PANEL: this is the "Refund" button for late deliveries. When the
  /// admin panel is built it needs:
  ///   * a queue of deals where [Deal.isLateRefundDue] is true (reported by the
  ///     buyer, 48 hours past the delivery date, still not delivered), oldest
  ///     first, showing the delivery date, when it was reported, and the chat;
  ///   * a "Refund buyer" button that calls this. The money goes back to the
  ///     account the buyer paid from, never to a new account;
  ///   * a record of which admin pressed it (the audit trail shows it).
  /// The buyer cannot trigger the refund themselves, and nothing refunds
  /// automatically: an admin always presses the button.
  ///
  /// Throws [NotAuthorisedToAdjudicate] for non-staff, [IllegalTransition] if
  /// the refund is not yet due.
  Future<Deal> refundLateDelivery(String dealId);

  /// The append-only audit trail, oldest first.
  Stream<List<DealEvent>> watchEvents(String dealId);

  // --- Disputes -------------------------------------------------------------

  /// Null when the deal has never been disputed.
  Stream<Dispute?> watchDispute(String dealId);

  /// Freezes the funds and starts the evidence window.
  /// Throws [DisputeNotAllowed], [DealNotFound].
  Future<Dispute> openDispute(String dealId, DisputeDraft draft);

  /// Throws [DisputeNotAllowed] once the evidence window has closed, or if a
  /// file has not been uploaded yet.
  Future<Dispute> addEvidence(String dealId, EvidenceDraft draft);

  /// The claimant drops their own claim. Funds unfreeze and the deal resumes
  /// from exactly where it was when the dispute opened.
  ///
  /// Only the party who opened it may withdraw. The other side agreeing to
  /// settle is not the same act, and letting them withdraw for the claimant
  /// would be a way to quietly kill a valid claim.
  ///
  /// Throws [DisputeNotAllowed].
  Future<Dispute> withdrawDispute(String dealId);

  /// Closes the evidence window and queues the dispute for a ruling.
  ///
  /// In production this is a scheduled job, not a user action. Exposed here so
  /// the console can pull a dispute forward once both sides have clearly
  /// finished.
  Future<Dispute> moveToReview(String dealId);

  // --- Adjudication ---------------------------------------------------------

  /// Every dispute an agent could act on, newest first. Empty for members.
  Stream<List<Dispute>> watchAdjudicationQueue();

  /// Rule on a dispute, moving the money accordingly:
  /// [DisputeOutcome.forSeller] releases, [DisputeOutcome.forBuyer] refunds.
  ///
  /// [rationale] is written to the deal timeline and shown to both parties.
  /// It is not optional and it is not a formality — see
  /// [DisputeResolution.rationale].
  ///
  /// Throws [NotAuthorisedToAdjudicate], [DisputeNotAllowed].
  Future<Dispute> resolveDispute(
    String dealId, {
    required DisputeOutcome outcome,
    required String rationale,
  });

  // --- Messages -------------------------------------------------------------

  Stream<List<ChatMessage>> watchMessages(String dealId);

  Future<void> sendMessage(String dealId, String text);
}
