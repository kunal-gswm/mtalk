import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/errors/app_failure.dart';
import 'package:money_talks/data/adapters/models/adapter_models.dart';
import 'package:money_talks/data/adapters/parsers/nse_bhavcopy_parser.dart';
import 'package:money_talks/data/adapters/parsers/nse_constituents_parser.dart';
import 'package:money_talks/data/adapters/validators/bhavcopy_validator.dart';
import 'package:money_talks/data/adapters/validators/constituents_validator.dart';

void main() {
  const parser = NseBhavcopyParser();
  const validator = BhavcopyValidator();
  const constituentsParser = NseConstituentsParser();
  const constituentsValidator = ConstituentsValidator();

  test('Parses and validates verified sec_bhavdata_full CSV fixture', () async {
    final csv = await File(
      'test/fixtures/sec_bhavdata_full_valid.csv',
    ).readAsString();
    final parsed = parser.parseCsv(csv);
    expect(parsed.parseErrors, isEmpty);
    expect(parsed.records.length, 2);

    final alpha = parsed.records.first;
    expect(alpha.symbol, 'ALPHA');
    expect(alpha.tradeDate, '2025-01-02');
    expect(alpha.turnover, closeTo(5113000.0, 0.01)); // Lakhs -> INR
    expect(alpha.deliverableQty, 25000);
    expect(alpha.deliverablePct, 50.0);

    final beta = parsed.records[1];
    expect(beta.deliverableQty, isNull); // '-' handled cleanly
    expect(beta.deliverablePct, isNull);

    final result = validator.validate(
      parsed.records,
      requestedDate: '2025-01-02',
    );
    expect(result.hasFatalError, isFalse);
    expect(result.validRecords.length, 2);
    expect(result.rejectedRecords, isEmpty);
  });

  test('Extracts and parses verified UDiFF ZIP archive', () async {
    final csv = await File('test/fixtures/nse_udiff_valid.csv').readAsString();
    final csvBytes = utf8.encode(csv);
    final archive = Archive()
      ..addFile(
        ArchiveFile(
          'BhavCopy_NSE_CM_0_0_0_20250102_F_0000.csv',
          csvBytes.length,
          csvBytes,
        ),
      );
    final zipBytes = ZipEncoder().encode(archive);

    final parsed = parser.parseBytes(zipBytes, contentType: 'application/zip');
    expect(parsed.parseErrors, isEmpty);
    expect(parsed.records.length, 1);
    expect(parsed.records.first.isin, 'INE000A01001');
    expect(parsed.records.first.tradeDate, '2025-01-02');
  });

  test('Detects holiday stale-data mismatch and rejects entire file', () async {
    final csv = await File(
      'test/fixtures/sec_bhavdata_full_valid.csv',
    ).readAsString();
    final parsed = parser.parseCsv(csv);

    // File contains 2025-01-02, but we requested 2025-01-03.
    final result = validator.validate(
      parsed.records,
      requestedDate: '2025-01-03',
    );
    expect(result.hasFatalError, isTrue);
    expect(result.validRecords, isEmpty);
    expect(result.fatalError, contains('Stale or mismatched trade date'));
  });

  test('Rejects missing columns with FormatChangeFailure', () {
    const badCsv = 'FOO,BAR,BAZ\n1,2,3\n';
    expect(() => parser.parseCsv(badCsv), throwsA(isA<FormatChangeFailure>()));
  });

  test(
    'Rejects invalid OHLC, negative volume, invalid date, and duplicates',
    () {
      const csv = '''
SYMBOL, SERIES, DATE1, PREV_CLOSE, OPEN_PRICE, HIGH_PRICE, LOW_PRICE, LAST_PRICE, CLOSE_PRICE, AVG_PRICE, TTL_TRD_QNTY, TURNOVER_LACS, NO_OF_TRADES, DELIV_QTY, DELIV_PER
GOOD, EQ, 02-Jan-2025, 100, 100, 110, 95, 105, 105, 102, 1000, 10.2, 50, 500, 50
GOOD, EQ, 02-Jan-2025, 100, 100, 110, 95, 105, 105, 102, 1000, 10.2, 50, 500, 50
BADOHLC, EQ, 02-Jan-2025, 100, 120, 110, 95, 105, 105, 102, 1000, 10.2, 50, 500, 50
NEGVOL, EQ, 02-Jan-2025, 100, 100, 110, 95, 105, 105, 102, -10, 10.2, 50, 500, 50
BADDATE, EQ, 99-Foo-2025, 100, 100, 110, 95, 105, 105, 102, 1000, 10.2, 50, 500, 50
''';
      final parsed = parser.parseCsv(csv);
      final parseRejects = parsed.parseErrors
          .map(
            (e) => RejectedRecord(
              rowNumber: e.rowNumber,
              identifier: e.identifier,
              reason: e.reason,
            ),
          )
          .toList();

      final result = validator.validate(
        parsed.records,
        requestedDate: '2025-01-02',
        initialRejections: parseRejects,
      );

      expect(result.hasFatalError, isFalse);
      expect(result.validRecords.length, 1);
      expect(result.validRecords.first.symbol, 'GOOD');
      expect(result.rejectedRecords.length, 4);
    },
  );

  test(
    'Parses NSE constituent CSV and keeps weight null when absent',
    () async {
      final csv = await File(
        'test/fixtures/ind_nifty500_sample.csv',
      ).readAsString();
      final parsed = constituentsParser.parseCsv(
        csv,
        indexSymbol: 'NIFTY 500',
        effectiveFrom: '2025-01-02',
      );
      final result = constituentsValidator.validate(
        parsed,
        requestedDate: '2025-01-02',
      );

      expect(result.hasFatalError, isFalse);
      expect(result.validRecords.length, 2);
      expect(result.validRecords.first.weightPct, isNull);
      expect(result.validRecords.first.isin, 'INE000A01001');
    },
  );
}
