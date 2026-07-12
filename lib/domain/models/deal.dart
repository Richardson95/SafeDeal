import 'package:flutter/foundation.dart';

import 'deal_status.dart';
import 'money.dart';
import 'trust_score.dart';
import 'verification_level.dart';

/// What is being traded. Drives iconography, the evidence checklist a dispute
/// agent sees, and eventually the risk model — a ₦2m "phone" deal between two
/// week-old accounts deserves more scrutiny than a ₦2m invoice between two
/// verified businesses.
enum DealCategory {
  physicalGoods('Physical goods', 'Phones, laptops, electronics, clothing'),
  freelanceService('Freelance service', 'Design, code, writing, video, ads'),
  vehicle('Vehicle', 'Cars, bikes, parts — pending inspection'),
  realEstate('Property', 'Land, rent, agency fees, documents'),
  digitalProduct('Digital product', 'Courses, software, domains, accounts'),
  construction('Construction', 'Milestone-based project payments'),
  other('Other', 'Anything else two people agree on');

  const DealCategory(this.label, this.hint);
  final String label;
  final String hint;
}

/// Who absorbs the platform fee. Agreed up front, because discovering it at
/// payout is how marketplaces earn their first one-star reviews.
enum FeePayer {
  buyer('Buyer pays the fee'),
  seller('Seller pays the fee'),
  split('Fee is split evenly');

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
    this.feeBasisPoints = defaultFeeBasisPoints,
    this.feePayer = FeePayer.buyer,
    this.milestones = const [],
    this.fundedAt,
    this.deliveredAt,
    this.deliveryDeadline,
    this.preDisputeStatus,
    this.inspectionWindow = const Duration(days: 3),
  });

  /// 2% — the headline rate from the business plan.
  static const defaultFeeBasisPoints = 200;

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
  final int feeBasisPoints;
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

  DealParty get counterparty => currentUserIsBuyer ? seller : buyer;
  DealParty get self => currentUserIsBuyer ? buyer : seller;

  bool get isMilestoneBased => milestones.isNotEmpty;

  /// The platform's cut.
  Money get platformFee => amount.percentageOf(feeBasisPoints);

  /// Total debited from the buyer.
  Money get buyerPays => switch (feePayer) {
        FeePayer.buyer => amount + platformFee,
        FeePayer.seller => amount,
        // `allocate` guarantees the two halves sum back to the whole fee, so a
        // split of an odd number of kobo never loses one.
        FeePayer.split => amount + platformFee.allocate(2).first,
      };

  /// Total credited to the seller on release.
  Money get sellerReceives => switch (feePayer) {
        FeePayer.buyer => amount,
        FeePayer.seller => amount - platformFee,
        FeePayer.split => amount - platformFee.allocate(2).last,
      };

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
        feeBasisPoints: feeBasisPoints,
        feePayer: feePayer,
        milestones: milestones,
        fundedAt: fundedAt,
        deliveredAt: deliveredAt,
        deliveryDeadline: deliveryDeadline,
        preDisputeStatus: preDisputeStatus,
        inspectionWindow: inspectionWindow,
      );

  Deal copyWith({
    String? title,
    String? description,
    DealCategory? category,
    Money? amount,
    DealStatus? status,
    int? feeBasisPoints,
    FeePayer? feePayer,
    List<DealMilestone>? milestones,
    DateTime? fundedAt,
    DateTime? deliveredAt,
    DateTime? deliveryDeadline,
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
        feeBasisPoints: feeBasisPoints ?? this.feeBasisPoints,
        feePayer: feePayer ?? this.feePayer,
        milestones: milestones ?? this.milestones,
        fundedAt: fundedAt ?? this.fundedAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        deliveryDeadline: deliveryDeadline ?? this.deliveryDeadline,
        preDisputeStatus: preDisputeStatus,
        inspectionWindow: inspectionWindow,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Deal && other.id == id && other.status == status;

  @override
  int get hashCode => Object.hash(id, status);

  @override
  String toString() => 'Deal($reference, ${status.name})';
}
