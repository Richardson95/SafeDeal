import 'package:flutter/foundation.dart';

/// Why we interrupted the user.
///
/// Ordered by how much it matters. A security alert and a marketing message
/// must never look alike, because the day they do is the day a real account
/// takeover gets swiped away with the promos.
enum NotificationKind {
  /// Someone signed in, changed a password, or a new device appeared.
  security('Security'),

  /// Funds moved, or are waiting on you.
  money('Money'),

  /// A dispute needs your evidence or has been ruled on.
  dispute('Dispute'),

  /// Ordinary lifecycle: terms accepted, item delivered.
  deal('Deals'),

  /// Product news. The only kind a user may switch off entirely.
  announcement('News');

  const NotificationKind(this.label);
  final String label;

  /// Cannot be muted. Regulatory and safety obligation, not a growth lever.
  bool get isMandatory => switch (this) {
        security || money || dispute => true,
        deal || announcement => false,
      };
}

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.dealId,
    this.dealReference,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;

  /// Set when tapping should open a deal.
  final String? dealId;
  final String? dealReference;

  bool get isActionable => dealId != null;

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        kind: kind,
        title: title,
        body: body,
        createdAt: createdAt,
        read: read ?? this.read,
        dealId: dealId,
        dealReference: dealReference,
      );
}
