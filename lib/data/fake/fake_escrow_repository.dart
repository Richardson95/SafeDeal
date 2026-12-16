import 'dart:async';
import 'dart:math';

import '../../core/utils/formatters.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/deal.dart';
import '../../domain/models/deal_event.dart';
import '../../domain/models/deal_status.dart';
import '../../domain/models/dispute.dart';
import '../../domain/models/fees.dart';
import '../../domain/models/money.dart';
import '../../domain/models/payment_method.dart';
import '../../domain/models/trust_score.dart';
import '../../domain/models/verification_level.dart';
import '../../domain/repositories/escrow_repository.dart';

/// In-memory [EscrowRepository]. Seeds a realistic spread of deals across the
/// lifecycle so every status pill, empty state, and balance tile can be seen
/// without a backend.
///
/// Every mutation appends to the event log, exactly as the real backend must:
/// if a transition can happen without leaving an audit record here, the same
/// gap will exist in production.
class FakeEscrowRepository implements EscrowRepository {
  FakeEscrowRepository({this.latency = const Duration(milliseconds: 500)}) {
    _deals = _seedDeals();
    _events = _seedEvents(_deals);
    _disputes = _seedDisputes(_deals);
    _messages = _seedMessages(_deals);
  }

  final Duration latency;

  final _dealsCtl = StreamController<List<Deal>>.broadcast();
  final _eventsCtl = StreamController<Map<String, List<DealEvent>>>.broadcast();
  final _disputesCtl = StreamController<Map<String, Dispute>>.broadcast();
  final _messagesCtl =
      StreamController<Map<String, List<ChatMessage>>>.broadcast();

  late List<Deal> _deals;
  late Map<String, List<DealEvent>> _events;
  late Map<String, Dispute> _disputes;
  late Map<String, List<ChatMessage>> _messages;

  static const _me = 'Adaeze Okonkwo';

  /// Rulings are attributed to a named human, never to "SafeDeal". Somebody
  /// decided where your money went, and you are entitled to know who.
  static const _agentName = 'Ifeoma N. — SafeDeal Disputes';

  /// Excludes 0/O and 1/I. References get read aloud over the phone and
  /// retyped from a WhatsApp message; visually confusable glyphs turn into
  /// support tickets.
  static const _refAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  static final _rng = Random();

  static String _newReference() {
    final chars = List.generate(
      6,
      (_) => _refAlphabet[_rng.nextInt(_refAlphabet.length)],
    ).join();
    return 'SD-$chars';
  }

  static String _id(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_rng.nextInt(9999)}';

  // --- Publishing -----------------------------------------------------------

  void _publishDeals() {
    if (!_dealsCtl.isClosed) _dealsCtl.add(List.unmodifiable(_deals));
  }

  void _publishEvents() {
    if (!_eventsCtl.isClosed) _eventsCtl.add(Map.unmodifiable(_events));
  }

  void _publishDisputes() {
    if (!_disputesCtl.isClosed) _disputesCtl.add(Map.unmodifiable(_disputes));
  }

  void _publishMessages() {
    if (!_messagesCtl.isClosed) _messagesCtl.add(Map.unmodifiable(_messages));
  }

  void _appendEvent(String dealId, DealEvent event) {
    _events = {
      ..._events,
      dealId: [...?_events[dealId], event],
    };
    _publishEvents();
  }

  void _appendSystemMessage(String dealId, String text) {
    final msg = ChatMessage.system(
      id: _id('msg'),
      dealId: dealId,
      text: text,
      sentAt: DateTime.now(),
    );
    _messages = {
      ..._messages,
      dealId: [...?_messages[dealId], msg],
    };
    _publishMessages();
  }

  // --- Deals ----------------------------------------------------------------

  @override
  Stream<List<Deal>> watchDeals() async* {
    yield List.unmodifiable(_deals);
    yield* _dealsCtl.stream;
  }

  @override
  Stream<Deal> watchDeal(String dealId) => watchDeals()
      .map((all) => all.where((d) => d.id == dealId))
      .where((matches) => matches.isNotEmpty)
      .map((matches) => matches.first);

  @override
  Future<Deal> dealByReference(String reference) async {
    await Future<void>.delayed(latency);
    final normalised = reference.trim().toUpperCase();
    final match = _deals.where((d) => d.reference == normalised);
    if (match.isEmpty) throw DealNotFound(reference);
    return match.first;
  }

  @override
  Future<Deal> createDeal(DealDraft draft) async {
    await Future<void>.delayed(latency);

    // Mirrors the server-side checks. Enforced again here so the fake can't be
    // used to build a UI that assumes limits don't exist.
    if (!draft.currentUserIsBuyer && !myLevel.canSell) {
      throw const SellerNotVerified();
    }
    if (draft.amount < FeeSchedule.minimumDeal) {
      throw BelowMinimumDeal(FeeSchedule.minimumDeal);
    }
    _checkLimit(draft.amount);

    final me = _self();
    final them = DealParty(
      userId: 'usr_${draft.counterpartyContact.hashCode.abs()}',
      displayName: draft.counterpartyContact,
      verification: VerificationLevel.basic,
      trustScore: TrustScore.compute(
        completedDeals: 0,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 3,
        verification: VerificationLevel.basic,
      ),
    );

    final deal = Deal(
      id: _id('deal'),
      reference: _newReference(),
      title: draft.title,
      description: draft.description,
      category: draft.category,
      amount: draft.amount,
      status: DealStatus.pendingAcceptance,
      buyer: draft.currentUserIsBuyer ? me : them,
      seller: draft.currentUserIsBuyer ? them : me,
      currentUserIsBuyer: draft.currentUserIsBuyer,
      createdAt: DateTime.now(),
      feePayer: draft.feePayer,
      deliveryDeadline: draft.deliveryDeadline,
      inspectionWindow: draft.inspectionWindow,
    );

    _deals = [deal, ..._deals];
    _events = {
      ..._events,
      deal.id: [
        DealEvent(
          id: _id('evt'),
          type: DealEventType.created,
          at: deal.createdAt,
          actorName: _me,
        ),
        DealEvent(
          id: _id('evt'),
          type: DealEventType.sent,
          at: deal.createdAt,
          actorName: _me,
          detail: 'Sent to ${draft.counterpartyContact}',
        ),
      ],
    };
    _messages = {..._messages, deal.id: []};
    _appendSystemMessage(deal.id, 'Deal ${deal.reference} created.');

    _publishDeals();
    _publishEvents();
    return deal;
  }

  @override
  Future<Deal> advance(String dealId, DealStatus next) async {
    await Future<void>.delayed(latency);

    // Accepting is when a seller commits to a deal someone else created.
    final deal = _deals.where((d) => d.id == dealId).firstOrNull;
    if (deal != null &&
        next == DealStatus.awaitingFunding &&
        !deal.currentUserIsBuyer &&
        !myLevel.canSell) {
      throw const SellerNotVerified();
    }

    return _advanceNow(dealId, next);
  }

  void _checkLimit(Money amount) {
    if (!myLevel.permits(amount)) {
      throw LimitExceeded(myLevel.singleDealLimit ?? Money.zero);
    }
  }

  /// The transition itself, without simulated latency. Shared by [advance],
  /// [fundDeal] and the dispute methods so all of them leave identical audit
  /// trails.
  ///
  /// [actor] attributes the event. A ruling is performed by an agent, not by
  /// whichever party happened to be looking at the deal.
  Deal _advanceNow(String dealId, DealStatus next, {String? actor}) {
    final i = _deals.indexWhere((d) => d.id == dealId);
    if (i == -1) throw const DealNotFound('unknown');

    final Deal advanced;
    try {
      advanced = _deals[i].transitionTo(next);
    } on StateError catch (e) {
      throw IllegalTransition(e.message);
    }

    _deals = [..._deals]..[i] = advanced;
    _publishDeals();

    final (type, detail, amount) = switch (next) {
      DealStatus.awaitingFunding => (DealEventType.accepted, null, null),
      DealStatus.declined => (DealEventType.declined, null, null),
      DealStatus.funded => (
          DealEventType.funded,
          null,
          advanced.buyerPays,
        ),
      DealStatus.delivered => (DealEventType.delivered, null, null),
      DealStatus.completed => (
          DealEventType.released,
          null,
          advanced.sellerReceives,
        ),
      DealStatus.disputed => (DealEventType.disputeOpened, null, null),
      DealStatus.refunded => (DealEventType.refunded, null, advanced.buyerPays),
      DealStatus.cancelled => (DealEventType.cancelled, null, null),
      DealStatus.expired => (DealEventType.expired, null, null),
      _ => (DealEventType.message, null, null),
    };

    _appendEvent(
      dealId,
      DealEvent(
        id: _id('evt'),
        type: type,
        at: DateTime.now(),
        actorName: actor ?? (next == DealStatus.expired ? 'SafeDeal' : _me),
        detail: detail,
        amount: amount,
      ),
    );
    _appendSystemMessage(dealId, type.label);

    return advanced;
  }

  @override
  Future<Deal> fundDeal(String dealId, PaymentChannel channel) async {
    // Payment providers are slow. Modelling that here is the only way the
    // funding screen's loading state gets designed rather than discovered.
    await Future<void>.delayed(latency * 2);

    final deal = _deals.where((d) => d.id == dealId).firstOrNull;
    if (deal == null) throw const DealNotFound('unknown');
    // A buyer joining a seller's deal meets the limit here, not at creation.
    _checkLimit(deal.amount);

    return _advanceNow(dealId, DealStatus.funded);
  }

  @override
  Future<Deal> reportLateDelivery(String dealId) async {
    await Future<void>.delayed(latency);
    final i = _deals.indexWhere((d) => d.id == dealId);
    if (i == -1) throw const DealNotFound('unknown');

    final now = DateTime.now();
    final deal = _deals[i];
    if (!deal.canReportLateDelivery(now)) {
      throw const IllegalTransition(
        'You can report a late delivery once the delivery date has passed '
        'and the item has not been marked delivered.',
      );
    }

    final reported = deal.copyWith(lateDeliveryReportedAt: now);
    _deals = [..._deals]..[i] = reported;
    _publishDeals();

    _appendEvent(
      dealId,
      DealEvent(
        id: _id('evt'),
        type: DealEventType.lateDeliveryReported,
        at: now,
        actorName: _me,
        detail: 'Refund due ${Fmt.absolute(reported.lateRefundDueAt!)} if '
            'not delivered by then.',
      ),
    );
    _appendSystemMessage(
      dealId,
      'The buyer reported that delivery is late. If it is not delivered by '
      '${Fmt.absolute(reported.lateRefundDueAt!)}, SafeDeal will refund the '
      'buyer.',
    );
    return reported;
  }

  @override
  Future<Deal> refundLateDelivery(String dealId) async {
    await Future<void>.delayed(latency);
    if (!actingAsAgent) {
      throw const NotAuthorisedToAdjudicate(
        'Only SafeDeal staff can refund a late delivery.',
      );
    }

    final deal = _deals.where((d) => d.id == dealId).firstOrNull;
    if (deal == null) throw const DealNotFound('unknown');
    if (!deal.isLateRefundDue(DateTime.now())) {
      throw const IllegalTransition(
        'This refund is not due: the buyer must report the late delivery, and '
        '48 hours must pass after the delivery date with nothing delivered.',
      );
    }

    return _advanceNow(dealId, DealStatus.refunded, actor: _agentName);
  }

  @override
  Stream<List<DealEvent>> watchEvents(String dealId) async* {
    yield List.unmodifiable(_events[dealId] ?? const []);
    yield* _eventsCtl.stream
        .map((all) => List<DealEvent>.unmodifiable(all[dealId] ?? const []));
  }

  // --- Disputes -------------------------------------------------------------

  @override
  Stream<Dispute?> watchDispute(String dealId) async* {
    yield _disputes[dealId];
    yield* _disputesCtl.stream.map((all) => all[dealId]);
  }

  @override
  Future<Dispute> openDispute(String dealId, DisputeDraft draft) async {
    await Future<void>.delayed(latency);

    final i = _deals.indexWhere((d) => d.id == dealId);
    if (i == -1) throw const DealNotFound('unknown');
    final deal = _deals[i];

    if (_disputes.containsKey(dealId)) {
      throw const DisputeNotAllowed('This deal is already in dispute.');
    }
    if (!deal.status.canTransitionTo(DealStatus.disputed)) {
      throw DisputeNotAllowed(
        'A deal that is ${deal.status.label.toLowerCase()} cannot be disputed.',
      );
    }

    final dispute = Dispute(
      id: _id('dsp'),
      dealId: dealId,
      reason: draft.reason,
      description: draft.description,
      openedByName: _me,
      openedByIsBuyer: deal.currentUserIsBuyer,
      openedAt: DateTime.now(),
      status: DisputeStatus.awaitingEvidence,
      evidence: draft.evidence,
    );

    _disputes = {..._disputes, dealId: dispute};
    _publishDisputes();

    // Freezing the funds and recording the dispute must happen together.
    _advanceNow(dealId, DealStatus.disputed);

    return dispute;
  }

  @override
  Future<Dispute> addEvidence(String dealId, EvidenceDraft draft) async {
    // Uploads are slow. Modelling that is the only way the progress state on
    // the evidence tile gets designed rather than discovered on 3G.
    await Future<void>.delayed(latency * 2);

    final dispute = _disputes[dealId];
    if (dispute == null) {
      throw const DisputeNotAllowed('This deal is not in dispute.');
    }
    if (!dispute.status.acceptsEvidence) {
      throw const DisputeNotAllowed(
        'The evidence window for this dispute has closed.',
      );
    }

    final file = draft.file;
    if (file != null && !file.isUploaded) {
      throw const DisputeNotAllowed(
        'That file has not finished uploading. Try attaching it again.',
      );
    }

    final deal = _deals.firstWhere((d) => d.id == dealId);
    final evidence = Evidence(
      id: _id('ev'),
      kind: draft.kind,
      label: draft.label,
      submittedBy: _me,
      submittedByIsBuyer: deal.currentUserIsBuyer,
      submittedAt: DateTime.now(),
      file: draft.file,
      note: draft.note,
      platform: draft.platform,
    );

    final updated = dispute.copyWith(
      evidence: [...dispute.evidence, evidence],
    );
    _disputes = {..._disputes, dealId: updated};
    _publishDisputes();

    _appendEvent(
      dealId,
      DealEvent(
        id: _id('evt'),
        type: DealEventType.evidenceAdded,
        at: evidence.submittedAt,
        actorName: evidence.submittedBy,
        detail: '${evidence.kind.label}: ${evidence.label}',
      ),
    );

    return updated;
  }

  @override
  Future<Dispute> withdrawDispute(String dealId) async {
    await Future<void>.delayed(latency);

    final dispute = _disputes[dealId];
    if (dispute == null) {
      throw const DisputeNotAllowed('This deal is not in dispute.');
    }
    if (dispute.status.isResolved) {
      throw const DisputeNotAllowed('This dispute is already closed.');
    }

    final deal = _deals.firstWhere((d) => d.id == dealId);

    // Only the claimant may drop their own claim. Letting the accused withdraw
    // it for them would be a quiet way to kill a valid dispute.
    if (dispute.openedByIsBuyer != deal.currentUserIsBuyer) {
      throw const DisputeNotAllowed(
        'Only the person who opened this dispute can withdraw it.',
      );
    }

    final resumeTo = deal.preDisputeStatus;
    if (resumeTo == null) {
      throw const DisputeNotAllowed(
        'We cannot tell what state this deal was in. Contact support.',
      );
    }

    final updated = dispute.copyWith(
      status: DisputeStatus.withdrawn,
      resolvedAt: DateTime.now(),
    );
    _disputes = {..._disputes, dealId: updated};
    _publishDisputes();

    // Unfreeze, resuming exactly where the deal left off.
    _advanceNow(dealId, resumeTo);
    _appendSystemMessage(dealId, 'Dispute withdrawn. The deal has resumed.');

    return updated;
  }

  @override
  Future<Dispute> moveToReview(String dealId) async {
    await Future<void>.delayed(latency);

    final dispute = _disputes[dealId];
    if (dispute == null) {
      throw const DisputeNotAllowed('This deal is not in dispute.');
    }
    if (!dispute.status.isAdjudicable) {
      throw const DisputeNotAllowed('This dispute is already closed.');
    }

    final updated = dispute.copyWith(status: DisputeStatus.underReview);
    _disputes = {..._disputes, dealId: updated};
    _publishDisputes();
    _appendSystemMessage(
      dealId,
      'Evidence window closed. An agent is reviewing this dispute.',
    );
    return updated;
  }

  // --- Adjudication ---------------------------------------------------------

  /// Flipped by the fake auth repo when the demo agent signs in. The real
  /// implementation reads the role from the session, and the server checks it
  /// again before moving a single kobo.
  bool actingAsAgent = false;

  /// The signed-in user's verification level, mirrored like [actingAsAgent].
  VerificationLevel myLevel = VerificationLevel.identity;

  @override
  Stream<List<Dispute>> watchAdjudicationQueue() async* {
    List<Dispute> queue(Map<String, Dispute> all) {
      if (!actingAsAgent) return const [];
      final open = all.values.where((d) => d.status.isAdjudicable).toList()
        ..sort((a, b) => a.openedAt.compareTo(b.openedAt));
      // Oldest first: the person who has been waiting longest for their money
      // is the one who gets seen next.
      return List.unmodifiable(open);
    }

    yield queue(_disputes);
    yield* _disputesCtl.stream.map(queue);
  }

  @override
  Future<Dispute> resolveDispute(
    String dealId, {
    required DisputeOutcome outcome,
    required String rationale,
  }) async {
    await Future<void>.delayed(latency);

    if (!actingAsAgent) {
      throw const NotAuthorisedToAdjudicate(
        'Only a SafeDeal dispute agent can rule on a dispute.',
      );
    }

    final dispute = _disputes[dealId];
    if (dispute == null) {
      throw const DisputeNotAllowed('This deal is not in dispute.');
    }
    if (!dispute.status.isAdjudicable) {
      throw const DisputeNotAllowed('This dispute has already been decided.');
    }
    if (rationale.trim().length < DisputeResolution.minimumRationaleLength) {
      throw const NotAuthorisedToAdjudicate(
        'A ruling needs a written reason both parties can read.',
      );
    }

    final resolution = DisputeResolution(
      outcome: outcome,
      rationale: rationale.trim(),
      agentName: _agentName,
      decidedAt: DateTime.now(),
    );

    final updated = dispute.copyWith(
      status: outcome.resultingStatus,
      resolution: resolution,
      resolvedAt: resolution.decidedAt,
    );
    _disputes = {..._disputes, dealId: updated};
    _publishDisputes();

    // The ruling and the money must move together. `_advanceNow` appends the
    // ledger event; doing it in the opposite order would leave a window in
    // which the dispute reads "resolved" while the funds are still frozen.
    final next = switch (outcome) {
      DisputeOutcome.forBuyer => DealStatus.refunded,
      DisputeOutcome.forSeller => DealStatus.completed,
    };
    _advanceNow(dealId, next, actor: _agentName);

    _appendEvent(
      dealId,
      DealEvent(
        id: _id('evt'),
        type: DealEventType.disputeResolved,
        at: resolution.decidedAt,
        actorName: _agentName,
        detail: '${outcome.label}. ${resolution.rationale}',
      ),
    );
    _appendSystemMessage(dealId, 'Dispute resolved: ${outcome.label}.');

    return updated;
  }

  // --- Messages -------------------------------------------------------------

  @override
  Stream<List<ChatMessage>> watchMessages(String dealId) async* {
    yield List.unmodifiable(_messages[dealId] ?? const []);
    yield* _messagesCtl.stream
        .map((all) => List<ChatMessage>.unmodifiable(all[dealId] ?? const []));
  }

  @override
  Future<void> sendMessage(String dealId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final message = ChatMessage(
      id: _id('msg'),
      dealId: dealId,
      senderName: _me,
      sentByMe: true,
      text: trimmed,
      sentAt: DateTime.now(),
    );

    _messages = {
      ..._messages,
      dealId: [...?_messages[dealId], message],
    };
    _publishMessages();

    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  void dispose() {
    _dealsCtl.close();
    _eventsCtl.close();
    _disputesCtl.close();
    _messagesCtl.close();
  }

  // --- Seed data ------------------------------------------------------------

  static DealParty _self() => DealParty(
        userId: 'usr_demo',
        displayName: _me,
        verification: VerificationLevel.identity,
        trustScore: TrustScore.compute(
          completedDeals: 23,
          disputesLost: 0,
          disputesWon: 1,
          accountAgeDays: 428,
          verification: VerificationLevel.identity,
        ),
      );

  static DealParty _party(
    String name, {
    required int deals,
    required int ageDays,
    VerificationLevel level = VerificationLevel.identity,
    int lost = 0,
    int won = 0,
  }) =>
      DealParty(
        userId: 'usr_${name.hashCode.abs()}',
        displayName: name,
        verification: level,
        trustScore: TrustScore.compute(
          completedDeals: deals,
          disputesLost: lost,
          disputesWon: won,
          accountAgeDays: ageDays,
          verification: level,
        ),
      );

  static List<Deal> _seedDeals() {
    final now = DateTime.now();
    final me = _self();

    return [
      Deal(
        id: 'deal_1',
        reference: 'SD-7K2M9P',
        title: 'iPhone 15 Pro Max — 256GB',
        description:
            'Space Black, unlocked, 94% battery health. Includes original box '
            'and charger. Buyer inspects on delivery in Ikeja.',
        category: DealCategory.physicalGoods,
        amount: Money.fromMajor(985000),
        status: DealStatus.funded,
        buyer: me,
        seller: _party('Chinedu Eze', deals: 47, ageDays: 690),
        currentUserIsBuyer: true,
        createdAt: now.subtract(const Duration(days: 2)),
        fundedAt: now.subtract(const Duration(days: 1)),
        deliveryDeadline: now.add(const Duration(days: 3)),
      ),
      Deal(
        id: 'deal_2',
        reference: 'SD-3XQ8VD',
        title: 'Brand identity & logo system',
        description:
            'Full identity: logo, type scale, colour palette, brand guide PDF. '
            'Two revision rounds included.',
        category: DealCategory.freelanceService,
        amount: Money.fromMajor(450000),
        status: DealStatus.delivered,
        buyer: _party('Bella Nwosu', deals: 12, ageDays: 210),
        seller: me,
        currentUserIsBuyer: false,
        createdAt: now.subtract(const Duration(days: 14)),
        fundedAt: now.subtract(const Duration(days: 12)),
        deliveredAt: now.subtract(const Duration(days: 1)),
        feePayer: FeePayer.split,
      ),
      Deal(
        id: 'deal_3',
        reference: 'SD-9LM4TR',
        title: 'Toyota Corolla 2015 — pending inspection',
        description:
            'Registered, first body. Release contingent on the mechanic report '
            'from AutoCheck Lagos.',
        category: DealCategory.vehicle,
        amount: Money.fromMajor(1900000),
        status: DealStatus.awaitingFunding,
        buyer: me,
        seller: _party(
          'Lagos Auto Hub Ltd',
          deals: 130,
          ageDays: 1100,
          level: VerificationLevel.business,
        ),
        currentUserIsBuyer: true,
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
      Deal(
        id: 'deal_4',
        reference: 'SD-2WD6HK',
        title: 'MacBook Air M2 — 512GB',
        description:
            'Seller shipped a 256GB unit, not the 512GB we agreed. Evidence '
            'uploaded: chat log, listing screenshot, unboxing video.',
        category: DealCategory.physicalGoods,
        amount: Money.fromMajor(1150000),
        status: DealStatus.disputed,
        buyer: me,
        seller: _party(
          'Kola Adeyemi',
          deals: 3,
          ageDays: 21,
          level: VerificationLevel.basic,
          lost: 2,
        ),
        currentUserIsBuyer: true,
        createdAt: now.subtract(const Duration(days: 9)),
        fundedAt: now.subtract(const Duration(days: 8)),
        deliveredAt: now.subtract(const Duration(days: 3)),
      ),
      Deal(
        id: 'deal_5',
        reference: 'SD-6RB3YF',
        title: 'Landing page + checkout build',
        description: 'Next.js marketing site with Paystack checkout.',
        category: DealCategory.freelanceService,
        amount: Money.fromMajor(320000),
        status: DealStatus.completed,
        buyer: _party('Tunde Bakare', deals: 31, ageDays: 500),
        seller: me,
        currentUserIsBuyer: false,
        createdAt: now.subtract(const Duration(days: 40)),
        fundedAt: now.subtract(const Duration(days: 38)),
        deliveredAt: now.subtract(const Duration(days: 34)),
      ),
      Deal(
        id: 'deal_6',
        reference: 'SD-8NC5JQ',
        title: 'Mini flat — Yaba (annual rent)',
        description:
            'Rent held in escrow until the tenancy agreement is signed and '
            'keys are handed over.',
        category: DealCategory.realEstate,
        amount: Money.fromMajor(1800000),
        status: DealStatus.pendingAcceptance,
        buyer: me,
        seller: _party(
          'Prime Shelter Realty',
          deals: 88,
          ageDays: 900,
          level: VerificationLevel.business,
        ),
        currentUserIsBuyer: true,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      // Late: the delivery date passed yesterday and nothing has arrived, so
      // the buyer can report it and watch the 48-hour refund countdown.
      Deal(
        id: 'deal_7',
        reference: 'SD-3PV8KW',
        title: 'Ankara fabric — 6 yards x 4',
        description:
            'Four 6-yard bundles of Ankara print fabric, as shown in the '
            'Instagram post. Delivery to Surulere by dispatch rider.',
        category: DealCategory.physicalGoods,
        amount: Money.fromMajor(48000),
        status: DealStatus.funded,
        buyer: me,
        seller: _party(
          'Zainab Fabrics',
          deals: 6,
          ageDays: 120,
          level: VerificationLevel.identity,
        ),
        currentUserIsBuyer: true,
        feePayer: FeePayer.split,
        createdAt: now.subtract(const Duration(days: 5)),
        fundedAt: now.subtract(const Duration(days: 5)),
        deliveryDeadline: now.subtract(const Duration(hours: 20)),
      ),
    ];
  }

  /// Reconstructs a plausible history for each seeded deal, so the timeline on
  /// the detail screen is never empty on first launch.
  static Map<String, List<DealEvent>> _seedEvents(List<Deal> deals) {
    final events = <String, List<DealEvent>>{};

    for (final d in deals) {
      final log = <DealEvent>[
        DealEvent(
          id: 'evt_${d.id}_created',
          type: DealEventType.created,
          at: d.createdAt,
          actorName: d.currentUserIsBuyer ? _me : d.buyer.displayName,
        ),
        DealEvent(
          id: 'evt_${d.id}_sent',
          type: DealEventType.sent,
          at: d.createdAt.add(const Duration(minutes: 1)),
          actorName: d.currentUserIsBuyer ? _me : d.buyer.displayName,
        ),
      ];

      if (d.status != DealStatus.pendingAcceptance) {
        log.add(DealEvent(
          id: 'evt_${d.id}_accepted',
          type: DealEventType.accepted,
          at: d.createdAt.add(const Duration(hours: 1)),
          actorName: d.seller.displayName,
        ));
      }

      if (d.fundedAt != null) {
        log.add(DealEvent(
          id: 'evt_${d.id}_funded',
          type: DealEventType.funded,
          at: d.fundedAt!,
          actorName: d.buyer.displayName,
          amount: d.buyerPays,
        ));
      }

      if (d.deliveredAt != null) {
        log.add(DealEvent(
          id: 'evt_${d.id}_delivered',
          type: DealEventType.delivered,
          at: d.deliveredAt!,
          actorName: d.seller.displayName,
        ));
      }

      if (d.status == DealStatus.completed) {
        log.add(DealEvent(
          id: 'evt_${d.id}_released',
          type: DealEventType.released,
          at: d.deliveredAt!.add(const Duration(days: 1)),
          actorName: d.buyer.displayName,
          amount: d.sellerReceives,
        ));
      }

      if (d.status == DealStatus.disputed) {
        log.add(DealEvent(
          id: 'evt_${d.id}_disputed',
          type: DealEventType.disputeOpened,
          at: d.deliveredAt!.add(const Duration(hours: 4)),
          actorName: d.buyer.displayName,
          detail: 'Not as described',
        ));
        log.add(DealEvent(
          id: 'evt_${d.id}_evidence',
          type: DealEventType.evidenceAdded,
          at: d.deliveredAt!.add(const Duration(hours: 5)),
          actorName: d.buyer.displayName,
          detail: 'Video: Unboxing showing 256GB label',
        ));
      }

      events[d.id] = log..sort((a, b) => a.at.compareTo(b.at));
    }
    return events;
  }

  static Map<String, Dispute> _seedDisputes(List<Deal> deals) {
    final disputed = deals.where((d) => d.status == DealStatus.disputed);
    return {
      for (final d in disputed)
        d.id: Dispute(
          id: 'dsp_${d.id}',
          dealId: d.id,
          reason: DisputeReason.notAsDescribed,
          description:
              'I paid for the 512GB model and the listing said 512GB. The unit '
              'that arrived is 256GB. I have the original chat and an unboxing '
              'video showing the label.',
          openedByName: _me,
          openedByIsBuyer: true,
          openedAt: d.deliveredAt!.add(const Duration(hours: 4)),
          status: DisputeStatus.awaitingEvidence,
          // Both sides represented, so the console has a real decision to make
          // rather than a formality to rubber-stamp.
          evidence: [
            Evidence(
              id: 'ev_1',
              kind: EvidenceKind.video,
              label: 'Unboxing showing 256GB label',
              submittedBy: _me,
              submittedByIsBuyer: true,
              submittedAt: d.deliveredAt!.add(const Duration(hours: 5)),
            ),
            Evidence(
              id: 'ev_2',
              kind: EvidenceKind.screenshot,
              label: 'Original listing stating 512GB',
              submittedBy: _me,
              submittedByIsBuyer: true,
              submittedAt: d.deliveredAt!.add(const Duration(hours: 5)),
            ),
            Evidence(
              id: 'ev_2b',
              kind: EvidenceKind.chat,
              platform: ChatPlatform.whatsapp,
              label: 'Seller confirming "512GB, brand new"',
              submittedBy: _me,
              submittedByIsBuyer: true,
              submittedAt: d.deliveredAt!.add(const Duration(hours: 5)),
            ),
            Evidence(
              id: 'ev_3',
              kind: EvidenceKind.screenshot,
              label: 'My listing, which says 256GB',
              submittedBy: d.seller.displayName,
              submittedByIsBuyer: false,
              submittedAt: d.deliveredAt!.add(const Duration(hours: 20)),
            ),
            Evidence(
              id: 'ev_4',
              kind: EvidenceKind.trackingNumber,
              label: 'GIG-LOS-88420193',
              submittedBy: d.seller.displayName,
              submittedByIsBuyer: false,
              submittedAt: d.deliveredAt!.add(const Duration(hours: 20)),
              note: 'Delivered and signed for on the agreed date.',
            ),
          ],
        ),
    };
  }

  static Map<String, List<ChatMessage>> _seedMessages(List<Deal> deals) {
    final now = DateTime.now();
    final map = <String, List<ChatMessage>>{};

    for (final d in deals) {
      map[d.id] = [
        ChatMessage.system(
          id: 'msg_${d.id}_0',
          dealId: d.id,
          text: 'Deal ${d.reference} created.',
          sentAt: d.createdAt,
        ),
      ];
    }

    map['deal_1'] = [
      ...map['deal_1']!,
      ChatMessage(
        id: 'msg_1_1',
        dealId: 'deal_1',
        senderName: 'Chinedu Eze',
        sentByMe: false,
        text: 'Good afternoon. The phone is ready, box and charger included.',
        sentAt: now.subtract(const Duration(days: 1, hours: 4)),
      ),
      ChatMessage(
        id: 'msg_1_2',
        dealId: 'deal_1',
        senderName: _me,
        sentByMe: true,
        text: 'Perfect. I have funded the escrow. Please send it to Ikeja.',
        sentAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      ChatMessage.system(
        id: 'msg_1_3',
        dealId: 'deal_1',
        text: 'Funds deposited into escrow.',
        sentAt: now.subtract(const Duration(days: 1)),
      ),
      ChatMessage(
        id: 'msg_1_4',
        dealId: 'deal_1',
        senderName: 'Chinedu Eze',
        sentByMe: false,
        text: 'Dispatched. Rider will arrive tomorrow before noon.',
        sentAt: now.subtract(const Duration(hours: 20)),
        attachmentLabel: 'Dispatch receipt.pdf',
      ),
    ];

    map['deal_4'] = [
      ...map['deal_4']!,
      ChatMessage(
        id: 'msg_4_1',
        dealId: 'deal_4',
        senderName: _me,
        sentByMe: true,
        text: 'This is the 256GB model. We agreed 512GB.',
        sentAt: now.subtract(const Duration(days: 3)),
      ),
      ChatMessage(
        id: 'msg_4_2',
        dealId: 'deal_4',
        senderName: 'Kola Adeyemi',
        sentByMe: false,
        text: 'The listing said 256GB. You misread it.',
        sentAt: now.subtract(const Duration(days: 3)),
      ),
      ChatMessage.system(
        id: 'msg_4_3',
        dealId: 'deal_4',
        text: 'Dispute opened. Funds are frozen pending review.',
        sentAt: now.subtract(const Duration(days: 2, hours: 20)),
      ),
    ];

    return map;
  }
}
