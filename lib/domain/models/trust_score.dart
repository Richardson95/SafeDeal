import 'package:flutter/foundation.dart';

import 'verification_level.dart';

/// How much confidence a stranger should place in this account.
enum TrustBand {
  atRisk('At risk', 'Recent disputes or very little history'),
  building('Building trust', 'New account, still establishing a record'),
  reliable('Reliable', 'A consistent history of completed deals'),
  excellent('Excellent', 'An exceptional, long-standing track record');

  const TrustBand(this.label, this.summary);
  final String label;
  final String summary;
}

/// A single contributing factor, surfaced so the score is never a black box.
///
/// Opaque scores breed conspiracy theories and support tickets. If we tell
/// someone their score is 62, we owe them the reason.
@immutable
class TrustFactor {
  const TrustFactor({
    required this.label,
    required this.earned,
    required this.available,
    required this.detail,
  });

  final String label;

  /// Points this account actually earned, out of [available].
  final int earned;
  final int available;
  final String detail;

  double get ratio => available == 0 ? 0 : earned / available;
}

/// A portable reputation that a user carries across every deal.
///
/// The long-term asset of the business: escrow can be copied in a quarter, a
/// reputation graph with real history cannot.
@immutable
class TrustScore {
  const TrustScore._({
    required this.value,
    required this.factors,
    required this.completedDeals,
    required this.disputesLost,
    required this.disputesWon,
    required this.accountAgeDays,
    required this.verification,
  });

  /// Recompute from raw account history. Deterministic and total — the same
  /// inputs always yield the same score, which matters when a user disputes it.
  ///
  /// Weights (100 points):
  ///   40  transaction history
  ///   25  dispute record
  ///   20  identity verification
  ///   15  account longevity
  factory TrustScore.compute({
    required int completedDeals,
    required int disputesLost,
    required int disputesWon,
    required int accountAgeDays,
    required VerificationLevel verification,
  }) {
    // History: saturates at 25 completed deals. Diminishing returns stop a
    // high-volume seller from farming an unassailable score on volume alone.
    final historyPts = (completedDeals.clamp(0, 25) / 25 * 40).round();

    // Disputes: start with full marks, lose heavily for each loss. Winning a
    // dispute you didn't start is not evidence of virtue, so wins only refund
    // a little of what the dispute itself cost.
    final totalDisputes = disputesLost + disputesWon;
    final disputePts = totalDisputes == 0
        ? 25
        : (25 - disputesLost * 10 + disputesWon * 2).clamp(0, 25);

    final verificationPts = switch (verification) {
      VerificationLevel.unverified => 0,
      VerificationLevel.basic => 6,
      VerificationLevel.identity => 15,
      VerificationLevel.business => 20,
    };

    // Longevity: full marks at one year. Cheap to fake a new account; not
    // cheap to fake a year of one.
    final agePts = (accountAgeDays.clamp(0, 365) / 365 * 15).round();

    final total = (historyPts + disputePts + verificationPts + agePts)
        .clamp(0, 100)
        .toInt();

    return TrustScore._(
      value: total,
      completedDeals: completedDeals,
      disputesLost: disputesLost,
      disputesWon: disputesWon,
      accountAgeDays: accountAgeDays,
      verification: verification,
      factors: [
        TrustFactor(
          label: 'Transaction history',
          earned: historyPts,
          available: 40,
          detail: completedDeals == 0
              ? 'No completed deals yet'
              : '$completedDeals completed ${completedDeals == 1 ? 'deal' : 'deals'}',
        ),
        TrustFactor(
          label: 'Dispute record',
          earned: disputePts,
          available: 25,
          detail: totalDisputes == 0
              ? 'Never been in a dispute'
              : '$disputesWon won, $disputesLost lost',
        ),
        TrustFactor(
          label: 'Identity verification',
          earned: verificationPts,
          available: 20,
          detail: verification.title,
        ),
        TrustFactor(
          label: 'Account age',
          earned: agePts,
          available: 15,
          detail: _ageLabel(accountAgeDays),
        ),
      ],
    );
  }

  static String _ageLabel(int days) {
    if (days < 30) return '$days ${days == 1 ? 'day' : 'days'} old';
    if (days < 365) return '${days ~/ 30} months old';
    final years = days ~/ 365;
    return '$years ${years == 1 ? 'year' : 'years'} old';
  }

  /// 0–100.
  final int value;
  final List<TrustFactor> factors;

  /// The raw history the score was computed from.
  ///
  /// Retained rather than discarded so the score can be recomputed when one
  /// input changes — verifying an ID must move the number immediately, and
  /// without these a caller would have to re-fetch the whole account history
  /// or, worse, guess.
  final int completedDeals;
  final int disputesLost;
  final int disputesWon;
  final int accountAgeDays;
  final VerificationLevel verification;

  /// The same account, re-scored at a new KYC tier.
  TrustScore withVerification(VerificationLevel level) => TrustScore.compute(
        completedDeals: completedDeals,
        disputesLost: disputesLost,
        disputesWon: disputesWon,
        accountAgeDays: accountAgeDays,
        verification: level,
      );

  /// The same account, re-scored as of today. Account age creeps upward on its
  /// own, so a score read a year later is stale even if nothing else changed.
  TrustScore atAge(int days) => TrustScore.compute(
        completedDeals: completedDeals,
        disputesLost: disputesLost,
        disputesWon: disputesWon,
        accountAgeDays: days,
        verification: verification,
      );

  TrustBand get band => switch (value) {
        < 40 => TrustBand.atRisk,
        < 70 => TrustBand.building,
        < 85 => TrustBand.reliable,
        _ => TrustBand.excellent,
      };

  /// For the score ring.
  double get fraction => value / 100;

  @override
  String toString() => '$value/100';
}
