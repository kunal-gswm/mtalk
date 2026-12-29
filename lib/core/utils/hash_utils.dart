import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Content hashing utilities for idempotent response caching.
abstract final class HashUtils {
  /// Returns the lowercase hexadecimal SHA-256 digest of [bytes].
  static String sha256Bytes(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }

  /// Returns the lowercase hexadecimal SHA-256 digest of UTF-8 [text].
  static String sha256String(String text) {
    return sha256.convert(utf8.encode(text)).toString();
  }
}
