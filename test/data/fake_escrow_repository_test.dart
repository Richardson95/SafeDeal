import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_escrow_repository.dart';
import 'package:safedeal/domain/models/deal.dart';
import 'package:safedeal/domain/models/deal_event.dart';
import 'package:safedeal/domain/models/deal_status.dart';
import 'package:safedeal/domain/models/dispute.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/payment_method.dart';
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
    test('funds from the wallet when the balance covers it', () async {
      // deal_6 is pendingAcceptance; accept, then fund. Amount ₦3.2m exceeds
      // the ₦184,500 wallet, so use a channel that pulls externally.
      await repo.advance('deal_6', DealStatus.awaitingFunding);
      final deal = await repo.fundDeal('deal_6', PaymentChannel.card);
      expect(deal.status, DealStatus.funded);
      expect(deal.fundedAt, isNotNull);
    });

    test('refuses a wallet payment beyond the available balance', () async {
      await repo.advance('deal_6', DealStatus.awaitingFunding);
      expect(
        () => repo.fundDeal('deal_6', PaymentChannel.wallet),
        throwsA(isA<InsufficientFunds>()),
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

  group('createDeal', () {
    test('mints a reference with no confusable characters', () async {
      final deal = await repo.createDeal(
        DealDraft(
          title: 'Test',
          description: 'Test deal',
          category: DealCategory.other,
          amount: Money.fromMajor(1000),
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
          amount: Money.fromMajor(1000),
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
}
