import 'package:flutter/foundation.dart';

import 'deal_status.dart';
import 'fees.dart';
import 'money.dart';
import 'trust_score.dart';
import 'verification_level.dart';

/// What is being traded. Drives iconography, the evidence checklist a dispute
/// agent sees, and eventually the risk model — a ₦2m "phone" deal between two
/// week-old accounts deserves more scrutiny than a ₦2m invoice between two
/// verified businesses.
///
/// There is deliberately no "digital product" category. Social media accounts
/// break the platforms' rules and a seller can recover one after release;
/// courses, software licences and domains are hard to prove delivered and
/// attract piracy. None of them can be settled fairly in a dispute.
enum DealCategory {
  physicalGoods('Physical goods', 'Phones, laptops, electronics, clothing'),
  freelanceService('Freelance service', 'Design, code, writing, video, ads'),
  vehicle('Vehicle', 'Cars, bikes, parts — pending inspection'),
  realEstate('Property', 'Land, rent, agency fees, documents'),
  construction('Construction', 'Milestone-based project payments'),
  other('Other', 'Anything else two people agree on');

  const DealCategory(this.label, this.hint);
  final String label;
  final String hint;
}

/// Who pays SafeDeal's fee. 50/50 by default. Whoever creates the deal can
/// change it (say the vendor offers to cover it all), and the other side
/// agrees to it by accepting the terms. Agreed up front, because discovering
/// it at payout is how marketplaces earn their first one-star reviews.
enum FeePayer {
  split('Split 50/50'),
  buyer('Buyer pays the fee'),
  seller('Vendor pays the fee');

  const FeePayer(this.label);
  final String label;
}

/// The other side of a deal, as much of them as you're allowed to see.
///
/// A snapshot rather than a live `SdUser` reference: the trust score shown on a
/// completed deal should be the score *at the time you agreed to it*, not
/// today's. Otherwise the record of why you trusted someone silently rewrites
/// itself.
@immutable
class DealParty {
  const DealParty({
    required this.userId,
    required this.displayName,
    required this.verification,
    required this.trustScore,
    this.avatarUrl,
  });

  final String userId;
  final String displayName;
  final VerificationLevel verification;
  final TrustScore trustScore;
  final String? avatarUrl;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

/// One stage of a staged payout (construction, long freelance engagements).
@immutable
class DealMilestone {
  const DealMilestone({
    required this.id,
    required this.title,
    required this.amount,
    this.releasedAt,
  });

  final String id;
  final String title;
  final Money amount;
  final DateTime? releasedAt;

  bool get isReleased => releasedAt != null;
}

/// An escrow agreement between two parties.
@immutable
class Deal {
  const Deal({
    required this.id,
    required this.reference,
    required this.title,
    required this.description,
    required this.category,
    required this.amount,
    required this.status,
    required this.buyer,
    required this.seller,
    required this.currentUserIsBuyer,
    required this.createdAt,
    this.feePayer = FeePayer.split,
    this.milestones = const [],
    this.fundedAt,
    this.deliveredAt,
    this.deliveryDeadline,
    this.preDisputeStatus,
    this.inspectionWindow = const Duration(days: 3),
    this.lateDeliveryReportedAt,
  });

  /// How long after a missed delivery date a buyer becomes due a refund.
  static const lateDeliveryGrace = Duration(hours: 48);


  final String id;

  /// Human-quotable identifier, e.g. `SD-4K2M9P`. What people paste into a
  /// WhatsApp thread, so it must be short and unambiguous when read aloud.
  final String reference;

  final String title;
  final String description;
  final DealCategory category;

  /// The agreed price of the goods or service. Fees sit on top of, or come out
  /// of, this figure depending on [feePayer] — it is never silently altered.
  final Money amount;

  final DealStatus status;
  final DealParty buyer;
  final DealParty seller;

  /// Which side of this deal the signed-in user is on. Nearly every screen
  /// branches on it: the same deal reads "you'll receive" or "you'll pay".
  final bool currentUserIsBuyer;

  final DateTime createdAt;
  final FeePayer feePayer;
  final List<DealMilestone> milestones;

  /// When the buyer's money entered escrow.
  final DateTime? fundedAt;

  /// When the seller marked the goods or work delivered. Distinct from
  /// [fundedAt]: a construction deal may be funded months before anything is
  /// handed over, and the inspection clock must start at handover.
  final DateTime? deliveredAt;

  final DateTime? deliveryDeadline;

  /// The state this deal was in when a dispute opened.
  ///
  /// Set only while [status] is `disputed`. Withdrawing a dispute must put the
  /// deal back exactly where it was — a deal disputed from `funded` has not
  /// been delivered, and resuming it as `delivered` would hand the seller an
  /// inspection clock they never earned.
  final DealStatus? preDisputeStatus;

  /// How long the buyer has to inspect before auto-release.
  final Duration inspectionWindow;

  /// When the buyer told SafeDeal the vendor missed [deliveryDeadline].
  final DateTime? lateDeliveryReportedAt;

  /// When a late-delivery refund becomes due: 48 hours after the agreed
  /// delivery date. Null if the deal has no delivery date.
  DateTime? get lateRefundDueAt => deliveryDeadline?.add(lateDeliveryGrace);

  /// Money is held, nothing has been delivered, and the delivery date passed.
  bool isOverdue(DateTime now) =>
      status == DealStatus.funded &&
      deliveryDeadline != null &&
      now.isAfter(deliveryDeadline!);

  /// The buyer may report a late delivery once, after the delivery date.
  bool canReportLateDelivery(DateTime now) =>
      currentUserIsBuyer && isOverdue(now) && lateDeliveryReportedAt == null;

  /// Reported late, and the 48-hour grace has run out with nothing delivered.
  /// An admin can now refund the buyer. If the vendor marks it delivered in
  /// the meantime the deal leaves `funded` and this turns false.
  bool isLateRefundDue(DateTime now) =>
      isOverdue(now) &&
      lateDeliveryReportedAt != null &&
      !now.isBefore(lateRefundDueAt!);

  DealParty get counterparty => currentUserIsBuyer ? seller : buyer;
  DealParty get self => currentUserIsBuyer ? buyer : seller;

  bool get isMilestoneBased => milestones.isNotEmpty;

  /// The whole fee for this deal's size, before it is split.
  Money get fullFee => FeeSchedule.feeFor(amount);

  /// Who pays what of the fee on a deal of [amount]. The one place the split
  /// is worked out, so the create-deal review and the deal itself can never
  /// disagree.
  static ({Money buyer, Money seller}) feeShares(Money amount, FeePayer payer) {
    final fee = FeeSchedule.feeFor(amount);
    // `allocate` guarantees the two halves sum back to the whole fee.
    return switch (payer) {
      FeePayer.buyer => (buyer: fee, seller: Money.zero),
      FeePayer.seller => (buyer: Money.zero, seller: fee),
      FeePayer.split => (
          buyer: fee.allocate(2).first,
          seller: fee.allocate(2).last,
        ),
    };
  }

  /// The buyer's share of the fee.
  Money get buyerFee => feeShares(amount, feePayer).buyer;

  /// The vendor's share of the fee.
  Money get sellerFee => feeShares(amount, feePayer).seller;

  /// What SafeDeal actually earns on this deal.
  Money get platformFee => buyerFee + sellerFee;

  /// Total debited from the buyer.
  Money get buyerPays => amount + buyerFee;

  /// Total credited to the seller on release.
  Money get sellerReceives => amount - sellerFee;

  /// What the signed-in user's own bottom line is.
  Money get yourAmount => currentUserIsBuyer ? buyerPays : sellerReceives;

  /// Money currently under SafeDeal's custody for this deal.
  Money get amountInEscrow => status.holdsFunds ? buyerPays : Money.zero;

  /// When funds auto-release if the buyer neither confirms nor disputes.
  ///
  /// Without this a buyer could hold a seller's payment hostage indefinitely by
  /// simply never pressing the button. The window is the seller's protection,
  /// exactly as escrow is the buyer's.
  DateTime? get autoReleaseAt {
    if (status != DealStatus.delivered) return null;
    final delivered = deliveredAt;
    if (delivered == null) return null;
    return delivered.add(inspectionWindow);
  }

  /// Guarded transition. Returns the advanced deal, or throws if the move is
  /// illegal — a caller trying to release funds from an unfunded deal is a bug
  /// we want loud, not a silent no-op.
  Deal transitionTo(DealStatus next) {
    if (!status.canTransitionTo(next)) {
      throw StateError(
        'Illegal deal transition: ${status.name} -> ${next.name} '
        'on deal $reference. Legal moves: '
        '${status.allowedTransitions.map((s) => s.name).join(', ')}',
      );
    }

    final leavingDispute = status == DealStatus.disputed;
    final isResumption =
        leavingDispute && DealStatus.disputableFrom.contains(next);

    // `disputed` lists both resumable states as legal, because the enum has no
    // memory. Only one of them is correct for this particular deal.
    if (isResumption && next != preDisputeStatus) {
      throw StateError(
        'Cannot resume $reference as ${next.name}: the dispute was opened from '
        '${preDisputeStatus?.name ?? 'an unrecorded state'}.',
      );
    }

    final enteringDispute = next == DealStatus.disputed;

    final now = DateTime.now();
    return _withStatus(
      status: next,
      // Stamp the clock the moment each event actually happens; these two
      // timestamps are what the auto-release job and the dispute team read.
      fundedAt: next == DealStatus.funded ? now : fundedAt,
      deliveredAt: next == DealStatus.delivered ? now : deliveredAt,
      // Remember where we came from on the way in; forget it on the way out,
      // so a later dispute cannot resume into a stale state.
      preDisputeStatus: enteringDispute
          ? status
          : leavingDispute
              ? null
              : preDisputeStatus,
    );
  }

  /// [copyWith] cannot clear a nullable field — passing null there means
  /// "keep the current value". Leaving a dispute must actually clear
  /// [preDisputeStatus], so the transition writes through this instead.
  Deal _withStatus({
    required DealStatus status,
    required DateTime? fundedAt,
    required DateTime? deliveredAt,
    required DealStatus? preDisputeStatus,
  }) =>
      Deal(
        id: id,
        reference: reference,
        title: title,
        description: description,
        category: category,
        amount: amount,
        status: status,
        buyer: buyer,
        seller: seller,
        currentUserIsBuyer: currentUserIsBuyer,
        createdAt: createdAt,
        feePayer: feePayer,
        milestones: milestones,
        fundedAt: fundedAt,
        deliveredAt: deliveredAt,
        deliveryDeadline: deliveryDeadline,
        preDisputeStatus: preDisputeStatus,
        inspectionWindow: inspectionWindow,
        lateDeliveryReportedAt: lateDeliveryReportedAt,
      );

  Deal copyWith({
    String? title,
    String? description,
    DealCategory? category,
    Money? amount,
    DealStatus? status,
    FeePayer? feePayer,
    List<DealMilestone>? milestones,
    DateTime? fundedAt,
    DateTime? deliveredAt,
    DateTime? deliveryDeadline,
    DateTime? lateDeliveryReportedAt,
  }) =>
      Deal(
        id: id,
        reference: reference,
        title: title ?? this.title,
        description: description ?? this.description,
        category: category ?? this.category,
        amount: amount ?? this.amount,
        status: status ?? this.status,
        buyer: buyer,
        seller: seller,
        currentUserIsBuyer: currentUserIsBuyer,
        createdAt: createdAt,
        feePayer: feePayer ?? this.feePayer,
        milestones: milestones ?? this.milestones,
        fundedAt: fundedAt ?? this.fundedAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        deliveryDeadline: deliveryDeadline ?? this.deliveryDeadline,
        preDisputeStatus: preDisputeStatus,
        inspectionWindow: inspectionWindow,
        lateDeliveryReportedAt:
            lateDeliveryReportedAt ?? this.lateDeliveryReportedAt,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Deal &&
          other.id == id &&
          other.status == status &&
          other.lateDeliveryReportedAt == lateDeliveryReportedAt;

  @override
  int get hashCode => Object.hash(id, status, lateDeliveryReportedAt);

  @override
  String toString() => 'Deal($reference, ${status.name})';
}
