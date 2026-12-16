import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../../domain/models/dispute.dart';

/// Why a file could not be accepted.
sealed class StorageFailure implements Exception {
  const StorageFailure(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

class FileTooLarge extends StorageFailure {
  const FileTooLarge(this.limitBytes)
      : super('That file is too large to upload.');
  final int limitBytes;
}

class UnsupportedFileType extends StorageFailure {
  const UnsupportedFileType(this.extension)
      : super('That kind of file cannot be used as evidence.');
  final String extension;
}

class StorageUnavailable extends StorageFailure {
  const StorageUnavailable()
      : super('We could not save that file. Check your device storage.');
}

/// Copies picked files into a place only SafeDeal can read.
///
/// A dispute file is a photograph of somebody's damaged property, a bank
/// receipt, or an ID card. Two rules follow, and both are enforced here rather
/// than left to each call site:
///
///  * **Never the shared gallery.** `getApplicationSupportDirectory()` is
///    outside the media store, so evidence never appears in Google Photos, a
///    backup app, or another app's picker.
///  * **Never the user's filename.** A name from a content provider is
///    attacker-controlled and may contain `../`. We mint our own.
abstract interface class EvidenceStorage {
  /// Hard ceiling. Above this, a slow Nigerian mobile upload will time out
  /// long before it completes, and the user is better told now.
  static const maxFileBytes = 25 * 1024 * 1024;

  static const imageExtensions = {'jpg', 'jpeg', 'png', 'heic', 'webp'};
  static const videoExtensions = {'mp4', 'mov', 'm4v', '3gp'};
  static const documentExtensions = {'pdf', 'doc', 'docx'};

  /// Exported chats: WhatsApp's "Export chat" (without media) and Telegram's
  /// plain-text export. Zips are refused: an agent should never have to open
  /// an archive a stranger built.
  static const chatExportExtensions = {'txt'};

  /// Copy [sourcePath] into private storage.
  ///
  /// Throws [FileTooLarge], [UnsupportedFileType], [StorageUnavailable].
  Future<StoredFile> store(String sourcePath, {String? originalName});

  /// Remove a stored file. Used when the user discards evidence before
  /// submitting, so abandoned drafts don't accumulate on disk forever.
  Future<void> delete(StoredFile file);

  /// Total bytes SafeDeal is holding. Shown in settings.
  Future<int> usedBytes();

  /// Removes every locally cached evidence file. Used when the account is
  /// deleted. The uploaded copies are unaffected; see `EvidenceUploader`.
  Future<void> clearAll();
}

class LocalEvidenceStorage implements EvidenceStorage {
  static final _rng = Random.secure();

  /// Subdirectory of application support. Excluded from iOS backup by living
  /// under Application Support rather than Documents.
  static const _folder = 'evidence';

  Future<Directory> _dir() async {
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}${Platform.pathSeparator}$_folder');
      if (!dir.existsSync()) await dir.create(recursive: true);
      return dir;
    } on Object {
      throw const StorageUnavailable();
    }
  }

  static String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot == -1 || dot == path.length - 1) return '';
    return path.substring(dot + 1).toLowerCase();
  }

  static String _mimeFor(String extension) => switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'heic' => 'image/heic',
        'webp' => 'image/webp',
        'mp4' || 'm4v' => 'video/mp4',
        'mov' => 'video/quicktime',
        '3gp' => 'video/3gpp',
        'pdf' => 'application/pdf',
        'txt' => 'text/plain',
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        _ => 'application/octet-stream',
      };

  /// 128 bits of entropy. The filename must not be guessable from a deal
  /// reference, and must not collide across two uploads in the same second.
  static String _mintName(String extension) {
    final bytes = List.generate(16, (_) => _rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return extension.isEmpty ? hex : '$hex.$extension';
  }

  @override
  Future<StoredFile> store(String sourcePath, {String? originalName}) async {
    final source = File(sourcePath);
    if (!source.existsSync()) throw const StorageUnavailable();

    final extension = _extensionOf(originalName ?? sourcePath);
    final allowed = {
      ...EvidenceStorage.imageExtensions,
      ...EvidenceStorage.videoExtensions,
      ...EvidenceStorage.documentExtensions,
      ...EvidenceStorage.chatExportExtensions,
    };
    if (!allowed.contains(extension)) throw UnsupportedFileType(extension);

    // Check the size before copying, not after. Copying a 400MB video onto a
    // full phone just to reject it is a good way to brick the flow.
    final size = await source.length();
    if (size > EvidenceStorage.maxFileBytes) {
      throw const FileTooLarge(EvidenceStorage.maxFileBytes);
    }
    if (size == 0) throw const StorageUnavailable();

    final dir = await _dir();
    final target = '${dir.path}${Platform.pathSeparator}${_mintName(extension)}';

    try {
      await source.copy(target);
    } on FileSystemException {
      throw const StorageUnavailable();
    }

    return StoredFile(
      path: target,
      sizeBytes: size,
      mimeType: _mimeFor(extension),
      // Kept for display only. Never joined into a path.
      originalName: originalName,
    );
  }

  @override
  Future<void> delete(StoredFile file) async {
    final f = File(file.path);
    if (f.existsSync()) {
      try {
        await f.delete();
      } on FileSystemException {
        // A file we cannot delete is not worth failing a user action over.
      }
    }
  }

  @override
  Future<void> clearAll() async {
    try {
      final dir = await _dir();
      if (dir.existsSync()) await dir.delete(recursive: true);
    } on Object {
      // Best effort: a file the OS will not let us delete is not worth
      // failing an account deletion over.
    }
  }

  @override
  Future<int> usedBytes() async {
    final dir = await _dir();
    var total = 0;
    await for (final entity in dir.list()) {
      if (entity is File) total += await entity.length();
    }
    return total;
  }
}
