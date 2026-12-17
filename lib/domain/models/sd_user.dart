import 'package:flutter/foundation.dart';

import 'trust_score.dart';
import 'verification_level.dart';

/// What this account is allowed to do.
///
/// Adjudication decides where other people's money goes, so it is gated on the
/// *server*-issued role. This enum exists so the client can hide a console it
/// has no business showing — it is not, and must never be treated as, the
/// authorisation itself.
enum UserRole {
  /// Buys and sells. Everyone.
  member,

  /// A SafeDeal dispute agent. Can read both sides' evidence and rule.
  disputeAgent;

  bool get canAdjudicate => this == disputeAgent;
}

/// A SafeDeal account.
///
/// Deliberately does *not* carry tokens, passwords, or a session. Those live in
/// secure storage behind `SecureStore`, never in a model that could end up in a
/// log line, a crash report, or a widget's `toString()`.
@immutable
class SdUser {
  const SdUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.verification,
    required this.trustScore,
    required this.joinedAt,
    this.avatarUrl,
    this.businessName,
    this.verifiedName,
    this.isPremium = false,
    this.role = UserRole.member,
  });

  final String id;
  final String fullName;
  final String email;
  final String phone;
  final VerificationLevel verification;
  final TrustScore trustScore;
  final DateTime joinedAt;
  final String? avatarUrl;
  final String? businessName;

  /// The name on the user's BVN record, as the verification partner returned
  /// it. Null until BVN verification passes. Set by the server, never typed.
  ///
  /// Payout accounts are checked against this, not [fullName]. [fullName] is
  /// whatever was typed at sign-up; checking payouts against it would let
  /// someone verify with their own BVN and then be paid into an account in any
  /// name they chose to sign up with.
  final String? verifiedName;

  /// Paid subscriber — earns the gold treatment.
  final bool isPremium;

  /// Never trust this for authorisation. See [UserRole].
  final UserRole role;

  bool get canAdjudicate => role.canAdjudicate;

  /// The name to show on a deal. A registered business trades under its
  /// business name; a counterparty needs to see the entity they can pursue.
  String get displayName => businessName ?? fullName;

  /// Up to two letters for the fallback avatar.
  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.firstLetters(2);
    return '${parts.first.firstLetters(1)}${parts.last.firstLetters(1)}';
  }

  /// `+234 803 *** 4521` — enough to recognise your own number, not enough for
  /// a shoulder-surfer to reuse it.
  String get maskedPhone {
    if (phone.length < 6) return phone;
    final head = phone.substring(0, phone.length - 6);
    final tail = phone.substring(phone.length - 3);
    return '$head***$tail';
  }

  /// `d***e@gmail.com`
  String get maskedEmail {
    final at = email.indexOf('@');
    if (at <= 1) return email;
    final name = email.substring(0, at);
    final domain = email.substring(at);
    if (name.length <= 2) return '${name[0]}***$domain';
    return '${name[0]}***${name[name.length - 1]}$domain';
  }

  int get accountAgeDays => DateTime.now().difference(joinedAt).inDays;

  SdUser copyWith({
    String? fullName,
    String? email,
    String? phone,
    VerificationLevel? verification,
    TrustScore? trustScore,
    String? avatarUrl,
    String? businessName,
    String? verifiedName,
    bool? isPremium,
    UserRole? role,
  }) =>
      SdUser(
        id: id,
        fullName: fullName ?? this.fullName,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        verification: verification ?? this.verification,
        trustScore: trustScore ?? this.trustScore,
        joinedAt: joinedAt,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        businessName: businessName ?? this.businessName,
        verifiedName: verifiedName ?? this.verifiedName,
        isPremium: isPremium ?? this.isPremium,
        role: role ?? this.role,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is SdUser && other.id == id;

  @override
  int get hashCode => id.hashCode;

  /// Redacted on purpose. `toString()` output reaches crash reporters.
  @override
  String toString() => 'SdUser($id)';
}

extension on String {
  String firstLetters(int n) =>
      (length <= n ? this : substring(0, n)).toUpperCase();
}
