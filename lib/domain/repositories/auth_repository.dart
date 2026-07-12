import '../models/sd_user.dart';
import '../models/verification_level.dart';

/// Everything authentication can go wrong with, enumerated.
///
/// A sealed hierarchy rather than raw exceptions: the UI must `switch` over it
/// exhaustively, so adding `AccountLocked` tomorrow becomes a compile error at
/// every screen that has to say something about it, instead of a silent
/// "Something went wrong".
sealed class AuthFailure implements Exception {
  const AuthFailure(this.message);

  /// Safe to show a user verbatim. Never contains server internals.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class InvalidCredentials extends AuthFailure {
  const InvalidCredentials()
      : super('That email and password combination is not correct.');
}

class EmailAlreadyRegistered extends AuthFailure {
  const EmailAlreadyRegistered()
      : super('An account already exists with this email address.');
}

class WeakPassword extends AuthFailure {
  const WeakPassword(super.message);
}

class InvalidOtp extends AuthFailure {
  const InvalidOtp()
      : super('That code is not correct. Check it and try again.');
}

class OtpExpired extends AuthFailure {
  const OtpExpired() : super('That code has expired. Request a new one.');
}

/// Rate limiting. Deliberately vague about *why* — telling an attacker exactly
/// which of email or password was wrong, or precisely how many attempts remain,
/// hands them a free oracle.
class TooManyAttempts extends AuthFailure {
  const TooManyAttempts(this.retryAfter)
      : super('Too many attempts. Please wait before trying again.');
  final Duration retryAfter;
}

class NetworkFailure extends AuthFailure {
  const NetworkFailure()
      : super('We could not reach SafeDeal. Check your connection.');
}

class SessionExpired extends AuthFailure {
  const SessionExpired() : super('Your session expired. Please sign in again.');
}

/// A KYC submission was rejected — bad scan, mismatched name, expired document.
class VerificationRejected extends AuthFailure {
  const VerificationRejected(super.message);
}

/// What a user submits to climb the KYC ladder.
///
/// Deliberately holds *file references*, never the bytes and never the parsed
/// document numbers. Identity documents leave this device for the verification
/// provider and are not retained in app memory, in a model's `toString()`, or
/// in a crash report.
class IdentitySubmission {
  IdentitySubmission({
    required this.documentType,
    required this.documentImagePath,
    required this.selfieImagePath,
  });

  final IdDocumentType documentType;
  final String documentImagePath;
  final String selfieImagePath;
}

enum IdDocumentType {
  nin('National ID (NIN)'),
  driversLicence("Driver's licence"),
  votersCard("Voter's card"),
  passport('International passport');

  const IdDocumentType(this.label);
  final String label;
}

class BusinessSubmission {
  BusinessSubmission({
    required this.businessName,
    required this.rcNumber,
    required this.address,
    required this.certificatePath,
  });

  final String businessName;

  /// CAC registration number.
  final String rcNumber;

  final String address;
  final String certificatePath;
}

/// The contract every auth backend must satisfy.
///
/// Note what is absent: no tokens, no headers, no `Response` objects. The app
/// above this line has no idea whether it is talking to Firebase, a bespoke
/// REST API, or an in-memory fake — and it must stay that way, because
/// regulated payment partners get swapped and the UI should not care.
abstract interface class AuthRepository {
  /// Emits the signed-in user, or null when signed out. Emits immediately on
  /// listen with the current value, so the router can gate on the first frame.
  Stream<SdUser?> authStateChanges();

  /// Synchronous read of the last known state. Null when signed out.
  SdUser? get currentUser;

  /// Throws [InvalidCredentials], [TooManyAttempts], [NetworkFailure].
  Future<void> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates the account and dispatches an OTP. The user is *not* signed in
  /// until [verifyOtp] succeeds.
  ///
  /// Throws [EmailAlreadyRegistered], [WeakPassword], [NetworkFailure].
  Future<void> signUp({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  });

  /// Completes sign-up or step-up auth. Throws [InvalidOtp], [OtpExpired].
  Future<void> verifyOtp(String code);

  Future<void> resendOtp();

  Future<void> signOut();

  /// Clears every trace of the account from this device. Used when a user
  /// reports the phone stolen from another session.
  Future<void> wipeLocalSession();

  // --- Password reset -------------------------------------------------------

  /// Start a password reset for [email].
  ///
  /// This **must not** reveal whether an account exists. Whether the address is
  /// registered or not, it resolves the same way and takes the same time — a
  /// caller who could tell the difference would have a free tool for probing
  /// which emails have SafeDeal accounts, which for a money app is a map of who
  /// to target. The only failures it may raise are ones an attacker learns
  /// nothing from.
  ///
  /// Throws [TooManyAttempts], [NetworkFailure].
  Future<void> requestPasswordReset(String email);

  /// Finish the reset with the code from the email and a new password.
  ///
  /// The user is **not** signed in afterwards — they return to the sign-in
  /// screen and use the new password. Completing a reset must not itself be a
  /// way to obtain a session, or a stolen reset link becomes a stolen account.
  ///
  /// Throws [InvalidOtp], [OtpExpired], [WeakPassword], [TooManyAttempts].
  Future<void> completePasswordReset({
    required String code,
    required String newPassword,
  });

  /// Change the password of the signed-in user.
  ///
  /// Requires [currentPassword] as a knowledge factor: a stolen, still-unlocked
  /// phone must not be one tap away from a new password that locks the owner
  /// out. The new password is re-checked against the strength policy, and a
  /// real backend revokes every other session on success so a thief holding an
  /// old token is logged out.
  ///
  /// Throws [InvalidCredentials] (wrong current password), [WeakPassword],
  /// [SessionExpired], [NetworkFailure].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  // --- Profile and KYC ------------------------------------------------------

  /// Raises the account to [VerificationLevel.identity] on success.
  /// Throws [VerificationRejected], [NetworkFailure].
  Future<void> submitIdentityVerification(IdentitySubmission submission);

  /// Raises the account to [VerificationLevel.business] on success.
  /// Requires identity verification first.
  /// Throws [VerificationRejected], [NetworkFailure].
  Future<void> submitBusinessVerification(BusinessSubmission submission);

  Future<void> updateProfile({String? fullName});
}
