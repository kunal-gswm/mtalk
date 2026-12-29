import 'package:workmanager/workmanager.dart';

/// Top-level task identifier registered with Android WorkManager.
const String kDailyEodSyncTaskName = 'com.moneytalks.dailyEodSync';

/// Manages Android WorkManager scheduling for daily post-market EOD syncs.
///
/// Note: Android does not guarantee exact wall-clock execution; this schedules
/// a periodic daily attempt with network constraints and battery-friendly
/// backoff while keeping manual sync available from Settings.
class EodSyncScheduler {
  const EodSyncScheduler();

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
