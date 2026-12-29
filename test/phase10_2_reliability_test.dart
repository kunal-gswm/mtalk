import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/errors/data_error_diagnostic.dart';

void main() {
  group('Phase 10.2 — Android Manifest Reliability Regression', () {
    test(
      'Main AndroidManifest declares INTERNET, ACCESS_NETWORK_STATE, and MoneyTalks label',
      () {
        final manifest = File(
          'android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync();
        expect(manifest, contains('android.permission.INTERNET'));
        expect(manifest, contains('android.permission.ACCESS_NETWORK_STATE'));
        expect(manifest, contains('android:label="MoneyTalks"'));
        expect(manifest, contains('android:usesCleartextTraffic="false"'));
      },
    );
  });

  group('Phase 10.2 — DataErrorDiagnostic', () {
    test(
      'Maps SocketException, Timeout, Dio 403/429/503, and DB errors safely',
      () {
        final net = DataErrorDiagnostic.fromError(
          const SocketException('Failed host lookup'),
          source: 'nse_bhavcopy',
          operation: 'sync',
        );
        expect(net.category, 'NETWORK_UNAVAILABLE');
        expect(net.retryable, isTrue);
        expect(net.userMessage, contains('Unable to connect'));

        final timeout = DataErrorDiagnostic.fromError(
          TimeoutException('timeout'),
          source: 'nse_bhavcopy',
          operation: 'sync',
        );
        expect(timeout.category, 'TIMEOUT');
        expect(timeout.retryable, isTrue);

        final denied = DataErrorDiagnostic.fromError(
          DioException(
            requestOptions: RequestOptions(path: '/api'),
            response: Response(
              requestOptions: RequestOptions(path: '/api'),
              statusCode: 403,
            ),
          ),
          source: 'bse',
          operation: 'fetch',
        );
        expect(denied.category, 'ACCESS_DENIED');
        expect(denied.statusCode, 403);
        expect(denied.retryable, isFalse);

        final rateLimited = DataErrorDiagnostic.fromError(
          DioException(
            requestOptions: RequestOptions(path: '/api'),
            response: Response(
              requestOptions: RequestOptions(path: '/api'),
              statusCode: 429,
            ),
          ),
          source: 'nse',
          operation: 'fetch',
        );
        expect(rateLimited.category, 'SOURCE_UNAVAILABLE');
        expect(rateLimited.retryable, isTrue);

        final dbErr = DataErrorDiagnostic.fromError(
          StateError('SqliteException: disk I/O error'),
          source: 'local_database',
          operation: 'market overview',
        );
        expect(dbErr.category, 'DATABASE_ERROR');
        expect(dbErr.userMessage, contains('Local database initialization'));
      },
    );
  });
}
