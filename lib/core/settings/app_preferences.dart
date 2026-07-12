import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../security/screen_guard.dart';
import '../security/secure_store.dart';
import '../security/session_manager.dart';

/// One persisted boolean setting, backed by [SecureStore].
///
/// Reads its stored value on first watch and writes through on every change,
/// so a toggle survives a restart. [state] is updated optimistically before the
/// write resolves — a settings switch that lags the tap reads as broken.
///
/// Subclasses override [onApplied] to carry a runtime side effect (flipping an
/// OS flag, re-arming a timer) alongside persistence.
class BoolPref extends AsyncNotifier<bool> {
  BoolPref(this._key, {required this.defaultValue});

  final SecureKey _key;
  final bool defaultValue;

  @override
  Future<bool> build() =>
      ref.watch(secureStoreProvider).readFlag(_key, defaultValue: defaultValue);

  Future<void> set({required bool value}) async {
    state = AsyncData(value);
    await ref.read(secureStoreProvider).writeFlag(_key, value: value);
    await onApplied(value: value);
  }

  /// Side effect to run after a change is persisted. Base does nothing.
  Future<void> onApplied({required bool value}) async {}
}

/// Notify on deal state changes (funded, delivered, released). Defaults on.
final dealUpdatesPrefProvider = AsyncNotifierProvider<BoolPref, bool>(
  () => BoolPref(SecureKey.notifyDealUpdates, defaultValue: true),
);

/// Notify on account-security events. Defaults on, but may be switched off.
final securityAlertsPrefProvider = AsyncNotifierProvider<BoolPref, bool>(
  () => BoolPref(SecureKey.notifySecurityAlerts, defaultValue: true),
);

/// Screenshot / screen-recording protection on sensitive screens.
///
/// Persistence lives in [BoolPref]; the override drives the actual OS flag,
/// both when the stored value first loads and whenever the user toggles it.
class ScreenshotProtectionPref extends BoolPref {
  ScreenshotProtectionPref()
      : super(SecureKey.screenshotProtection, defaultValue: true);

  @override
  Future<bool> build() async {
    final value = await super.build();
    // Apply the loaded preference to the guard. ScreenGuard is a plain static,
    // not a provider, so this is a safe side effect from within build().
    await ScreenGuard.setUserEnabled(enabled: value);
    return value;
  }

  @override
  Future<void> onApplied({required bool value}) =>
      ScreenGuard.setUserEnabled(enabled: value);
}

final screenshotProtectionProvider =
    AsyncNotifierProvider<ScreenshotProtectionPref, bool>(
  ScreenshotProtectionPref.new,
);

/// Idle auto-lock. Persistence in [BoolPref]; the override tells the lock
/// controller to arm or disarm its idle timer.
///
/// The controller loads this same flag in its own `build`, so the timer is
/// correct from launch; this provider owns the settings-screen display and the
/// live toggle.
class AutoLockPref extends BoolPref {
  AutoLockPref() : super(SecureKey.autoLock, defaultValue: true);

  @override
  Future<void> onApplied({required bool value}) async {
    ref.read(appLockProvider.notifier).setAutoLockEnabled(enabled: value);
  }
}

final autoLockPrefProvider = AsyncNotifierProvider<AutoLockPref, bool>(
  AutoLockPref.new,
);
