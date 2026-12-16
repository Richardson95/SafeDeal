import 'dart:io';

import 'package:flutter/material.dart';

import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/formatters.dart';
import '../domain/models/chat_message.dart';
import '../domain/models/dispute.dart';

/// One message in a deal thread.
///
/// The user's own messages are navy; the counterparty's are a neutral surface.
/// Never green — green means money moved, and a chat bubble has moved nothing.
class SdChatBubble extends StatelessWidget {
  const SdChatBubble({required this.message, super.key});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    if (message.isSystem) return _SystemLine(message: message);

    final mine = message.sentByMe;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        // Never let a bubble span the full width: without a margin the reader
        // loses the visual cue of who is speaking.
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: Gap.sm),
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.md,
            vertical: Gap.sm + 2,
          ),
          decoration: BoxDecoration(
            color: mine ? c.primary : c.surface,
            border: mine ? null : Border.all(color: c.border),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(Radii.md),
              topRight: const Radius.circular(Radii.md),
              bottomLeft: Radius.circular(mine ? Radii.md : Radii.xs),
              bottomRight: Radius.circular(mine ? Radii.xs : Radii.md),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.attachmentLabel != null) ...[
                Container(
                  padding: const EdgeInsets.all(Gap.sm),
                  margin: const EdgeInsets.only(bottom: Gap.sm),
                  decoration: BoxDecoration(
                    color: mine
                        ? Colors.white.withValues(alpha: 0.12)
                        : c.surfaceSunken,
                    borderRadius: Radii.rXs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.description_rounded,
                        size: 16,
                        color: mine ? Colors.white70 : c.textSecondary,
                      ),
                      Gap.w8,
                      Flexible(
                        child: Text(
                          message.attachmentLabel!,
                          overflow: TextOverflow.ellipsis,
                          style: SdType.bodySmall.copyWith(
                            color: mine ? Colors.white : c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Text(
                message.text,
                style: SdType.bodyMedium.copyWith(
                  color: mine ? c.onPrimary : c.textPrimary,
                  height: 1.4,
                ),
              ),
              Gap.h4,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Fmt.time(message.sentAt),
                    style: SdType.bodySmall.copyWith(
                      fontSize: 10.5,
                      color: mine ? Colors.white70 : c.textTertiary,
                    ),
                  ),
                  if (mine) ...[
                    Gap.w4,
                    Icon(
                      switch (message.status) {
                        MessageStatus.sending => Icons.schedule_rounded,
                        MessageStatus.sent => Icons.done_all_rounded,
                        MessageStatus.failed => Icons.error_outline_rounded,
                      },
                      size: 12,
                      color: message.status == MessageStatus.failed
                          ? c.errorSubtle
                          : Colors.white70,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A platform announcement inside the thread. Centred and unattributed so it
/// can never be mistaken for something the counterparty said.
class _SystemLine extends StatelessWidget {
  const _SystemLine({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: Gap.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.md,
          vertical: Gap.xs + 2,
        ),
        decoration: BoxDecoration(
          color: c.surfaceSunken,
          borderRadius: Radii.rFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_rounded, size: 11, color: c.textTertiary),
            Gap.w4,
            Text(
              message.text,
              style: SdType.bodySmall.copyWith(
                fontSize: 11,
                color: c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A date separator between message groups.
class SdChatDayDivider extends StatelessWidget {
  const SdChatDayDivider({required this.at, super.key});

  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.md),
      child: Row(
        children: [
          Expanded(child: Divider(color: c.border)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md),
            child: Text(
              Fmt.dayLabel(at),
              style: SdType.labelSmall.copyWith(color: c.textTertiary),
            ),
          ),
          Expanded(child: Divider(color: c.border)),
        ],
      ),
    );
  }
}

/// A single piece of uploaded evidence.
///
/// Images render their actual thumbnail. An agent scanning twelve attachments
/// should not have to open each one to discover which is the cracked screen.
class SdEvidenceTile extends StatelessWidget {
  const SdEvidenceTile({
    required this.evidence,
    this.onTap,
    this.onRemove,
    super.key,
  });

  final Evidence evidence;
  final VoidCallback? onTap;

  /// Only offered on evidence the user has not yet submitted.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final icon = switch (evidence.kind) {
      EvidenceKind.photo || EvidenceKind.screenshot => Icons.image_rounded,
      EvidenceKind.chat => Icons.forum_rounded,
      EvidenceKind.video => Icons.videocam_rounded,
      EvidenceKind.document => Icons.description_rounded,
      EvidenceKind.trackingNumber => Icons.local_shipping_rounded,
      EvidenceKind.receipt => Icons.receipt_long_rounded,
    };

    final file = evidence.file;
    final showThumbnail = file != null && file.isImage;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.rSm,
        child: Container(
          padding: const EdgeInsets.all(Gap.md),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: Radii.rSm,
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: Radii.rXs,
                child: SizedBox.square(
                  dimension: 44,
                  child: showThumbnail
                      ? Image.file(
                          File(file.path),
                          fit: BoxFit.cover,
                          // A file can vanish between listing and painting —
                          // the OS clears caches, the user clears storage.
                          // Fall back rather than throwing in a build.
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: c.surfaceSunken,
                            child: Icon(
                              Icons.broken_image_rounded,
                              size: Sizes.iconMd,
                              color: c.textTertiary,
                            ),
                          ),
                        )
                      : ColoredBox(
                          color: c.surfaceSunken,
                          child: Icon(
                            icon,
                            size: Sizes.iconMd,
                            color: c.textSecondary,
                          ),
                        ),
                ),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      evidence.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SdType.titleSmall.copyWith(color: c.textPrimary),
                    ),
                    Gap.h2,
                    Text(
                      [
                        evidence.platform != null
                            ? '${evidence.platform!.label} chat'
                            : evidence.kind.label,
                        if (file != null) file.humanSize,
                        evidence.submittedBy,
                        Fmt.relative(evidence.submittedAt),
                      ].join('  •  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SdType.bodySmall.copyWith(color: c.textTertiary),
                    ),
                    if (evidence.note != null) ...[
                      Gap.h4,
                      Text(
                        evidence.note!,
                        style: SdType.bodySmall.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove',
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.close_rounded,
                    size: Sizes.iconMd,
                    color: c.textTertiary,
                  ),
                )
              else if (file != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: Sizes.iconMd,
                  color: c.textTertiary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen look at one attachment.
///
/// Wrapped in [SecureScreen] by its caller: an evidence photo may be somebody's
/// passport, and it must not land in a screenshot or the app switcher.
class SdEvidenceViewer extends StatelessWidget {
  const SdEvidenceViewer({required this.evidence, super.key});

  final Evidence evidence;

  static Future<void> open(BuildContext context, Evidence evidence) {
    if (evidence.file == null) return Future.value();
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SdEvidenceViewer(evidence: evidence),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final file = evidence.file!;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(evidence.label, style: SdType.titleMedium),
        systemOverlayStyle: SdOverlay.onNavy,
      ),
      body: Center(
        child: file.isImage
            ? InteractiveViewer(
                // Agents zoom into serial numbers and damage. 5x is enough to
                // read a label on a 1920px capture without going to mush.
                maxScale: 5,
                child: Image.file(
                  File(file.path),
                  errorBuilder: (context, _, _) => _Unavailable(
                    message: 'This file is no longer on this device.',
                  ),
                ),
              )
            : _Unavailable(
                message: file.isVideo
                    ? 'Video playback is not built yet.\n${file.humanSize}'
                    : '${file.originalName ?? 'Document'}\n${file.humanSize}',
              ),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Gap.xxxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.insert_drive_file_rounded,
            color: Colors.white38,
            size: 56,
          ),
          Gap.h16,
          Text(
            message,
            textAlign: TextAlign.center,
            style: SdType.bodyMedium.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
