import 'package:flutter/foundation.dart';

import 'money.dart';

/// How a buyer gets money into escrow.
///
/// SafeDeal never touches card numbers or bank credentials. Each of these
/// hands off to a licensed payment provider, which is both a regulatory
/// necessity and the reason none of these enum cases carry a PAN or an account
/// number — there is nothing sensitive here to leak.
///
/// There is deliberately no wallet. Money enters escrow for one deal and leaves
/// to a bank account when that deal ends; SafeDeal never keeps a stored balance
/// for anyone, because that is e-money and needs a CBN licence.
enum PaymentChannel {
  /// Free to the buyer: SafeDeal's fee covers Paystack's cost here.
  bankTransfer(
    'Bank transfer',
    'Transfer to a one-time account number. Confirms in minutes.',
    hasProcessingFee: false,
  ),

  /// The buyer pays Paystack's card charge on top. Passing it through is
  /// honest; hiding it inside SafeDeal's fee is not.
  card(
    'Debit card',
    'Instant. Verve, Mastercard, Visa.',
    hasProcessingFee: true,
  );

  const PaymentChannel(
    this.label,
    this.description, {
    required this.hasProcessingFee,
  });

  final String label;
  final String description;
  final bool hasProcessingFee;

  /// What the buyer pays on top of [amount] so that, after Paystack takes its
  /// charge, exactly [amount] reaches escrow. Zero for bank transfer.
  ///
  /// Paystack charges on the whole sum it collects, including this extra, so
  /// adding 1.5% + ₦100 of [amount] would leave escrow short. This grosses up.
  Money processingFeeOn(Money amount) => hasProcessingFee
      ? PaystackCardPricing.chargeToReceive(amount) - amount
      : Money(0, amount.currency);
}

/// Paystack's local (Nigerian) card pricing, set 17 Dec 2026. Check
/// paystack.com/pricing before launch: if it changes, change it here only.
abstract final class PaystackCardPricing {
  /// 1.5%.
  static const basisPoints = 150;

  /// ₦100, in kobo. Waived on payments under [flatWaivedBelow].
  static const flatKobo = 10000;

  /// ₦2,500, in kobo.
  static const flatWaivedBelow = 250000;

  /// ₦2,000, in kobo. Paystack never takes more than this on one payment.
  static const capKobo = 200000;

  /// What Paystack keeps from a card payment of [charged].
  static Money feeOn(Money charged) {
    final flat = charged.minorUnits < flatWaivedBelow ? 0 : flatKobo;
    final fee = charged.percentageOf(basisPoints).minorUnits + flat;
    return Money(fee > capKobo ? capKobo : fee, charged.currency);
  }

  /// The smallest card charge that leaves at least [net] after [feeOn].
  static Money chargeToReceive(Money net) {
    final n = net.minorUnits;
    bool covers(int charge) =>
        charge - feeOn(Money(charge, net.currency)).minorUnits >= n;

    // Once the cap applies, the fee is a flat ₦2,000.
    final capped = n + capKobo;

    // Below the cap: charge - (1.5% of charge + ₦100) = net, so
    // charge ≈ (net + ₦100) / 0.985. Rounding in [feeOn] can put the true
    // answer a kobo either side of that, so settle it exactly.
    var charge = (n + flatKobo) * 10000 ~/ (10000 - basisPoints);
    while (!covers(charge)) {
      charge++;
    }
    while (covers(charge - 1)) {
      charge--;
    }
    return Money(charge < capped ? charge : capped, net.currency);
  }
}

/// A vendor's bank account, which escrow pays into when a deal completes.
@immutable
class BankAccount {
  const BankAccount({
    required this.id,
    required this.bankName,
    required this.accountName,
    required this.last4,
    this.isDefault = false,
  });

  final String id;
  final String bankName;
  final String accountName;

  /// Only ever the last four digits. The full number lives with the payment
  /// partner, never in this app's memory or on this device.
  final String last4;

  final bool isDefault;

  String get masked => '•••• $last4';

  BankAccount copyWith({bool? isDefault}) => BankAccount(
        id: id,
        bankName: bankName,
        accountName: accountName,
        last4: last4,
        isDefault: isDefault ?? this.isDefault,
      );
}
