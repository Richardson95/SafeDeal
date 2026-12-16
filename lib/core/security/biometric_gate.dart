import 'package:flutter/services.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:local_auth/local_auth.dart';

/// Outcome of an unlock attempt. Callers must handle each case explicitly —
/// "did it work" is not a rich enough question when the answer decides whether
/// somebody sees an escrow balance.
enum UnlockResult {
  /// Identity confirmed.
  success,

  /// User backed out. Not a security event; do not punish them.
  cancelled,

  /// Wrong finger/face, too many times. The OS has now locked out the sensor.
  lockedOut,

  /// Hardware exists but the user has enrolled no biometrics, or has no device
  /// passcode. We cannot gate on something that was never set up.
  notEnrolled,

  /// No sensor on this device.
  unavailable,

  failed,
}

/// Biometric (and device-passcode) app lock.
///
/// This is a *local* gate: it proves the person holding the phone is its owner.
/// It is not authentication against SafeDeal's servers and it must never be
/// treated as such. Passing this gate unlocks the UI; it does not mint a token.
/// Anything that moves money still requires a live, server-verified session.
class BiometricGate {
  BiometricGate([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  /// Hardware present *and* something enrolled to check against.
  Future<bool> get isAvailable async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      return _auth.canCheckBiometrics;
    } on PlatformException {
      return false;
    }
  }

  /// Face ID / fingerprint / iris, whichever this device offers.
  Future<List<BiometricType>> get enrolled async {
    try {
      return await _auth.getAvailableBiometrics();
    } on PlatformException {
      return const [];
    }
  }

  /// A label to put on the unlock button, e.g. "Unlock with Face ID".
  Future<String> get methodLabel async {
    final types = await enrolled;
    if (types.contains(BiometricType.face)) return 'Face ID';
    if (types.contains(BiometricType.fingerprint) ||
        types.contains(BiometricType.strong)) {
      return 'fingerprint';
    }
    if (types.contains(BiometricType.iris)) return 'iris';
    return 'device passcode';
  }

  /// Prompt the user.
  ///
  /// `biometricOnly: false` lets a user with a passcode but no enrolled finger
  /// still get in. Locking those users out entirely gains no security — the
  /// passcode already protects the keystore our tokens live in.
  Future<UnlockResult> authenticate({
    required String reason,
    bool biometricOnly = false,
  }) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        options: AuthenticationOptions(
          biometricOnly: biometricOnly,
          // Keep the prompt up if the user glances away or a call arrives.
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      return ok ? UnlockResult.success : UnlockResult.cancelled;
    } on PlatformException catch (e) {
      return switch (e.code) {
        auth_error.notAvailable => UnlockResult.unavailable,
        auth_error.notEnrolled => UnlockResult.notEnrolled,
        auth_error.lockedOut ||
        auth_error.permanentlyLockedOut =>
          UnlockResult.lockedOut,
        _ => UnlockResult.failed,
      };
    }
  }
}
