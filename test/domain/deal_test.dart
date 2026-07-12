import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/domain/models/deal.dart';
import 'package:safedeal/domain/models/deal_status.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/trust_score.dart';
import 'package:safedeal/domain/models/verification_level.dart';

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

Deal _deal({
  Money? amount,
  FeePayer feePayer = FeePayer.buyer,
  DealStatus status = DealStatus.funded,
  bool currentUserIsBuyer = true,
}) =>
    Deal(
      id: 'd1',
      reference: 'SD-TEST01',
      title: 'Test deal',
      description: '',
      category: DealCategory.physicalGoods,
      amount: amount ?? Money.fromMajor(50000),
      status: status,
      buyer: _party('Buyer'),
      seller: _party('Seller'),
      currentUserIsBuyer: currentUserIsBuyer,
      createdAt: DateTime(2026),
      feePayer: feePayer,
    );

void main() {
  group('fees', () {
    test('default rate is 2%', () {
      expect(_deal().platformFee, Money.fromMajor(1000));
    });

    test('buyer pays: seller receives the full agreed amount', () {
      final d = _deal(feePayer: FeePayer.buyer);
      expect(d.buyerPays, Money.fromMajor(51000));
      expect(d.sellerReceives, Money.fromMajor(50000));
    });

    test('seller pays: buyer is debited only the agreed amount', () {
      final d = _deal(feePayer: FeePayer.seller);
      expect(d.buyerPays, Money.fromMajor(50000));
      expect(d.sellerReceives, Money.fromMajor(49000));
    });

    test('split: the two halves reconstitute the whole fee exactly', () {
      // An odd fee in kobo is the interesting case — naive halving loses one.
      final d = _deal(amount: const Money(50001), feePayer: FeePayer.split);
      final fee = d.platformFee;

      expect(
        d.buyerPays - d.sellerReceives,
        fee,
        reason: 'buyer overpay + seller underpay must equal the platform fee',
      );
    });

    test('the platform never creates or destroys money', () {
      for (final payer in FeePayer.values) {
        final d = _deal(amount: const Money(333333), feePayer: payer);
        expect(
          d.buyerPays - d.sellerReceives,
          d.platformFee,
          reason: 'ledger must balance for ${payer.name}',
        );
      }
    });
  });

  group('perspective', () {
    test('buyer sees what they pay, seller sees what they receive', () {
      expect(_deal(currentUserIsBuyer: true).yourAmount, Money.fromMajor(51000));
      expect(
        _deal(currentUserIsBuyer: false).yourAmount,
        Money.fromMajor(50000),
      );
    });

    test('counterparty is the other side', () {
      expect(_deal(currentUserIsBuyer: true).counterparty.displayName, 'Seller');
      expect(_deal(currentUserIsBuyer: false).counterparty.displayName, 'Buyer');
    });
  });

  group('escrow custody', () {
    test('a funded deal reports the full buyer debit as held', () {
      expect(_deal(status: DealStatus.funded).amountInEscrow,
          Money.fromMajor(51000));
    });

    test('an unfunded or closed deal holds nothing', () {
      expect(_deal(status: DealStatus.awaitingFunding).amountInEscrow,
          Money.zero);
      expect(_deal(status: DealStatus.completed).amountInEscrow, Money.zero);
    });

    test('"active" is a strictly wider set than "holds funds"', () {
      // The dashboard once captioned the escrow balance with the *active*
      // deal count, overstating how many deals the money spanned. These are
      // different questions and must never be conflated.
      final actionable =
          DealStatus.values.where((s) => s.isActionable).toSet();
      final holding = DealStatus.values.where((s) => s.holdsFunds).toSet();

      expect(holding, isNot(equals(actionable)));
      expect(
        holding.difference(actionable),
        isEmpty,
        reason: 'anything holding funds must also be actionable',
      );
      expect(
        actionable.difference(holding),
        contains(DealStatus.awaitingFunding),
        reason: 'a deal awaiting payment is active but holds nothing',
      );
    });
  });

  group('transitionTo', () {
    test('advances on a legal move and stamps fundedAt', () {
      final d = _deal(status: DealStatus.awaitingFunding);
      final funded = d.transitionTo(DealStatus.funded);
      expect(funded.status, DealStatus.funded);
      expect(funded.fundedAt, isNotNull);
    });

    test('throws loudly on an illegal move', () {
      final d = _deal(status: DealStatus.awaitingFunding);
      expect(
        () => d.transitionTo(DealStatus.completed),
        throwsA(isA<StateError>()),
      );
    });

    test('a completed deal cannot be re-released', () {
      final d = _deal(status: DealStatus.completed);
      expect(
        () => d.transitionTo(DealStatus.completed),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('auto-release clock', () {
    test('starts at delivery, not at funding', () {
      // A deal funded long ago and delivered today must give the buyer the
      // full inspection window — measuring from fundedAt would auto-release
      // the seller's payment the instant they marked it delivered.
      final funded = _deal(status: DealStatus.awaitingFunding)
          .transitionTo(DealStatus.funded)
          .copyWith(fundedAt: DateTime(2026), status: DealStatus.funded);

      final delivered = funded.transitionTo(DealStatus.delivered);

      expect(delivered.deliveredAt, isNotNull);
      expect(
        delivered.autoReleaseAt!.difference(delivered.deliveredAt!),
        delivered.inspectionWindow,
      );

      // The decisive assertion: the deadline sits a full window past delivery,
      // which is far beyond a window past the (much older) funding date.
      final wouldHaveBeenIfAnchoredToFunding =
          delivered.fundedAt!.add(delivered.inspectionWindow);
      expect(
        delivered.autoReleaseAt!.isAfter(wouldHaveBeenIfAnchoredToFunding),
        isTrue,
      );
    });

    test('is null unless the deal is awaiting inspection', () {
      expect(_deal(status: DealStatus.funded).autoReleaseAt, isNull);
      expect(_deal(status: DealStatus.completed).autoReleaseAt, isNull);
    });
  });
}
