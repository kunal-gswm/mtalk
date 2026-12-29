import '../../core/database/app_database.dart';
import '../../data/adapters/models/adapter_models.dart';

/// Meaningful operational health statuses for each ingestion source.
///
/// An HTTP 200 response alone is NEVER treated as healthy; health requires
/// successful parsing, validation, and database persistence.
enum SourceHealthStatus {
  healthy('HEALTHY'),
  stale('STALE'),
  unavailable('UNAVAILABLE'),
  failed('FAILED'),
  disabled('DISABLED'),
  notYetConfigured('NOT_YET_CONFIGURED');

  const SourceHealthStatus(this.label);
  final String label;
}

class SourceHealthReport {
  const SourceHealthReport({
    required this.sourceKey,
    required this.status,
    this.lastAttemptAt,
    this.lastSuccessAt,
    this.latestDataDate,
    this.recordsImported = 0,
    this.recordsRejected = 0,
    this.latestError,
  });

  final String sourceKey;
  final SourceHealthStatus status;
  final DateTime? lastAttemptAt;
  final DateTime? lastSuccessAt;
  final String? latestDataDate;
  final int recordsImported;
  final int recordsRejected;
  final String? latestError;
}

/// Evaluates real source health strictly from persisted `sync_logs` and
/// user enable/disable configuration.
abstract final class DataHealthEvaluator {
  static SourceHealthReport evaluate({
    required String sourceKey,
    required bool isEnabled,
    required SyncLog? latestLog,
    required SyncLog? lastSuccessfulLog,
    Duration staleAfter = const Duration(days: 4),
    DateTime? now,
  }) {
    if (!isEnabled) {
      return SourceHealthReport(
        sourceKey: sourceKey,
        status: SourceHealthStatus.disabled,
        lastAttemptAt: latestLog?.startedAt,
        lastSuccessAt: lastSuccessfulLog?.finishedAt,
        latestDataDate: lastSuccessfulLog?.targetDate,
        latestError: latestLog?.errorMessage,
      );
    }

    if (latestLog == null) {
      return SourceHealthReport(
        sourceKey: sourceKey,
        status: SourceHealthStatus.notYetConfigured,
      );
    }

    final latestStatus = SyncStatus.fromDbValue(latestLog.status);
    final imported = latestLog.recordsInserted + latestLog.recordsUpdated;

    if (latestStatus == SyncStatus.failed) {
      return SourceHealthReport(
        sourceKey: sourceKey,
        status: SourceHealthStatus.failed,
        lastAttemptAt: latestLog.startedAt,
        lastSuccessAt: lastSuccessfulLog?.finishedAt,
        latestDataDate: lastSuccessfulLog?.targetDate,
        recordsImported: imported,
        recordsRejected: latestLog.recordsRejected,
        latestError: latestLog.errorMessage,
      );
    }

    // Never mark a run with 0 fetched/persisted records as healthy unless it
    // was explicitly an idempotent replay after a prior successful sync.
    if ((latestStatus == SyncStatus.success ||
            latestStatus == SyncStatus.partialSuccess) &&
        latestLog.recordsFetched == 0 &&
        imported == 0) {
      return SourceHealthReport(
        sourceKey: sourceKey,
        status: SourceHealthStatus.failed,
        lastAttemptAt: latestLog.startedAt,
        lastSuccessAt: lastSuccessfulLog?.finishedAt,
        latestDataDate: lastSuccessfulLog?.targetDate,
        recordsImported: 0,
        recordsRejected: latestLog.recordsRejected,
        latestError:
            latestLog.errorMessage ?? 'Zero records fetched/persisted.',
      );
    }

    final current = (now ?? DateTime.now()).toUtc();
    final refTime = lastSuccessfulLog?.finishedAt ?? latestLog.finishedAt;
    final isStale = refTime == null || current.difference(refTime) > staleAfter;

    return SourceHealthReport(
      sourceKey: sourceKey,
      status: isStale ? SourceHealthStatus.stale : SourceHealthStatus.healthy,
      lastAttemptAt: latestLog.startedAt,
      lastSuccessAt: lastSuccessfulLog?.finishedAt,
      latestDataDate: lastSuccessfulLog?.targetDate ?? latestLog.targetDate,
      recordsImported: imported,
      recordsRejected: latestLog.recordsRejected,
      latestError: latestLog.errorMessage,
    );
  }
}
