import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/errors/app_failure.dart';
import 'package:money_talks/core/network/http_client.dart';
import 'package:money_talks/core/network/network_config.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options, int callCount)
  handler;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return handler(options, calls);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('Retries HTTP 429 and 503 then succeeds', () async {
    final waited = <Duration>[];
    final dio = Dio();
    final adapter = _FakeHttpClientAdapter((options, call) async {
      if (call == 1) {
        return ResponseBody.fromString('rate limited', 429);
      }
      if (call == 2) {
        return ResponseBody.fromString('service unavailable', 503);
      }
      return ResponseBody.fromString(
        'ok-data',
        200,
        headers: {
          Headers.contentTypeHeader: ['text/csv'],
        },
      );
    });
    dio.httpClientAdapter = adapter;

    final client = MoneyTalksHttpClient(
      dio: dio,
      config: const NetworkConfig(
        minRequestInterval: Duration.zero,
        maxRetries: 3,
        initialBackoff: Duration(milliseconds: 100),
      ),
      wait: (d) async => waited.add(d),
    );

    final resp = await client.getBytes('https://example.test/file.csv');
    expect(resp.statusCode, 200);
    expect(String.fromCharCodes(resp.bytes), 'ok-data');
    expect(adapter.calls, 3);
    expect(waited.length, 2);
  });

  test(
    'Retries transient receive timeout and fails after maxRetries',
    () async {
      final waited = <Duration>[];
      final dio = Dio();
      final adapter = _FakeHttpClientAdapter((options, call) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      });
      dio.httpClientAdapter = adapter;

      final client = MoneyTalksHttpClient(
        dio: dio,
        config: const NetworkConfig(
          minRequestInterval: Duration.zero,
          maxRetries: 2,
          initialBackoff: Duration(milliseconds: 50),
        ),
        wait: (d) async => waited.add(d),
      );

      await expectLater(
        () => client.getBytes('https://example.test/timeout.csv'),
        throwsA(isA<NetworkFailure>()),
      );
      expect(adapter.calls, 3); // 1 initial + 2 retries
      expect(waited.length, 2);
    },
  );

  test('Never retries permanent 4xx errors (403, 404)', () async {
    for (final status in [401, 403, 404]) {
      final dio = Dio();
      final adapter = _FakeHttpClientAdapter(
        (options, call) async => ResponseBody.fromString('denied', status),
      );
      dio.httpClientAdapter = adapter;

      final client = MoneyTalksHttpClient(
        dio: dio,
        config: const NetworkConfig(
          minRequestInterval: Duration.zero,
          maxRetries: 3,
        ),
        wait: (_) async {},
      );

      await expectLater(
        () => client.getBytes('https://example.test/denied'),
        throwsA(
          isA<NetworkFailure>().having(
            (f) => f.statusCode,
            'statusCode',
            status,
          ),
        ),
      );
      expect(adapter.calls, 1, reason: 'HTTP $status must not be retried');
    }
  });
}
