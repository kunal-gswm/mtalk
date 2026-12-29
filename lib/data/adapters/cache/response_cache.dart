import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/utils/hash_utils.dart';

/// Stored metadata alongside each cached raw response file.
class CacheEntryMetadata {
  const CacheEntryMetadata({
    required this.source,
    required this.targetDate,
    required this.url,
    required this.sha256,
    required this.fetchedAt,
    required this.sizeBytes,
    this.contentType,
  });

  final String source;
  final String targetDate;
  final String url;
  final String sha256;
  final DateTime fetchedAt;
  final int sizeBytes;
  final String? contentType;

  Map<String, Object?> toJson() => {
    'source': source,
    'targetDate': targetDate,
    'url': url,
    'sha256': sha256,
    'fetchedAt': fetchedAt.toUtc().toIso8601String(),
    'sizeBytes': sizeBytes,
    'contentType': contentType,
  };

  static CacheEntryMetadata? tryFromJson(Map<String, Object?> json) {
    final source = json['source'];
    final targetDate = json['targetDate'];
    final url = json['url'];
    final sha = json['sha256'];
    final fetchedAtStr = json['fetchedAt'];
    final sizeBytes = json['sizeBytes'];
    if (source is! String ||
        targetDate is! String ||
        url is! String ||
        sha is! String ||
        fetchedAtStr is! String ||
        sizeBytes is! int) {
      return null;
    }
    final fetchedAt = DateTime.tryParse(fetchedAtStr);
    if (fetchedAt == null) return null;
    return CacheEntryMetadata(
      source: source,
      targetDate: targetDate,
      url: url,
      sha256: sha,
      fetchedAt: fetchedAt.toUtc(),
      sizeBytes: sizeBytes,
      contentType: json['contentType'] as String?,
    );
  }
}

/// Verified cached payload retrieved from [ResponseCache].
class CachedPayload {
  const CachedPayload({required this.bytes, required this.metadata});

  final Uint8List bytes;
  final CacheEntryMetadata metadata;
}

/// On-disk SHA-256 verified cache for raw downloaded market-data responses.
class ResponseCache {
  ResponseCache({required this.rootDir});

  final Directory rootDir;

  String _safeKey(String source, String targetDate) {
    final sanitized = '${source}_$targetDate'.replaceAll(
      RegExp(r'[^a-zA-Z0-9._-]'),
      '_',
    );
    return sanitized;
  }

  File _dataFile(String source, String targetDate) =>
      File(p.join(rootDir.path, '${_safeKey(source, targetDate)}.bin'));

  File _metaFile(String source, String targetDate) =>
      File(p.join(rootDir.path, '${_safeKey(source, targetDate)}.meta.json'));

  /// Reads and verifies the SHA-256 integrity of a cached entry.
  /// Returns `null` if missing or corrupted (and removes corrupted files).
  Future<CachedPayload?> get(String source, String targetDate) async {
    final dataFile = _dataFile(source, targetDate);
    final metaFile = _metaFile(source, targetDate);

    if (!await dataFile.exists() || !await metaFile.exists()) {
      return null;
    }

    try {
      final rawMeta = await metaFile.readAsString();
      final decoded = jsonDecode(rawMeta);
      if (decoded is! Map<String, Object?>) {
        await delete(source, targetDate);
        return null;
      }

      final metadata = CacheEntryMetadata.tryFromJson(decoded);
      if (metadata == null) {
        await delete(source, targetDate);
        return null;
      }

      final bytes = await dataFile.readAsBytes();
      final actualHash = HashUtils.sha256Bytes(bytes);
      if (bytes.length != metadata.sizeBytes || actualHash != metadata.sha256) {
        await delete(source, targetDate);
        return null;
      }

      return CachedPayload(bytes: bytes, metadata: metadata);
    } catch (_) {
      await delete(source, targetDate);
      return null;
    }
  }

  /// Stores [bytes] and its SHA-256 metadata atomically.
  Future<CacheEntryMetadata> put({
    required String source,
    required String targetDate,
    required String url,
    required Uint8List bytes,
    required DateTime fetchedAt,
    String? contentType,
  }) async {
    if (!await rootDir.exists()) {
      await rootDir.create(recursive: true);
    }

    final metadata = CacheEntryMetadata(
      source: source,
      targetDate: targetDate,
      url: url,
      sha256: HashUtils.sha256Bytes(bytes),
      fetchedAt: fetchedAt.toUtc(),
      sizeBytes: bytes.length,
      contentType: contentType,
    );

    final dataFile = _dataFile(source, targetDate);
    final metaFile = _metaFile(source, targetDate);

    final tmpData = File('${dataFile.path}.tmp');
    final tmpMeta = File('${metaFile.path}.tmp');

    await tmpData.writeAsBytes(bytes, flush: true);
    await tmpMeta.writeAsString(jsonEncode(metadata.toJson()), flush: true);

    await tmpData.rename(dataFile.path);
    await tmpMeta.rename(metaFile.path);

    return metadata;
  }

  /// Removes cached data and metadata files for `(source, targetDate)`.
  Future<void> delete(String source, String targetDate) async {
    final dataFile = _dataFile(source, targetDate);
    final metaFile = _metaFile(source, targetDate);
    if (await dataFile.exists()) await dataFile.delete();
    if (await metaFile.exists()) await metaFile.delete();
  }
}
