import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/domain/models/money.dart';
import 'package:safedeal/domain/models/trust_score.dart';
import 'package:safedeal/domain/models/verification_level.dart';

TrustScore _score({
  int completedDeals = 0,
  int disputesLost = 0,
  int disputesWon = 0,
  int accountAgeDays = 0,
  VerificationLevel verification = VerificationLevel.unverified,
}) =>
    TrustScore.compute(
      completedDeals: completedDeals,
      disputesLost: disputesLost,
      disputesWon: disputesWon,
      accountAgeDays: accountAgeDays,
      verification: verification,
    );

void main() {
  group('bounds', () {
    test('a brand-new unverified account scores low but not negative', () {
      final s = _score();
      // Starts with a full dispute record (25) and nothing else.
      expect(s.value, 25);
      expect(s.band, TrustBand.atRisk);
    });

    test('a perfect account approaches 100', () {
      final s = _score(
        completedDeals: 100,
        accountAgeDays: 1000,
        verification: VerificationLevel.business,
      );
      expect(s.value, 100);
      expect(s.band, TrustBand.excellent);
    });

    test('never exceeds 100 or drops below 0', () {
      final high = _score(
        completedDeals: 9999,
        disputesWon: 50,
        accountAgeDays: 99999,
        verification: VerificationLevel.business,
      );
      expect(high.value, lessThanOrEqualTo(100));

      final low = _score(disputesLost: 20);
      expect(low.value, greaterThanOrEqualTo(0));
    });
  });

  group('signal', () {
    test('losing disputes hurts materially', () {
      final clean = _score(completedDeals: 10, accountAgeDays: 365);
      final dirty =
          _score(completedDeals: 10, accountAgeDays: 365, disputesLost: 2);
      expect(dirty.value, lessThan(clean.value));
      expect(clean.value - dirty.value, 20);
    });

    test('history saturates so volume alone cannot buy a perfect score', () {
      final a = _score(completedDeals: 25);
      final b = _score(completedDeals: 500);
      expect(a.value, b.value);
    });

    test('verification lifts the score', () {
      final unverified = _score(completedDeals: 5);
      final verified =
          _score(completedDeals: 5, verification: VerificationLevel.identity);
      expect(verified.value, greaterThan(unverified.value));
    });
  });

  group('transparency', () {
    test('factors always sum to the score', () {
      final s = _score(
        completedDeals: 12,
        disputesLost: 1,
        disputesWon: 1,
        accountAgeDays: 200,
        verification: VerificationLevel.identity,
      );
      final summed = s.factors.fold(0, (t, f) => t + f.earned);
      expect(summed, s.value);
    });

    test('every factor has a human-readable detail line', () {
      for (final f in _score().factors) {
        expect(f.label, isNotEmpty);
        expect(f.detail, isNotEmpty);
        expect(f.available, greaterThan(0));
      }
    });
  });

  group('bands', () {
    test('band always agrees with the numeric value it was derived from', () {
      // Sweep real inputs across the whole space rather than re-implementing
      // the banding rule in the test, which would assert nothing.
      for (var deals = 0; deals <= 30; deals += 3) {
        for (var lost = 0; lost <= 2; lost++) {
          for (final level in VerificationLevel.values) {
            final s = _score(
              completedDeals: deals,
              disputesLost: lost,
              accountAgeDays: deals * 12,
              verification: level,
            );

            final expected = switch (s.value) {
              < 40 => TrustBand.atRisk,
              < 70 => TrustBand.building,
              < 85 => TrustBand.reliable,
              _ => TrustBand.excellent,
            };
            expect(s.band, expected, reason: 'score ${s.value}');
          }
        }
      }
    });

    test('a scammer profile lands in atRisk, a veteran in excellent', () {
      final scammer = _score(
        completedDeals: 1,
        disputesLost: 3,
        accountAgeDays: 4,
        verification: VerificationLevel.basic,
      );
      expect(scammer.band, TrustBand.atRisk);

      final veteran = _score(
        completedDeals: 40,
        accountAgeDays: 900,
        verification: VerificationLevel.business,
      );
      expect(veteran.band, TrustBand.excellent);
    });

    test('fraction tracks the value', () {
      expect(_score(completedDeals: 0).fraction, closeTo(0.25, 0.001));
    });
  });

  group('verification limits', () {
    test('unverified accounts cannot transact at all', () {
      expect(VerificationLevel.unverified.canTransact, isFalse);
      expect(VerificationLevel.unverified.permits(Money.fromMajor(1)), isFalse);
    });

    test('basic is capped at ₦100,000 per deal', () {
      expect(VerificationLevel.basic.permits(Money.fromMajor(100000)), isTrue);
      expect(VerificationLevel.basic.permits(Money.fromMajor(100001)), isFalse);
    });

    test('only BVN-verified users can sell', () {
      expect(VerificationLevel.unverified.canSell, isFalse);
      expect(VerificationLevel.basic.canSell, isFalse);
      expect(VerificationLevel.identity.canSell, isTrue);
      expect(VerificationLevel.business.canSell, isTrue);
    });

    test('business has no preset ceiling', () {
      expect(
        VerificationLevel.business.permits(Money.fromMajor(500000000)),
        isTrue,
      );
      expect(VerificationLevel.business.singleDealLimit, isNull);
    });

    test('the ladder is strictly ascending and terminates', () {
      expect(VerificationLevel.unverified.next, VerificationLevel.basic);
      expect(VerificationLevel.business.next, isNull);
    });
  });
}
