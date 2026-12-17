import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/change_password_page.dart';
import '../../features/auth/forgot_password_page.dart';
import '../../features/auth/otp_page.dart';
import '../../features/auth/sign_in_page.dart';
import '../../features/auth/sign_up_page.dart';
import '../../features/auth/welcome_page.dart';
import '../../features/deals/create_deal_page.dart';
import '../../features/deals/deal_chat_page.dart';
import '../../features/deals/deal_detail_page.dart';
import '../../features/deals/deals_list_page.dart';
import '../../features/deals/fund_deal_page.dart';
import '../../features/deals/search_deal_page.dart';
import '../../features/disputes/adjudicate_page.dart';
import '../../features/disputes/adjudication_queue_page.dart';
import '../../features/disputes/open_dispute_page.dart';
import '../../features/home/dashboard_page.dart';
import '../../features/legal/legal_document_page.dart';
import '../../features/notifications/notifications_page.dart';
import '../../features/onboarding/onboarding_page.dart';
import '../../features/payouts/add_payout_account_page.dart';
import '../../features/payouts/payout_accounts_page.dart';
import '../../features/profile/delete_account_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/profile/settings_page.dart';
import '../../features/shell/app_shell.dart';
import '../../features/splash/splash_page.dart';
import '../../features/verification/verification_page.dart';
import '../providers.dart';

/// Every destination in the app, named once.
///
/// Screens navigate with `context.go(SdRoute.deals.path)` rather than raw
/// strings, so a renamed path is a compile error instead of a dead link.
enum SdRoute {
  // Pre-auth.
  splash('/splash'),
  onboarding('/onboarding'),
  welcome('/welcome'),
  signIn('/sign-in'),
  signUp('/sign-up'),
  verifyOtp('/verify-otp'),
  forgotPassword('/forgot-password'),

  // The three bottom-nav branches.
  home('/home'),
  deals('/deals'),
  profile('/profile'),

  // Pushed full-screen routes.
  //
  // `newDeal` must be declared before `dealDetail`: go_router matches in
  // declaration order, and `/deal/:id` would otherwise swallow `/deal/new`
  // and try to open a deal whose id is the literal string "new".
  newDeal('/deal/new'),
  searchDeal('/deal/search'),
  dealDetail('/deal/:id'),
  fundDeal('/deal/:id/fund'),
  dealChat('/deal/:id/chat'),
  openDispute('/deal/:id/dispute'),

  verification('/verification'),
  settings('/settings'),
  changePassword('/change-password'),
  deleteAccount('/delete-account'),
  payoutAccounts('/payout-accounts'),
  addPayoutAccount('/payout-accounts/add'),
  notifications('/notifications'),

  /// Terms and privacy. Public: a person must be able to read what they are
  /// agreeing to *before* they have an account to read it with.
  legal('/legal/:doc'),

  // Agent-only. Gated in `redirect` below, and again by each screen.
  disputeQueue('/adjudication'),
  adjudicate('/adjudication/:id');

  const SdRoute(this.path);
  final String path;

  /// Substitutes `:id`. `SdRoute.fundDeal.forDeal('deal_1')` -> `/deal/deal_1/fund`.
  String forDeal(String dealId) => path.replaceFirst(':id', dealId);

  /// Substitutes `:doc`. `SdRoute.legal.forDocument('terms')` -> `/legal/terms`.
  String forDocument(String slug) => path.replaceFirst(':doc', slug);

  /// Reachable without a session.
  static const _publicPaths = {
    '/splash',
    '/onboarding',
    '/welcome',
    '/sign-in',
    '/sign-up',
    '/verify-otp',
    '/forgot-password',
  };

  /// Meaningless once you're signed in — bounce away from these.
  static const _preAuthOnlyPaths = {
    '/welcome',
    '/sign-in',
    '/sign-up',
    '/verify-otp',
    '/forgot-password',
  };

  /// The legal documents are reachable signed-out, by prefix: the welcome
  /// screen links to them, and bouncing that reader to sign-in would be a fine
  /// joke to play on someone trying to read what they are about to agree to.
  static bool isPublic(String path) =>
      _publicPaths.contains(path) || path.startsWith('/legal/');

  static bool isPreAuthOnly(String path) => _preAuthOnlyPaths.contains(path);
}

/// Keys let go_router keep the shell mounted while pushing full-screen routes
/// above it. Without the root key, `/deal/new` would render *inside* the
/// bottom bar, which is wrong for a modal task the user must finish or abandon.
final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // go_router wants a Listenable to know when to re-run `redirect`. Bumping a
  // counter on every auth change is the cheapest bridge from Riverpod's
  // stream-shaped world to that API.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: SdRoute.splash.path,
    refreshListenable: refresh,
    debugLogDiagnostics: false,

    /// The single source of truth for who may see what.
    ///
    /// Centralising this is a security property, not a convenience. If each
    /// screen guarded itself, the one screen that forgot would be the breach.
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);

      // Auth state not yet resolved. Hold on the splash rather than flashing
      // the welcome screen at a user who is, in fact, signed in.
      if (auth.isLoading) return null;

      final signedIn = auth.valueOrNull != null;
      final loc = state.matchedLocation;

      // The splash decides for itself where to go once it has read the
      // onboarding flag, so never redirect away from it.
      if (loc == SdRoute.splash.path) return null;

      if (!signedIn && !SdRoute.isPublic(loc)) return SdRoute.welcome.path;
      if (signedIn && SdRoute.isPreAuthOnly(loc)) return SdRoute.home.path;

      // Adjudication decides where other people's money goes. Hiding the route
      // is the cheapest of the three checks that guard it — the screens refuse
      // to render, and the repository refuses to act, for a non-agent.
      if (loc.startsWith('/adjudication') &&
          !(auth.valueOrNull?.canAdjudicate ?? false)) {
        return SdRoute.home.path;
      }

      return null;
    },

    routes: [
      GoRoute(path: SdRoute.splash.path, builder: (_, _) => const SplashPage()),
      GoRoute(
        path: SdRoute.onboarding.path,
        builder: (_, _) => const OnboardingPage(),
      ),
      GoRoute(
        path: SdRoute.welcome.path,
        builder: (_, _) => const WelcomePage(),
      ),
      GoRoute(path: SdRoute.signIn.path, builder: (_, _) => const SignInPage()),
      GoRoute(path: SdRoute.signUp.path, builder: (_, _) => const SignUpPage()),
      GoRoute(
        path: SdRoute.verifyOtp.path,
        builder: (context, state) =>
            OtpPage(
              destination: state.uri.queryParameters['to'] ?? '',
              asVendor: state.uri.queryParameters['vendor'] == '1',
            ),
      ),
      GoRoute(
        path: SdRoute.forgotPassword.path,
        builder: (_, _) => const ForgotPasswordPage(),
      ),

      // The three persistent tabs. `indexedStack` keeps each branch's scroll
      // position and navigation stack alive across tab switches — a user who
      // scrolls halfway down their deals, checks their profile, and comes back
      // should land exactly where they left.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellNavigatorKey,
            routes: [
              GoRoute(
                path: SdRoute.home.path,
                builder: (_, _) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: SdRoute.deals.path,
                builder: (_, _) => const DealsListPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: SdRoute.profile.path,
                builder: (_, _) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),

      // Full-screen routes, pushed above the shell.
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.newDeal.path,
        builder: (_, _) => const CreateDealPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.searchDeal.path,
        builder: (_, _) => const SearchDealPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.dealDetail.path,
        builder: (context, state) =>
            DealDetailPage(dealId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.fundDeal.path,
        builder: (context, state) =>
            FundDealPage(dealId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.dealChat.path,
        builder: (context, state) =>
            DealChatPage(dealId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.openDispute.path,
        builder: (context, state) =>
            OpenDisputePage(dealId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.verification.path,
        builder: (_, state) => VerificationPage(
          startWithBvn: state.uri.queryParameters['start'] == 'bvn',
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.settings.path,
        builder: (_, _) => const SettingsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.changePassword.path,
        builder: (_, _) => const ChangePasswordPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.deleteAccount.path,
        builder: (_, _) => const DeleteAccountPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.payoutAccounts.path,
        builder: (_, _) => const PayoutAccountsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.addPayoutAccount.path,
        builder: (_, _) => const AddPayoutAccountPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.notifications.path,
        builder: (_, _) => const NotificationsPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.legal.path,
        builder: (context, state) {
          final document =
              LegalDocument.fromSlug(state.pathParameters['doc'] ?? '');
          // An unknown slug is a bad deep link, not a crash. Send them to the
          // terms rather than a red screen.
          return LegalDocumentPage(document: document ?? LegalDocument.terms);
        },
      ),

      // `/adjudication` before `/adjudication/:id` — go_router matches in
      // declaration order, and the parameterised path would otherwise swallow
      // the queue.
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.disputeQueue.path,
        builder: (_, _) => const AdjudicationQueuePage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: SdRoute.adjudicate.path,
        builder: (context, state) =>
            AdjudicatePage(dealId: state.pathParameters['id']!),
      ),
    ],

    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, size: 48),
              const SizedBox(height: 16),
              Text(
                'That page does not exist.',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.go(SdRoute.home.path),
                child: const Text('Back to safety'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
});
