import 'package:flutter/foundation.dart';

/// Why a buyer or seller escalated.
///
/// A closed list, not free text. Structured reasons let the risk model see that
/// one seller attracts nine "not as described" claims while another attracts
/// none — which free-form prose can never surface.
enum DisputeReason {
  notDelivered(
    'Nothing was delivered',
    'The deadline passed and I received nothing.',
  ),
  notAsDescribed(
    'Not as described',
    'I received something materially different from what we agreed.',
  ),
  damaged('Arrived damaged', 'The item was broken or unusable on arrival.'),
  counterfeit('Counterfeit or fake', 'The item is not genuine.'),
  incomplete('Partially delivered', 'Some of what we agreed is missing.'),
  qualityOfWork(
    'Work not to standard',
    'The service was delivered but does not meet what we agreed.',
  ),
  other('Something else', 'None of the above describes my problem.');

  const DisputeReason(this.label, this.hint);
  final String label;
  final String hint;
}

/// What the parties uploaded to prove their case.
enum EvidenceKind {
  photo('Photo', 'Take or choose a photo'),
  video('Video', 'Record or choose a video'),
  document('Document', 'PDF, receipt, contract'),
  screenshot('Screenshot', 'A listing or page screenshot'),
  chat('Chat', 'Screenshots or an export of where the deal was discussed'),
  trackingNumber('Tracking number', 'A courier tracking reference'),
  receipt('Receipt', 'Proof of payment');

  const EvidenceKind(this.label, this.hint);
  final String label;
  final String hint;

  /// Whether submitting this requires a file at all. A tracking number is
  /// evidence too, and forcing the user to photograph it would be absurd.
  bool get needsFile => this != trackingNumber;

  /// Whether the stored file can be rendered as an image thumbnail.
  bool get isImage => this == photo || this == screenshot || this == receipt;
}

/// Where the two parties discussed the deal. Most SafeDeal deals start in a
/// DM, so the chat is often the only record of what was actually agreed.
enum ChatPlatform {
  whatsapp('WhatsApp'),
  instagram('Instagram'),
  tiktok('TikTok'),
  facebook('Facebook / Messenger'),
  telegram('Telegram'),
  jiji('Jiji'),
  x('X (Twitter)'),
  sms('SMS'),
  other('Somewhere else');

  const ChatPlatform(this.label);
  final String label;
}

/// A file that has been copied into app-private storage.
///
/// Holds a path, never bytes. Evidence videos run to tens of megabytes and
/// keeping them in a model that gets rebuilt on every frame is how a dispute
/// screen runs a phone out of memory.
@immutable
class StoredFile {
  const StoredFile({
    required this.path,
    required this.sizeBytes,
    required this.mimeType,
    this.originalName,
    this.remoteId,
  });

  /// The local copy. After upload this is only a cache for thumbnails: the
  /// OS may clear it, and the dispute team never sees it.
  final String path;
  final int sizeBytes;
  final String mimeType;

  /// What the user's file was called before we copied it. Shown in the UI;
  /// never used to construct a path, because a filename from a content
  /// provider is attacker-controlled and may contain `../`.
  final String? originalName;

  /// SafeDeal's server-side id for the uploaded copy. Null until uploaded.
  /// The uploaded copy is the evidence; it is what the dispute team reviews,
  /// and it survives the user losing or wiping their phone.
  final String? remoteId;

  bool get isUploaded => remoteId != null;

  StoredFile uploadedAs(String id) => StoredFile(
        path: path,
        sizeBytes: sizeBytes,
        mimeType: mimeType,
        originalName: originalName,
        remoteId: id,
      );

  bool get isImage => mimeType.startsWith('image/');
  bool get isVideo => mimeType.startsWith('video/');

  String get humanSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

@immutable
class Evidence {
  const Evidence({
    required this.id,
    required this.kind,
    required this.label,
    required this.submittedBy,
    required this.submittedByIsBuyer,
    required this.submittedAt,
    this.file,
    this.note,
    this.platform,
  });

  final String id;
  final EvidenceKind kind;

  /// For chat evidence: where the conversation took place.
  final ChatPlatform? platform;

  /// A one-line description. For a tracking number this *is* the number.
  final String label;

  final String submittedBy;

  /// Which side of the deal submitted it. Stored explicitly rather than
  /// inferred from the name: a dispute agent must be able to attribute every
  /// file even after a user changes their display name.
  final bool submittedByIsBuyer;

  final DateTime submittedAt;

  /// Null for text-only evidence such as a tracking number.
  final StoredFile? file;

  final String? note;
}

/// Where a dispute stands.
enum DisputeStatus {
  /// Both sides may still upload. Funds frozen.
  awaitingEvidence('Awaiting evidence'),

  /// The window closed; an agent is reading.
  underReview('Under review'),

  /// Money went back to the buyer.
  resolvedForBuyer('Resolved for buyer'),

  /// Money went on to the seller.
  resolvedForSeller('Resolved for seller'),

  /// The claimant dropped it. The deal resumes where it left off.
  withdrawn('Withdrawn');

  const DisputeStatus(this.label);
  final String label;

  bool get isResolved => switch (this) {
        resolvedForBuyer || resolvedForSeller || withdrawn => true,
        _ => false,
      };

  /// Evidence may still be added.
  bool get acceptsEvidence => this == awaitingEvidence;

  /// An agent may rule on it.
  bool get isAdjudicable => switch (this) {
        awaitingEvidence || underReview => true,
        _ => false,
      };
}

/// How an agent ruled.
///
/// Deliberately binary. A partial refund sounds humane and is a trap: it needs
/// a ledger that can split a single escrow hold across two payees, plus a
/// second dispute over the split. Until the ledger supports it, offering the
/// option would write cheques the system cannot cash.
enum DisputeOutcome {
  forBuyer(
    'Refund the buyer',
    'The full amount returns to the buyer. The seller receives nothing.',
  ),
  forSeller(
    'Release to the seller',
    'The seller is paid in full. The buyer receives nothing back.',
  );

  const DisputeOutcome(this.label, this.consequence);
  final String label;
  final String consequence;

  DisputeStatus get resultingStatus => switch (this) {
        forBuyer => DisputeStatus.resolvedForBuyer,
        forSeller => DisputeStatus.resolvedForSeller,
      };
}

/// An agent's decision, and the reasoning behind it.
@immutable
class DisputeResolution {
  const DisputeResolution({
    required this.outcome,
    required this.rationale,
    required this.agentName,
    required this.decidedAt,
  });

  final DisputeOutcome outcome;

  /// Owed to both parties. A decision that moves someone's money without an
  /// explanation is indistinguishable, from where they sit, from theft.
  final String rationale;

  final String agentName;
  final DateTime decidedAt;

  /// The floor for a ruling that has to survive being read by the loser.
  static const minimumRationaleLength = 40;
}

@immutable
class Dispute {
  const Dispute({
    required this.id,
    required this.dealId,
    required this.reason,
    required this.description,
    required this.openedByName,
    required this.openedByIsBuyer,
    required this.openedAt,
    required this.status,
    this.evidence = const [],
    this.resolution,
    this.resolvedAt,
  });

  final String id;
  final String dealId;
  final DisputeReason reason;

  /// The claimant's own account, in their words.
  final String description;

  final String openedByName;
  final bool openedByIsBuyer;
  final DateTime openedAt;
  final DisputeStatus status;
  final List<Evidence> evidence;

  /// Present once an agent has ruled.
  final DisputeResolution? resolution;

  final DateTime? resolvedAt;

  /// How long both sides have to submit evidence before review begins.
  static const evidenceWindow = Duration(days: 5);

  DateTime get evidenceClosesAt => openedAt.add(evidenceWindow);

  Duration get timeLeftForEvidence {
    final left = evidenceClosesAt.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Evidence from one side of the deal, oldest first.
  List<Evidence> evidenceFrom({required bool buyer}) =>
      evidence.where((e) => e.submittedByIsBuyer == buyer).toList();

  /// A dispute where only one side ever spoke is a dispute an agent should be
  /// slower to rule on. Surfaced in the console.
  bool get isOneSided =>
      evidenceFrom(buyer: true).isEmpty || evidenceFrom(buyer: false).isEmpty;

  Dispute copyWith({
    DisputeStatus? status,
    List<Evidence>? evidence,
    DisputeResolution? resolution,
    DateTime? resolvedAt,
  }) =>
      Dispute(
        id: id,
        dealId: dealId,
        reason: reason,
        description: description,
        openedByName: openedByName,
        openedByIsBuyer: openedByIsBuyer,
        openedAt: openedAt,
        status: status ?? this.status,
        evidence: evidence ?? this.evidence,
        resolution: resolution ?? this.resolution,
        resolvedAt: resolvedAt ?? this.resolvedAt,
      );
}
