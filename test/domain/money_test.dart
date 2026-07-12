import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/domain/models/money.dart';

void main() {
  group('Money construction', () {
    test('fromMajor scales into minor units', () {
      expect(Money.fromMajor(50000).minorUnits, 5000000);
      expect(Money.fromMajor(0.5).minorUnits, 50);
    });

    test('tryParse strips symbols and separators', () {
      expect(Money.tryParse('₦50,000.00'), Money.fromMajor(50000));
      expect(Money.tryParse(' 1,250 '), Money.fromMajor(1250));
    });

    test('tryParse refuses garbage rather than guessing', () {
      expect(Money.tryParse(''), isNull);
      expect(Money.tryParse('abc'), isNull);
      expect(Money.tryParse('₦'), isNull);
    });
  });

  group('Money arithmetic', () {
    test('addition and subtraction are exact', () {
      final a = Money.fromMajor(0.1);
      final b = Money.fromMajor(0.2);
      // The whole reason Money exists: 0.1 + 0.2 == 0.3 exactly.
      expect(a + b, Money.fromMajor(0.3));
      expect((a + b).minorUnits, 30);
    });

    test('summing a hundred kobo yields exactly one naira', () {
      final total = List.filled(100, const Money(1))
          .fold(Money.zero, (sum, m) => sum + m);
      expect(total, Money.fromMajor(1));
    });

    test('comparison operators', () {
      expect(Money.fromMajor(10) > Money.fromMajor(5), isTrue);
      expect(Money.fromMajor(5) <= Money.fromMajor(5), isTrue);
    });
  });

  group('percentageOf (basis points)', () {
    test('2% of ₦50,000 is ₦1,000', () {
      expect(Money.fromMajor(50000).percentageOf(200), Money.fromMajor(1000));
    });

    test('rounds half-up at the kobo', () {
      // 1 kobo * 50% = 0.5 kobo -> rounds up to 1.
      expect(const Money(1).percentageOf(5000), const Money(1));
      // 1 kobo * 49% = 0.49 kobo -> rounds down to 0.
      expect(const Money(1).percentageOf(4900), Money.zero);
    });

    test('never loses precision on an awkward rate', () {
      // 2.5% of ₦1,999.99
      final fee = Money.fromMajor(1999.99).percentageOf(250);
      expect(fee.minorUnits, 5000); // ₦50.00
    });
  });

  group('allocate', () {
    test('splits evenly when it divides cleanly', () {
      final parts = Money.fromMajor(300).allocate(3);
      expect(parts, everyElement(Money.fromMajor(100)));
    });

    test('distributes the remainder without losing a kobo', () {
      // 100 kobo across 3 ways: 34 + 33 + 33 == 100.
      final parts = const Money(100).allocate(3);
      expect(parts.map((p) => p.minorUnits), [34, 33, 33]);

      final total = parts.fold(Money.zero, (sum, p) => sum + p);
      expect(total, const Money(100), reason: 'parts must sum to the whole');
    });

    test('a 7-way split of 1 kobo still sums to 1 kobo', () {
      final parts = const Money(1).allocate(7);
      expect(parts.fold(Money.zero, (s, p) => s + p), const Money(1));
    });
  });

  group('formatting', () {
    test('formatTidy drops decimals only when whole', () {
      expect(Money.fromMajor(50000).formatTidy(), '₦50,000');
      expect(Money.fromMajor(50000.5).formatTidy(), '₦50,000.50');
    });

    test('formatCompact abbreviates above a thousand', () {
      expect(Money.fromMajor(1200000).formatCompact(), '₦1.2M');
      expect(Money.fromMajor(999).formatCompact(), '₦999');
    });
  });
}
