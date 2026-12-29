import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/theme/app_colors.dart';
import 'domain/services/eod_sync_scheduler.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.secondarySurface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize WorkManager safely without blocking first frame.
  unawaited(const EodSyncScheduler().initializeAndSchedule());

  runApp(const ProviderScope(child: MoneyTalksApp()));
}
