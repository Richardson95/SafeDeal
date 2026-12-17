import 'dart:async';

import '../../domain/models/sd_user.dart';
import '../../domain/models/trust_score.dart';
import '../../domain/models/verification_level.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/payout_repository.dart' show namesMatch;

/// In-memory [AuthRepository] for development and widget tests.
///
/// Exercises every failure branch the real backend will have, so the UI is
/// forced to handle them before a server exists. Swap for a Firebase or REST
/// implementation by changing one provider override — no screen changes.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.latency = const Duration(milliseconds: 700)});

  /// Simulated round-trip. Real enough that loading states get designed rather
  /// than discovered in production on a 3G connection.
  final Duration latency;

  /// The OTP the fake always expects. Development only.
  static const devOtp = '123456';

  /// A pre-seeded account so you can sign in without registering.
  static const demoEmail = 'demo@safedeal.ng';
  static const demoPassword = 'Demo@1234';

  /// A pre-seeded dispute agent, so the adjudication console can be opened in
  /// development. In production an agent is a separate, SSO-backed identity —
  /// never a member account with a flag flipped.
  static const agentEmail = 'agent@safedeal.ng';
  static const agentPassword = 'Agent@1234';

  final _controller = StreamController<SdUser?>.broadcast();
  SdUser? _current;

  /// Sign-up parked here until the OTP clears.
  SdUser? _pendingVerification;
  int _otpAttempts = 0;
  int _signInAttempts = 0;

  /// True only after a reset was requested for a *real* account. Kept private
  /// so the UI cannot read it and reconstruct the account-exists oracle the
  /// interface is careful not to leak.
  bool _resetPending = false;

  /// Rate limit on *requesting* a reset — throttles email spam.
  int _resetAttempts = 0;

  /// Rate limit on *guessing* the reset code — throttles brute force.
  int _resetOtpAttempts = 0;

  /// Passwords of accounts created in this session. The demo accounts' are
  /// the constants above.
  final Map<String, String> _signUpPasswords = {};

  /// Deleted accounts. Their emails can no longer sign in.
  final Set<String> _deleted = {};

  String? _passwordFor(String email) => switch (email) {
        demoEmail => demoPassword,
        agentEmail => agentPassword,
        _ => _signUpPasswords[email],
      };

  @override
  SdUser? get currentUser => _current;

  @override
  Stream<SdUser?> authStateChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  void _emit(SdUser? user) {
    _current = user;
    if (!_controller.isClosed) _controller.add(user);
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(latency);

    if (_signInAttempts >= 5) {
      throw const TooManyAttempts(Duration(minutes: 5));
    }

    final address = email.trim().toLowerCase();
    if (_deleted.contains(address)) {
      _signInAttempts++;
      throw const InvalidCredentials();
    }
    final user = switch ((address, password)) {
      (demoEmail, demoPassword) => _demoUser(),
      (agentEmail, agentPassword) => _agentUser(),
      _ => null,
    };

    if (user == null) {
      _signInAttempts++;
      throw const InvalidCredentials();
    }

    _signInAttempts = 0;
    _emit(user);
  }

  @override
  Future<void> signUp({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    await Future<void>.delayed(latency);

    if (email.trim().toLowerCase() == demoEmail) {
      throw const EmailAlreadyRegistered();
    }

    // A brand-new account: no history, nothing proven. Its trust score should
    // look exactly as thin as it is.
    _pendingVerification = SdUser(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim(),
      verification: VerificationLevel.unverified,
      trustScore: TrustScore.compute(
        completedDeals: 0,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 0,
        verification: VerificationLevel.unverified,
      ),
      joinedAt: DateTime.now(),
    );
    _otpAttempts = 0;
    _signUpPasswords[email.trim().toLowerCase()] = password;
  }

  @override
  Future<void> verifyOtp(String code) async {
    await Future<void>.delayed(latency);

    if (_otpAttempts >= 5) throw const TooManyAttempts(Duration(minutes: 15));

    if (code != devOtp) {
      _otpAttempts++;
      throw const InvalidOtp();
    }

    final pending = _pendingVerification;
    if (pending == null) throw const OtpExpired();

    // Phone + email now confirmed, so the account graduates to Basic.
    final verified = pending.copyWith(
      verification: VerificationLevel.basic,
      trustScore: TrustScore.compute(
        completedDeals: 0,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 0,
        verification: VerificationLevel.basic,
      ),
    );
    _pendingVerification = null;
    _otpAttempts = 0;
    _emit(verified);
  }

  @override
  Future<void> resendOtp() async {
    await Future<void>.delayed(latency);
    _otpAttempts = 0;
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _emit(null);
  }

  @override
  Future<void> wipeLocalSession() async {
    _pendingVerification = null;
    _otpAttempts = 0;
    _signInAttempts = 0;
    _emit(null);
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    // The same delay whether or not the account exists. A response that came
    // back faster for unknown addresses would be a timing oracle — the caller
    // could tell registered emails apart without ever reading the reply.
    await Future<void>.delayed(latency);

    if (_resetAttempts >= 5) throw const TooManyAttempts(Duration(minutes: 15));
    _resetAttempts++;

    final address = email.trim().toLowerCase();
    final isRealAccount = address == demoEmail || address == agentEmail;

    // A code is "sent" only for a real account. But the method returns void and
    // the same way regardless, so nothing the caller can observe distinguishes
    // the two cases. This flag is server-side truth the client never sees.
    _resetPending = isRealAccount;
    _resetOtpAttempts = 0;
  }

  @override
  Future<void> completePasswordReset({
    required String code,
    required String newPassword,
  }) async {
    await Future<void>.delayed(latency);

    if (_resetOtpAttempts >= 5) {
      throw const TooManyAttempts(Duration(minutes: 15));
    }

    // A reset that was never requested, or requested for an address with no
    // account, has no valid code. Treat a wrong code and a never-sent code
    // identically, so guessing reveals nothing about which accounts exist.
    if (!_resetPending || code != devOtp) {
      _resetOtpAttempts++;
      throw const InvalidOtp();
    }

    // The real backend re-runs its own strength policy here; a client that
    // skipped it could set a one-character password over the wire.
    if (newPassword.length < 8) {
      throw const WeakPassword('Use at least 8 characters.');
    }

    // In the fake there is nothing to persist — the demo passwords are const.
    // The real implementation writes the new hash and revokes existing
    // sessions, so a thief who reset the password cannot keep an old one alive.
    _resetPending = false;
    _resetAttempts = 0;
    _resetOtpAttempts = 0;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future<void>.delayed(latency);

    final user = _current;
    if (user == null) throw const SessionExpired();

    // Verify the current password against the seeded credentials. A real
    // backend re-hashes and compares; here the demo accounts have const ones.
    final expected = _passwordFor(user.email);
    if (expected == null || currentPassword != expected) {
      throw const InvalidCredentials();
    }

    // A "change" to the same password is a no-op that just teaches the user
    // their new password is the old one — refuse it.
    if (newPassword == currentPassword) {
      throw const WeakPassword(
        'Choose a password different from your current one.',
      );
    }

    // The real backend re-runs its own strength policy here; never trust the
    // client to have done it.
    if (newPassword.length < 8) {
      throw const WeakPassword('Use at least 8 characters.');
    }

    // Nothing to persist in the fake — the demo passwords are const. The real
    // implementation writes the new hash and revokes other sessions.
  }

  // --- Profile and KYC ------------------------------------------------------

  /// A BVN ending in this is rejected, so the failure path is reachable in
  /// development. A KYC flow whose rejection screen has never been seen is a
  /// KYC flow whose rejection screen does not work.
  static const rejectedBvnSuffix = '0000';

  /// A BVN ending in this belongs to someone else by name, so the
  /// name-mismatch rejection is reachable in development.
  static const otherPersonBvnSuffix = '9999';

  /// The name the BVN registry holds. Stands in for the verification
  /// partner's lookup: surname first, in capitals, as banks keep it.
  static String _bvnRecordName(String bvn, String typedName) {
    if (bvn.endsWith(otherPersonBvnSuffix)) return 'EZE CHINEDU EMEKA';
    final parts = typedName.trim().split(RegExp(r'\s+'));
    return [parts.last, ...parts.take(parts.length - 1)].join(' ').toUpperCase();
  }

  @override
  Future<void> submitIdentityVerification(IdentitySubmission submission) async {
    // Document review is slow in reality. Modelling it forces the UI to have a
    // real pending state rather than an instant, dishonest success.
    await Future<void>.delayed(latency * 3);

    final user = _current;
    if (user == null) throw const SessionExpired();

    if (!RegExp(r'^\d{11}$').hasMatch(submission.bvn)) {
      throw const VerificationRejected('A BVN is 11 digits.');
    }
    if (submission.bvn.endsWith(rejectedBvnSuffix)) {
      throw const VerificationRejected(
        'We could not match your selfie to this BVN. Check the number, and '
        'take the selfie in good light with your face fully visible.',
      );
    }

    // The selfie proves the BVN is theirs. This proves the account is: the
    // name they signed up with must be the name on the BVN. From here on,
    // payouts are checked against the BVN name, never the typed one.
    final bvnName = _bvnRecordName(submission.bvn, user.fullName);
    if (!namesMatch(user.fullName, bvnName)) {
      throw const VerificationRejected(
        'The name on this BVN does not match the name on your SafeDeal '
        'account. Contact support to correct your name.',
      );
    }

    _emit(
      _reScore(user, VerificationLevel.identity)
          .copyWith(verifiedName: bvnName),
    );
  }

  @override
  Future<void> submitBusinessVerification(BusinessSubmission submission) async {
    await Future<void>.delayed(latency * 3);

    final user = _current;
    if (user == null) throw const SessionExpired();

    // The ladder must be climbed in order: a business is only as trustworthy
    // as the identified human who registered it.
    if (user.verification.tier < VerificationLevel.identity.tier) {
      throw const VerificationRejected(
        'Verify your own identity before verifying a business.',
      );
    }

    if (!RegExp(r'^(RC)?\d{6,8}$', caseSensitive: false)
        .hasMatch(submission.rcNumber.trim())) {
      throw const VerificationRejected(
        'That does not look like a valid CAC registration number.',
      );
    }

    _emit(
      _reScore(user, VerificationLevel.business)
          .copyWith(businessName: submission.businessName.trim()),
    );
  }

  @override
  Future<void> updateProfile({String? fullName}) async {
    await Future<void>.delayed(latency);
    final user = _current;
    if (user == null) throw const SessionExpired();

    // Once BVN-verified, the name is the BVN's. Letting it drift would show
    // counterparties a name nobody checked.
    if (fullName != null &&
        user.verifiedName != null &&
        !namesMatch(fullName, user.verifiedName!)) {
      throw const VerificationRejected(
        'Your name is set by your BVN and cannot be changed to a different '
        'one. Contact support if it is wrong.',
      );
    }
    _emit(user.copyWith(fullName: fullName ?? user.fullName));
  }

  /// Verification feeds the trust score, so raising a level must recompute it.
  /// Forgetting this is how a user verifies their ID and watches their score
  /// stubbornly stay the same.
  static SdUser _reScore(SdUser user, VerificationLevel level) => user.copyWith(
        verification: level,
        trustScore: user.trustScore.withVerification(level),
      );

  @override
  Future<void> deleteAccount({required String password}) async {
    await Future<void>.delayed(latency);

    final user = _current;
    if (user == null) throw const SessionExpired();

    final expected = _passwordFor(user.email);
    if (expected == null || password != expected) {
      throw const InvalidCredentials();
    }

    _deleted.add(user.email);
    _signUpPasswords.remove(user.email);
    _emit(null);
  }

  void dispose() => _controller.close();

  static SdUser _demoUser() {
    final joined = DateTime.now().subtract(const Duration(days: 428));
    return SdUser(
      id: 'usr_demo',
      fullName: 'Adaeze Okonkwo',
      verifiedName: 'OKONKWO ADAEZE',
      email: demoEmail,
      phone: '+2348031234521',
      verification: VerificationLevel.identity,
      trustScore: TrustScore.compute(
        completedDeals: 23,
        disputesLost: 0,
        disputesWon: 1,
        accountAgeDays: 428,
        verification: VerificationLevel.identity,
      ),
      joinedAt: joined,
    );
  }

  static SdUser _agentUser() {
    final joined = DateTime.now().subtract(const Duration(days: 900));
    return SdUser(
      id: 'usr_agent',
      fullName: 'Ifeoma Nwachukwu',
      verifiedName: 'NWACHUKWU IFEOMA',
      email: agentEmail,
      phone: '+2348090000001',
      verification: VerificationLevel.identity,
      trustScore: TrustScore.compute(
        completedDeals: 0,
        disputesLost: 0,
        disputesWon: 0,
        accountAgeDays: 900,
        verification: VerificationLevel.identity,
      ),
      joinedAt: joined,
      role: UserRole.disputeAgent,
    );
  }
}
