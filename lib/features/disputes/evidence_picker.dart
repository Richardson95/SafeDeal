import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/media/media_picker.dart';
import '../../core/providers.dart';
import '../../core/storage/evidence_storage.dart';
import '../../design_system/design_system.dart';
import '../../domain/models/dispute.dart';
import '../../domain/repositories/escrow_repository.dart';

/// Picks a file, validates it, copies it into private storage, and hands back
/// an [EvidenceDraft] ready to submit.
///
/// Returns null if the user backed out — which is not an error and must not
/// raise a snackbar. Every other failure surfaces a specific message; "Upload
/// failed" tells a user nothing they can act on.
class EvidencePicker {
  const EvidencePicker._();

  static Future<EvidenceDraft?> show(BuildContext context, WidgetRef ref) async {
    final source = await showModalBottomSheet<_Source>(
      context: context,
      // Six options plus a header exceed the default sheet height on a short
      // phone. Without this the last option is clipped and Flutter paints the
      // overflow stripes.
      isScrollControlled: true,
      builder: (context) => const _SourceSheet(),
    );
    if (source == null || !context.mounted) return null;

    if (source == _Source.trackingNumber) {
      return _askForTrackingNumber(context);
    }

    final picker = ref.read(mediaPickerProvider);
    final storage = ref.read(evidenceStorageProvider);

    final PickedMedia picked;
    try {
      picked = await switch (source) {
        _Source.camera => picker.photoFromCamera(),
        _Source.gallery => picker.photoFromGallery(),
        _Source.recordVideo => picker.videoFromCamera(),
        _Source.chooseVideo => picker.videoFromGallery(),
        _Source.document => picker.document(),
        _Source.trackingNumber => throw StateError('handled above'),
      };
    } on PickFailure catch (e) {
      if (!context.mounted) return null;
      // Cancelling is a decision, not a failure. Saying "no file was chosen"
      // to someone who just pressed Back is nagging.
      if (e is! PickCancelled) SdSnack.error(context, e.message);
      return null;
    }

    if (!context.mounted) return null;

    // Copying a 25MB video takes a moment on a cheap phone.
    final progress = _showProgress(context);
    try {
      final stored = await storage.store(picked.path, originalName: picked.name);
      progress.close();
      if (!context.mounted) return null;

      final kind = _kindFor(source, stored);
      return EvidenceDraft(
        kind: kind,
        label: _labelFor(source, kind, picked),
        file: stored,
      );
    } on StorageFailure catch (e) {
      progress.close();
      if (!context.mounted) return null;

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
      return null;
    }
  }

  /// What a human should see in the evidence list.
  ///
  /// A document keeps the name its owner gave it — that name is often the
  /// evidence ("GTBank statement June.pdf"). A camera capture does not:
  /// image_picker hands back `scaled_cad6fa38-0216-….jpg`, which tells a
  /// dispute agent nothing and looks like a leak of our internals.
  static String _labelFor(_Source source, EvidenceKind kind, PickedMedia p) {
    if (source == _Source.document) {
      final name = p.name;
      if (name != null && name.trim().isNotEmpty) return name;
    }
    return '${kind.label} · ${Fmt.time(DateTime.now())}';
  }

  /// The kind is inferred from what the file *is*, not from which button was
  /// pressed: a user who taps "Document" and picks a JPEG should still get a
  /// thumbnail.
  static EvidenceKind _kindFor(_Source source, StoredFile file) {
    if (file.isVideo) return EvidenceKind.video;
    if (file.isImage) {
      return source == _Source.gallery
          ? EvidenceKind.screenshot
          : EvidenceKind.photo;
    }
    return EvidenceKind.document;
  }

  static _ProgressHandle _showProgress(BuildContext context) {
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
                CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation(context.colors.primaryEmphasis),
                ),
                Gap.h16,
                Text(
                  'Attaching…',
                  style: SdType.bodyMedium
                      .copyWith(color: context.colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    return _ProgressHandle(entry);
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
  _ProgressHandle(this._entry);
  final OverlayEntry _entry;
  bool _closed = false;

  void close() {
    if (_closed) return;
    _closed = true;
    _entry.remove();
  }
}

enum _Source {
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
                    'Photos, video, receipts or a courier reference.',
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
