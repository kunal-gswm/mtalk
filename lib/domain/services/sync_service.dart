import 'package:dio/dio.dart';

import '../../core/errors/app_failure.dart';
import '../../core/utils/date_utils.dart';
import '../../data/adapters/models/adapter_models.dart';
import '../../data/adapters/nse/nse_bhavcopy_adapter.dart';
import '../../data/adapters/nse/nse_index_constituents_adapter.dart';
import '../../data/repositories/market_data_repository.dart';
import '../../data/repositories/sync_log_repository.dart';

/// Coordinates fetch → cache → parse → validate → transactional write → sync log.
///
/// Prevents concurrent duplicate sync operations for the same `(source, date)`.
class SyncService {
  SyncService({
    required this.marketDataRepository,
    required this.syncLogRepository,
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc());

  final MarketDataRepository marketDataRepository;
  final SyncLogRepository syncLogRepository;
  final DateTime Function() _now;

  final Set<String> _inFlightKeys = <String>{};

  bool isRunning(String source, DateTime targetDate) {
    final key = '${source}_${MarketDateUtils.toIsoDate(targetDate)}';
    return _inFlightKeys.contains(key);
  }

  /// Runs a manual sync for NSE equity Bhavcopy on [targetDate].
  Future<AdapterSyncResult> syncBhavcopy({
    required NseBhavcopyAdapter adapter,
    required DateTime targetDate,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final isoDate = MarketDateUtils.toIsoDate(targetDate);
    final lockKey = '${adapter.sourceId}_$isoDate';
    final startedAt = _now();

    if (!_inFlightKeys.add(lockKey)) {
      return AdapterSyncResult(
        source: adapter.sourceId,
        targetDate: isoDate,
        status: SyncStatus.skipped,
        recordsFetched: 0,
        recordsInserted: 0,
        recordsUpdated: 0,
        recordsRejected: 0,
        errorMessage:
            'Sync already running for ${adapter.sourceId} ($isoDate).',
        startedAt: startedAt,
        finishedAt: _now(),
      );
    }

    final logId = await syncLogRepository.startLog(
      source: adapter.sourceId,
      targetDate: isoDate,
      startedAt: startedAt,
    );

    try {
      final payload = await adapter.fetch(
        targetDate,
        forceRefresh: forceRefresh,
        cancelToken: cancelToken,
      );

      final parsed = adapter.parse(payload);
      final validation = adapter.validate(parsed, requestedDate: isoDate);

      if (validation.hasFatalError) {
        final finishedAt = _now();
        await syncLogRepository.finishLog(
          logId: logId,
          status: SyncStatus.failed,
          recordsFetched: parsed.length + validation.rejectedRecords.length,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          errorMessage: validation.fatalError,
          finishedAt: finishedAt,
        );
        return AdapterSyncResult(
          source: adapter.sourceId,
          targetDate: isoDate,
          status: SyncStatus.failed,
          recordsFetched: parsed.length + validation.rejectedRecords.length,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          fromCache: payload.provenance.fromCache,
          errorMessage: validation.fatalError,
          rejectionSamples: validation.rejectedRecords.take(5).toList(),
          startedAt: startedAt,
          finishedAt: finishedAt,
        );
      }

      if (validation.validRecords.isEmpty) {
        final finishedAt = _now();
        const msg = 'No valid records remained after validation.';
        await syncLogRepository.finishLog(
          logId: logId,
          status: SyncStatus.failed,
          recordsFetched: validation.totalProcessed,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          errorMessage: msg,
          finishedAt: finishedAt,
        );
        return AdapterSyncResult(
          source: adapter.sourceId,
          targetDate: isoDate,
          status: SyncStatus.failed,
          recordsFetched: validation.totalProcessed,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          fromCache: payload.provenance.fromCache,
          errorMessage: msg,
          rejectionSamples: validation.rejectedRecords.take(5).toList(),
          startedAt: startedAt,
          finishedAt: finishedAt,
        );
      }

      final persisted = await marketDataRepository.saveBhavcopyBatch(
        records: validation.validRecords,
        source: adapter.sourceId,
        tradeDate: isoDate,
        payloadHash: payload.provenance.payloadHash,
        fetchedAt: payload.provenance.fetchedAt,
      );

      final status = validation.rejectedRecords.isEmpty
          ? SyncStatus.success
          : SyncStatus.partialSuccess;
      final finishedAt = _now();
      final errorSummary = validation.rejectedRecords.isEmpty
          ? null
          : '${validation.rejectedRecords.length} record(s) rejected. '
                'First: ${validation.rejectedRecords.first}';

      await syncLogRepository.finishLog(
        logId: logId,
        status: status,
        recordsFetched: validation.totalProcessed,
        recordsInserted: persisted.inserted,
        recordsUpdated: persisted.updated,
        recordsRejected: validation.rejectedRecords.length,
        payloadHash: payload.provenance.payloadHash,
        errorMessage: errorSummary,
        finishedAt: finishedAt,
      );

      return AdapterSyncResult(
        source: adapter.sourceId,
        targetDate: isoDate,
        status: status,
        recordsFetched: validation.totalProcessed,
        recordsInserted: persisted.inserted,
        recordsUpdated: persisted.updated,
        recordsRejected: validation.rejectedRecords.length,
        payloadHash: payload.provenance.payloadHash,
        fromCache: payload.provenance.fromCache,
        isIdenticalReplay: persisted.isIdenticalReplay,
        errorMessage: errorSummary,
        rejectionSamples: validation.rejectedRecords.take(5).toList(),
        startedAt: startedAt,
        finishedAt: finishedAt,
      );
    } catch (e) {
      final finishedAt = _now();
      final msg = e is AppFailure ? e.message : e.toString();
      await syncLogRepository.finishLog(
        logId: logId,
        status: SyncStatus.failed,
        recordsFetched: 0,
        recordsInserted: 0,
        recordsUpdated: 0,
        recordsRejected: 0,
        errorMessage: msg,
        finishedAt: finishedAt,
      );
      return AdapterSyncResult(
        source: adapter.sourceId,
        targetDate: isoDate,
        status: SyncStatus.failed,
        recordsFetched: 0,
        recordsInserted: 0,
        recordsUpdated: 0,
        recordsRejected: 0,
        errorMessage: msg,
        startedAt: startedAt,
        finishedAt: finishedAt,
      );
    } finally {
      _inFlightKeys.remove(lockKey);
    }
  }

  /// Runs a manual sync for a single NSE index constituent CSV.
  Future<AdapterSyncResult> syncIndexConstituents({
    required NseIndexConstituentsAdapter adapter,
    required DateTime effectiveDate,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final isoDate = MarketDateUtils.toIsoDate(effectiveDate);
    final lockKey = '${adapter.sourceId}_$isoDate';
    final startedAt = _now();

    if (!_inFlightKeys.add(lockKey)) {
      return AdapterSyncResult(
        source: adapter.sourceId,
        targetDate: isoDate,
        status: SyncStatus.skipped,
        recordsFetched: 0,
        recordsInserted: 0,
        recordsUpdated: 0,
        recordsRejected: 0,
        errorMessage:
            'Sync already running for ${adapter.sourceId} ($isoDate).',
        startedAt: startedAt,
        finishedAt: _now(),
      );
    }

    final logId = await syncLogRepository.startLog(
      source: adapter.sourceId,
      targetDate: isoDate,
      startedAt: startedAt,
    );

    try {
      final payload = await adapter.fetch(
        effectiveDate,
        forceRefresh: forceRefresh,
        cancelToken: cancelToken,
      );
      final parsed = adapter.parse(payload);
      final validation = adapter.validate(parsed, requestedDate: isoDate);

      if (validation.hasFatalError || validation.validRecords.isEmpty) {
        final msg =
            validation.fatalError ??
            'No valid constituent records remained after validation.';
        final finishedAt = _now();
        await syncLogRepository.finishLog(
          logId: logId,
          status: SyncStatus.failed,
          recordsFetched: validation.totalProcessed,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          errorMessage: msg,
          finishedAt: finishedAt,
        );
        return AdapterSyncResult(
          source: adapter.sourceId,
          targetDate: isoDate,
          status: SyncStatus.failed,
          recordsFetched: validation.totalProcessed,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          fromCache: payload.provenance.fromCache,
          errorMessage: msg,
          rejectionSamples: validation.rejectedRecords.take(5).toList(),
          startedAt: startedAt,
          finishedAt: finishedAt,
        );
      }

      final persisted = await marketDataRepository.saveIndexConstituents(
        indexSymbol: adapter.indexDefinition.symbol,
        indexName: adapter.indexDefinition.name,
        records: validation.validRecords,
        effectiveFrom: isoDate,
        source: adapter.sourceId,
        fetchedAt: payload.provenance.fetchedAt,
      );

      final status = validation.rejectedRecords.isEmpty
          ? SyncStatus.success
          : SyncStatus.partialSuccess;
      final finishedAt = _now();
      final errorSummary = validation.rejectedRecords.isEmpty
          ? null
          : '${validation.rejectedRecords.length} record(s) rejected. '
                'First: ${validation.rejectedRecords.first}';

      await syncLogRepository.finishLog(
        logId: logId,
        status: status,
        recordsFetched: validation.totalProcessed,
        recordsInserted: persisted.inserted,
        recordsUpdated: persisted.updated,
        recordsRejected: validation.rejectedRecords.length,
        payloadHash: payload.provenance.payloadHash,
        errorMessage: errorSummary,
        finishedAt: finishedAt,
      );

      return AdapterSyncResult(
        source: adapter.sourceId,
        targetDate: isoDate,
        status: status,
        recordsFetched: validation.totalProcessed,
        recordsInserted: persisted.inserted,
        recordsUpdated: persisted.updated,
        recordsRejected: validation.rejectedRecords.length,
        payloadHash: payload.provenance.payloadHash,
        fromCache: payload.provenance.fromCache,
        isIdenticalReplay: persisted.isIdenticalReplay,
        errorMessage: errorSummary,
        rejectionSamples: validation.rejectedRecords.take(5).toList(),
        startedAt: startedAt,
        finishedAt: finishedAt,
      );
    } catch (e) {
      final finishedAt = _now();
      final msg = e is AppFailure ? e.message : e.toString();
      await syncLogRepository.finishLog(
        logId: logId,
        status: SyncStatus.failed,
        recordsFetched: 0,
        recordsInserted: 0,
        recordsUpdated: 0,
        recordsRejected: 0,
        errorMessage: msg,
        finishedAt: finishedAt,
      );
      return AdapterSyncResult(
        source: adapter.sourceId,
        targetDate: isoDate,
        status: SyncStatus.failed,
        recordsFetched: 0,
        recordsInserted: 0,
        recordsUpdated: 0,
        recordsRejected: 0,
        errorMessage: msg,
        startedAt: startedAt,
        finishedAt: finishedAt,
      );
    } finally {
      _inFlightKeys.remove(lockKey);
    }
  }
}
