import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// A file the user chose, before it has been copied anywhere.
class PickedMedia {
  const PickedMedia({required this.path, this.name});

  final String path;

  /// The user's own filename, for display. Untrusted.
  final String? name;
}

/// Reasons a pick can end without a file.
sealed class PickFailure implements Exception {
  const PickFailure(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The user backed out. Not an error — say nothing.
class PickCancelled extends PickFailure {
  const PickCancelled() : super('No file was chosen.');
}

/// Camera or photo access was refused, permanently.
class PickPermissionDenied extends PickFailure {
  const PickPermissionDenied()
      : super(
          'SafeDeal needs permission to use that. Enable it in your phone '
          'settings, then try again.',
        );
}

class PickFailed extends PickFailure {
  const PickFailed() : super('We could not open that. Try another file.');
}

/// Wraps `image_picker` and `file_picker`.
///
/// Exists so that the dispute screens never import a plugin directly, and so
/// the two plugins' very different failure conventions — one throws a
/// `PlatformException`, the other returns null — are normalised into one sealed
/// hierarchy the UI can switch over.
class MediaPicker {
  MediaPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Photo evidence is downscaled before it ever reaches storage.
  ///
  /// A modern phone shoots 12MP JPEGs of ~6MB. Nothing in a dispute needs that:
  /// an agent is looking at whether the screen is cracked, not counting pixels.
  /// 1920px and quality 85 lands around 400KB, which uploads on a bad
  /// connection.
  static const _maxImageDimension = 1920.0;
  static const _imageQuality = 85;

  /// Videos are capped by duration rather than resolution — `image_picker`
  /// cannot transcode, and a 4K clip would blow the 25MB storage ceiling in a
  /// few seconds.
  static const _maxVideoDuration = Duration(seconds: 60);

  Future<PickedMedia> photoFromCamera() =>
      _image(ImageSource.camera);

  Future<PickedMedia> photoFromGallery() =>
      _image(ImageSource.gallery);

  /// Several gallery photos at once, for chat screenshots: a conversation
  /// rarely fits on one screen.
  Future<List<PickedMedia>> photosFromGallery({int limit = 10}) async {
    try {
      final files = await _picker.pickMultiImage(
        maxWidth: _maxImageDimension,
        maxHeight: _maxImageDimension,
        imageQuality: _imageQuality,
        limit: limit,
        requestFullMetadata: false,
      );
      if (files.isEmpty) throw const PickCancelled();
      return [for (final f in files) PickedMedia(path: f.path, name: f.name)];
    } on PlatformException catch (e) {
      throw _translate(e);
    }
  }

  Future<PickedMedia> videoFromCamera() =>
      _video(ImageSource.camera);

  Future<PickedMedia> videoFromGallery() =>
      _video(ImageSource.gallery);

  Future<PickedMedia> _image(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: _maxImageDimension,
        maxHeight: _maxImageDimension,
        imageQuality: _imageQuality,
        // Keep the original orientation baked in. An agent should not have to
        // tilt their head to read a receipt.
        requestFullMetadata: false,
      );
      if (file == null) throw const PickCancelled();
      return PickedMedia(path: file.path, name: file.name);
    } on PlatformException catch (e) {
      throw _translate(e);
    }
  }

  Future<PickedMedia> _video(ImageSource source) async {
    try {
      final file = await _picker.pickVideo(
        source: source,
        maxDuration: _maxVideoDuration,
      );
      if (file == null) throw const PickCancelled();
      return PickedMedia(path: file.path, name: file.name);
    } on PlatformException catch (e) {
      throw _translate(e);
    }
  }

  /// Documents come through the system file picker, which needs no runtime
  /// permission on either platform — it hands back a scoped URI.
  Future<PickedMedia> document() =>
      _file(const ['pdf', 'doc', 'docx']);

  /// A receipt or bank alert: a PDF, or a photo or screenshot of one.
  Future<PickedMedia> receipt() =>
      _file(const ['pdf', 'jpg', 'jpeg', 'png', 'heic', 'webp']);

  /// An exported chat. WhatsApp: open the chat, ⋮ > More > Export chat >
  /// Without media, which produces a .txt file.
  Future<PickedMedia> chatExport() => _file(const ['txt']);

  Future<PickedMedia> _file(List<String> extensions) async {
    try {
      // `pickFiles` is static in file_picker 11; the older
      // `FilePicker.platform.pickFiles` form was removed.
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
        // Paths only. Loading a 25MB PDF into memory to then write it straight
        // back out to disk would double peak memory for nothing.
        withData: false,
      );

      final file = result?.files.singleOrNull;
      final path = file?.path;
      if (path == null) throw const PickCancelled();

      return PickedMedia(path: path, name: file!.name);
    } on PlatformException catch (e) {
      throw _translate(e);
    }
  }

  static PickFailure _translate(PlatformException e) => switch (e.code) {
        'camera_access_denied' ||
        'photo_access_denied' ||
        'read_external_storage_denied' =>
          const PickPermissionDenied(),
        _ => const PickFailed(),
      };
}
