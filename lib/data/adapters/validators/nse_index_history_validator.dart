import '../../../core/utils/date_utils.dart';
import '../models/adapter_models.dart';
import '../models/index_history_record.dart';

/// Validates official NSE daily index OHLC records and guards against
/// stale holiday responses.
class NseIndexHistoryValidator {
  const NseIndexHistoryValidator();

  ValidationResult<IndexHistoryRecord> validate(
    List<IndexHistoryRecord> records, {
    required String requestedDate,
    List<RejectedRecord> initialRejections = const [],
  }) {
    final normalizedRequested = MarketDateUtils.parseExchangeDateToIso(
      requestedDate,
    );
    if (normalizedRequested == null) {
      return ValidationResult<IndexHistoryRecord>(
        validRecords: const [],
        rejectedRecords: initialRejections,
        fatalError: 'Invalid requested index date: "$requestedDate"',
      );
    }

    if (records.isEmpty && initialRejections.isEmpty) {
      return const ValidationResult<IndexHistoryRecord>(
        validRecords: [],
        rejectedRecords: [],
        fatalError: 'Index history CSV contained zero records.',
      );
    }

    final mismatched = records
        .map((r) => r.tradeDate)
        .where((d) => d != normalizedRequested)
        .toSet();
    if (mismatched.isNotEmpty) {
      return ValidationResult<IndexHistoryRecord>(
        validRecords: const [],
        rejectedRecords: initialRejections,
        fatalError:
            'Stale or mismatched index date. Requested $normalizedRequested, '
            'file contains ${mismatched.join(', ')}.',
      );
    }

    final valid = <IndexHistoryRecord>[];
    final rejected = <RejectedRecord>[...initialRejections];
    final seen = <String>{};

    for (final r in records) {
      String? reason;
      if (r.symbol.trim().isEmpty) {
        reason = 'Missing index identifier';
      } else if (r.open <= 0 || r.high <= 0 || r.low <= 0 || r.close <= 0) {
        reason = 'Non-positive OHLC index value';
      } else if (r.low > r.open || r.open > r.high) {
        reason = 'Invalid OHLC: expected low <= open <= high';
      } else if (r.low > r.close || r.close > r.high) {
        reason = 'Invalid OHLC: expected low <= close <= high';
      } else if (r.volume < 0) {
        reason = 'Negative volume';
      } else if (seen.contains(r.uniqueKey)) {
        reason = 'Duplicate index row for ${r.uniqueKey}';
      }

      if (reason != null) {
        rejected.add(
          RejectedRecord(
            rowNumber: r.rowNumber,
            identifier: r.symbol,
            reason: reason,
          ),
        );
      } else {
        seen.add(r.uniqueKey);
        valid.add(r);
      }
    }

    return ValidationResult<IndexHistoryRecord>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }
}
