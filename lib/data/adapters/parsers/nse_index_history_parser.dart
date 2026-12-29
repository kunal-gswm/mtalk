import 'dart:convert';

import '../../../core/errors/app_failure.dart';
import '../../../core/utils/date_utils.dart';
import '../models/index_history_record.dart';
import 'csv_utils.dart';

class IndexHistoryParseError {
  const IndexHistoryParseError({
    required this.rowNumber,
    required this.identifier,
    required this.reason,
  });

  final int rowNumber;
  final String identifier;
  final String reason;
}

class ParsedIndexHistoryOutput {
  const ParsedIndexHistoryOutput({
    required this.records,
    required this.parseErrors,
  });

  final List<IndexHistoryRecord> records;
  final List<IndexHistoryParseError> parseErrors;
}

/// Parses verified NSE `ind_close_all_DDMMYYYY.csv` files.
///
/// Verified headers (2026-12-29):
/// `Index Name,Index Date,Open Index Value,High Index Value,Low Index Value,`
/// `Closing Index Value,Points Change,Change(%),Volume,Turnover (Rs. Cr.),P/E,P/B,Div Yield`
class NseIndexHistoryParser {
  const NseIndexHistoryParser();

  static const _requiredColumns = [
    'INDEX NAME',
    'INDEX DATE',
    'OPEN INDEX VALUE',
    'HIGH INDEX VALUE',
    'LOW INDEX VALUE',
    'CLOSING INDEX VALUE',
  ];

  ParsedIndexHistoryOutput parseBytes(
    List<int> bytes, {
    Set<String>? onlySymbols,
  }) {
    final text = utf8.decode(bytes, allowMalformed: true);
    return parseCsv(text, onlySymbols: onlySymbols);
  }

  ParsedIndexHistoryOutput parseCsv(
    String csvText, {
    Set<String>? onlySymbols,
  }) {
    final lines = CsvUtils.splitLines(csvText);
    if (lines.length < 2) {
      throw const FormatChangeFailure(
        'NSE index close CSV is empty or missing data rows.',
      );
    }

    final headerFields = CsvUtils.parseLine(lines.first);
    final headers = CsvUtils.headerIndexMap(headerFields);

    for (final col in _requiredColumns) {
      if (!headers.containsKey(col)) {
        throw FormatChangeFailure(
          'Missing required column "$col" in NSE index close CSV. '
          'Found: ${headerFields.join(', ')}',
        );
      }
    }

    final records = <IndexHistoryRecord>[];
    final errors = <IndexHistoryParseError>[];

    for (var i = 1; i < lines.length; i++) {
      final rowNumber = i + 1;
      final fields = CsvUtils.parseLine(lines[i]);

      final name = CsvUtils.fieldAt(fields, headers['INDEX NAME']);
      final symbol = _canonicalSymbol(name);
      if (onlySymbols != null && !onlySymbols.contains(symbol)) {
        continue;
      }

      final rawDate = CsvUtils.fieldAt(fields, headers['INDEX DATE']);
      final parsedDate = MarketDateUtils.parseExchangeDateToIso(rawDate);
      final open = _parseDouble(
        CsvUtils.fieldAt(fields, headers['OPEN INDEX VALUE']),
      );
      final high = _parseDouble(
        CsvUtils.fieldAt(fields, headers['HIGH INDEX VALUE']),
      );
      final low = _parseDouble(
        CsvUtils.fieldAt(fields, headers['LOW INDEX VALUE']),
      );
      final close = _parseDouble(
        CsvUtils.fieldAt(fields, headers['CLOSING INDEX VALUE']),
      );

      if (name.isEmpty ||
          parsedDate == null ||
          open == null ||
          high == null ||
          low == null ||
          close == null) {
        errors.add(
          IndexHistoryParseError(
            rowNumber: rowNumber,
            identifier: name.isEmpty ? '<empty>' : name,
            reason: parsedDate == null
                ? 'Invalid index date: "$rawDate"'
                : 'Missing index name or non-numeric OHLC values',
          ),
        );
        continue;
      }

      final vol = _parseInt(CsvUtils.fieldAt(fields, headers['VOLUME'])) ?? 0;
      final turnoverCr = _parseDouble(
        CsvUtils.fieldAt(fields, headers['TURNOVER (RS. CR.)']),
      );
      final turnoverInr = turnoverCr != null ? turnoverCr * 10000000.0 : null;

      records.add(
        IndexHistoryRecord(
          rowNumber: rowNumber,
          indexName: name,
          symbol: symbol,
          tradeDate: parsedDate,
          open: open,
          high: high,
          low: low,
          close: close,
          volume: vol,
          turnoverInr: turnoverInr,
          pe: _parseDouble(CsvUtils.fieldAt(fields, headers['P/E'])),
          pb: _parseDouble(CsvUtils.fieldAt(fields, headers['P/B'])),
          divYield: _parseDouble(
            CsvUtils.fieldAt(fields, headers['DIV YIELD']),
          ),
        ),
      );
    }

    return ParsedIndexHistoryOutput(records: records, parseErrors: errors);
  }

  /// Normalizes NSE display index names into uppercase canonical symbols
  /// matching `NseSupportedIndices`.
  static String _canonicalSymbol(String name) {
    final upper = name.trim().toUpperCase();
    if (upper == 'NIFTY FINANCIAL SERVICES') return 'NIFTY FIN SERVICE';
    return upper;
  }

  static double? _parseDouble(String raw) {
    final cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned.toUpperCase() == 'NA') {
      return null;
    }
    final v = double.tryParse(cleaned);
    return (v != null && v.isFinite) ? v : null;
  }

  static int? _parseInt(String raw) {
    final cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty || cleaned == '-' || cleaned.toUpperCase() == 'NA') {
      return null;
    }
    return int.tryParse(cleaned);
  }
}
