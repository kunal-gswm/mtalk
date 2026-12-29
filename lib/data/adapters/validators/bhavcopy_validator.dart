import '../../../core/utils/date_utils.dart';
import '../models/adapter_models.dart';
import '../models/bhavcopy_record.dart';

/// Validates parsed Bhavcopy records against structural, domain, and
/// holiday stale-data invariants.
class BhavcopyValidator {
  const BhavcopyValidator();

  ValidationResult<BhavcopyRecord> validate(
    List<BhavcopyRecord> records, {
    required String requestedDate,
    List<RejectedRecord> initialRejections = const [],
  }) {
    final normalizedRequested = MarketDateUtils.parseExchangeDateToIso(
      requestedDate,
    );
    if (normalizedRequested == null) {
      return ValidationResult<BhavcopyRecord>(
        validRecords: const [],
        rejectedRecords: initialRejections,
        fatalError: 'Invalid requested trading date: "$requestedDate"',
      );
    }

    if (records.isEmpty && initialRejections.isEmpty) {
      return const ValidationResult<BhavcopyRecord>(
        validRecords: [],
        rejectedRecords: [],
        fatalError: 'Bhavcopy payload contained zero records.',
      );
    }

    // Holiday stale-data guard: if the file's internal trade date does not
    // match the requested trading date, reject the entire file before insert.
    final mismatchedDates = records
        .map((r) => r.tradeDate)
        .where((d) => d != normalizedRequested)
        .toSet();
    if (mismatchedDates.isNotEmpty) {
      return ValidationResult<BhavcopyRecord>(
        validRecords: const [],
        rejectedRecords: initialRejections,
        fatalError:
            'Stale or mismatched trade date detected. Requested '
            '$normalizedRequested, but file contains '
            '${mismatchedDates.join(', ')}.',
      );
    }

    final valid = <BhavcopyRecord>[];
    final rejected = <RejectedRecord>[...initialRejections];
    final seenKeys = <String>{};

    for (final record in records) {
      final reason = _checkRecord(record, normalizedRequested, seenKeys);
      if (reason != null) {
        rejected.add(
          RejectedRecord(
            rowNumber: record.rowNumber,
            identifier: '${record.symbol}|${record.series}',
            reason: reason,
          ),
        );
      } else {
        seenKeys.add(record.uniqueKey);
        valid.add(record);
      }
    }

    return ValidationResult<BhavcopyRecord>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }

  String? _checkRecord(
    BhavcopyRecord r,
    String requestedDate,
    Set<String> seenKeys,
  ) {
    if (r.symbol.trim().isEmpty || r.series.trim().isEmpty) {
      return 'Missing mandatory identifier (symbol/series)';
    }
    if (r.tradeDate != requestedDate) {
      return 'Trade date ${r.tradeDate} does not match requested $requestedDate';
    }
    if (!r.open.isFinite ||
        !r.high.isFinite ||
        !r.low.isFinite ||
        !r.close.isFinite) {
      return 'Non-finite OHLC value';
    }
    if (r.open <= 0 || r.high <= 0 || r.low <= 0 || r.close <= 0) {
      return 'Non-positive OHLC price';
    }
    if (r.low > r.open || r.open > r.high) {
      return 'Invalid OHLC relationship: expected low <= open <= high '
          '(L=${r.low}, O=${r.open}, H=${r.high})';
    }
    if (r.low > r.close || r.close > r.high) {
      return 'Invalid OHLC relationship: expected low <= close <= high '
          '(L=${r.low}, C=${r.close}, H=${r.high})';
    }
    if (r.volume < 0) {
      return 'Negative volume (${r.volume})';
    }
    if (r.turnover != null && (!r.turnover!.isFinite || r.turnover! < 0)) {
      return 'Negative or invalid turnover (${r.turnover})';
    }
    if (r.deliverableQty != null && r.deliverableQty! < 0) {
      return 'Negative deliverable quantity (${r.deliverableQty})';
    }
    if (r.deliverablePct != null &&
        (!r.deliverablePct!.isFinite ||
            r.deliverablePct! < 0 ||
            r.deliverablePct! > 100)) {
      return 'Invalid deliverable percentage (${r.deliverablePct})';
    }
    if (seenKeys.contains(r.uniqueKey)) {
      return 'Duplicate record for ${r.uniqueKey}';
    }
    return null;
  }
}
