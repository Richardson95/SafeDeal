import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/domain/models/deal.dart';
import 'package:safedeal/domain/models/deal_status.dart';
import 'package:safedeal/domain/models/fees.dart';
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
    test('default is a 50/50 split', () {
      final d = Deal(
        id: 'd',
        reference: 'SD-TEST02',
        title: 't',
        description: '',
        category: DealCategory.other,
        amount: Money.fromMajor(50000),
        status: DealStatus.funded,
        buyer: _party('Buyer'),
        seller: _party('Seller'),
        currentUserIsBuyer: true,
        createdAt: DateTime(2026),
      );
      expect(d.feePayer, FeePayer.split);
    });

    test('₦50,000 is in the ₦1,500 band', () {
      expect(_deal().fullFee, Money.fromMajor(1500));
    });

    test('split: each side pays half', () {
      final d = _deal(feePayer: FeePayer.split);
      expect(d.buyerPays, Money.fromMajor(50750));
      expect(d.sellerReceives, Money.fromMajor(49250));
    });

    test('buyer pays: vendor receives the full agreed amount', () {
      final d = _deal(feePayer: FeePayer.buyer);
      expect(d.buyerPays, Money.fromMajor(51500));
      expect(d.sellerReceives, Money.fromMajor(50000));
    });

    test('vendor pays: buyer is debited only the agreed amount', () {
      final d = _deal(feePayer: FeePayer.seller);
      expect(d.buyerPays, Money.fromMajor(50000));
      expect(d.sellerReceives, Money.fromMajor(48500));
    });

    test('the platform never creates or destroys money', () {
      for (final payer in FeePayer.values) {
        final d = _deal(amount: const Money(33333301), feePayer: payer);
        expect(
          d.buyerPays - d.sellerReceives,
          d.platformFee,
          reason: 'ledger must balance for ${payer.name}',
        );
      }
    });
  });

  group('fee schedule', () {
    Money fee(num major) => FeeSchedule.feeFor(Money.fromMajor(major));

    test('band edges', () {
      expect(fee(5000), Money.fromMajor(500));
      expect(fee(10000), Money.fromMajor(500));
      expect(fee(10001), Money.fromMajor(750));
      expect(fee(20000), Money.fromMajor(750));
      expect(fee(20001), Money.fromMajor(1000));
      expect(fee(35000), Money.fromMajor(1000));
      expect(fee(35001), Money.fromMajor(1500));
      expect(fee(50000), Money.fromMajor(1500));
      expect(fee(50001), Money.fromMajor(2500));
      expect(fee(100000), Money.fromMajor(2500));
      expect(fee(100001), Money.fromMajor(3000));
      expect(fee(250000), Money.fromMajor(3000));
      expect(fee(250001), Money.fromMajor(4000));
      expect(fee(500000), Money.fromMajor(4000));
      expect(fee(500001), Money.fromMajor(5000));
      expect(fee(1000000), Money.fromMajor(5000));
      expect(fee(1000001), Money.fromMajor(6000));
      expect(fee(50000000), Money.fromMajor(6000));
    });

    test('the fee never shrinks as the deal grows', () {
      var previous = FeeSchedule.feeFor(FeeSchedule.minimumDeal);
      for (var major = 5000; major <= 2000000; major += 500) {
        final f = fee(major);
        expect(f >= previous, isTrue, reason: 'fee fell at ₦$major');
        previous = f;
      }
    });

    test('a kobo over a band edge moves up a band', () {
      expect(
        FeeSchedule.feeFor(Money.fromMajor(10000) + const Money(1)),
        Money.fromMajor(750),
      );
    });

    test('minimum fee is ₦500 and minimum deal is ₦5,000', () {
      expect(FeeSchedule.minimumFee, Money.fromMajor(500));
      expect(FeeSchedule.minimumDeal, Money.fromMajor(5000));
    });
  });

  group('perspective', () {
    test('buyer sees what they pay, seller sees what they receive', () {
      expect(_deal(currentUserIsBuyer: true).yourAmount, Money.fromMajor(51500));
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
          Money.fromMajor(51500));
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
