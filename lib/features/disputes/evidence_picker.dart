import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/media_picker.dart';
import '../../core/providers.dart';
import '../../core/storage/evidence_storage.dart';
import '../../core/storage/evidence_uploader.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/dispute.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Picks evidence, validates it, uploads it to SafeDeal, and hands back
/// [EvidenceDraft]s ready to submit.
///
/// Every file is uploaded here, at attach time, so a dispute never depends on
/// a copy that lives only on the user's phone (see [EvidenceUploader]).
///
/// Returns an empty list if the user backed out — which is not an error and
/// must not raise a snackbar. Every other failure surfaces a specific message.
class EvidencePicker {
  const EvidencePicker._();

  static Future<List<EvidenceDraft>> show(
    BuildContext context,
    WidgetRef ref, {
    required String dealId,
  }) async {
    final source = await showModalBottomSheet<_Source>(
      context: context,
      // Six options plus a header exceed the default sheet height on a short
      // phone. Without this the last option is clipped and Flutter paints the
      // overflow stripes.
      isScrollControlled: true,
      builder: (context) => const _SourceSheet(),
    );
    if (source == null || !context.mounted) return const [];

    if (source == _Source.trackingNumber) {
      final draft = await _askForTrackingNumber(context);
      return [?draft];
    }

    // Chats: ask where the conversation happened before opening the picker,
    // so the agent always knows which app a screenshot came from.
    ChatPlatform? platform;
    if (source == _Source.chatScreenshots || source == _Source.chatExport) {
      platform = await _askForPlatform(context);
      if (platform == null || !context.mounted) return const [];
    }

    final picker = ref.read(mediaPickerProvider);
    final storage = ref.read(evidenceStorageProvider);
    final uploader = ref.read(evidenceUploaderProvider);

    final List<PickedMedia> picked;
    try {
      picked = switch (source) {
        _Source.chatScreenshots => await picker.photosFromGallery(),
        _Source.chatExport => [await picker.chatExport()],
        _Source.receipt => [await picker.receipt()],
        _Source.camera => [await picker.photoFromCamera()],
        _Source.gallery => [await picker.photoFromGallery()],
        _Source.recordVideo => [await picker.videoFromCamera()],
        _Source.chooseVideo => [await picker.videoFromGallery()],
        _Source.document => [await picker.document()],
        _Source.trackingNumber => throw StateError('handled above'),
      };
    } on PickFailure catch (e) {
      if (!context.mounted) return const [];
      // Cancelling is a decision, not a failure. Saying "no file was chosen"
      // to someone who just pressed Back is nagging.
      if (e is! PickCancelled) SdSnack.error(context, e.message);
      return const [];
    }

    if (!context.mounted) return const [];

    final progress = _showProgress(context);
    final drafts = <EvidenceDraft>[];
    final kept = <StoredFile>[];
    try {
      for (var i = 0; i < picked.length; i++) {
        final p = picked[i];
        final prefix =
            picked.length > 1 ? 'Uploading ${i + 1} of ${picked.length}' : 'Uploading';
        progress.update('$prefix…', 0);

        final stored = await storage.store(p.path, originalName: p.name);
        kept.add(stored);
        final uploaded = await uploader.upload(
          stored,
          dealId: dealId,
          onProgress: (v) => progress.update('$prefix…', v),
        );

        final kind = _kindFor(source, uploaded);
        drafts.add(
          EvidenceDraft(
            kind: kind,
            label: _labelFor(
              source,
              kind,
              p,
              platform: platform,
              index: i,
              count: picked.length,
            ),
            file: uploaded,
            platform: platform,
          ),
        );
      }
      progress.close();
      return drafts;
    } on UploadFailed catch (e) {
      progress.close();
      // All or nothing: half a chat is worse than none, because it reads as
      // the whole story.
      for (final f in kept) {
        storage.delete(f);
      }
      if (context.mounted) SdSnack.error(context, e.message);
      return const [];
    } on StorageFailure catch (e) {
      progress.close();
      for (final f in kept) {
        storage.delete(f);
      }
      if (!context.mounted) return const [];

      switch (e) {
        case FileTooLarge(:final limitBytes):
          SdSnack.error(
            context,
            'That file is over ${limitBytes ~/ (1024 * 1024)}MB. '
            'Trim the video, or upload a photo instead.',
          );
        case UnsupportedFileType(:final extension):
          SdSnack.error(
            context,
            extension.isEmpty
                ? 'We cannot read that kind of file.'
                : 'We cannot use .$extension files as evidence.',
          );
        case StorageUnavailable():
          SdSnack.error(context, e.message);
      }
      return const [];
    }
  }

  static Future<ChatPlatform?> _askForPlatform(BuildContext context) =>
      showModalBottomSheet<ChatPlatform>(
        context: context,
        isScrollControlled: true,
        builder: (context) {
          final c = context.colors;
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.xl,
                      Gap.md,
                      Gap.xl,
                      Gap.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Where did you discuss the deal?',
                          style: SdType.titleLarge.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                        Gap.h4,
                        Text(
                          'Show the other person\'s name or handle and the '
                          'dates in your screenshots.',
                          style: SdType.bodySmall.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final p in ChatPlatform.values)
                    SdTile(
                      title: p.label,
                      icon: Icons.forum_outlined,
                      onTap: () => Navigator.of(context).pop(p),
                    ),
                  Gap.h16,
                ],
              ),
            ),
          );
        },
      );

  /// What a human should see in the evidence list.
  ///
  /// A document keeps the name its owner gave it — that name is often the
  /// evidence ("GTBank statement June.pdf"). A camera capture does not:
  /// image_picker hands back `scaled_cad6fa38-0216-….jpg`, which tells a
  /// dispute agent nothing and looks like a leak of our internals.
  static String _labelFor(
    _Source source,
    EvidenceKind kind,
    PickedMedia p, {
    ChatPlatform? platform,
    int index = 0,
    int count = 1,
  }) {
    if (platform != null) {
      final what = source == _Source.chatExport ? 'exported chat' : 'chat';
      return count > 1
          ? '${platform.label} $what (${index + 1} of $count)'
          : '${platform.label} $what';
    }
    if (source == _Source.document || source == _Source.receipt) {
      final name = p.name;
      if (name != null && name.trim().isNotEmpty) return name;
    }
    return '${kind.label} · ${Fmt.time(DateTime.now())}';
  }

  /// The kind is inferred from what the file *is*, not from which button was
  /// pressed: a user who taps "Document" and picks a JPEG should still get a
  /// thumbnail.
  static EvidenceKind _kindFor(_Source source, StoredFile file) {
    if (source == _Source.chatScreenshots || source == _Source.chatExport) {
      return EvidenceKind.chat;
    }
    if (source == _Source.receipt) return EvidenceKind.receipt;
    if (file.isVideo) return EvidenceKind.video;
    if (file.isImage) {
      return source == _Source.gallery
          ? EvidenceKind.screenshot
          : EvidenceKind.photo;
    }
    return EvidenceKind.document;
  }

  static _ProgressHandle _showProgress(BuildContext context) {
    final status = ValueNotifier<(String, double)>(('Uploading…', 0));
    final entry = OverlayEntry(
      builder: (context) => ColoredBox(
        color: context.colors.scrim,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(Gap.xl),
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: Radii.rMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<(String, double)>(
                  valueListenable: status,
                  builder: (context, s, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 200,
                        child: LinearProgressIndicator(
                          value: s.$2 == 0 ? null : s.$2,
                          color: context.colors.primaryEmphasis,
                        ),
                      ),
                      Gap.h16,
                      Text(
                        s.$1,
                        style: SdType.bodyMedium
                            .copyWith(color: context.colors.textSecondary),
                      ),
                      Gap.h4,
                      Text(
                        'Saved to SafeDeal, so it is safe even if you lose '
                        'your phone.',
                        style: SdType.bodySmall
                            .copyWith(color: context.colors.textTertiary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    return _ProgressHandle(entry, status);
  }

  static Future<EvidenceDraft?> _askForTrackingNumber(
    BuildContext context,
  ) async {
    final controller = TextEditingController();
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tracking number',
                  style: SdType.headlineSmall
                      .copyWith(color: context.colors.textPrimary),
                ),
                Gap.h8,
                Text(
                  'The courier reference. An agent can check it directly.',
                  style: SdType.bodyMedium
                      .copyWith(color: context.colors.textSecondary),
                ),
                Gap.h24,
                SdTextField(
                  label: 'Reference',
                  hint: 'GIG-LOS-88420193',
                  controller: controller,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
                ),
                Gap.h20,
                SdButton(
                  label: 'Attach',
                  onPressed: () =>
                      Navigator.of(context).pop(controller.text.trim()),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    controller.dispose();
    if (value == null || value.isEmpty) return null;

    return EvidenceDraft(kind: EvidenceKind.trackingNumber, label: value);
  }
}

class _ProgressHandle {
  _ProgressHandle(this._entry, this._status);
  final OverlayEntry _entry;
  final ValueNotifier<(String, double)> _status;
  bool _closed = false;

  void update(String label, double progress) {
    if (!_closed) _status.value = (label, progress);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _entry.remove();
    _status.dispose();
  }
}

enum _Source {
  chatScreenshots('Chat screenshots', Icons.forum_rounded),
  chatExport('Exported chat (WhatsApp, Telegram)', Icons.text_snippet_rounded),
  receipt('Receipt or bank alert', Icons.receipt_long_rounded),
  camera('Take a photo', Icons.photo_camera_rounded),
  gallery('Choose a photo', Icons.photo_library_rounded),
  recordVideo('Record a video', Icons.videocam_rounded),
  chooseVideo('Choose a video', Icons.video_library_rounded),
  document('Attach a document', Icons.description_rounded),
  trackingNumber('Add a tracking number', Icons.local_shipping_rounded);

  const _Source(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _SourceSheet extends StatelessWidget {
  const _SourceSheet();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add evidence',
                    style: SdType.titleLarge.copyWith(color: c.textPrimary),
                  ),
                  Gap.h4,
                  Text(
                    'Chats, receipts, photos, video or a courier reference. '
                    'Everything is saved to SafeDeal for the dispute team.',
                    style: SdType.bodySmall.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            for (final source in _Source.values)
              SdTile(
                title: source.label,
                icon: source.icon,
                onTap: () => Navigator.of(context).pop(source),
              ),
            Gap.h16,
          ],
        ),
      ),
    );
  }
}
