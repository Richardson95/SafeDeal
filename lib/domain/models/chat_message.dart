import 'package:flutter/foundation.dart';

/// A message inside a deal.
///
/// Not a chat feature — an evidence trail that happens to look like a chat.
/// Conversations about a deal must live *with* the deal, because "he said he'd
/// ship on Tuesday" is worthless when it's buried in WhatsApp and worth
/// everything when it's timestamped next to the escrow record.
///
/// Consequently messages are never edited or deleted, only sent.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.dealId,
    required this.senderName,
    required this.sentByMe,
    required this.text,
    required this.sentAt,
    this.attachmentLabel,
    this.status = MessageStatus.sent,
  });

  /// A message the platform wrote: "Funds released", "Dispute opened".
  /// Rendered centred and unattributed, so it can never be mistaken for
  /// something the counterparty said.
  const ChatMessage.system({
    required this.id,
    required this.dealId,
    required this.text,
    required this.sentAt,
  })  : senderName = 'SafeDeal',
        sentByMe = false,
        attachmentLabel = null,
        status = MessageStatus.sent;

  final String id;
  final String dealId;
  final String senderName;
  final bool sentByMe;
  final String text;
  final DateTime sentAt;
  final String? attachmentLabel;
  final MessageStatus status;

  bool get isSystem => senderName == 'SafeDeal';

  ChatMessage copyWith({MessageStatus? status}) => ChatMessage(
        id: id,
        dealId: dealId,
        senderName: senderName,
        sentByMe: sentByMe,
        text: text,
        sentAt: sentAt,
        attachmentLabel: attachmentLabel,
        status: status ?? this.status,
      );
}

enum MessageStatus { sending, sent, failed }
