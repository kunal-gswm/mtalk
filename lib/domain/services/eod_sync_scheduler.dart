import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/database/app_database.dart';
import '../../core/network/http_client.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/trading_day_fallback.dart';
import '../../data/adapters/models/adapter_models.dart';
import '../../data/adapters/nse/nse_bhavcopy_adapter.dart';
import '../../data/adapters/nse/nse_index_history_adapter.dart';
import '../../data/repositories/market_data_repository.dart';
import '../../data/repositories/phase4_data_repository.dart';
import '../../data/repositories/sync_log_repository.dart';
import 'sync_service.dart';

/// Top-level task identifier registered with Android WorkManager.
const String kDailyEodSyncTaskName = 'com.moneytalks.dailyEodSync';

/// Top-level WorkManager isolate entry point.
///
/// Opens its own isolated Drift DB & Dio client, executes bounded 404-safe
/// NSE Bhavcopy + Official Index History syncs, records sync logs, and closes
/// resources cleanly in `finally`.
@pragma('vm:entry-point')
void moneyTalksCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    final db = AppDatabase();
    final httpClient = MoneyTalksHttpClient();
    try {
      final marketRepo = MarketDataRepository(db);
      final logRepo = SyncLogRepository(db);
      final phase4Repo = Phase4DataRepository(db, marketDataRepo: marketRepo);
      final syncService = SyncService(
        marketDataRepository: marketRepo,
        syncLogRepository: logRepo,
      );

      final now = DateTime.now().toUtc();
      final bhavcopyAdapter = NseBhavcopyAdapter(httpClient: httpClient);
      final bhavcopyRes = await TradingDayFallback.runWithFallback(
        startDate: now,
        maxLookbackDays: 5,
        action: (candidate) => syncService.syncBhavcopy(
          adapter: bhavcopyAdapter,
          targetDate: candidate,
        ),
      );

      final indexAdapter = NseIndexHistoryAdapter(httpClient: httpClient);
      final indexDate = bhavcopyRes.selectedDate;
      final isoDate = MarketDateUtils.toIsoDate(indexDate);
      final startedAt = DateTime.now().toUtc();
      final logId = await logRepo.startLog(
        source: indexAdapter.sourceId,
        targetDate: isoDate,
        startedAt: startedAt,
      );
      final payload = await indexAdapter.fetch(indexDate);
      final parsed = indexAdapter.parse(payload);
      final validation = indexAdapter.validate(parsed, requestedDate: isoDate);
      if (validation.hasFatalError || validation.validRecords.isEmpty) {
        await logRepo.finishLog(
          logId: logId,
          status: SyncStatus.failed,
          recordsFetched: validation.totalProcessed,
          recordsInserted: 0,
          recordsUpdated: 0,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          errorMessage: validation.fatalError ?? 'No valid index records.',
          finishedAt: DateTime.now().toUtc(),
        );
      } else {
        final persisted = await phase4Repo.saveIndexHistoryBatch(
          records: validation.validRecords,
          source: indexAdapter.sourceId,
          tradeDate: isoDate,
          payloadHash: payload.provenance.payloadHash,
          fetchedAt: payload.provenance.fetchedAt,
        );
        await logRepo.finishLog(
          logId: logId,
          status: validation.rejectedRecords.isEmpty
              ? SyncStatus.success
              : SyncStatus.partialSuccess,
          recordsFetched: validation.totalProcessed,
          recordsInserted: persisted.inserted,
          recordsUpdated: persisted.updated,
          recordsRejected: validation.rejectedRecords.length,
          payloadHash: payload.provenance.payloadHash,
          finishedAt: DateTime.now().toUtc(),
        );
      }
      debugPrint('MoneyTalks background sync complete for $isoDate ($task).');
      return true;
    } catch (e) {
      debugPrint('MoneyTalks WorkManager task failed ($task): $e');
      return false;
    } finally {
      httpClient.close();
      await db.close();
    }
  });
}

/// Manages Android WorkManager initialization & scheduling for daily EOD syncs.
///
/// Note: Android does not guarantee exact wall-clock execution; this schedules
/// a periodic daily attempt with network constraints and battery-friendly
/// backoff while keeping manual sync available from Settings.
class EodSyncScheduler {
  const EodSyncScheduler();

  static bool _initialized = false;

  /// Initializes WorkManager once and registers the unique periodic EOD task.
  /// Handles startup failures safely without crashing the application.
  Future<bool> initializeAndSchedule() async {
    try {
      if (!_initialized) {
        await Workmanager().initialize(moneyTalksCallbackDispatcher);
        _initialized = true;
      }
      await scheduleDailyEodSync();
      return true;
    } catch (e) {
      debugPrint('WorkManager startup skipped safely: $e');
      return false;
    }
  }

  /// Registers the daily periodic EOD sync task using network constraints.
  Future<void> scheduleDailyEodSync() async {
    await Workmanager().registerPeriodicTask(
      kDailyEodSyncTaskName,
      kDailyEodSyncTaskName,
      frequency: const Duration(hours: 24),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 15),
    );
  }

  /// Cancels any scheduled periodic EOD sync task.
  Future<void> cancelDailyEodSync() async {
    await Workmanager().cancelByUniqueName(kDailyEodSyncTaskName);
  }
}
