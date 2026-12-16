import 'money.dart';

/// SafeDeal's fee: a flat amount by deal size, not a percentage.
///
/// | Deal amount           | Fee    |
/// |-----------------------|--------|
/// | ₦5,000 – ₦19,000      | ₦500   |
/// | ₦19,001 – ₦50,000     | ₦1,000 |
/// | ₦50,001 – ₦150,000    | ₦2,000 |
/// | ₦150,001 – ₦500,000   | ₦3,500 |
/// | above ₦500,000        | ₦5,000 |
///
/// Split 50/50 between buyer and vendor by default; see `FeePayer`. Per deal
/// only: there is no subscription (dropped 16 Dec 2026, because Paystack's
/// per-deal cost made heavy subscribers loss-making, and Apple may demand
/// in-app purchase for it).
abstract final class FeeSchedule {
  /// The smallest deal SafeDeal takes. Below this the ₦500 minimum fee would
  /// be more than a tenth of the price.
  static final minimumDeal = Money.fromMajor(5000);

  /// Each band's top (inclusive) and fee. The last band has no top.
  static final List<({Money? upTo, Money fee})> bands = [
    (upTo: Money.fromMajor(19000), fee: Money.fromMajor(500)),
    (upTo: Money.fromMajor(50000), fee: Money.fromMajor(1000)),
    (upTo: Money.fromMajor(150000), fee: Money.fromMajor(2000)),
    (upTo: Money.fromMajor(500000), fee: Money.fromMajor(3500)),
    (upTo: null, fee: Money.fromMajor(5000)),
  ];

  static Money get minimumFee => bands.first.fee;

  /// The whole fee for a deal of [amount], before it is split.
  static Money feeFor(Money amount) {
    for (final band in bands) {
      final top = band.upTo;
      if (top == null || amount <= top) return band.fee;
    }
    return bands.last.fee;
  }
}
