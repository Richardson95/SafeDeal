# SafeDeal

Trust infrastructure for online commerce. Money goes into escrow, not to the
stranger, and stays there until both sides are satisfied.

Flutter (Dart 3.10), Android + iOS.

---

## Running it

```bash
flutter pub get
flutter run
```

The app runs today against in-memory fake repositories. Sign in with the seeded
account:

| | |
|---|---|
| Email | `demo@safedeal.ng` |
| Password | `Demo@1234` |
| OTP (sign-up) | `123456` |

To open the adjudication console, sign in as the seeded dispute agent:

| | |
|---|---|
| Email | `agent@safedeal.ng` |
| Password | `Agent@1234` |

In production an agent is a separate, SSO-backed identity — never a member
account with a flag flipped.

Buyers verify nothing beyond sign-up and can pay up to ₦100,000 per deal; a
refund goes back to the account they paid from. Vendors must verify with BVN +
selfie before they can sell or add a payout account. The demo account is
already BVN-verified; sign up a new account to see the buyer-only experience.
In the BVN step, any 11-digit BVN passes except one ending `0000`.

Late delivery: deal `SD-3PV8KW` (Ankara fabric) is a day past its delivery
date. As the buyer you can report it and watch the 48-hour refund countdown.
The refund itself is a staff action (`EscrowRepository.refundLateDelivery`)
for the admin panel, which is not built yet.

Dispute evidence (chat screenshots, exported chats, receipts, photos, video)
is uploaded when attached. The upload is simulated by `FakeEvidenceUploader`;
production requirements are in `lib/core/storage/evidence_uploader.dart`.

Adding a payout account uses a simulated name lookup. Any 10-digit number
resolves to the signed-in user's name, except one ending `0000` (no such
account) or `9999` (someone else's account, so it is refused).

Screens showing money or credentials are screenshot-protected on Android. To
capture them for design review or store listings:

```bash
flutter run --dart-define=SD_DISABLE_SCREEN_GUARD=true
```

That define is inert in release builds — see `lib/core/security/screen_guard.dart`.

---

## Architecture

```
lib/
  core/
    theme/        design tokens: palette -> semantic colors -> ThemeData
    security/     secure storage, biometric lock, session timeout, screen guard
    router/       go_router: bottom-nav shell + centralised auth gating
    utils/        validators, date/duration formatters
    providers.dart   <- the composition root; the ONLY file naming a concrete repo
  domain/
    models/       Money, Deal, DealStatus, DealEvent, Dispute, TrustScore,
                  WalletTransaction, AppNotification, PaymentChannel
    repositories/ abstract interfaces + sealed failure types
  data/fake/      in-memory implementations
  design_system/  SdButton, SdDealCard, SdTrustRing, SdEscrowStepper,
                  SdTimeline, SdMoneyField, SdConfirmSheet, SdChatBubble, ...
  features/
    splash, onboarding, auth, lock
    shell/        bottom nav + floating "new deal" button
    home/         dashboard
    deals/        list, detail, create wizard, fund, chat, search
    disputes/     open dispute, dispute detail + evidence
    payouts/      bank accounts escrow pays into (there is no wallet)
    verification/ KYC ladder (identity, business)
    profile/      trust breakdown, settings
    notifications/
```

Dependencies point inward. `features` and `design_system` depend on `domain`;
`domain` depends on nothing. Swapping the backend means writing one class per
repository interface and editing four lines of `providers.dart` — no screen
changes.

### Screens

| Route | What it does |
|---|---|
| `/home` | Escrow balance, quick actions, three most recent deals |
| `/deals` | Filterable list — buying/selling × needs-you/in-escrow/disputed/closed |
| `/deal/:id` | Timeline, counterparty trust, money breakdown, state-driven actions |
| `/deal/new` | Four-step wizard: role → what → how much → with whom → review |
| `/deal/:id/fund` | Choose a payment channel and deposit into escrow |
| `/deal/:id/chat` | Message thread, kept with the deal as evidence |
| `/deal/:id/dispute` | Open a dispute, or view the existing one and add evidence |
| `/deal/search` | Look a deal up by its `SD-XXXXXX` reference |
| `/verification` | The KYC ladder and what each rung unlocks |
| `/payout-accounts` | Bank accounts that releases and refunds are paid into (no wallet) |
| `/payout-accounts/add` | Add an account; the name on it must match the user's |
| `/profile` | Trust score with full factor breakdown |
| `/settings` | App lock, theme, notification policy, sign out |
| `/notifications` | Notification centre, badged on the bell |
| `/adjudication` | **Agent only.** Queue of disputes awaiting a ruling, oldest first |
| `/adjudication/:id` | **Agent only.** Both sides' evidence, and the ruling |

---

## Decisions worth knowing

**Money is never a `double`.** `Money` holds an integer count of kobo. `0.1 +
0.2 != 0.3` in binary floating point, and a platform whose business is holding
other people's money cannot shed fractions of a kobo. Fees are taken in basis
points (2% = `percentageOf(200)`), and `Money.allocate(n)` distributes
remainders so split payouts always sum back to the whole.

**`DealStatus` is a guarded state machine.** Legal transitions are declared on
the enum, not scattered across screens. A funded deal can never be
plain-`cancelled` — money is already held, so it must exit through `refunded`,
which is a ledger event. `Deal.transitionTo` throws on an illegal move rather
than silently no-opping. The client guard keeps the UI honest; the **server**
remains the authority on moving money.

**Money held is not money paid.** Escrow (`funded`) renders navy, not green.
Green is reserved for `completed`, the only state where funds actually moved.
Colouring held funds green would tell a seller they've been paid and a buyer
they've lost the money — both wrong.

**Filled green buttons use a deeper emerald than the brand's `#16A34A`.**
White on `#16A34A` scores 3.3:1, which fails WCAG AA for button labels. The
brand green remains the identity colour for icons, rings, and progress bars,
where the 3:1 non-text threshold applies and it passes comfortably. See the
contrast policy in `lib/core/theme/app_colors.dart`.

**Auto-release is timed from delivery, not funding.** A construction deal may be
funded months before handover; anchoring the inspection window to `fundedAt`
would release the seller's payment the instant they marked it delivered.

**`MainActivity` extends `FlutterFragmentActivity`.** `local_auth` shows
`BiometricPrompt`, a `DialogFragment`, which needs a `FragmentActivity` host.
On a plain `FlutterActivity` app-lock throws at runtime — on exactly the devices
it exists to protect. Do not change the superclass.

**A withdrawn dispute resumes exactly where it left off.** `Deal.preDisputeStatus`
remembers whether the deal was `funded` or `delivered` when the dispute opened.
The enum lists both as legal exits from `disputed` because it has no memory;
`Deal.transitionTo` rejects the wrong one. Resuming a `funded` deal as
`delivered` would hand the seller an inspection clock and an auto-release they
never earned.

**Adjudication is binary: refund the buyer, or release to the seller.** A partial
refund sounds humane and is a trap — it needs a ledger that can split one escrow
hold across two payees, plus a second dispute over the split. Until the ledger
supports it, offering the option would write cheques the system cannot cash.

**A ruling requires a written reason.** `resolveDispute` rejects anything under
40 characters, and the console disables its button until both an outcome and a
rationale exist — so an agent cannot pick the outcome first and reverse-engineer
the justification. Both parties see the reason and the agent's name. A decision
that moves someone's money without an explanation is indistinguishable, from
where they sit, from theft.

**Evidence never touches the shared gallery.** Files are copied into
`getApplicationSupportDirectory()` under a minted 128-bit hex name. The user's
own filename is kept for display only, never joined into a path — a name from a
content provider is attacker-controlled and may contain `../`. Verified on
device: `-rw------- 0442cbc8…jpg`, owner-only, inside app-private storage.

**Android declares no `CAMERA` permission.** `image_picker` captures through
`ACTION_IMAGE_CAPTURE`, which delegates to the camera app and needs none.
Declaring it would oblige us to request it at runtime for no gain, and an escrow
app asking for camera access is exactly the kind of thing that makes people
close it. The manifest declares `<queries>` for the capture intents instead.

---

## Security posture, stated honestly

| Control | Android | iOS |
|---|---|---|
| Screenshot / recording block | **Yes** — `FLAG_SECURE` | **No.** No public API exists |
| App-switcher snapshot hidden | Yes | Yes — opaque navy cover on resign-active |
| Screenshot detection | n/a | Yes, after the fact (audit trail) |
| Secrets at rest | EncryptedSharedPreferences (Keystore) | Keychain, `first_unlock_this_device` |
| Cloud backup of app data | Disabled | Keychain item not migrated to new devices |
| Biometric app-lock | Yes | Yes |
| Cleartext HTTP | Blocked app-wide | — |

Any library claiming to block iOS screenshots is using a private API or lying.
Assume every screen is photographable — a second phone defeats every platform.

App-lock is a **local** gate. It proves who holds the phone; it does not mint a
session token. Anything that moves money still requires a live, server-verified
session.

`minSdk` is pinned to `max(flutter.minSdkVersion, 23)`. Below API 23,
`flutter_secure_storage` silently degrades to plain SharedPreferences — refresh
tokens in cleartext on disk.

---

## Tests

```bash
flutter test
```

67 tests. The interesting ones are not widget smoke tests:

- `test/domain/money_test.dart` — exact arithmetic, half-up fee rounding,
  remainder-preserving allocation.
- `test/domain/deal_status_test.dart` — no state is a dead end, no terminal
  state has an exit, funds can't be released from an unfunded deal.
- `test/domain/deal_test.dart` — the platform never creates or destroys money
  (`buyerPays - sellerReceives == platformFee`, for every fee payer).

---

## Not built yet

Every screen exists and every flow runs. What is missing is real infrastructure,
not UI.

- **Backend.** Everything runs on the four fakes in `lib/data/fake/`. The
  screens do not know or care.
- **Payments.** Holding customer funds needs a licensed partner. `PaymentChannel`
  models the hand-off; nothing actually moves money. Design that integration
  before you launch, not after.
- **Evidence upload to a server.** Files are captured, validated and stored
  privately on the device. Nothing leaves the phone — there is no bucket to put
  them in yet, and the dispute agent in production is not on this handset.
- **Video playback.** A video attachment is stored and listed; tapping it shows
  its size, not its frames. Needs `video_player`.
- **KYC document capture.** Still a stub: the verification flow records that a
  document *type* was chosen. The dispute evidence pipeline is the one to reuse
  when wiring it up.
- **Push notifications.** The in-app notification centre works; nothing is
  delivered while the app is closed.
- **Localisation.** `intl` is wired; no `.arb` files yet.

## The app icon

Generated, never hand-drawn:

```bash
python tool/generate_icon.py      # draws the three source PNGs
dart run flutter_launcher_icons   # fans them out to Android + iOS
```

`tool/generate_icon.py` renders the shield from the **same bezier coordinates**
as `_ShieldPainter` in `lib/design_system/sd_logo.dart`. Edit the script, not
the PNGs — an app icon that is a near-miss of the in-app logo reads as sloppy
in exactly the place a finance app cannot afford to.

Three outputs, because the platforms want different things:

| File | Consumed by |
|---|---|
| `icon.png` | iOS, legacy Android launchers, Play Store listing. Flattened — iOS rejects an alpha channel |
| `icon_foreground.png` | Android 8+ adaptive icon, over a flat `#0F3D91` background layer |
| `icon_monochrome.png` | Android 13+ themed icon, tinted by the system to match the wallpaper |

The checkmark is *punched out* of the shield rather than stroked in navy, so one
silhouette serves all three: over navy it yields a navy check, and as a themed
icon the system tints only what remains.

`FOREGROUND_SCALE` looks small (0.80) because `flutter_launcher_icons` wraps the
foreground in a 16% inset before the launcher's mask applies. The constant is
derived, not guessed — see the comment above it.

## Before shipping

- Replace the debug signing config in `android/app/build.gradle.kts`.
- Certificate-pin the API client once a backend exists.
- Screen passwords against a breached-password corpus server-side. The denylist
  in `validators.dart` is indicative only; an attacker never runs your validator.
- Re-check `SdConfirmSheet` copy on every irreversible action. Two of the three
  bugs found while testing this build were copy shown to the wrong party.

## Gradle memory

`android/gradle.properties` pins the daemon to 4 GB. The Flutter template ships
`-Xmx8G -XX:MaxMetaspaceSize=4G`; on a machine also running an emulator that
reserves 12 GB, pushes the system into swap, and made a release build take over
two hours in R8. Raise it only if R8 reports an actual `OutOfMemoryError`.
