import 'package:flutter_test/flutter_test.dart';
import 'package:safedeal/core/storage/evidence_uploader.dart';
import 'package:safedeal/domain/models/dispute.dart';

void main() {
  const local = StoredFile(
    path: '/private/evidence/abc.jpg',
    sizeBytes: 300 * 1024,
    mimeType: 'image/jpeg',
    originalName: 'whatsapp.jpg',
  );

  test('a local file is not uploaded until it has a server id', () {
    expect(local.isUploaded, isFalse);
  });

  test('upload returns the same file with a server id', () async {
    final uploader = FakeEvidenceUploader(stepDelay: Duration.zero);
    final uploaded = await uploader.upload(local, dealId: 'deal_4');

    expect(uploaded.isUploaded, isTrue);
    expect(uploaded.remoteId, startsWith('evd_'));
    expect(uploaded.path, local.path);
    expect(uploaded.sizeBytes, local.sizeBytes);
  });

  test('progress climbs to exactly 1', () async {
    final uploader = FakeEvidenceUploader(stepDelay: Duration.zero);
    final seen = <double>[];
    await uploader.upload(local, dealId: 'deal_4', onProgress: seen.add);

    expect(seen, isNotEmpty);
    expect(seen.last, 1.0);
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThan(seen[i - 1]));
    }
  });
}
