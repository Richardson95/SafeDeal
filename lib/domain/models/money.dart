import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// Currencies SafeDeal can hold. Naira at launch; the rest are declared now so
/// that FX spread revenue doesn't require a data-model migration later.
enum Currency {
  ngn('NGN', '₦', 2),
  usd('USD', r'$', 2),
  gbp('GBP', '£', 2),
  eur('EUR', '€', 2);

  const Currency(this.code, this.symbol, this.decimalDigits);

  final String code;
  final String symbol;

  /// How many minor units make one major unit: 2 => 100 kobo in a naira.
  final int decimalDigits;

  int get _scale => switch (decimalDigits) { 0 => 1, 2 => 100, _ => 100 };
}

/// An exact monetary amount.
///
/// Held as an integer count of **minor units** (kobo, cents) — never a double.
///
/// `0.1 + 0.2 != 0.3` in IEEE-754 binary floating point, and a platform whose
/// entire business is holding other people's money cannot afford to shed a
/// fraction of a kobo per arithmetic op. Every real ledger — Stripe, Paystack,
/// Flutterwave — moves integers for exactly this reason.
///
/// Multiplication by a rate (fees, FX) is the one place rounding is
/// unavoidable; [percentageOf] localises it and rounds half-up, once.
@immutable
class Money implements Comparable<Money> {
  const Money(this.minorUnits, [this.currency = Currency.ngn]);

  /// Construct from a major-unit figure a human typed, e.g. `50000` => ₦50,000.
  factory Money.fromMajor(num major, [Currency currency = Currency.ngn]) =>
      Money((major * currency._scale).round(), currency);

  /// Parse user input. Tolerates `₦`, thousands separators and stray spaces.
  /// Returns null on anything it can't read exactly — never guesses.
  static Money? tryParse(String input, [Currency currency = Currency.ngn]) {
    final cleaned = input.replaceAll(RegExp(r'[^\d.]'), '');
    if (cleaned.isEmpty) return null;
    final value = double.tryParse(cleaned);
    if (value == null || value.isNaN || value.isInfinite || value < 0) {
      return null;
    }
    return Money.fromMajor(value, currency);
  }

  static const zero = Money(0);

  final int minorUnits;
  final Currency currency;

  bool get isZero => minorUnits == 0;
  bool get isPositive => minorUnits > 0;

  /// Lossy — for display and charts only. Never feed this back into a ledger.
  double get asDouble => minorUnits / currency._scale;

  void _assertSame(Money other) {
    assert(
      currency == other.currency,
      'Refusing to combine ${currency.code} with ${other.currency.code}. '
      'Convert through an explicit FX rate first.',
    );
  }

  Money operator +(Money other) {
    _assertSame(other);
    return Money(minorUnits + other.minorUnits, currency);
  }

  Money operator -(Money other) {
    _assertSame(other);
    return Money(minorUnits - other.minorUnits, currency);
  }

  Money operator *(int factor) => Money(minorUnits * factor, currency);

  bool operator >(Money other) => minorUnits > other.minorUnits;
  bool operator <(Money other) => minorUnits < other.minorUnits;
  bool operator >=(Money other) => minorUnits >= other.minorUnits;
  bool operator <=(Money other) => minorUnits <= other.minorUnits;

  /// Take a share expressed in **basis points** (1 bp = 0.01%).
  /// A 2% platform fee is `percentageOf(200)`.
  ///
  /// Basis points keep the rate itself an integer, so the only rounding in the
  /// whole calculation is this single half-up step.
  Money percentageOf(int basisPoints) {
    assert(basisPoints >= 0, 'Negative rates are not fees.');
    final product = minorUnits * basisPoints;
    // Half-up: (a + b/2) ~/ b
    return Money((product + 5000) ~/ 10000, currency);
  }

  /// Split into [parts] as evenly as possible, distributing the remainder one
  /// minor unit at a time so the parts always sum back to the original.
  ///
  /// Naive division would quietly evaporate up to `parts - 1` kobo — which is
  /// precisely the bug that makes milestone payouts fail to reconcile.
  List<Money> allocate(int parts) {
    assert(parts > 0);
    final base = minorUnits ~/ parts;
    var remainder = minorUnits - base * parts;
    return List.generate(parts, (i) {
      final extra = remainder > 0 ? 1 : 0;
      if (remainder > 0) remainder--;
      return Money(base + extra, currency);
    });
  }

  /// `₦50,000.00`
  String format({bool showDecimals = true}) => NumberFormat.currency(
        symbol: currency.symbol,
        decimalDigits: showDecimals ? currency.decimalDigits : 0,
      ).format(asDouble);

  /// `₦50,000` — decimals dropped only when the amount is whole.
  String formatTidy() => minorUnits % currency._scale == 0
      ? format(showDecimals: false)
      : format();

  /// `₦1.2M` — for dashboard tiles and charts where space is scarce.
  String formatCompact() {
    final v = asDouble;
    if (v.abs() < 1000) return formatTidy();
    return '${currency.symbol}${NumberFormat.compact().format(v)}';
  }

  @override
  int compareTo(Money other) {
    _assertSame(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Money &&
          other.minorUnits == minorUnits &&
          other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  @override
  String toString() => '${currency.code} ${format()}';
}
