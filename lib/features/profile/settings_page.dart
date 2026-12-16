import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/security/biometric_gate.dart';
import '../../core/security/screen_guard.dart';
import '../../core/security/secure_store.dart';
import '../../core/security/session_manager.dart';
import '../../core/settings/app_preferences.dart';
import '../../design_system/design_system.dart';
import '../legal/legal_document_page.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  String _biometricLabel = 'biometrics';
  bool _biometricAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadBiometrics();
  }

  Future<void> _loadBiometrics() async {
    final gate = ref.read(biometricGateProvider);
    final available = await gate.isAvailable;
    final label = await gate.methodLabel;
    if (mounted) {
      setState(() {
        _biometricAvailable = available;
        _biometricLabel = label;
      });
    }
  }

  Future<void> _setBiometric({required bool value}) async {
    // Enabling app-lock must itself be authenticated. Otherwise someone holding
    // your unlocked phone could enrol their own finger as the gate.
    if (value) {
      final result = await ref.read(biometricGateProvider).authenticate(
            reason: 'Confirm it is you before turning on app lock',
          );
      if (result != UnlockResult.success) return;
    }

    await ref
        .read(secureStoreProvider)
        .writeFlag(SecureKey.biometricEnabled, value: value);
    ref.invalidate(biometricEnabledProvider);

    if (mounted) {
      SdSnack.success(
        context,
        value ? 'App lock is on.' : 'App lock is off.',
      );
    }
  }

  Future<void> _signOut() async {
    final ok = await SdConfirmSheet.show(
      context,
      title: 'Sign out?',
      message:
          'Your deals and money stay exactly where they are. You will need to '
          'sign in again to see them.',
      confirmLabel: 'Sign out',
      icon: Icons.logout_rounded,
      variant: SdButtonVariant.danger,
    );
    if (!ok) return;

    // Order matters. Wipe the local secrets first, so a crash mid-sign-out
    // leaves the device unable to authenticate rather than holding a live
    // token beside a cleared session.
    await ref.read(secureStoreProvider).wipeSession();
    await ref.read(authRepositoryProvider).signOut();
    if (!mounted) return;
    ref.read(appLockProvider.notifier).unlock();
    context.go(SdRoute.welcome.path);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final themeMode = ref.watch(themeModeProvider);
    final biometricOn =
        ref.watch(biometricEnabledProvider).valueOrNull ?? false;

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Settings'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
          children: [
            SdTileGroup(
              header: 'Security',
              children: [
                SdTile(
                  title: 'Unlock with $_biometricLabel',
                  subtitle: _biometricAvailable
                      ? 'Required every time you open SafeDeal'
                      : 'Not available on this device',
                  icon: Icons.fingerprint_rounded,
                  trailing: Switch.adaptive(
                    value: biometricOn && _biometricAvailable,
                    onChanged: _biometricAvailable
                        ? (v) => _setBiometric(value: v)
                        : null,
                  ),
                ),
                _screenshotTile(context),
                _autoLockTile(context),
                SdTile(
                  title: 'Change password',
                  icon: Icons.lock_outline_rounded,
                  onTap: () => context.push(SdRoute.changePassword.path),
                ),
              ],
            ),
            Gap.h16,
            SdTileGroup(
              header: 'Appearance',
              children: [
                SdTile(
                  title: 'Theme',
                  icon: Icons.palette_outlined,
                  value: switch (themeMode) {
                    ThemeMode.system => 'System',
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                  },
                  onTap: () => _pickTheme(context),
                ),
              ],
            ),
            Gap.h16,
            SdTileGroup(
              header: 'Notifications',
              children: [
                _prefTile(
                  title: 'Security alerts',
                  subtitle: 'New sign-ins, password changes, and dispute '
                      'rulings',
                  icon: Icons.shield_outlined,
                  provider: securityAlertsPrefProvider,
                ),
                _prefTile(
                  title: 'Deal updates',
                  subtitle: 'When a deal is funded, delivered, or released',
                  icon: Icons.notifications_outlined,
                  provider: dealUpdatesPrefProvider,
                ),
              ],
            ),
            Gap.h16,
            SdTileGroup(
              header: 'Legal',
              children: [
                SdTile(
                  title: 'Terms of service',
                  icon: Icons.gavel_rounded,
                  onTap: () => context.push(
                    SdRoute.legal.forDocument(LegalDocument.terms.slug),
                  ),
                ),
                SdTile(
                  title: 'Privacy policy',
                  icon: Icons.privacy_tip_outlined,
                  onTap: () => context.push(
                    SdRoute.legal.forDocument(LegalDocument.privacy.slug),
                  ),
                ),
              ],
            ),
            Gap.h24,
            SdTileGroup(
              children: [
                SdTile(
                  title: 'Sign out',
                  icon: Icons.logout_rounded,
                  destructive: true,
                  onTap: _signOut,
                ),
                SdTile(
                  title: 'Delete account',
                  icon: Icons.delete_forever_outlined,
                  destructive: true,
                  onTap: () => context.push(SdRoute.deleteAccount.path),
                ),
              ],
            ),
            Gap.h24,
            Center(
              child: Text(
                'SafeDeal 0.1.0',
                style: SdType.bodySmall.copyWith(color: c.textTertiary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A notification preference row: a labelled switch that persists on change.
  Widget _prefTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required AsyncNotifierProvider<BoolPref, bool> provider,
  }) {
    final value = ref.watch(provider).valueOrNull ?? true;
    return SdTile(
      title: title,
      subtitle: subtitle,
      icon: icon,
      trailing: Switch.adaptive(
        value: value,
        onChanged: (v) => ref.read(provider.notifier).set(value: v),
      ),
    );
  }

  Widget _screenshotTile(BuildContext context) {
    final on = ref.watch(screenshotProtectionProvider).valueOrNull ?? true;
    // Nothing to toggle where the platform can't act at all (web, desktop,
    // tests) — offer the switch disabled with an honest reason.
    final controllable = ScreenGuard.isSupported;

    final subtitle = !controllable
        ? 'Not available on this platform'
        : !on
            ? 'Screenshots are allowed on every screen'
            : ScreenGuard.blocksCaptureWhenOn
                ? 'Screens showing money are blocked from capture'
                : 'iOS cannot fully block screenshots — we hide the '
                    'app-switcher preview instead';

    return SdTile(
      title: 'Screenshot protection',
      subtitle: subtitle,
      icon: Icons.screenshot_monitor_rounded,
      trailing: Switch.adaptive(
        value: on && controllable,
        onChanged: controllable
            ? (v) =>
                ref.read(screenshotProtectionProvider.notifier).set(value: v)
            : null,
      ),
    );
  }

  Widget _autoLockTile(BuildContext context) {
    final on = ref.watch(autoLockPrefProvider).valueOrNull ?? true;
    return SdTile(
      title: 'Automatic lock',
      subtitle: on
          ? 'Locks after ${SessionPolicy.idleTimeout.inMinutes} minutes of '
              'inactivity'
          : 'Stays unlocked while the app is open',
      icon: Icons.timer_outlined,
      trailing: Switch.adaptive(
        value: on,
        onChanged: (v) => ref.read(autoLockPrefProvider.notifier).set(value: v),
      ),
    );
  }

  Future<void> _pickTheme(BuildContext context) async {
    final mode = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Text(
                'Theme',
                style: SdType.titleLarge.copyWith(
                  color: context.colors.textPrimary,
                ),
              ),
            ),
            SdTile(
              title: 'Follow the system',
              icon: Icons.brightness_auto_rounded,
              onTap: () => Navigator.of(context).pop(ThemeMode.system),
            ),
            SdTile(
              title: 'Light',
              icon: Icons.light_mode_rounded,
              onTap: () => Navigator.of(context).pop(ThemeMode.light),
            ),
            SdTile(
              title: 'Dark',
              icon: Icons.dark_mode_rounded,
              onTap: () => Navigator.of(context).pop(ThemeMode.dark),
            ),
            Gap.h16,
          ],
        ),
      ),
    );
    if (mode != null) ref.read(themeModeProvider.notifier).set(mode);
  }
}
