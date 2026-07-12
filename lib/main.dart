import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/security/screen_guard.dart';
import 'core/security/secure_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Portrait only. Every layout here is a single thumb-reachable column; a
  // landscape escrow stepper helps nobody, and locking orientation removes an
  // entire class of layout bug from a product that renders money.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Draw behind the system bars. Per-theme icon brightness is handled by
  // AppBarTheme.systemOverlayStyle, so it flips correctly with dark mode.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Apply the saved screenshot-protection preference before the first frame,
  // so a user who switched it off last session isn't briefly surprised by it
  // snapping back on. Absent (first launch) reads as on — the secure default.
  await ScreenGuard.setUserEnabled(
    enabled: await SecureStore()
        .readFlag(SecureKey.screenshotProtection, defaultValue: true),
  );

  runApp(const ProviderScope(child: SafeDealApp()));
}
