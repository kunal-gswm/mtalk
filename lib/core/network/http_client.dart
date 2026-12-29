import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../errors/app_failure.dart';
import 'network_config.dart';
import 'request_pacer.dart';
import 'retry_policy.dart';

/// Structured binary HTTP response returned by [MoneyTalksHttpClient].
class HttpBinaryResponse {
  const HttpBinaryResponse({
    required this.bytes,
    required this.statusCode,
    required this.contentType,
    required this.url,
    required this.fetchedAt,
  });

  final Uint8List bytes;
  final int statusCode;
  final String? contentType;
  final String url;
  final DateTime fetchedAt;
}

typedef NetworkLogger = void Function(String message);

/// Reusable Dio-based HTTP client with conservative pacing, bounded
/// exponential backoff retries, cancellation, and non-sensitive logging.
class MoneyTalksHttpClient {
  MoneyTalksHttpClient({
    Dio? dio,
    NetworkConfig config = const NetworkConfig(),
    RequestPacer? pacer,
    RetryPolicy? retryPolicy,
    Future<void> Function(Duration)? wait,
    NetworkLogger? logger,
  }) : _config = config,
       _pacer =
           pacer ??
           RequestPacer(
             minInterval: config.minRequestInterval,
             jitterMs: config.pacingJitterMs,
             wait: wait,
           ),
       _retryPolicy =
           retryPolicy ??
           RetryPolicy(
             maxRetries: config.maxRetries,
             initialBackoff: config.initialBackoff,
             maxBackoff: config.maxBackoff,
           ),
       _wait = wait ?? Future<void>.delayed,
       _logger = logger,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: config.connectTimeout,
               receiveTimeout: config.receiveTimeout,
               headers: config.defaultHeaders,
               responseType: ResponseType.bytes,
               validateStatus: (status) =>
                   status != null && status >= 200 && status < 300,
             ),
           );

  final Dio _dio;
  final NetworkConfig _config;
  final RequestPacer _pacer;
  final RetryPolicy _retryPolicy;
  final Future<void> Function(Duration) _wait;
  final NetworkLogger? _logger;

  /// Fetches raw bytes from [url] with pacing and retry policy.
  Future<HttpBinaryResponse> getBytes(
    String url, {
    Map<String, String>? headers,
    CancelToken? cancelToken,
  }) async {
    final mergedHeaders = <String, String>{
      ..._config.defaultHeaders,
      ...?headers,
    };

    for (var attempt = 0; ; attempt++) {
      await _pacer.pace();
      _log('GET $url (attempt ${attempt + 1}/${_retryPolicy.maxRetries + 1})');

      try {
        final response = await _dio.get<List<int>>(
          url,
          cancelToken: cancelToken,
          options: Options(
            headers: mergedHeaders,
            responseType: ResponseType.bytes,
            validateStatus: (status) =>
                status != null && status >= 200 && status < 300,
          ),
        );

        final data = response.data;
        if (data == null || data.isEmpty) {
          throw NetworkFailure(
            'Empty response body from $url',
            statusCode: response.statusCode,
          );
        }

        final statusCode = response.statusCode ?? 200;
        final contentType = response.headers.value(Headers.contentTypeHeader);
        _log('OK $statusCode ($contentType, ${data.length} bytes) $url');

        return HttpBinaryResponse(
          bytes: Uint8List.fromList(data),
          statusCode: statusCode,
          contentType: contentType,
          url: url,
          fetchedAt: DateTime.now().toUtc(),
        );
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        final canRetry = _retryPolicy.shouldRetry(e, attempt);
        _log(
          'ERR type=${e.type.name} status=${status ?? '-'} '
          'retry=$canRetry url=$url',
        );

        if (canRetry) {
          final delay = _retryPolicy.backoffFor(attempt);
          _log('Retrying after ${delay.inMilliseconds}ms...');
          await _wait(delay);
          continue;
        }

        throw NetworkFailure(
          _describeDioError(e, url),
          statusCode: status,
          cause: e,
        );
      }
    }
  }

  String _describeDioError(DioException e, String url) {
    final status = e.response?.statusCode;
    return switch (e.type) {
      DioExceptionType.cancel => 'Request cancelled: $url',
      DioExceptionType.connectionTimeout => 'Connection timeout: $url',
      DioExceptionType.receiveTimeout => 'Receive timeout: $url',
      DioExceptionType.sendTimeout => 'Send timeout: $url',
      DioExceptionType.connectionError => 'Connection error: $url',
      DioExceptionType.badResponse =>
        'HTTP ${status ?? 'error'} returned by $url',
      DioExceptionType.badCertificate => 'TLS certificate error: $url',
      DioExceptionType.transformTimeout => 'Response transform timeout: $url',
      DioExceptionType.unknown => 'Unexpected network error: $url',
    };
  }

  void _log(String message) {
    _logger?.call('[MoneyTalksHTTP] $message');
  }

  void close({bool force = false}) {
    _dio.close(force: force);
  }
}
