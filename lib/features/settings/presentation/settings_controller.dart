import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_utils.dart';
import '../../../data/adapters/models/adapter_models.dart';
import '../../../data/adapters/models/index_constituent_record.dart';
import '../../../data/providers/ingestion_providers.dart';

/// Selectable manual sync sources exposed in Settings.
enum SyncSourceOption {
  nseBhavcopy('NSE Equity Bhavcopy (Full CSV)', 'nse_bhavcopy'),
  nseIndexHistory('NSE Official Index History (EOD)', 'nse_index_history'),
  nifty500('NSE Nifty 500 Constituents', 'nse_index_nifty_500'),
  sectorConstituents('NSE Sector Indices (10 Lists)', 'nse_sector_indices');

  const SyncSourceOption(this.label, this.sourceKey);
  final String label;
  final String sourceKey;
}

class SettingsSyncState {
  const SettingsSyncState({
    this.selectedSource = SyncSourceOption.nseBhavcopy,
    this.status = SyncStatus.pending,
    this.isSyncing = false,
    this.lastSuccessfulSyncAt,
    this.recordsImported = 0,
    this.recordsRejected = 0,
    this.lastError,
    this.lastMessage,
  });

  final SyncSourceOption selectedSource;
  final SyncStatus status;
  final bool isSyncing;
  final DateTime? lastSuccessfulSyncAt;
  final int recordsImported;
  final int recordsRejected;
  final String? lastError;
  final String? lastMessage;

  SettingsSyncState copyWith({
    SyncSourceOption? selectedSource,
    SyncStatus? status,
    bool? isSyncing,
    DateTime? lastSuccessfulSyncAt,
    bool clearLastSuccess = false,
    int? recordsImported,
    int? recordsRejected,
    String? lastError,
    bool clearError = false,
    String? lastMessage,
  }) {
    return SettingsSyncState(
      selectedSource: selectedSource ?? this.selectedSource,
      status: status ?? this.status,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSuccessfulSyncAt: clearLastSuccess
          ? null
          : (lastSuccessfulSyncAt ?? this.lastSuccessfulSyncAt),
      recordsImported: recordsImported ?? this.recordsImported,
      recordsRejected: recordsRejected ?? this.recordsRejected,
      lastError: clearError ? null : (lastError ?? this.lastError),
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}

final settingsSyncControllerProvider =
    NotifierProvider<SettingsSyncController, SettingsSyncState>(
      SettingsSyncController.new,
    );

class SettingsSyncController extends Notifier<SettingsSyncState> {
  @override
  SettingsSyncState build() {
    Future.microtask(_loadPersistedStatus);
    return const SettingsSyncState();
  }

  Future<void> _loadPersistedStatus() async {
    final logRepo = ref.read(syncLogRepositoryProvider);
    final sourceKey =
        state.selectedSource == SyncSourceOption.sectorConstituents
        ? null
        : state.selectedSource.sourceKey;

    final lastSuccess = await logRepo.getLastSuccessfulLog(source: sourceKey);
    final latest = await logRepo.getLatestLog(source: sourceKey);

    state = state.copyWith(
      lastSuccessfulSyncAt: lastSuccess?.finishedAt,
      clearLastSuccess: lastSuccess?.finishedAt == null,
      status: latest != null
          ? SyncStatus.fromDbValue(latest.status)
          : SyncStatus.pending,
      recordsImported: latest != null
          ? latest.recordsInserted + latest.recordsUpdated
          : 0,
      recordsRejected: latest?.recordsRejected ?? 0,
      lastError: latest?.errorMessage,
      clearError: latest?.errorMessage == null,
    );
  }

  Future<void> selectSource(SyncSourceOption source) async {
    if (state.isSyncing) return;
    state = state.copyWith(selectedSource: source, clearError: true);
    await _loadPersistedStatus();
  }

  /// Triggers a manual sync for the currently selected source.
  /// Prevents duplicate concurrent runs while [state.isSyncing] is true.
  Future<void> runManualSync({DateTime? targetDate}) async {
    if (state.isSyncing) return;

    final date = targetDate ?? _defaultSyncDate();
    final syncService = ref.read(syncServiceProvider);

    state = state.copyWith(
      isSyncing: true,
      status: SyncStatus.running,
      clearError: true,
      lastMessage: 'Synchronizing ${state.selectedSource.label}...',
    );

    try {
      switch (state.selectedSource) {
        case SyncSourceOption.nseBhavcopy:
          final adapter = await ref.read(nseBhavcopyAdapterProvider.future);
          final result = await syncService.syncBhavcopy(
            adapter: adapter,
            targetDate: date,
          );
          _applyResult(result);
        case SyncSourceOption.nseIndexHistory:
          final adapter = await ref.read(nseIndexHistoryAdapterProvider.future);
          final logRepo = ref.read(syncLogRepositoryProvider);
          final phase4Repo = ref.read(phase4DataRepositoryProvider);
          final startedAt = DateTime.now().toUtc();
          final isoDate = MarketDateUtils.toIsoDate(date);
          final logId = await logRepo.startLog(
            source: adapter.sourceId,
            targetDate: isoDate,
            startedAt: startedAt,
          );
          final payload = await adapter.fetch(date);
          final parsed = adapter.parse(payload);
          final validation = adapter.validate(parsed, requestedDate: isoDate);
          if (validation.hasFatalError || validation.validRecords.isEmpty) {
            final finishedAt = DateTime.now().toUtc();
            await logRepo.finishLog(
              logId: logId,
              status: SyncStatus.failed,
              recordsFetched: validation.totalProcessed,
              recordsInserted: 0,
              recordsUpdated: 0,
              recordsRejected: validation.rejectedRecords.length,
              payloadHash: payload.provenance.payloadHash,
              errorMessage: validation.fatalError ?? 'No valid index records.',
              finishedAt: finishedAt,
            );
            _applyResult(
              AdapterSyncResult(
                source: adapter.sourceId,
                targetDate: isoDate,
                status: SyncStatus.failed,
                recordsFetched: validation.totalProcessed,
                recordsInserted: 0,
                recordsUpdated: 0,
                recordsRejected: validation.rejectedRecords.length,
                payloadHash: payload.provenance.payloadHash,
                fromCache: payload.provenance.fromCache,
                errorMessage:
                    validation.fatalError ?? 'No valid index records.',
                startedAt: startedAt,
                finishedAt: finishedAt,
              ),
            );
          } else {
            final persisted = await phase4Repo.saveIndexHistoryBatch(
              records: validation.validRecords,
              source: adapter.sourceId,
              tradeDate: isoDate,
              payloadHash: payload.provenance.payloadHash,
              fetchedAt: payload.provenance.fetchedAt,
            );
            final status = validation.rejectedRecords.isEmpty
                ? SyncStatus.success
                : SyncStatus.partialSuccess;
            final finishedAt = DateTime.now().toUtc();
            await logRepo.finishLog(
              logId: logId,
              status: status,
              recordsFetched: validation.totalProcessed,
              recordsInserted: persisted.inserted,
              recordsUpdated: persisted.updated,
              recordsRejected: validation.rejectedRecords.length,
              payloadHash: payload.provenance.payloadHash,
              finishedAt: finishedAt,
            );
            _applyResult(
              AdapterSyncResult(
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
                startedAt: startedAt,
                finishedAt: finishedAt,
              ),
            );
          }
        case SyncSourceOption.nifty500:
          final adapter = await ref.read(
            nseIndexAdapterProvider(NseSupportedIndices.nifty500).future,
          );
          final result = await syncService.syncIndexConstituents(
            adapter: adapter,
            effectiveDate: date,
          );
          _applyResult(result);
        case SyncSourceOption.sectorConstituents:
          var totalImported = 0;
          var totalRejected = 0;
          var failedCount = 0;
          String? firstError;

          final sectors = NseSupportedIndices.all
              .where((d) => d.sectorCode != null)
              .toList();
          for (final sectorDef in sectors) {
            final adapter = await ref.read(
              nseIndexAdapterProvider(sectorDef).future,
            );
            final result = await syncService.syncIndexConstituents(
              adapter: adapter,
              effectiveDate: date,
            );
            totalImported += result.recordsInserted + result.recordsUpdated;
            totalRejected += result.recordsRejected;
            if (result.status == SyncStatus.failed) {
              failedCount++;
              firstError ??= '${sectorDef.name}: ${result.errorMessage}';
            }
          }

          final finalStatus = failedCount == 0
              ? (totalRejected == 0
                    ? SyncStatus.success
                    : SyncStatus.partialSuccess)
              : (failedCount == sectors.length
                    ? SyncStatus.failed
                    : SyncStatus.partialSuccess);

          state = state.copyWith(
            isSyncing: false,
            status: finalStatus,
            recordsImported: totalImported,
            recordsRejected: totalRejected,
            lastSuccessfulSyncAt: finalStatus != SyncStatus.failed
                ? DateTime.now().toUtc()
                : state.lastSuccessfulSyncAt,
            lastError: firstError,
            clearError: firstError == null,
            lastMessage:
                'Synced ${sectors.length - failedCount}/${sectors.length} sector lists.',
          );
      }
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        status: SyncStatus.failed,
        lastError: e.toString(),
        lastMessage: 'Sync failed.',
      );
    }
  }

  void _applyResult(AdapterSyncResult result) {
    final isSuccess =
        result.status == SyncStatus.success ||
        result.status == SyncStatus.partialSuccess;

    state = state.copyWith(
      isSyncing: false,
      status: result.status,
      recordsImported: result.recordsInserted + result.recordsUpdated,
      recordsRejected: result.recordsRejected,
      lastSuccessfulSyncAt: isSuccess
          ? result.finishedAt
          : state.lastSuccessfulSyncAt,
      lastError: result.errorMessage,
      clearError: result.errorMessage == null,
      lastMessage: result.isIdenticalReplay
          ? 'Already up to date (identical payload hash).'
          : result.fromCache
          ? 'Processed from verified local cache.'
          : null,
    );
  }

  /// Picks the most recent weekday (IST-safe conservative default).
  DateTime _defaultSyncDate() {
    var d = DateTime.now().toUtc();
    while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
      d = d.subtract(const Duration(days: 1));
    }
    return DateTime.utc(d.year, d.month, d.day);
  }
}
