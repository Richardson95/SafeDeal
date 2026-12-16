import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:safedeal/core/storage/evidence_storage.dart';
import 'package:safedeal/domain/models/dispute.dart';

/// Redirects `getApplicationSupportDirectory()` into a temp folder so the real
/// copy/validate logic runs, rather than being mocked away.
class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  late Directory temp;
  late LocalEvidenceStorage storage;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('sd_evidence_test');
    PathProviderPlatform.instance = _FakePathProvider(temp.path);
    storage = LocalEvidenceStorage();
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  File makeSource(String name, {int bytes = 32}) {
    final f = File('${temp.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(List.filled(bytes, 7));
    return f;
  }

  group('validation', () {
    test('accepts images, video, documents and exported chats', () async {
      for (final ext in ['jpg', 'png', 'mp4', 'pdf', 'txt']) {
        final stored = await storage.store(makeSource('a.$ext').path);
        expect(stored.sizeBytes, 32);
      }
    });

    test('rejects an executable dressed as evidence', () {
      expect(
        () => storage.store(makeSource('payload.exe').path),
        throwsA(isA<UnsupportedFileType>()),
      );
    });

    test('rejects a file with no extension', () {
      expect(
        () => storage.store(makeSource('noextension').path),
        throwsA(isA<UnsupportedFileType>()),
      );
    });

    test('rejects a file over the size ceiling', () {
      final big = makeSource(
        'huge.mp4',
        bytes: EvidenceStorage.maxFileBytes + 1,
      );
      expect(
        () => storage.store(big.path),
        throwsA(isA<FileTooLarge>()),
      );
    });

    test('rejects an empty file', () {
      expect(
        () => storage.store(makeSource('empty.jpg', bytes: 0).path),
        throwsA(isA<StorageUnavailable>()),
      );
    });

    test('rejects a file that is not there', () {
      expect(
        () => storage.store('${temp.path}/does_not_exist.jpg'),
        throwsA(isA<StorageUnavailable>()),
      );
    });
  });

  group('the stored copy', () {
    test('never reuses the caller-supplied filename', () async {
      final stored = await storage.store(
        makeSource('receipt.jpg').path,
        originalName: '../../../etc/passwd.jpg',
      );

      // The traversal string survives only as a display label.
      expect(stored.originalName, '../../../etc/passwd.jpg');
      expect(stored.path, isNot(contains('..')));
      expect(stored.path, isNot(contains('passwd')));
      expect(File(stored.path).existsSync(), isTrue);
    });

    test('lands inside the private evidence directory', () async {
      final stored = await storage.store(makeSource('a.png').path);
      expect(stored.path, startsWith(temp.path));
      expect(stored.path, contains('evidence'));
    });

    test('two identical files do not collide', () async {
      final a = await storage.store(makeSource('same.jpg').path);
      final b = await storage.store(makeSource('same.jpg').path);
      expect(a.path, isNot(b.path));
      expect(File(a.path).existsSync(), isTrue);
      expect(File(b.path).existsSync(), isTrue);
    });

    test('carries the right mime type', () async {
      expect((await storage.store(makeSource('a.jpg').path)).mimeType,
          'image/jpeg');
      expect((await storage.store(makeSource('a.mp4').path)).mimeType, 'video/mp4');
      expect((await storage.store(makeSource('a.pdf').path)).mimeType,
          'application/pdf');
    });

    test('classifies image and video correctly', () async {
      expect((await storage.store(makeSource('a.png').path)).isImage, isTrue);
      expect((await storage.store(makeSource('a.mov').path)).isVideo, isTrue);
      expect((await storage.store(makeSource('a.pdf').path)).isImage, isFalse);
    });
  });

  group('lifecycle', () {
    test('delete removes the file and is safe to repeat', () async {
      final stored = await storage.store(makeSource('a.jpg').path);
      await storage.delete(stored);
      expect(File(stored.path).existsSync(), isFalse);
      // A second delete must not throw — dispose paths call it blind.
      await storage.delete(stored);
    });

    test('usedBytes totals what we are holding', () async {
      await storage.store(makeSource('a.jpg', bytes: 100).path);
      await storage.store(makeSource('b.png', bytes: 200).path);
      expect(await storage.usedBytes(), 300);
    });
  });

  group('human size', () {
    test('reads the way a person would say it', () {
      String size(int bytes) => StoredFile(
            path: 'x',
            sizeBytes: bytes,
            mimeType: 'image/jpeg',
          ).humanSize;

      expect(size(512), '512 B');
      expect(size(2048), '2 KB');
      expect(size(5 * 1024 * 1024), '5.0 MB');
    });
  });
}
