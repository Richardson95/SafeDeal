import 'money.dart';

/// SafeDeal's fee: a flat amount by deal size, not a percentage.
///
/// | Deal amount               | Fee     |
/// |---------------------------|---------|
/// | ₦5,000 – ₦10,000          | ₦500    |
/// | ₦10,001 – ₦20,000         | ₦750    |
/// | ₦20,001 – ₦35,000         | ₦1,000  |
/// | ₦35,001 – ₦50,000         | ₦1,500  |
/// | ₦50,001 – ₦100,000        | ₦2,500  |
/// | ₦100,001 – ₦250,000       | ₦3,000  |
/// | ₦250,001 – ₦500,000       | ₦4,000  |
/// | ₦500,001 – ₦1,000,000     | ₦5,000  |
/// | above ₦1,000,000          | ₦6,000  |
///
/// Bands are narrow where most deals are (₦10k–₦50k) so the fee rises with
/// the deal instead of jumping, and every band keeps at least ~₦225 after
/// Paystack's worst-case cost (1.5% + ₦100, capped at ₦2,000, plus the payout
/// transfer). Set 17 Dec 2026.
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
    (upTo: Money.fromMajor(10000), fee: Money.fromMajor(500)),
    (upTo: Money.fromMajor(20000), fee: Money.fromMajor(750)),
    (upTo: Money.fromMajor(35000), fee: Money.fromMajor(1000)),
    (upTo: Money.fromMajor(50000), fee: Money.fromMajor(1500)),
    (upTo: Money.fromMajor(100000), fee: Money.fromMajor(2500)),
    // Above ₦100k the steps are gentler: big buyers compare the fee with
    // paying the vendor directly, and Paystack's cost stops growing at
    // ₦2,000 anyway (lowered 17 Dec 2026).
    (upTo: Money.fromMajor(250000), fee: Money.fromMajor(3000)),
    (upTo: Money.fromMajor(500000), fee: Money.fromMajor(4000)),
    (upTo: Money.fromMajor(1000000), fee: Money.fromMajor(5000)),
    (upTo: null, fee: Money.fromMajor(6000)),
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
