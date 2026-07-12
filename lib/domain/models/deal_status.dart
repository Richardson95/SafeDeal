/// The lifecycle of an escrow deal.
///
/// This enum is the safety-critical core of SafeDeal. Money moves on state
/// transitions, so the set of *legal* transitions is encoded here rather than
/// scattered across screens and API handlers. A UI that can't invent an
/// illegal transition can't release funds it shouldn't.
enum DealStatus {
  /// Buyer is still composing. Nothing sent, nothing owed.
  draft,

  /// Terms sent to the counterparty, awaiting their acceptance.
  pendingAcceptance,

  /// Counterparty rejected the terms. Terminal.
  declined,

  /// Both sides agreed. Buyer must now deposit into escrow.
  awaitingFunding,

  /// Funds are held by SafeDeal. The seller may safely begin work.
  /// This is the state the entire product exists to create.
  funded,

  /// Seller says they've delivered. Buyer has a window to inspect.
  delivered,

  /// Buyer confirmed. Funds released to seller. Terminal, happy path.
  completed,

  /// Someone escalated. Funds frozen pending evidence review.
  disputed,

  /// Funds returned to the buyer (mutual cancel, or dispute found for buyer).
  /// Terminal.
  refunded,

  /// Called off before funding. Terminal.
  cancelled,

  /// Nobody acted in time. Terminal.
  expired;

  /// No further transitions are possible. The ledger entry is final.
  bool get isTerminal => switch (this) {
        completed || refunded || declined || cancelled || expired => true,
        _ => false,
      };

  /// SafeDeal is currently custodian of the buyer's money.
  ///
  /// Drives the "₦X held in escrow" indicators, and is the flag that must be
  /// reconciled against the partner bank's balance.
  bool get holdsFunds => switch (this) {
        funded || delivered || disputed => true,
        _ => false,
      };

  /// Ended without the seller being paid.
  bool get isUnhappyEnding => switch (this) {
        declined || cancelled || expired || refunded => true,
        _ => false,
      };

  /// Whether this deal needs a human to do something right now.
  bool get isActionable => !isTerminal;

  /// The legal next states. Everything not listed is rejected.
  Set<DealStatus> get allowedTransitions => switch (this) {
        draft => {pendingAcceptance, cancelled},
        pendingAcceptance => {awaitingFunding, declined, cancelled, expired},
        awaitingFunding => {funded, cancelled, expired},
        // A funded deal can never simply be "cancelled" — money is already
        // held, so it must exit through `refunded`, which is a ledger event.
        funded => {delivered, disputed, refunded},
        delivered => {completed, disputed},
        // An agent rules for the seller (completed) or the buyer (refunded).
        // The claimant may also withdraw, which returns the deal to whichever
        // state it was in when the dispute opened. The enum cannot know which
        // of those two that was, so it permits both and `Deal.transitionTo`
        // enforces that the destination matches `preDisputeStatus`.
        disputed => {completed, refunded, funded, delivered},
        completed || refunded || declined || cancelled || expired => const {},
      };

  /// States a deal can be disputed from, and therefore the only states a
  /// withdrawn dispute can return it to.
  static const disputableFrom = {funded, delivered};

  bool canTransitionTo(DealStatus next) => allowedTransitions.contains(next);

  /// Short label for pills and lists.
  String get label => switch (this) {
        draft => 'Draft',
        pendingAcceptance => 'Awaiting acceptance',
        declined => 'Declined',
        awaitingFunding => 'Awaiting payment',
        funded => 'In escrow',
        delivered => 'Awaiting confirmation',
        completed => 'Completed',
        disputed => 'In dispute',
        refunded => 'Refunded',
        cancelled => 'Cancelled',
        expired => 'Expired',
      };

  /// One plain sentence, written to reassure. Shown under the status pill on
  /// the deal screen. No jargon — the reader may be a first-time user who is
  /// mid-transaction with a stranger and quietly anxious.
  String get explainer => switch (this) {
        draft => 'Only you can see this. Send it when the terms look right.',
        pendingAcceptance =>
          'Waiting for the other party to review and accept your terms.',
        declined => 'The other party did not accept these terms.',
        awaitingFunding =>
          'Terms are agreed. Deposit the funds to start the deal safely.',
        funded =>
          'Your money is held securely by SafeDeal. It will not reach the '
              'seller until you confirm delivery.',
        delivered =>
          'The seller says they have delivered. Inspect it, then release the '
              'payment or open a dispute.',
        completed => 'Payment released. This deal is closed.',
        disputed =>
          'Funds are frozen while our team reviews the evidence from both '
              'sides. Nobody can move this money.',
        refunded => 'The money was returned to the buyer. This deal is closed.',
        cancelled => 'This deal was called off before any money was deposited.',
        expired => 'This deal timed out before it was funded.',
      };

  /// Position in the happy-path progress indicator, or null if this status is
  /// off the main track (dispute, refund, expiry).
  int? get happyPathStep => switch (this) {
        draft || pendingAcceptance => 0,
        awaitingFunding => 1,
        funded => 2,
        delivered => 3,
        completed => 4,
        _ => null,
      };

  static const happyPathLabels = [
    'Agree terms',
    'Fund escrow',
    'Deliver',
    'Inspect',
    'Released',
  ];
}
