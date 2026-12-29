import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../adapters/models/adapter_models.dart';

/// Repository managing persistent sync audit logs in `sync_logs`.
class SyncLogRepository {
  SyncLogRepository(this._db);

  final AppDatabase _db;

  Future<int> startLog({
    required String source,
    required String targetDate,
    required DateTime startedAt,
  }) {
    return _db
        .into(_db.syncLogs)
        .insert(
          SyncLogsCompanion.insert(
            source: source,
            targetDate: Value(targetDate),
            status: SyncStatus.running.dbValue,
            startedAt: startedAt,
          ),
        );
  }

  Future<void> finishLog({
    required int logId,
    required SyncStatus status,
    required int recordsFetched,
    required int recordsInserted,
    required int recordsUpdated,
    required int recordsRejected,
    required DateTime finishedAt,
    String? payloadHash,
    String? errorMessage,
  }) {
    return (_db.update(_db.syncLogs)..where((t) => t.id.equals(logId))).write(
      SyncLogsCompanion(
        status: Value(status.dbValue),
        recordsFetched: Value(recordsFetched),
        recordsInserted: Value(recordsInserted),
        recordsUpdated: Value(recordsUpdated),
        recordsRejected: Value(recordsRejected),
        payloadHash: Value(payloadHash),
        errorMessage: Value(errorMessage),
        finishedAt: Value(finishedAt),
      ),
    );
  }

  /// Returns the most recent sync log across all sources (or for [source]).
  Future<SyncLog?> getLatestLog({String? source}) {
    final query = _db.select(_db.syncLogs)
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
      ..limit(1);
    if (source != null) {
      query.where((t) => t.source.equals(source));
    }
    return query.getSingleOrNull();
  }

  /// Returns the most recent successful (or partial success) sync log.
  Future<SyncLog?> getLastSuccessfulLog({String? source}) {
    final query = _db.select(_db.syncLogs)
      ..where(
        (t) => t.status.isIn([
          SyncStatus.success.dbValue,
          SyncStatus.partialSuccess.dbValue,
        ]),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.finishedAt)])
      ..limit(1);
    if (source != null) {
      query.where((t) => t.source.equals(source));
    }
    return query.getSingleOrNull();
  }

  /// Marks any `RUNNING` sync log older than [maxAge] as `FAILED` so
  /// interrupted app/process runs never leave stuck `RUNNING` states forever.
  Future<int> recoverStaleRunningLogs({
    Duration maxAge = const Duration(minutes: 15),
    DateTime? now,
  }) async {
    final current = (now ?? DateTime.now()).toUtc();
    final cutoff = current.subtract(maxAge);
    return (_db.update(_db.syncLogs)..where(
          (t) =>
              t.status.equals(SyncStatus.running.dbValue) &
              t.startedAt.isSmallerThanValue(cutoff),
        ))
        .write(
          SyncLogsCompanion(
            status: Value(SyncStatus.failed.dbValue),
            errorMessage: const Value(
              'Marked failed during startup recovery (stale RUNNING state).',
            ),
            finishedAt: Value(current),
          ),
        );
  }
}
