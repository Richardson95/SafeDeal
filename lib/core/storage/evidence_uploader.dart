import 'dart:math';

import '../../domain/models/dispute.dart';

/// The upload did not complete. Nothing was attached.
class UploadFailed implements Exception {
  const UploadFailed([
    this.message = 'The upload did not finish. Check your connection and try '
        'again.',
  ]);
  final String message;

  @override
  String toString() => 'UploadFailed: $message';
}

/// Sends evidence to SafeDeal, so it survives the user's phone.
///
/// A copy on the phone is not evidence: the phone gets lost, stolen, wiped or
/// runs out of space, and the dispute team never sees it. Every file is
/// uploaded when it is attached, and a dispute only accepts files that have
/// been uploaded ([StoredFile.isUploaded]).
///
/// Production requirements, for when the backend is built:
///   * upload straight to a private bucket (S3 or Google Cloud Storage) using
///     a short-lived signed URL from the API, never through a public link;
///   * encrypt at rest; only the two parties and dispute staff can read it;
///   * the server records each file's SHA-256 and upload time, so nobody can
///     swap a file after submitting it;
///   * delete uploads that were never attached to a dispute after 7 days.
abstract interface class EvidenceUploader {
  /// Uploads [file] for the deal [dealId] and returns it with its server id.
  /// [onProgress] receives values from 0 to 1.
  ///
  /// Throws [UploadFailed].
  Future<StoredFile> upload(
    StoredFile file, {
    required String dealId,
    void Function(double progress)? onProgress,
  });
}

/// Simulates an upload over a slow connection. Bigger files take longer.
class FakeEvidenceUploader implements EvidenceUploader {
  FakeEvidenceUploader({this.stepDelay = const Duration(milliseconds: 120)});

  final Duration stepDelay;
  static final _rng = Random.secure();

  @override
  Future<StoredFile> upload(
    StoredFile file, {
    required String dealId,
    void Function(double progress)? onProgress,
  }) async {
    // About one step per 512KB, between 4 and 20 steps.
    final steps = (file.sizeBytes ~/ (512 * 1024)).clamp(4, 20);
    for (var i = 1; i <= steps; i++) {
      await Future<void>.delayed(stepDelay);
      onProgress?.call(i / steps);
    }
    final id = List.generate(12, (_) => _rng.nextInt(36).toRadixString(36))
        .join();
    return file.uploadedAs('evd_$id');
  }
}
