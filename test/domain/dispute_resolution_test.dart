import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/data/fake/fake_escrow_repository.dart';
import 'package:safedeal/domain/models/deal.dart';
import 'package:safedeal/domain/models/deal_event.dart';
import 'package:safedeal/domain/models/deal_status.dart';
import 'package:safedeal/domain/models/dispute.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/trust_score.dart';
import 'package:safedeal/domain/models/verification_level.dart';
import 'package:safedeal/domain/repositories/escrow_repository.dart';

DealParty _party(String name) => DealParty(
      userId: name,
      displayName: name,
      verification: VerificationLevel.identity,
      trustScore: TrustScore.compute(
        completedDeals: 5,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 100,
        verification: VerificationLevel.identity,
      ),
    );

Deal _deal({required DealStatus status, DealStatus? preDisputeStatus}) => Deal(
      id: 'd1',
      reference: 'SD-TEST01',
      title: 'Test',
      description: '',
      category: DealCategory.physicalGoods,
      amount: Money.fromMajor(50000),
      status: status,
      buyer: _party('Buyer'),
      seller: _party('Seller'),
      currentUserIsBuyer: true,
      createdAt: DateTime(2026),
      preDisputeStatus: preDisputeStatus,
    );

void main() {
  group('entering a dispute', () {
    test('records where the deal came from', () {
      final funded = _deal(status: DealStatus.funded);
      final disputed = funded.transitionTo(DealStatus.disputed);
      expect(disputed.preDisputeStatus, DealStatus.funded);

      final delivered = _deal(status: DealStatus.delivered);
      expect(
        delivered.transitionTo(DealStatus.disputed).preDisputeStatus,
        DealStatus.delivered,
      );
    });

    test('is impossible from a state that holds no funds', () {
      for (final s in DealStatus.values) {
        if (DealStatus.disputableFrom.contains(s)) continue;
        expect(
          s.canTransitionTo(DealStatus.disputed),
          isFalse,
          reason: 'a ${s.name} deal has no frozen money to fight over',
        );
      }
    });
  });

  group('withdrawing a dispute', () {
    test('resumes exactly the state it was disputed from', () {
      final fromFunded =
          _deal(status: DealStatus.funded).transitionTo(DealStatus.disputed);
      expect(
        fromFunded.transitionTo(DealStatus.funded).status,
        DealStatus.funded,
      );

      final fromDelivered =
          _deal(status: DealStatus.delivered).transitionTo(DealStatus.disputed);
      expect(
        fromDelivered.transitionTo(DealStatus.delivered).status,
        DealStatus.delivered,
      );
    });

    test('cannot resume into the other resumable state', () {
      // Disputed from `funded`, so resuming as `delivered` would hand the
      // seller an inspection clock and an auto-release they never earned.
      final fromFunded =
          _deal(status: DealStatus.funded).transitionTo(DealStatus.disputed);

      expect(
        () => fromFunded.transitionTo(DealStatus.delivered),
        throwsA(isA<StateError>()),
      );
    });

    test('clears the memory on the way out, so a second dispute is honest', () {
      final resumed = _deal(status: DealStatus.funded)
          .transitionTo(DealStatus.disputed)
          .transitionTo(DealStatus.funded);
      expect(resumed.preDisputeStatus, isNull);

      // Deliver, then dispute again: it must remember `delivered` this time.
      final second = resumed
          .transitionTo(DealStatus.delivered)
          .transitionTo(DealStatus.disputed);
      expect(second.preDisputeStatus, DealStatus.delivered);
    });

    test('a ruling still works and does not need preDisputeStatus', () {
      final disputed =
          _deal(status: DealStatus.delivered).transitionTo(DealStatus.disputed);
      expect(disputed.transitionTo(DealStatus.completed).status,
          DealStatus.completed);
      expect(
        disputed.transitionTo(DealStatus.refunded).status,
        DealStatus.refunded,
      );
    });
  });

  group('outcomes', () {
    test('map to the right dispute status', () {
      expect(
        DisputeOutcome.forBuyer.resultingStatus,
        DisputeStatus.resolvedForBuyer,
      );
      expect(
        DisputeOutcome.forSeller.resultingStatus,
        DisputeStatus.resolvedForSeller,
      );
    });

    test('only open disputes are adjudicable', () {
      expect(DisputeStatus.awaitingEvidence.isAdjudicable, isTrue);
      expect(DisputeStatus.underReview.isAdjudicable, isTrue);
      expect(DisputeStatus.resolvedForBuyer.isAdjudicable, isFalse);
      expect(DisputeStatus.withdrawn.isAdjudicable, isFalse);
    });
  });

  group('repository adjudication', () {
    late FakeEscrowRepository repo;

    setUp(() => repo = FakeEscrowRepository(latency: Duration.zero));
    tearDown(() => repo.dispose());

    test('a member cannot rule', () {
      expect(
        () => repo.resolveDispute(
          'deal_4',
          outcome: DisputeOutcome.forBuyer,
          rationale: 'The buyer is clearly right about the storage capacity.',
        ),
        throwsA(isA<NotAuthorisedToAdjudicate>()),
      );
    });

    test('the queue is empty for a member', () async {
      expect(await repo.watchAdjudicationQueue().first, isEmpty);
    });

    test('an agent sees open disputes, oldest first', () async {
      repo.actingAsAgent = true;
      final queue = await repo.watchAdjudicationQueue().first;
      expect(queue, isNotEmpty);
      for (var i = 1; i < queue.length; i++) {
        expect(
          queue[i - 1].openedAt.isAfter(queue[i].openedAt),
          isFalse,
          reason: 'whoever has waited longest is seen first',
        );
      }
    });

    test('a ruling needs a written reason', () {
      repo.actingAsAgent = true;
      expect(
        () => repo.resolveDispute(
          'deal_4',
          outcome: DisputeOutcome.forBuyer,
          rationale: 'buyer wins',
        ),
        throwsA(isA<NotAuthorisedToAdjudicate>()),
      );
    });

    test('ruling for the buyer refunds and records the reason', () async {
      repo.actingAsAgent = true;
      const reason =
          'The listing screenshot supplied by the buyer clearly states 512GB, '
          'and the unboxing video shows a 256GB label.';

      final resolved = await repo.resolveDispute(
        'deal_4',
        outcome: DisputeOutcome.forBuyer,
        rationale: reason,
      );

      expect(resolved.status, DisputeStatus.resolvedForBuyer);
      expect(resolved.resolution!.rationale, reason);
      expect(resolved.resolution!.agentName, isNotEmpty);

      final deal = await repo.watchDeal('deal_4').first;
      expect(deal.status, DealStatus.refunded);
      expect(deal.status.holdsFunds, isFalse);

      final events = await repo.watchEvents('deal_4').first;
      expect(
        events.map((e) => e.type),
        containsAll([DealEventType.refunded, DealEventType.disputeResolved]),
      );
    });

    test('ruling for the seller releases the funds', () async {
      repo.actingAsAgent = true;
      final resolved = await repo.resolveDispute(
        'deal_4',
        outcome: DisputeOutcome.forSeller,
        rationale:
            'The seller\'s own listing states 256GB and the buyer accepted it.',
      );

      expect(resolved.status, DisputeStatus.resolvedForSeller);
      expect((await repo.watchDeal('deal_4').first).status,
          DealStatus.completed);
    });

    test('a dispute cannot be ruled on twice', () async {
      repo.actingAsAgent = true;
      const reason = 'Evidence from both sides supports the seller here, '
          'and the tracking number confirms delivery.';

      await repo.resolveDispute(
        'deal_4',
        outcome: DisputeOutcome.forSeller,
        rationale: reason,
      );

      expect(
        () => repo.resolveDispute(
          'deal_4',
          outcome: DisputeOutcome.forBuyer,
          rationale: reason,
        ),
        throwsA(isA<DisputeNotAllowed>()),
      );
    });
  });

  group('repository withdrawal', () {
    late FakeEscrowRepository repo;

    setUp(() => repo = FakeEscrowRepository(latency: Duration.zero));
    tearDown(() => repo.dispose());

    test('unfreezes the funds and resumes the deal', () async {
      // deal_1 is funded, current user is the buyer.
      await repo.openDispute(
        'deal_1',
        DisputeDraft(
          reason: DisputeReason.notDelivered,
          description: 'Nothing arrived.',
        ),
      );
      expect((await repo.watchDeal('deal_1').first).status,
          DealStatus.disputed);

      final withdrawn = await repo.withdrawDispute('deal_1');
      expect(withdrawn.status, DisputeStatus.withdrawn);

      final deal = await repo.watchDeal('deal_1').first;
      expect(deal.status, DealStatus.funded);
      expect(deal.preDisputeStatus, isNull);
      expect(deal.status.holdsFunds, isTrue);
    });

    test('a resolved dispute cannot be withdrawn', () async {
      repo.actingAsAgent = true;
      await repo.resolveDispute(
        'deal_4',
        outcome: DisputeOutcome.forBuyer,
        rationale:
            'The evidence overwhelmingly supports the buyer on capacity.',
      );
      expect(
        () => repo.withdrawDispute('deal_4'),
        throwsA(isA<DisputeNotAllowed>()),
      );
    });
  });
}
