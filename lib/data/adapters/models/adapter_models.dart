/// Supported dataset categories produced by market-data adapters.
enum AdapterDataType { equityBhavcopy, indexConstituents }

/// Explicit lifecycle states for ingestion runs.
enum SyncStatus {
  pending('PENDING'),
  running('RUNNING'),
  success('SUCCESS'),
  partialSuccess('PARTIAL_SUCCESS'),
  failed('FAILED'),
  skipped('SKIPPED');

  const SyncStatus(this.dbValue);
  final String dbValue;

  static SyncStatus fromDbValue(String value) {
    return SyncStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => SyncStatus.failed,
    );
  }
}

/// Metadata provenance attached to every fetched payload.
class DataProvenance {
  const DataProvenance({
    required this.source,
    required this.sourceUrl,
    required this.requestedDate,
    required this.fetchedAt,
    required this.payloadHash,
    this.fromCache = false,
  });

  final String source;
  final String sourceUrl;
  final String requestedDate; // ISO YYYY-MM-DD
  final DateTime fetchedAt;
  final String payloadHash;
  final bool fromCache;
}

/// Raw bytes plus provenance returned by [MarketDataAdapter.fetch].
class RawAdapterPayload {
  const RawAdapterPayload({
    required this.bytes,
    required this.provenance,
    this.contentType,
  });

  final List<int> bytes;
  final DataProvenance provenance;
  final String? contentType;
}

/// Single rejected row with human-readable reason for auditability.
class RejectedRecord {
  const RejectedRecord({
    required this.rowNumber,
    required this.identifier,
    required this.reason,
  });

  final int rowNumber;
  final String identifier;
  final String reason;

  @override
  String toString() => 'Row $rowNumber ($identifier): $reason';
}

/// Outcome of validating parsed adapter records.
class ValidationResult<T> {
  const ValidationResult({
    required this.validRecords,
    required this.rejectedRecords,
    this.fatalError,
  });

  final List<T> validRecords;
  final List<RejectedRecord> rejectedRecords;
  final String? fatalError;

  bool get hasFatalError => fatalError != null;
  int get totalProcessed => validRecords.length + rejectedRecords.length;
}

/// Structured summary returned by sync orchestration.
class AdapterSyncResult {
  const AdapterSyncResult({
    required this.source,
    required this.targetDate,
    required this.status,
    required this.recordsFetched,
    required this.recordsInserted,
    required this.recordsUpdated,
    required this.recordsRejected,
    this.payloadHash,
    this.fromCache = false,
    this.isIdenticalReplay = false,
    this.errorMessage,
    this.rejectionSamples = const [],
    required this.startedAt,
    this.finishedAt,
  });

  final String source;
  final String targetDate;
  final SyncStatus status;
  final int recordsFetched;
  final int recordsInserted;
  final int recordsUpdated;
  final int recordsRejected;
  final String? payloadHash;
  final bool fromCache;
  final bool isIdenticalReplay;
  final String? errorMessage;
  final List<RejectedRecord> rejectionSamples;
  final DateTime startedAt;
  final DateTime? finishedAt;
}
