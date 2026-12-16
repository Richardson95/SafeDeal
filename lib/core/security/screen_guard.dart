import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Blocks the OS from capturing screens that show money, identity documents,
/// or dispute evidence.
///
/// ## Platform reality, stated plainly
///
/// **Android** — `FLAG_SECURE` genuinely works. The screenshot fails, screen
/// recording produces a black frame, and the window is excluded from the
/// recents thumbnail. Non-rooted casting is blocked too.
///
/// **iOS** — there is **no public API that can prevent a screenshot.** Any
/// library claiming otherwise is either lying or relying on a private API that
/// will get the build rejected. What is actually achievable, and what this
/// class does:
///   * cover the window with an opaque view when the app resigns active, so
///     the app-switcher snapshot and any background screenshot show the SafeDeal
///     mark instead of an escrow balance;
///   * receive `userDidTakeScreenshot` *after the fact*, which lets us log the
///     event to the audit trail.
///
/// So on iOS this is deterrence and forensics, not prevention. Design flows on
/// the assumption a determined user can photograph any screen — including with
/// a second phone, which defeats every platform on earth.
class ScreenGuard {
  ScreenGuard._();

  static const _channel = MethodChannel('ng.safedeal/screen_guard');

  /// Nested secure screens are common (a deal detail pushes a receipt sheet).
  /// Without ref-counting, popping the inner one would unprotect the outer.
  static int _holders = 0;

  /// The user's master switch from Settings. When off, no screen engages the
  /// guard even while sensitive content is on display. Defaults on; loaded from
  /// secure storage at launch and updated live from the settings toggle.
  static bool _userEnabled = true;

  /// Mirrors the OS flag's actual state, so [_reconcile] only crosses the
  /// method channel when something genuinely changed.
  static bool _osApplied = false;

  /// Escape hatch for capturing screenshots of protected screens — store
  /// listings, design review, golden tests, demo recordings.
  ///
  /// ```
  /// flutter run --dart-define=SD_DISABLE_SCREEN_GUARD=true
  /// ```
  ///
  /// `&& kDebugMode` is the whole safety story: the define is inert in profile
  /// and release builds, so nobody can ship a store binary with screenshot
  /// protection switched off by a stray CI flag. Do not remove that clause.
  static const _bypassRequested = bool.fromEnvironment(
    'SD_DISABLE_SCREEN_GUARD',
  );

  static bool get _bypassed => _bypassRequested && kDebugMode;

  /// Whether this platform can do *anything* about capture — ignoring the user
  /// preference and whether a secure screen is currently mounted.
  static bool get _platformCapable =>
      !kIsWeb && !_bypassed && (Platform.isAndroid || Platform.isIOS);

  /// Kept for callers asking "could this device ever guard a screen at all".
  static bool get isSupported => _platformCapable;

  /// The user's current preference. Read by the settings toggle.
  static bool get userEnabled => _userEnabled;

  /// True only where capture is actually *prevented right now*: Android, with
  /// the user's protection left on. Drives the settings subtitle.
  static bool get preventsCapture =>
      _platformCapable && _userEnabled && Platform.isAndroid;

  /// Whether turning protection on *blocks* capture outright (Android) rather
  /// than merely hiding the app-switcher snapshot (iOS). Independent of the
  /// user's current choice, so the settings copy can be honest either way.
  static bool get blocksCaptureWhenOn =>
      _platformCapable && Platform.isAndroid;

  /// Flip the master switch. Applies immediately: if a secure screen is on
  /// display when the user turns protection off, the OS flag drops now rather
  /// than on the next navigation.
  static Future<void> setUserEnabled({required bool enabled}) async {
    _userEnabled = enabled;
    await _reconcile();
  }

  static Future<void> acquire() async {
    _holders++;
    await _reconcile();
  }

  static Future<void> release() async {
    if (_holders > 0) _holders--;
    await _reconcile();
  }

  /// Brings the OS flag in line with intent. Protection is applied only while
  /// at least one secure screen is mounted *and* the user hasn't switched it
  /// off — and only on a platform that can honour it. Ref-counting stays
  /// preference-independent so toggling the switch can't desync the count.
  static Future<void> _reconcile() async {
    final desired = _platformCapable && _userEnabled && _holders > 0;
    if (desired == _osApplied) return;
    _osApplied = desired;
    await _invoke(desired ? 'enable' : 'disable');
  }

  static Future<void> _invoke(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // Host app hasn't registered the channel (unit tests, desktop). Failing
      // loudly here would break tests for no security benefit — the guard is
      // defence in depth, never the only control.
      assert(() {
        debugPrint('ScreenGuard: channel unavailable, "$method" skipped.');
        return true;
      }());
    } on PlatformException catch (e) {
      debugPrint('ScreenGuard: $method failed — ${e.message}');
    }
  }
}

/// Marks its subtree as sensitive. Protection is engaged while mounted.
///
/// Wrap escrow balances, OTP entry, ID upload, and dispute evidence:
/// ```dart
/// SecureScreen(child: FundDealPage(dealId: id))
/// ```
class SecureScreen extends StatefulWidget {
  const SecureScreen({required this.child, super.key});

  final Widget child;

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  @override
  void initState() {
    super.initState();
    ScreenGuard.acquire();
  }

  @override
  void dispose() {
    // Fire-and-forget: dispose cannot await, and a dropped release would only
    // leave the app *more* protected than required.
    ScreenGuard.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
