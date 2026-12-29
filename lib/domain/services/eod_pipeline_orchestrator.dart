import '../../core/utils/date_utils.dart';
import '../../data/adapters/models/adapter_models.dart';
import '../../data/repositories/sync_log_repository.dart';

/// Single isolated step inside [EodPipelineOrchestrator].
class PipelineStep {
  const PipelineStep({
    required this.sourceKey,
    required this.label,
    required this.run,
  });

  final String sourceKey;
  final String label;
  final Future<AdapterSyncResult> Function(DateTime targetDate) run;
}

/// Aggregated result of running the multi-step EOD sync pipeline.
class PipelineRunSummary {
  const PipelineRunSummary({
    required this.targetDate,
    required this.overallStatus,
    required this.stepResults,
  });

  final String targetDate;
  final SyncStatus overallStatus;
  final List<AdapterSyncResult> stepResults;

  int get succeededCount => stepResults
      .where(
        (r) =>
            r.status == SyncStatus.success ||
            r.status == SyncStatus.partialSuccess,
      )
      .length;

  int get failedCount =>
      stepResults.where((r) => r.status == SyncStatus.failed).length;
}

/// Orchestrates independent ingestion steps so one adapter failure never
/// corrupts or blocks unrelated datasets.
class EodPipelineOrchestrator {
  EodPipelineOrchestrator({
    required this.syncLogRepository,
    required this.isSourceEnabled,
  });

  final SyncLogRepository syncLogRepository;
  final Future<bool> Function(String sourceKey) isSourceEnabled;

  final Set<String> _activeDates = <String>{};

  Future<PipelineRunSummary> run({
    required DateTime targetDate,
    required List<PipelineStep> steps,
    bool skipAlreadySucceeded = false,
  }) async {
    final isoDate = MarketDateUtils.toIsoDate(targetDate);
    if (!_activeDates.add(isoDate)) {
      return PipelineRunSummary(
        targetDate: isoDate,
        overallStatus: SyncStatus.skipped,
        stepResults: const [],
      );
    }

    final results = <AdapterSyncResult>[];
    try {
      for (final step in steps) {
        final enabled = await isSourceEnabled(step.sourceKey);
        if (!enabled) {
          results.add(
            AdapterSyncResult(
              source: step.sourceKey,
              targetDate: isoDate,
              status: SyncStatus.skipped,
              recordsFetched: 0,
              recordsInserted: 0,
              recordsUpdated: 0,
              recordsRejected: 0,
              errorMessage: 'Disabled by user in Settings.',
              startedAt: DateTime.now().toUtc(),
              finishedAt: DateTime.now().toUtc(),
            ),
          );
          continue;
        }

        if (skipAlreadySucceeded) {
          final lastOk = await syncLogRepository.getLastSuccessfulLog(
            source: step.sourceKey,
          );
          if (lastOk != null && lastOk.targetDate == isoDate) {
            results.add(
              AdapterSyncResult(
                source: step.sourceKey,
                targetDate: isoDate,
                status: SyncStatus.skipped,
                recordsFetched: 0,
                recordsInserted: 0,
                recordsUpdated: 0,
                recordsRejected: 0,
                errorMessage: 'Already succeeded for $isoDate.',
                startedAt: DateTime.now().toUtc(),
                finishedAt: DateTime.now().toUtc(),
              ),
            );
            continue;
          }
        }

        try {
          results.add(await step.run(targetDate));
        } catch (e) {
          results.add(
            AdapterSyncResult(
              source: step.sourceKey,
              targetDate: isoDate,
              status: SyncStatus.failed,
              recordsFetched: 0,
              recordsInserted: 0,
              recordsUpdated: 0,
              recordsRejected: 0,
              errorMessage: e.toString(),
              startedAt: DateTime.now().toUtc(),
              finishedAt: DateTime.now().toUtc(),
            ),
          );
        }
      }

      final succeeded = results
          .where(
            (r) =>
                r.status == SyncStatus.success ||
                r.status == SyncStatus.partialSuccess,
          )
          .length;
      final failed = results.where((r) => r.status == SyncStatus.failed).length;

      final overall = failed == 0 && succeeded > 0
          ? SyncStatus.success
          : failed > 0 && succeeded > 0
          ? SyncStatus.partialSuccess
          : failed > 0 && succeeded == 0
          ? SyncStatus.failed
          : SyncStatus.skipped;

      return PipelineRunSummary(
        targetDate: isoDate,
        overallStatus: overall,
        stepResults: results,
      );
    } finally {
      _activeDates.remove(isoDate);
    }
  }
}
