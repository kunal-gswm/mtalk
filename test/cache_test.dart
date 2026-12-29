import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/utils/hash_utils.dart';
import 'package:money_talks/data/adapters/cache/response_cache.dart';

void main() {
  late Directory tempDir;
  late ResponseCache cache;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('moneytalks_cache_test_');
    cache = ResponseCache(rootDir: tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Computes deterministic SHA-256 and returns cache hit', () async {
    final bytes = Uint8List.fromList(utf8.encode('sample-bhavcopy-content'));
    final now = DateTime.utc(2025, 1, 2, 12);

    final meta = await cache.put(
      source: 'nse_bhavcopy',
      targetDate: '2025-01-02',
      url: 'https://example.test/bhav.csv',
      bytes: bytes,
      fetchedAt: now,
      contentType: 'text/csv',
    );

    expect(meta.sha256, HashUtils.sha256Bytes(bytes));

    final hit = await cache.get('nse_bhavcopy', '2025-01-02');
    expect(hit, isNotNull);
    expect(hit!.bytes, bytes);
    expect(hit.metadata.sha256, meta.sha256);
    expect(hit.metadata.contentType, 'text/csv');
  });

  test('Rejects and deletes corrupted cached payload', () async {
    final bytes = Uint8List.fromList(utf8.encode('valid-data'));
    await cache.put(
      source: 'nse_bhavcopy',
      targetDate: '2025-01-02',
      url: 'https://example.test/bhav.csv',
      bytes: bytes,
      fetchedAt: DateTime.utc(2025, 1, 2),
    );

    // Corrupt the cached binary file.
    final binFile = File('${tempDir.path}/nse_bhavcopy_2025-01-02.bin');
    await binFile.writeAsString('tampered-data!');

    final miss = await cache.get('nse_bhavcopy', '2025-01-02');
    expect(miss, isNull);
    expect(await binFile.exists(), isFalse);
  });
}
