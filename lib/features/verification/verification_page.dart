import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/security/screen_guard.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/verification_level.dart';
import '../../domain/repositories/auth_repository.dart';

/// The KYC ladder.
///
/// Buyers never need to climb it: signing up is enough to buy up to the Basic
/// limit. Vendors must reach BVN verification to sell and be paid. Each rung
/// states plainly what it costs the user (more identity) and what it buys them. Framing verification as a benefit rather than
/// an obstacle is the difference between a 20% and an 80% completion rate.
class VerificationPage extends ConsumerStatefulWidget {
  const VerificationPage({this.startWithBvn = false, super.key});

  /// Open the BVN + selfie sheet on arrival. Set when someone signs up as a
  /// vendor, so the step they chose is in front of them, not one tap away.
  final bool startWithBvn;

  @override
  ConsumerState<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends ConsumerState<VerificationPage> {
  @override
  void initState() {
    super.initState();
    if (!widget.startWithBvn) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final level = ref.read(currentUserProvider)?.verification;
      // Already able to sell: nothing to open.
      if (level == null || level.canSell) return;
      _IdentityFlow.show(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();

    return SecureScreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: const Text('Verification'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xxxl),
          children: [
            Text(
              'Verify to sell,\nor to buy more',
              style: SdType.displayMedium.copyWith(color: c.textPrimary),
            ),
            Gap.h8,
            Text(
              'Buying needs nothing more than your account, for deals up to '
              '₦100,000. To sell, or to buy above that, verify with your BVN. '
              'It is how buyers know a real, named person is on the other end.',
              style: SdType.bodyLarge.copyWith(
                color: c.textSecondary,
                height: 1.55,
              ),
            ),
            Gap.h32,
            for (final level in VerificationLevel.values) ...[
              _LevelCard(
                level: level,
                current: user.verification,
                onStart: () => _start(level),
              ),
              Gap.h12,
            ],
            Gap.h16,
            SdBanner.ai(
              context,
              'Your BVN and selfie go straight to our verification partner. '
              'SafeDeal never stores your BVN or your selfie, and no one you '
              'deal with ever sees them.',
              title: 'What happens to your BVN',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _start(VerificationLevel level) async {
    switch (level) {
      case VerificationLevel.unverified:
      case VerificationLevel.basic:
        return;
      case VerificationLevel.identity:
        await _IdentityFlow.show(context, ref);
      case VerificationLevel.business:
        await _BusinessFlow.show(context, ref);
    }
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.current,
    required this.onStart,
  });

  final VerificationLevel level;
  final VerificationLevel current;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = current.tier >= level.tier;
    final isNext = level.tier == current.tier + 1;
    final tone = level.tone(c);

    return SdCard(
      borderColor: isNext ? c.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: done ? tone.withValues(alpha: 0.12) : c.surfaceSunken,
                  borderRadius: Radii.rSm,
                ),
                child: Icon(
                  done ? Icons.check_rounded : level.icon,
                  color: done ? tone : c.textTertiary,
                  size: Sizes.iconMd,
                ),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      level.title,
                      style: SdType.titleMedium.copyWith(color: c.textPrimary),
                    ),
                    Gap.h2,
                    Text(
                      level.limitDescription,
                      style: SdType.bodySmall.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              if (done)
                Icon(Icons.verified_rounded, color: tone, size: Sizes.iconMd),
            ],
          ),
          if (!done) ...[
            Gap.h16,
            Divider(color: c.border, height: 1),
            Gap.h16,
            Row(
              children: [
                Icon(
                  Icons.description_outlined,
                  size: 14,
                  color: c.textTertiary,
                ),
                Gap.w8,
                Expanded(
                  child: Text(
                    level.requirement,
                    style: SdType.bodySmall.copyWith(color: c.textTertiary),
                  ),
                ),
              ],
            ),
            if (isNext) ...[
              Gap.h16,
              SdButton(
                label: 'Start verification',
                size: SdButtonSize.medium,
                onPressed: onStart,
              ),
            ] else ...[
              Gap.h12,
              Text(
                'Complete the previous level first.',
                style: SdType.bodySmall.copyWith(color: c.textTertiary),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Identity capture, standing in for a real document scanner.
///
/// The submission model, the repository call, the pending state, and the
/// rejection path are all real. Only the camera is missing — and the fake
/// rejects a document whose path contains "expired", so the failure screen is
/// reachable today rather than discovered in production.
class _IdentityFlow extends ConsumerStatefulWidget {
  const _IdentityFlow();

  static Future<void> show(BuildContext context, WidgetRef _) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _IdentityFlow(),
      );

  @override
  ConsumerState<_IdentityFlow> createState() => _IdentityFlowState();
}

class _IdentityFlowState extends ConsumerState<_IdentityFlow> {
  final _bvn = TextEditingController();
  bool _selfieCaptured = false;
  bool _busy = false;

  @override
  void dispose() {
    _bvn.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).submitIdentityVerification(
            IdentitySubmission(
              bvn: _bvn.text,
              selfieImagePath: '/tmp/selfie.jpg',
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      SdSnack.success(context, 'BVN verified. You can now sell on SafeDeal.');
    } on AuthFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ready = _bvn.text.length == 11 && _selfieCaptured;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Verify with your BVN',
                style: SdType.headlineSmall.copyWith(color: c.textPrimary),
              ),
              Gap.h8,
              Text(
                'Takes about a minute. Dial *565*0# on the phone linked to '
                'your bank if you do not know your BVN.',
                style: SdType.bodyMedium.copyWith(color: c.textSecondary),
              ),
              Gap.h24,
              SdTextField(
                label: 'BVN',
                hint: '11 digits',
                controller: _bvn,
                prefixIcon: Icons.pin_outlined,
                keyboardType: TextInputType.number,
                maxLength: 11,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
              Gap.h16,
              _CaptureTile(
                title: 'Take a selfie',
                subtitle: 'We check it matches the photo on your BVN.',
                icon: Icons.face_rounded,
                done: _selfieCaptured,
                onTap: () => setState(() => _selfieCaptured = true),
              ),
              Gap.h24,
              SdButton(
                label: _busy ? 'Checking your BVN…' : 'Submit',
                isLoading: _busy,
                onPressed: ready ? _submit : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BusinessFlow extends ConsumerStatefulWidget {
  const _BusinessFlow();

  static Future<void> show(BuildContext context, WidgetRef _) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _BusinessFlow(),
      );

  @override
  ConsumerState<_BusinessFlow> createState() => _BusinessFlowState();
}

class _BusinessFlowState extends ConsumerState<_BusinessFlow> {
  final _name = TextEditingController();
  final _rc = TextEditingController();
  final _address = TextEditingController();
  bool _certificate = false;
  bool _busy = false;
  String? _rcError;

  @override
  void dispose() {
    _name.dispose();
    _rc.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _rcError = null;
    });
    try {
      await ref.read(authRepositoryProvider).submitBusinessVerification(
            BusinessSubmission(
              businessName: _name.text,
              rcNumber: _rc.text,
              address: _address.text,
              certificatePath: '/tmp/cac.pdf',
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      SdSnack.success(context, 'Your business is verified.');
    } on VerificationRejected catch (e) {
      if (mounted) setState(() => _rcError = e.message);
    } on AuthFailure catch (e) {
      if (mounted) SdSnack.error(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ready = _name.text.trim().isNotEmpty &&
        _rc.text.trim().isNotEmpty &&
        _address.text.trim().isNotEmpty &&
        _certificate;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Verify your business',
                style: SdType.headlineSmall.copyWith(color: c.textPrimary),
              ),
              Gap.h8,
              Text(
                'Verified businesses get the gold badge, priority dispute '
                'handling, and no preset transaction ceiling.',
                style: SdType.bodyMedium.copyWith(color: c.textSecondary),
              ),
              Gap.h24,
              SdTextField(
                label: 'Registered business name',
                hint: 'Lagos Auto Hub Ltd',
                controller: _name,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.next,
              ),
              Gap.h20,
              SdTextField(
                label: 'CAC registration number',
                hint: 'RC1234567',
                controller: _rc,
                errorText: _rcError,
                onChanged: (_) => setState(() => _rcError = null),
                textInputAction: TextInputAction.next,
              ),
              Gap.h20,
              SdTextField(
                label: 'Business address',
                hint: '14 Adeola Odeku St, Victoria Island, Lagos',
                controller: _address,
                onChanged: (_) => setState(() {}),
                maxLines: 2,
              ),
              Gap.h20,
              _CaptureTile(
                title: 'Upload your CAC certificate',
                subtitle: 'PDF or a clear photo.',
                icon: Icons.upload_file_rounded,
                done: _certificate,
                onTap: () => setState(() => _certificate = true),
              ),
              Gap.h24,
              SdButton(
                label: 'Submit for review',
                isLoading: _busy,
                onPressed: ready ? _submit : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptureTile extends StatelessWidget {
  const _CaptureTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.done,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          color: done ? c.secondarySubtle : c.surfaceSunken,
          borderRadius: Radii.rMd,
          border: Border.all(color: done ? c.secondaryBorder : c.border),
        ),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle_rounded : icon,
              color: done ? c.secondaryEmphasis : c.textSecondary,
              size: Sizes.iconLg,
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    done ? 'Captured' : title,
                    style: SdType.titleSmall.copyWith(
                      color: done ? c.onSecondarySubtle : c.textPrimary,
                    ),
                  ),
                  Gap.h2,
                  Text(
                    subtitle,
                    style: SdType.bodySmall.copyWith(color: c.textTertiary),
                  ),
                ],
              ),
            ),
            if (!done)
              Icon(
                Icons.camera_alt_rounded,
                color: c.textTertiary,
                size: Sizes.iconMd,
              ),
          ],
        ),
      ),
    );
  }
}
