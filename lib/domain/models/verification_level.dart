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

  /// Phone + email confirmed.
  basic(
    tier: 1,
    title: 'Basic',
    requirement: 'Phone number and email address',
    singleDealLimitMajor: 200000,
  ),

  /// Government ID + liveness selfie. A real, named human.
  identity(
    tier: 2,
    title: 'Identity verified',
    requirement: 'Government ID and a selfie check',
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
