import '../models/adapter_models.dart';
import '../models/index_constituent_record.dart';

/// Validates parsed NSE index constituent rows.
class ConstituentsValidator {
  const ConstituentsValidator();

  ValidationResult<IndexConstituentRecord> validate(
    List<IndexConstituentRecord> records, {
    required String requestedDate,
  }) {
    if (records.isEmpty) {
      return const ValidationResult<IndexConstituentRecord>(
        validRecords: [],
        rejectedRecords: [],
        fatalError: 'Constituent file contained zero records.',
      );
    }

    final valid = <IndexConstituentRecord>[];
    final rejected = <RejectedRecord>[];
    final seen = <String>{};

    for (final r in records) {
      if (r.symbol.trim().isEmpty || r.companyName.trim().isEmpty) {
        rejected.add(
          RejectedRecord(
            rowNumber: r.rowNumber,
            identifier: r.symbol.isEmpty ? '<empty>' : r.symbol,
            reason: 'Missing symbol or company name',
          ),
        );
        continue;
      }
      if (r.weightPct != null &&
          (!r.weightPct!.isFinite || r.weightPct! < 0 || r.weightPct! > 100)) {
        rejected.add(
          RejectedRecord(
            rowNumber: r.rowNumber,
            identifier: r.symbol,
            reason: 'Invalid constituent weight (${r.weightPct})',
          ),
        );
        continue;
      }
      if (seen.contains(r.uniqueKey)) {
        rejected.add(
          RejectedRecord(
            rowNumber: r.rowNumber,
            identifier: r.symbol,
            reason: 'Duplicate constituent entry for ${r.uniqueKey}',
          ),
        );
        continue;
      }

      seen.add(r.uniqueKey);
      valid.add(r);
    }

    return ValidationResult<IndexConstituentRecord>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }
}
