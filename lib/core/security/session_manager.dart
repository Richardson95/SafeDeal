import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'secure_store.dart';

/// Why the app locked itself. Shown on the lock screen so the user isn't left
/// wondering whether something went wrong.
enum LockReason {
  /// Never unlocked this launch.
  coldStart('Unlock to continue'),

  /// No touch for [SessionPolicy.idleTimeout].
  idle('Locked after a period of inactivity'),

  /// App was in the background long enough that we can't vouch for who is
  /// holding the phone now.
  backgrounded('Welcome back — unlock to continue'),

  /// Explicit user action.
  manual('Locked');

  const LockReason(this.message);
  final String message;
}

/// Timings chosen for a product that shows account balances.
///
/// Aggressive enough that a phone left on a desk stops being a wallet, relaxed
/// enough that reading a long dispute thread doesn't eject you mid-sentence.
abstract final class SessionPolicy {
  /// No touch for this long -> lock.
  static const idleTimeout = Duration(minutes: 3);

  /// Backgrounded for longer than this -> lock on return. A short grace period
  /// so that switching out to copy a bank reference, or answering a one-ring
  /// call, doesn't force a re-auth. Below this, the phone almost certainly
  /// never left the user's hand.
  static const backgroundGrace = Duration(seconds: 30);
}

@immutable
class AppLockState {
  const AppLockState({required this.isLocked, required this.reason});

  const AppLockState.locked(LockReason reason)
      : this(isLocked: true, reason: reason);

  const AppLockState.unlocked() : this(isLocked: false, reason: null);

  final bool isLocked;
  final LockReason? reason;
}

/// Owns the "is the app locked" question.
///
/// Locking hides the UI behind a biometric gate; it does **not** sign the user
/// out or discard their session token. Those are different severities: an idle
/// timeout should not cost you your place in a half-written deal.
class AppLockController extends Notifier<AppLockState> {
  Timer? _idleTimer;
  DateTime? _backgroundedAt;

  /// Whether the idle timer is allowed to arm. Loaded from the user's
  /// preference; the cold-start and background locks are *not* governed by it,
  /// since those protect the app at open time regardless.
  bool _autoLockEnabled = true;

  @override
  AppLockState build() {
    ref.onDispose(() => _idleTimer?.cancel());
    _loadAutoLockPreference();
    // Start locked. Proving who you are is the price of the first frame.
    return const AppLockState.locked(LockReason.coldStart);
  }

  Future<void> _loadAutoLockPreference() async {
    _autoLockEnabled = await ref
        .read(secureStoreProvider)
        .readFlag(SecureKey.autoLock, defaultValue: true);
    // If the user unlocked before the preference finished loading, honour it
    // now rather than waiting for the next pointer event.
    if (!state.isLocked) _restartIdleTimer();
  }

  /// Turn idle auto-lock on or off. Disabling cancels any pending timer;
  /// enabling re-arms it if the app is currently open and unlocked.
  void setAutoLockEnabled({required bool enabled}) {
    _autoLockEnabled = enabled;
    if (!enabled) {
      _idleTimer?.cancel();
    } else if (!state.isLocked) {
      _restartIdleTimer();
    }
  }

  void unlock() {
    state = const AppLockState.unlocked();
    _restartIdleTimer();
  }

  void lock([LockReason reason = LockReason.manual]) {
    _idleTimer?.cancel();
    if (!state.isLocked) state = AppLockState.locked(reason);
  }

  /// Called on every pointer down. Cheap: just resets a timer.
  void recordActivity() {
    if (state.isLocked) return;
    _restartIdleTimer();
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    if (!_autoLockEnabled) return;
    _idleTimer = Timer(
      SessionPolicy.idleTimeout,
      () => lock(LockReason.idle),
    );
  }

  void onAppPaused() {
    _backgroundedAt = DateTime.now();
    _idleTimer?.cancel();
  }

  void onAppResumed() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    if (state.isLocked) return;

    if (since != null &&
        DateTime.now().difference(since) > SessionPolicy.backgroundGrace) {
      lock(LockReason.backgrounded);
    } else {
      _restartIdleTimer();
    }
  }
}

final appLockProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);

/// Wraps the app to feed the lock controller.
///
/// Uses [Listener] rather than [GestureDetector] so activity is observed
/// during the bubble phase without ever competing for the gesture arena — a
/// keep-alive tap must never swallow a button press.
class SessionActivityDetector extends ConsumerStatefulWidget {
  const SessionActivityDetector({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SessionActivityDetector> createState() =>
      _SessionActivityDetectorState();
}

class _SessionActivityDetectorState
    extends ConsumerState<SessionActivityDetector> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onPause: () => ref.read(appLockProvider.notifier).onAppPaused(),
      onResume: () => ref.read(appLockProvider.notifier).onAppResumed(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => ref.read(appLockProvider.notifier).recordActivity(),
      child: widget.child,
    );
  }
}
