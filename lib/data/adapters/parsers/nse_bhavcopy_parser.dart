import 'dart:convert';

import 'package:archive/archive.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/utils/date_utils.dart';
import '../models/bhavcopy_record.dart';
import 'csv_utils.dart';

/// Result of parsing a single Bhavcopy payload, including malformed rows
/// that could not be converted into [BhavcopyRecord].
class ParsedBhavcopyOutput {
  const ParsedBhavcopyOutput({
    required this.records,
    required this.parseErrors,
  });

  final List<BhavcopyRecord> records;
  final List<BhavcopyParseError> parseErrors;
}

class BhavcopyParseError {
  const BhavcopyParseError({
    required this.rowNumber,
    required this.identifier,
    required this.reason,
  });

  final int rowNumber;
  final String identifier;
  final String reason;
}

/// Parses verified NSE EOD equity Bhavcopy formats:
/// 1. `sec_bhavdata_full_DDMMYYYY.csv` (plain CSV with delivery stats).
/// 2. `BhavCopy_NSE_CM_0_0_0_YYYYMMDD_F_0000.csv.zip` (UDiFF ZIP archive).
class NseBhavcopyParser {
  const NseBhavcopyParser();

  static const _requiredFullColumns = [
    'SYMBOL',
    'SERIES',
    'DATE1',
    'OPEN_PRICE',
    'HIGH_PRICE',
    'LOW_PRICE',
    'CLOSE_PRICE',
    'TTL_TRD_QNTY',
  ];

  static const _requiredUdiffColumns = [
    'TRADDT',
    'TCKRSYMB',
    'SCTYSRS',
    'OPNPRIC',
    'HGHPRIC',
    'LWPRIC',
    'CLSPRIC',
    'TTLTRADGVOL',
  ];

  /// Extracts CSV text from raw bytes (automatically decompressing ZIP files).
  String extractCsvText(List<int> bytes, {String? contentType}) {
    final isZip =
        _looksLikeZip(bytes) ||
        (contentType?.toLowerCase().contains('zip') ?? false);

    if (isZip) {
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        final csvEntry = archive.files.firstWhere(
          (f) => f.isFile && f.name.toLowerCase().endsWith('.csv'),
          orElse: () => throw const FormatChangeFailure(
            'ZIP archive does not contain a CSV file.',
          ),
        );
        final content = csvEntry.content as List<int>;
        if (content.isEmpty) {
          throw const FormatChangeFailure(
            'CSV file inside Bhavcopy ZIP archive is empty.',
          );
        }
        return utf8.decode(content, allowMalformed: true);
      } on FormatChangeFailure {
        rethrow;
      } catch (e) {
        throw FormatChangeFailure(
          'Failed to extract Bhavcopy ZIP archive.',
          cause: e,
        );
      }
    }

    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Parses raw bytes (CSV or ZIP) into [ParsedBhavcopyOutput].
  ParsedBhavcopyOutput parseBytes(List<int> bytes, {String? contentType}) {
    final csvText = extractCsvText(bytes, contentType: contentType);
    return parseCsv(csvText);
  }

  /// Parses CSV text, detecting `sec_bhavdata_full` vs UDiFF schema.
  ParsedBhavcopyOutput parseCsv(String csvText) {
    final lines = CsvUtils.splitLines(csvText);
    if (lines.length < 2) {
      throw const FormatChangeFailure(
        'Bhavcopy CSV is empty or missing data rows.',
      );
    }

    final headerFields = CsvUtils.parseLine(lines.first);
    final headers = CsvUtils.headerIndexMap(headerFields);

    final isFullFormat = _hasAllColumns(headers, _requiredFullColumns);
    final isUdiffFormat = _hasAllColumns(headers, _requiredUdiffColumns);

    if (!isFullFormat && !isUdiffFormat) {
      throw FormatChangeFailure(
        'Unrecognized NSE Bhavcopy CSV header: ${headerFields.join(', ')}',
      );
    }

    final records = <BhavcopyRecord>[];
    final errors = <BhavcopyParseError>[];

    for (var i = 1; i < lines.length; i++) {
      final rowNumber = i + 1;
      final fields = CsvUtils.parseLine(lines[i]);

      if (isFullFormat) {
        final symbol = CsvUtils.fieldAt(fields, headers['SYMBOL']);
        final series = CsvUtils.fieldAt(fields, headers['SERIES']);
        final rawDate = CsvUtils.fieldAt(fields, headers['DATE1']);
        final parsedDate = MarketDateUtils.parseExchangeDateToIso(rawDate);

        final open = _parseDouble(
          CsvUtils.fieldAt(fields, headers['OPEN_PRICE']),
        );
        final high = _parseDouble(
          CsvUtils.fieldAt(fields, headers['HIGH_PRICE']),
        );
        final low = _parseDouble(
          CsvUtils.fieldAt(fields, headers['LOW_PRICE']),
        );
        final close = _parseDouble(
          CsvUtils.fieldAt(fields, headers['CLOSE_PRICE']),
        );
        final volume = _parseInt(
          CsvUtils.fieldAt(fields, headers['TTL_TRD_QNTY']),
        );

        if (symbol.isEmpty ||
            series.isEmpty ||
            parsedDate == null ||
            open == null ||
            high == null ||
            low == null ||
            close == null ||
            volume == null) {
          errors.add(
            BhavcopyParseError(
              rowNumber: rowNumber,
              identifier: symbol.isEmpty ? '<empty>' : '$symbol|$series',
              reason: _missingReason(
                symbol: symbol,
                series: series,
                rawDate: rawDate,
                parsedDate: parsedDate,
                open: open,
                high: high,
                low: low,
                close: close,
                volume: volume,
              ),
            ),
          );
          continue;
        }

        final turnoverLacs = _parseDouble(
          CsvUtils.fieldAt(fields, headers['TURNOVER_LACS']),
        );
        final turnoverInr = turnoverLacs != null
            ? turnoverLacs * 100000.0
            : null;

        records.add(
          BhavcopyRecord(
            rowNumber: rowNumber,
            exchange: 'NSE',
            symbol: symbol,
            series: series,
            tradeDate: parsedDate,
            open: open,
            high: high,
            low: low,
            close: close,
            prevClose: _parseDouble(
              CsvUtils.fieldAt(fields, headers['PREV_CLOSE']),
            ),
            lastPrice: _parseDouble(
              CsvUtils.fieldAt(fields, headers['LAST_PRICE']),
            ),
            vwap: _parseDouble(CsvUtils.fieldAt(fields, headers['AVG_PRICE'])),
            volume: volume,
            turnover: turnoverInr,
            tradesCount: _parseInt(
              CsvUtils.fieldAt(fields, headers['NO_OF_TRADES']),
            ),
            deliverableQty: _parseInt(
              CsvUtils.fieldAt(fields, headers['DELIV_QTY']),
            ),
            deliverablePct: _parseDouble(
              CsvUtils.fieldAt(fields, headers['DELIV_PER']),
            ),
            currency: 'INR',
            valueUnit: 'ACTUAL',
          ),
        );
      } else {
        final symbol = CsvUtils.fieldAt(fields, headers['TCKRSYMB']);
        final series = CsvUtils.fieldAt(fields, headers['SCTYSRS']);
        final rawDate = CsvUtils.fieldAt(fields, headers['TRADDT']);
        final parsedDate = MarketDateUtils.parseExchangeDateToIso(rawDate);

        final open = _parseDouble(CsvUtils.fieldAt(fields, headers['OPNPRIC']));
        final high = _parseDouble(CsvUtils.fieldAt(fields, headers['HGHPRIC']));
        final low = _parseDouble(CsvUtils.fieldAt(fields, headers['LWPRIC']));
        final close = _parseDouble(
          CsvUtils.fieldAt(fields, headers['CLSPRIC']),
        );
        final volume = _parseInt(
          CsvUtils.fieldAt(fields, headers['TTLTRADGVOL']),
        );

        if (symbol.isEmpty ||
            series.isEmpty ||
            parsedDate == null ||
            open == null ||
            high == null ||
            low == null ||
            close == null ||
            volume == null) {
          errors.add(
            BhavcopyParseError(
              rowNumber: rowNumber,
              identifier: symbol.isEmpty ? '<empty>' : '$symbol|$series',
              reason: _missingReason(
                symbol: symbol,
                series: series,
                rawDate: rawDate,
                parsedDate: parsedDate,
                open: open,
                high: high,
                low: low,
                close: close,
                volume: volume,
              ),
            ),
          );
          continue;
        }

        final isin = CsvUtils.fieldAt(fields, headers['ISIN']);
        final name = CsvUtils.fieldAt(fields, headers['FININSTRMNM']);

        records.add(
          BhavcopyRecord(
            rowNumber: rowNumber,
            exchange: 'NSE',
            symbol: symbol,
            series: series,
            isin: isin.isEmpty ? null : isin,
            instrumentName: name.isEmpty ? null : name,
            tradeDate: parsedDate,
            open: open,
            high: high,
            low: low,
            close: close,
            prevClose: _parseDouble(
              CsvUtils.fieldAt(fields, headers['PRVSCLSGPRIC']),
            ),
            lastPrice: _parseDouble(
              CsvUtils.fieldAt(fields, headers['LASTPRIC']),
            ),
            volume: volume,
            turnover: _parseDouble(
              CsvUtils.fieldAt(fields, headers['TTLTRFVAL']),
            ),
            tradesCount: _parseInt(
              CsvUtils.fieldAt(fields, headers['TTLNBOFTXSEXCTD']),
            ),
            currency: 'INR',
            valueUnit: 'ACTUAL',
          ),
        );
      }
    }

    return ParsedBhavcopyOutput(records: records, parseErrors: errors);
  }

  static bool _looksLikeZip(List<int> bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        (bytes[2] == 0x03 || bytes[2] == 0x05 || bytes[2] == 0x07);
  }

  static bool _hasAllColumns(
    Map<String, int> headers,
    List<String> requiredColumns,
  ) {
    for (final col in requiredColumns) {
      if (!headers.containsKey(col)) return false;
    }
    return true;
  }

  static double? _parseDouble(String raw) {
    final cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned.toUpperCase() == 'NA') {
      return null;
    }
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  static int? _parseInt(String raw) {
    final cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned.toUpperCase() == 'NA') {
      return null;
    }
    return int.tryParse(cleaned);
  }

  static String _missingReason({
    required String symbol,
    required String series,
    required String rawDate,
    required String? parsedDate,
    required double? open,
    required double? high,
    required double? low,
    required double? close,
    required int? volume,
  }) {
    if (symbol.isEmpty) return 'Missing symbol';
    if (series.isEmpty) return 'Missing series';
    if (parsedDate == null) return 'Invalid trade date: "$rawDate"';
    if (open == null || high == null || low == null || close == null) {
      return 'Invalid or non-numeric OHLC values';
    }
    if (volume == null) return 'Invalid or non-numeric volume';
    return 'Malformed row';
  }
}
