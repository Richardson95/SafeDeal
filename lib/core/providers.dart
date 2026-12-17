import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/fake/fake_auth_repository.dart';
import '../data/fake/fake_escrow_repository.dart';
import '../data/fake/fake_notification_repository.dart';
import '../data/fake/fake_payout_repository.dart';
import '../domain/models/app_notification.dart';
import '../domain/models/chat_message.dart';
import '../domain/models/deal.dart';
import '../domain/models/deal_event.dart';
import '../domain/models/dispute.dart';
import '../domain/models/money.dart';
import '../domain/models/payment_method.dart';
import '../domain/models/sd_user.dart';
import '../domain/models/verification_level.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/escrow_repository.dart';
import '../domain/repositories/notification_repository.dart';
import '../domain/repositories/payout_repository.dart';
import 'media/media_picker.dart';
import 'security/biometric_gate.dart';
import 'security/secure_store.dart';
import 'storage/evidence_storage.dart';
import 'storage/evidence_uploader.dart';

/// The composition root.
///
/// This file is the *only* place that names a concrete repository. Moving to
/// Firebase or your own API means editing the four `Provider` bodies below and
/// nothing else — every screen depends on the abstract interface.
///
/// In tests, override these with `ProviderScope(overrides: [...])`.

/// Platform keystore. Stateless wrapper, safe to construct once.
final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());

final biometricGateProvider = Provider<BiometricGate>((ref) => BiometricGate());

/// Light / dark / follow-system. Defaults to system: a finance app that
/// ignores the phone's night mode feels like it wasn't finished.
final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;

  void set(ThemeMode mode) => state = mode;

  void toggle() => state = switch (state) {
        ThemeMode.dark => ThemeMode.light,
        _ => ThemeMode.dark,
      };
}

/// True once the user has seen onboarding. Read from secure storage at splash.
final onboardingSeenProvider = FutureProvider<bool>(
  (ref) => ref.watch(secureStoreProvider).readFlag(SecureKey.onboardingComplete),
);

/// Whether the user opted into unlocking with a fingerprint or face.
final biometricEnabledProvider = FutureProvider<bool>(
  (ref) => ref.watch(secureStoreProvider).readFlag(SecureKey.biometricEnabled),
);

// --- Repositories -----------------------------------------------------------

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repo = FakeAuthRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

final escrowRepositoryProvider = Provider<EscrowRepository>((ref) {
  final repo = FakeEscrowRepository();
  ref.onDispose(repo.dispose);

  // The fake has no session of its own, so mirror the signed-in user's role
  // into it. A real backend derives this from the request's credentials and
  // never takes the client's word for it.
  ref.listen<SdUser?>(currentUserProvider, (_, user) {
    repo
      ..actingAsAgent = user?.canAdjudicate ?? false
      ..myLevel = user?.verification ?? VerificationLevel.unverified;
  }, fireImmediately: true);

  return repo;
});

/// Copies picked files into app-private storage. See [EvidenceStorage].
final evidenceStorageProvider =
    Provider<EvidenceStorage>((ref) => LocalEvidenceStorage());

/// Sends evidence to SafeDeal. See [EvidenceUploader].
final evidenceUploaderProvider =
    Provider<EvidenceUploader>((ref) => FakeEvidenceUploader());

/// Camera, gallery and document pickers behind one interface.
final mediaPickerProvider = Provider<MediaPicker>((ref) => MediaPicker());

final payoutRepositoryProvider = Provider<PayoutRepository>((ref) {
  final repo = FakePayoutRepository();
  ref.onDispose(repo.dispose);

  // As with escrow: the fake has no session, so mirror the signed-in user. A
  // real backend takes the user and their verified name from the session.
  ref.listen<SdUser?>(currentUserProvider, (_, user) {
    repo
      ..userId = user?.id
      // The BVN record's name, never the name typed at sign-up.
      ..verifiedName = user?.verifiedName ?? ''
      ..canReceivePayouts =
          (user?.verification.canSell ?? false) && user?.verifiedName != null
      ..publish();
  }, fireImmediately: true);

  return repo;
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  final repo = FakeNotificationRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

// --- Auth -------------------------------------------------------------------

/// The signed-in user, or null. The router listens to this to gate routes.
final authStateProvider = StreamProvider<SdUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// Convenience: `null` while loading, which the router treats as "not yet".
final currentUserProvider = Provider<SdUser?>(
  (ref) => ref.watch(authStateProvider).valueOrNull,
);

final isSignedInProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider) != null,
);

// --- Deals ------------------------------------------------------------------

final dealsProvider = StreamProvider<List<Deal>>(
  (ref) => ref.watch(escrowRepositoryProvider).watchDeals(),
);

/// A single deal, live. Family so each detail screen watches only its own.
final dealProvider = StreamProvider.family<Deal, String>(
  (ref, dealId) => ref.watch(escrowRepositoryProvider).watchDeal(dealId),
);

final dealEventsProvider = StreamProvider.family<List<DealEvent>, String>(
  (ref, dealId) => ref.watch(escrowRepositoryProvider).watchEvents(dealId),
);

final dealDisputeProvider = StreamProvider.family<Dispute?, String>(
  (ref, dealId) => ref.watch(escrowRepositoryProvider).watchDispute(dealId),
);

/// True when the signed-in user may open the adjudication console.
///
/// A UI convenience only. The repository re-checks, and the server checks
/// again — showing an agent a button is not the same as letting them move
/// somebody's money.
final canAdjudicateProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider)?.canAdjudicate ?? false,
);

/// Disputes waiting for a ruling. Empty unless the user is an agent.
final adjudicationQueueProvider = StreamProvider<List<Dispute>>(
  (ref) => ref.watch(escrowRepositoryProvider).watchAdjudicationQueue(),
);

final dealMessagesProvider = StreamProvider.family<List<ChatMessage>, String>(
  (ref, dealId) => ref.watch(escrowRepositoryProvider).watchMessages(dealId),
);

/// Deals that still need someone to act. What the dashboard leads with.
final activeDealsProvider = Provider<List<Deal>>((ref) {
  final deals = ref.watch(dealsProvider).valueOrNull ?? const [];
  return deals.where((d) => d.status.isActionable).toList();
});

/// Deals whose money SafeDeal is currently custodian of, from this user's side.
/// These, and only these, sum to [escrowBalanceProvider].
final escrowedDealsProvider = Provider<List<Deal>>((ref) {
  final deals = ref.watch(dealsProvider).valueOrNull ?? const [];
  return deals
      .where((d) => d.status.holdsFunds && d.currentUserIsBuyer)
      .toList();
});

/// Total of the buyer's money currently held by SafeDeal.
///
/// Derived from the deal list rather than fetched separately: two sources for
/// one number is one source too many, and the day they disagree is the day a
/// user stops trusting the app.
final escrowBalanceProvider = Provider<Money>((ref) {
  return ref
      .watch(escrowedDealsProvider)
      .fold(Money.zero, (sum, d) => sum + d.amountInEscrow);
});

// --- Notifications ----------------------------------------------------------

// --- Payouts ----------------------------------------------------------------

final payoutAccountsProvider = StreamProvider<List<BankAccount>>(
  (ref) => ref.watch(payoutRepositoryProvider).watchAccounts(),
);

/// Where releases and refunds go. Null until the user adds an account.
final defaultPayoutAccountProvider = Provider<BankAccount?>((ref) {
  final accounts = ref.watch(payoutAccountsProvider).valueOrNull ?? const [];
  return accounts.where((a) => a.isDefault).firstOrNull ?? accounts.firstOrNull;
});

final notificationsProvider = StreamProvider<List<AppNotification>>(
  (ref) => ref.watch(notificationRepositoryProvider).watchNotifications(),
);

final unreadNotificationsProvider = StreamProvider<int>(
  (ref) => ref.watch(notificationRepositoryProvider).unreadCount(),
);
