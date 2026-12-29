import 'dart:convert';

import '../../../core/errors/app_failure.dart';
import '../models/index_constituent_record.dart';
import 'csv_utils.dart';

/// Parses verified NSE index constituent CSVs (`ind_nifty*list.csv`).
///
/// Verified headers (2026-12-29):
/// `Company Name,Industry,Symbol,Series,ISIN Code`
///
/// Note: NSE constituent CSVs do not include weights; [weightPct] is stored
/// as `null` rather than invented.
class NseConstituentsParser {
  const NseConstituentsParser();

  static const _requiredColumns = ['COMPANY NAME', 'SYMBOL', 'SERIES'];

  List<IndexConstituentRecord> parseBytes(
    List<int> bytes, {
    required String indexSymbol,
    required String effectiveFrom,
  }) {
    final text = utf8.decode(bytes, allowMalformed: true);
    return parseCsv(
      text,
      indexSymbol: indexSymbol,
      effectiveFrom: effectiveFrom,
    );
  }

  List<IndexConstituentRecord> parseCsv(
    String csvText, {
    required String indexSymbol,
    required String effectiveFrom,
  }) {
    final lines = CsvUtils.splitLines(csvText);
    if (lines.length < 2) {
      throw FormatChangeFailure(
        'Constituent CSV for $indexSymbol is empty or missing rows.',
      );
    }

    final headerFields = CsvUtils.parseLine(lines.first);
    final headers = CsvUtils.headerIndexMap(headerFields);

    for (final col in _requiredColumns) {
      if (!headers.containsKey(col)) {
        throw FormatChangeFailure(
          'Missing required column "$col" in $indexSymbol constituent CSV. '
          'Found: ${headerFields.join(', ')}',
        );
      }
    }

    final records = <IndexConstituentRecord>[];
    for (var i = 1; i < lines.length; i++) {
      final fields = CsvUtils.parseLine(lines[i]);
      final companyName = CsvUtils.fieldAt(fields, headers['COMPANY NAME']);
      final industry = CsvUtils.fieldAt(fields, headers['INDUSTRY']);
      final symbol = CsvUtils.fieldAt(fields, headers['SYMBOL']);
      final series = CsvUtils.fieldAt(fields, headers['SERIES']);
      final isin = CsvUtils.fieldAt(fields, headers['ISIN CODE']);
      final rawWeight = CsvUtils.fieldAt(fields, headers['WEIGHTAGE']) != ''
          ? CsvUtils.fieldAt(fields, headers['WEIGHTAGE'])
          : CsvUtils.fieldAt(fields, headers['WEIGHT']);

      final parsedWeight = rawWeight.isEmpty
          ? null
          : double.tryParse(rawWeight.replaceAll('%', '').trim());

      records.add(
        IndexConstituentRecord(
          rowNumber: i + 1,
          indexSymbol: indexSymbol,
          companyName: companyName,
          symbol: symbol,
          series: series.isEmpty ? 'EQ' : series,
          industryName: industry.isEmpty ? null : industry,
          isin: isin.isEmpty ? null : isin,
          weightPct: (parsedWeight != null && parsedWeight.isFinite)
              ? parsedWeight
              : null,
          effectiveFrom: effectiveFrom,
        ),
      );
    }

    return records;
  }
}
