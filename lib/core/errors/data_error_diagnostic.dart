import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// Structured, user-safe diagnostic description for data-loading failures.
class DataErrorDiagnostic {
  const DataErrorDiagnostic({
    required this.source,
    required this.operation,
    required this.category,
    required this.userMessage,
    required this.retryable,
    required this.timestamp,
    this.statusCode,
  });

  final String source;
  final String operation;
  final String category;
  final String userMessage;
  final bool retryable;
  final DateTime timestamp;
  final int? statusCode;

  /// Converts an arbitrary runtime error into a safe, actionable message
  /// without exposing sensitive headers, tokens, or raw stack traces.
  factory DataErrorDiagnostic.fromError(
    Object error, {
    required String source,
    required String operation,
    DateTime? timestamp,
  }) {
    final now = timestamp ?? DateTime.now().toUtc();
    if (error is SocketException) {
      return DataErrorDiagnostic(
        source: source,
        operation: operation,
        category: 'NETWORK_UNAVAILABLE',
        userMessage:
            'Unable to connect to the data source. Check internet access and try again.',
        retryable: true,
        timestamp: now,
      );
    }
    if (error is TimeoutException) {
      return DataErrorDiagnostic(
        source: source,
        operation: operation,
        category: 'TIMEOUT',
        userMessage: 'The data source timed out. Please retry shortly.',
        retryable: true,
        timestamp: now,
      );
    }
    if (error is DioException) {
      final code = error.response?.statusCode;
      if (code == 403) {
        return DataErrorDiagnostic(
          source: source,
          operation: operation,
          category: 'ACCESS_DENIED',
          userMessage: 'Data source declined the request (HTTP 403).',
          retryable: false,
          timestamp: now,
          statusCode: code,
        );
      }
      if (code == 429 || (code != null && code >= 500)) {
        return DataErrorDiagnostic(
          source: source,
          operation: operation,
          category: 'SOURCE_UNAVAILABLE',
          userMessage:
              'Data source is temporarily unavailable (HTTP $code). Please retry.',
          retryable: true,
          timestamp: now,
          statusCode: code,
        );
      }
      return DataErrorDiagnostic(
        source: source,
        operation: operation,
        category: 'HTTP_ERROR',
        userMessage:
            'Unable to retrieve data from $source. Check connectivity and retry.',
        retryable: true,
        timestamp: now,
        statusCode: code,
      );
    }
    final text = error.toString().toLowerCase();
    if (text.contains('sqlite') || text.contains('database')) {
      return DataErrorDiagnostic(
        source: source,
        operation: operation,
        category: 'DATABASE_ERROR',
        userMessage:
            'Local database initialization failed. Retry or restart the app.',
        retryable: true,
        timestamp: now,
      );
    }
    return DataErrorDiagnostic(
      source: source,
      operation: operation,
      category: 'UNKNOWN_ERROR',
      userMessage: 'Unable to load $operation right now. Please retry.',
      retryable: true,
      timestamp: now,
    );
  }
}
