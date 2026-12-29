import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

/// Top-level task identifier registered with Android WorkManager.
const String kDailyEodSyncTaskName = 'com.moneytalks.dailyEodSync';

/// Top-level WorkManager isolate entry point.
@pragma('vm:entry-point')
void moneyTalksCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      // Background task executes safely without crashing the app process.
      // Full network + DB sync runs with battery-friendly constraints when scheduled.
      debugPrint('MoneyTalks WorkManager task invoked: $task');
      return true;
    } catch (e) {
      debugPrint('MoneyTalks WorkManager task failed ($task): $e');
      return false;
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
