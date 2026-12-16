import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_escrow_repository.dart';
import 'package:safedeal/domain/models/deal.dart';
import 'package:safedeal/domain/models/deal_event.dart';
import 'package:safedeal/domain/models/deal_status.dart';
import 'package:safedeal/domain/models/dispute.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/payment_method.dart';
import 'package:safedeal/domain/models/trust_score.dart';
import 'package:safedeal/domain/models/verification_level.dart';
import 'package:safedeal/domain/repositories/escrow_repository.dart';

void main() {
  late FakeEscrowRepository repo;

  setUp(() => repo = FakeEscrowRepository(latency: Duration.zero));
  tearDown(() => repo.dispose());

  group('lookup', () {
    test('finds a deal by reference, case-insensitively', () async {
      final deal = await repo.dealByReference('sd-7k2m9p');
      expect(deal.reference, 'SD-7K2M9P');
    });

    test('throws DealNotFound for an unknown reference', () {
      expect(
        () => repo.dealByReference('SD-XXXXXX'),
        throwsA(isA<DealNotFound>()),
      );
    });
  });

  group('advance', () {
    test('rejects an illegal transition', () {
      // deal_3 is awaitingFunding; jumping straight to completed would release
      // funds that were never deposited.
      expect(
        () => repo.advance('deal_3', DealStatus.completed),
        throwsA(isA<IllegalTransition>()),
      );
    });

    test('a legal transition appends a ledger event with the amount',
        () async {
      final before = await repo.watchEvents('deal_3').first;
      final deal = await repo.advance('deal_3', DealStatus.funded);
      final after = await repo.watchEvents('deal_3').first;

      expect(deal.status, DealStatus.funded);
      expect(after.length, before.length + 1);

      final event = after.last;
      expect(event.type, DealEventType.funded);
      expect(event.type.isLedgerEvent, isTrue);
      expect(
        event.amount,
        deal.buyerPays,
        reason: 'the audit trail must record what actually moved',
      );
    });

    test('every state change leaves an audit record', () async {
      final start = (await repo.watchEvents('deal_3').first).length;
      await repo.advance('deal_3', DealStatus.funded);
      await repo.advance('deal_3', DealStatus.delivered);
      await repo.advance('deal_3', DealStatus.completed);

      final events = await repo.watchEvents('deal_3').first;
      expect(events.length, start + 3);
      expect(
        events.map((e) => e.type),
        containsAllInOrder([
          DealEventType.funded,
          DealEventType.delivered,
          DealEventType.released,
        ]),
      );
    });
  });

  group('fundDeal', () {
    test('funds an accepted deal by bank transfer', () async {
      // deal_6 is pendingAcceptance; accept, then fund.
      await repo.advance('deal_6', DealStatus.awaitingFunding);
      final deal = await repo.fundDeal('deal_6', PaymentChannel.bankTransfer);
      expect(deal.status, DealStatus.funded);
      expect(deal.fundedAt, isNotNull);
    });

    test('an unverified buyer cannot pay into a deal above ₦100,000', () async {
      // deal_6 is ₦1.8m. The buyer's cap applies when they pay, not only
      // when they create, because a seller may have created the deal.
      await repo.advance('deal_6', DealStatus.awaitingFunding);
      repo.myLevel = VerificationLevel.basic;
      expect(
        () => repo.fundDeal('deal_6', PaymentChannel.bankTransfer),
        throwsA(isA<LimitExceeded>()),
      );
    });

    test('funding an already-funded deal is rejected', () {
      // deal_1 is seeded as funded.
      expect(
        () => repo.fundDeal('deal_1', PaymentChannel.card),
        throwsA(isA<IllegalTransition>()),
      );
    });
  });

  group('disputes', () {
    test('opening a dispute freezes the deal and records both', () async {
      final dispute = await repo.openDispute(
        'deal_1',
        DisputeDraft(
          reason: DisputeReason.notDelivered,
          description: 'Nothing arrived after two weeks.',
        ),
      );

      expect(dispute.status, DisputeStatus.awaitingEvidence);

      final deal = await repo.watchDeal('deal_1').first;
      expect(deal.status, DealStatus.disputed);
      expect(
        deal.status.holdsFunds,
        isTrue,
        reason: 'a disputed deal still holds the money',
      );

      final events = await repo.watchEvents('deal_1').first;
      expect(events.last.type, DealEventType.disputeOpened);
    });

    test('a deal cannot be disputed twice', () async {
      // deal_4 is seeded already disputed.
      expect(
        () => repo.openDispute(
          'deal_4',
          DisputeDraft(reason: DisputeReason.other, description: 'again'),
        ),
        throwsA(isA<DisputeNotAllowed>()),
      );
    });

    test('a completed deal cannot be disputed', () {
      expect(
        () => repo.openDispute(
          'deal_5',
          DisputeDraft(reason: DisputeReason.other, description: 'too late'),
        ),
        throwsA(isA<DisputeNotAllowed>()),
      );
    });

    test('evidence is appended and logged', () async {
      final before = (await repo.watchDispute('deal_4').first)!;
      final updated = await repo.addEvidence(
        'deal_4',
        EvidenceDraft(
          kind: EvidenceKind.receipt,
          label: 'Bank receipt',
        ),
      );

      expect(updated.evidence.length, before.evidence.length + 1);

      final events = await repo.watchEvents('deal_4').first;
      expect(events.last.type, DealEventType.evidenceAdded);
    });

    test('refuses a file that was never uploaded', () {
      expect(
        () => repo.addEvidence(
          'deal_4',
          EvidenceDraft(
            kind: EvidenceKind.chat,
            label: 'WhatsApp chat',
            platform: ChatPlatform.whatsapp,
            file: const StoredFile(
              path: '/private/evidence/a.jpg',
              sizeBytes: 1024,
              mimeType: 'image/jpeg',
            ),
          ),
        ),
        throwsA(isA<DisputeNotAllowed>()),
      );
    });

    test('keeps where a chat took place', () async {
      final updated = await repo.addEvidence(
        'deal_4',
        EvidenceDraft(
          kind: EvidenceKind.chat,
          label: 'Instagram chat',
          platform: ChatPlatform.instagram,
          file: const StoredFile(
            path: '/private/evidence/a.jpg',
            sizeBytes: 1024,
            mimeType: 'image/jpeg',
            remoteId: 'evd_test',
          ),
        ),
      );

      final added = updated.evidence.last;
      expect(added.kind, EvidenceKind.chat);
      expect(added.platform, ChatPlatform.instagram);
      expect(added.file!.isUploaded, isTrue);
    });
  });

  group('messages', () {
    test('sending appends to the thread', () async {
      final before = (await repo.watchMessages('deal_1').first).length;
      await repo.sendMessage('deal_1', 'Any update on the delivery?');
      final after = await repo.watchMessages('deal_1').first;

      expect(after.length, before + 1);
      expect(after.last.text, 'Any update on the delivery?');
      expect(after.last.sentByMe, isTrue);
    });

    test('empty messages are ignored', () async {
      final before = (await repo.watchMessages('deal_1').first).length;
      await repo.sendMessage('deal_1', '   ');
      expect((await repo.watchMessages('deal_1').first).length, before);
    });

    test('a state change posts a system message', () async {
      final before = (await repo.watchMessages('deal_3').first).length;
      await repo.advance('deal_3', DealStatus.funded);
      final after = await repo.watchMessages('deal_3').first;

      expect(after.length, before + 1);
      expect(after.last.isSystem, isTrue);
      expect(after.last.sentByMe, isFalse);
    });
  });

  group('selling needs BVN', () {
    DealDraft draft({required bool buyer}) => DealDraft(
          title: 'Shoes',
          description: 'Two pairs of sneakers',
          category: DealCategory.physicalGoods,
          amount: Money.fromMajor(30000),
          counterpartyContact: 'someone@example.com',
          currentUserIsBuyer: buyer,
        );

    test('an unverified user can buy', () async {
      repo.myLevel = VerificationLevel.basic;
      final deal = await repo.createDeal(draft(buyer: true));
      expect(deal.currentUserIsBuyer, isTrue);
    });

    test('an unverified user cannot create a deal as the seller', () {
      repo.myLevel = VerificationLevel.basic;
      expect(
        () => repo.createDeal(draft(buyer: false)),
        throwsA(isA<SellerNotVerified>()),
      );
    });

    test('an unverified seller cannot accept a deal', () async {
      // The buyer creates the deal; the seller is the one who accepts.
      final deal = await repo.createDeal(draft(buyer: false));
      repo.myLevel = VerificationLevel.basic;
      expect(
        () => repo.advance(deal.id, DealStatus.awaitingFunding),
        throwsA(isA<SellerNotVerified>()),
      );
    });

    test('a BVN-verified seller can accept', () async {
      final deal = await repo.createDeal(draft(buyer: false));
      final accepted = await repo.advance(deal.id, DealStatus.awaitingFunding);
      expect(accepted.status, DealStatus.awaitingFunding);
    });
  });

  group('createDeal', () {
    test('mints a reference with no confusable characters', () async {
      final deal = await repo.createDeal(
        DealDraft(
          title: 'Test',
          description: 'Test deal',
          category: DealCategory.other,
          amount: Money.fromMajor(10000),
          counterpartyContact: 'someone@example.com',
          currentUserIsBuyer: true,
        ),
      );

      expect(deal.reference, startsWith('SD-'));
      expect(deal.reference.length, 9);
      expect(
        deal.reference.substring(3),
        isNot(matches(RegExp('[01OI]'))),
        reason: '0/O and 1/I get misread when a reference is read aloud',
      );
    });

    test('refuses an amount beyond the verification limit', () {
      expect(
        () => repo.createDeal(
          DealDraft(
            title: 'Mansion',
            description: 'Too big',
            category: DealCategory.realEstate,
            amount: Money.fromMajor(50000000),
            counterpartyContact: 'seller@example.com',
            currentUserIsBuyer: true,
          ),
        ),
        throwsA(isA<LimitExceeded>()),
      );
    });

    test('a new deal starts with a created + sent audit trail', () async {
      final deal = await repo.createDeal(
        DealDraft(
          title: 'Test',
          description: 'Test deal',
          category: DealCategory.other,
          amount: Money.fromMajor(10000),
          counterpartyContact: 'someone@example.com',
          currentUserIsBuyer: true,
        ),
      );

      final events = await repo.watchEvents(deal.id).first;
      expect(
        events.map((e) => e.type),
        [DealEventType.created, DealEventType.sent],
      );
    });
  });

  group('late delivery', () {
    // deal_7 is funded; its delivery date passed 20 hours ago, so the refund
    // falls due in 28 hours. deal_1 is funded with a date 3 days away.

    test('the buyer can report a delivery once it is past the date', () async {
      final deal = await repo.reportLateDelivery('deal_7');
      expect(deal.lateDeliveryReportedAt, isNotNull);

      final events = await repo.watchEvents('deal_7').first;
      expect(events.last.type, DealEventType.lateDeliveryReported);
    });

    test('cannot report before the delivery date', () {
      expect(
        () => repo.reportLateDelivery('deal_1'),
        throwsA(isA<IllegalTransition>()),
      );
    });

    test('cannot report the same deal twice', () async {
      await repo.reportLateDelivery('deal_7');
      expect(
        () => repo.reportLateDelivery('deal_7'),
        throwsA(isA<IllegalTransition>()),
      );
    });

    test('only staff can refund', () async {
      await repo.reportLateDelivery('deal_7');
      expect(
        () => repo.refundLateDelivery('deal_7'),
        throwsA(isA<NotAuthorisedToAdjudicate>()),
      );
    });

    test('staff cannot refund before the 48 hours are up', () async {
      await repo.reportLateDelivery('deal_7');
      repo.actingAsAgent = true;
      expect(
        () => repo.refundLateDelivery('deal_7'),
        throwsA(isA<IllegalTransition>()),
      );
    });
  });

  group('late delivery rules on Deal', () {
    Deal funded({required Duration sinceDeadline, DateTime? reportedAt}) {
      final now = DateTime.now();
      return Deal(
        id: 'd',
        reference: 'SD-TEST01',
        title: 'Shoes',
        description: 'Sneakers',
        category: DealCategory.physicalGoods,
        amount: Money.fromMajor(20000),
        status: DealStatus.funded,
        buyer: DealParty(
          userId: 'b',
          displayName: 'Buyer',
          verification: VerificationLevel.basic,
          trustScore: _score(VerificationLevel.basic),
        ),
        seller: DealParty(
          userId: 's',
          displayName: 'Seller',
          verification: VerificationLevel.identity,
          trustScore: _score(VerificationLevel.identity),
        ),
        currentUserIsBuyer: true,
        createdAt: now.subtract(const Duration(days: 7)),
        deliveryDeadline: now.subtract(sinceDeadline),
        lateDeliveryReportedAt: reportedAt,
      );
    }

    test('refund falls due exactly 48 hours after the delivery date', () {
      final d = funded(sinceDeadline: const Duration(hours: 1));
      expect(d.lateRefundDueAt, d.deliveryDeadline!.add(Deal.lateDeliveryGrace));
      expect(Deal.lateDeliveryGrace, const Duration(hours: 48));
    });

    test('not due until the buyer has reported it', () {
      final d = funded(sinceDeadline: const Duration(hours: 60));
      expect(d.isLateRefundDue(DateTime.now()), isFalse);
      expect(d.canReportLateDelivery(DateTime.now()), isTrue);
    });

    test('reported, but still inside the 48 hours: not due', () {
      final d = funded(
        sinceDeadline: const Duration(hours: 20),
        reportedAt: DateTime.now(),
      );
      expect(d.isLateRefundDue(DateTime.now()), isFalse);
    });

    test('reported and past the 48 hours: due', () {
      final d = funded(
        sinceDeadline: const Duration(hours: 49),
        reportedAt: DateTime.now().subtract(const Duration(hours: 10)),
      );
      expect(d.isLateRefundDue(DateTime.now()), isTrue);
    });

    test('once delivered, a refund is never due', () {
      final d = funded(
        sinceDeadline: const Duration(hours: 49),
        reportedAt: DateTime.now().subtract(const Duration(hours: 10)),
      ).transitionTo(DealStatus.delivered);
      expect(d.isLateRefundDue(DateTime.now()), isFalse);
    });
  });
}

TrustScore _score(VerificationLevel level) => TrustScore.compute(
      completedDeals: 0,
      disputesLost: 0,
      disputesWon: 0,
      accountAgeDays: 1,
      verification: level,
    );
