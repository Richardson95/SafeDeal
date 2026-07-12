import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Every key SafeDeal is allowed to persist.
///
/// An enum rather than loose strings: a typo in a key name silently creates a
/// second, orphaned secret that never gets wiped on sign-out. That is how
/// session tokens outlive the sessions they belong to.
enum SecureKey {
  accessToken('sd.access_token'),
  refreshToken('sd.refresh_token'),
  deviceId('sd.device_id'),

  /// Whether the user opted into unlocking the app with biometrics.
  biometricEnabled('sd.biometric_enabled'),

  /// Blocks screenshots and screen recording on money/evidence screens
  /// (Android `FLAG_SECURE`). Defaults on.
  screenshotProtection('sd.screenshot_protection'),

  /// Auto-locks the app after a period of inactivity. Defaults on.
  autoLock('sd.auto_lock'),

  /// Notify on deal state changes — funded, delivered, released. Defaults on.
  notifyDealUpdates('sd.notify_deal_updates'),

  /// Notify on account-security events — new sign-in, password change, dispute
  /// ruling. Defaults on, but the user may switch it off.
  notifySecurityAlerts('sd.notify_security_alerts'),

  /// Set once onboarding has been seen. Not a secret, but keeping it here
  /// means a single `wipe()` truly resets the app.
  onboardingComplete('sd.onboarding_complete');

  const SecureKey(this.name);
  final String name;
}

/// Typed wrapper over the platform keystore.
///
/// Android: EncryptedSharedPreferences, backed by the hardware-isolated
/// Keystore. iOS: Keychain, with `first_unlock_this_device` accessibility —
/// readable after the first unlock following a reboot, but never migrated to a
/// new device via encrypted backup. A refresh token restored onto an attacker's
/// phone from an iCloud backup would be a total account compromise.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  final FlutterSecureStorage _storage;

  Future<String?> read(SecureKey key) => _storage.read(key: key.name);

  Future<void> write(SecureKey key, String value) =>
      _storage.write(key: key.name, value: value);

  Future<void> delete(SecureKey key) => _storage.delete(key: key.name);

  /// Reads a boolean flag. Returns [defaultValue] when the key was never
  /// written — the distinction matters for settings that default *on*, where a
  /// missing value must not read as `false`.
  Future<bool> readFlag(SecureKey key, {bool defaultValue = false}) async {
    final value = await read(key);
    if (value == null) return defaultValue;
    return value == 'true';
  }

  Future<void> writeFlag(SecureKey key, {required bool value}) =>
      write(key, value.toString());

  /// Destroy every secret. Called on sign-out, on a detected compromise, and
  /// after too many failed unlock attempts.
  ///
  /// Deliberately deletes tokens *before* anything else, so a crash midway
  /// through leaves the device unable to authenticate rather than leaving a
  /// live token next to a cleared session.
  Future<void> wipeSession() async {
    await _storage.delete(key: SecureKey.accessToken.name);
    await _storage.delete(key: SecureKey.refreshToken.name);
    await _storage.delete(key: SecureKey.biometricEnabled.name);
  }

  /// Full factory reset, including onboarding state and device identity.
  Future<void> wipeAll() => _storage.deleteAll();
}
