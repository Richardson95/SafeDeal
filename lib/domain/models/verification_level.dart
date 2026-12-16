import 'money.dart';

/// KYC ladder. Each rung unlocks a higher single-transaction ceiling.
///
/// Limits are a fraud control, not a growth funnel: an account that has proven
/// nothing about who owns it should not be able to move ₦5m through escrow on
/// day one. Raising the ceiling requires giving up more identity, which is
/// exactly the trade a legitimate user is happy to make and a scammer is not.
enum VerificationLevel {
  /// Signed up, proved nothing. Can browse and receive, cannot transact.
  unverified(
    tier: 0,
    title: 'Unverified',
    requirement: 'Verify your phone and email to start transacting',
  ),

  /// Phone + email confirmed at sign-up. Enough to buy; buyers are never
  /// asked to verify anything more for deals up to the limit.
  basic(
    tier: 1,
    title: 'Basic',
    requirement: 'Phone number and email address',
    singleDealLimitMajor: 100000,
  ),

  /// BVN + liveness selfie matched to the BVN photo. A real, named human.
  /// Required to sell: only verified vendors can be paid out.
  identity(
    tier: 2,
    title: 'BVN verified',
    requirement: 'Your BVN and a selfie',
    singleDealLimitMajor: 2000000,
  ),

  /// Registered business: CAC certificate + verified address.
  business(
    tier: 3,
    title: 'Verified business',
    requirement: 'CAC registration and business address',
  );

  const VerificationLevel({
    required this.tier,
    required this.title,
    required this.requirement,
    this.singleDealLimitMajor,
  });

  final int tier;
  final String title;
  final String requirement;

  /// Ceiling per deal in major units. `null` means no fixed ceiling — business
  /// accounts are reviewed individually rather than capped by a constant.
  final int? singleDealLimitMajor;

  Money? get singleDealLimit => singleDealLimitMajor == null
      ? null
      : Money.fromMajor(singleDealLimitMajor!);

  bool get canTransact => this != unverified;

  /// Vendors must be BVN-verified to sell and to be paid out. Buyers need not.
  bool get canSell => tier >= identity.tier;

  /// Whether this level is sufficient to open a deal of [amount].
  bool permits(Money amount) {
    if (!canTransact) return false;
    final ceiling = singleDealLimit;
    if (ceiling == null) return true;
    return amount <= ceiling;
  }

  /// The next rung, or null at the top.
  VerificationLevel? get next {
    final i = values.indexOf(this);
    return i + 1 < values.length ? values[i + 1] : null;
  }

  bool operator >=(VerificationLevel other) => tier >= other.tier;

  String get limitDescription => switch (singleDealLimit) {
        null when canTransact => 'No preset limit',
        null => 'Cannot transact',
        final l => 'Up to ${l.formatCompact()} per deal',
      };
}
