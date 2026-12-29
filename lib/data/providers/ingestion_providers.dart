import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/database/database_provider.dart';
import '../../core/network/http_client.dart';
import '../../domain/services/sync_service.dart';
import '../adapters/cache/response_cache.dart';
import '../adapters/models/index_constituent_record.dart';
import '../adapters/nse/nse_bhavcopy_adapter.dart';
import '../adapters/nse/nse_index_constituents_adapter.dart';
import '../adapters/nse/nse_index_history_adapter.dart';
import '../repositories/market_data_repository.dart';
import '../repositories/phase4_data_repository.dart';
import '../repositories/sync_log_repository.dart';

final httpClientProvider = Provider<MoneyTalksHttpClient>((ref) {
  final client = MoneyTalksHttpClient();
  ref.onDispose(client.close);
  return client;
});

final responseCacheProvider = FutureProvider<ResponseCache>((ref) async {
  final dir = await getApplicationSupportDirectory();
  return ResponseCache(rootDir: Directory(p.join(dir.path, 'http_cache')));
});

final marketDataRepositoryProvider = Provider<MarketDataRepository>((ref) {
  return MarketDataRepository(ref.watch(appDatabaseProvider));
});

final syncLogRepositoryProvider = Provider<SyncLogRepository>((ref) {
  return SyncLogRepository(ref.watch(appDatabaseProvider));
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    marketDataRepository: ref.watch(marketDataRepositoryProvider),
    syncLogRepository: ref.watch(syncLogRepositoryProvider),
  );
});

final nseBhavcopyAdapterProvider = FutureProvider<NseBhavcopyAdapter>((
  ref,
) async {
  final cache = await ref.watch(responseCacheProvider.future);
  return NseBhavcopyAdapter(
    httpClient: ref.watch(httpClientProvider),
    cache: cache,
  );
});

final nseIndexAdapterProvider =
    FutureProvider.family<NseIndexConstituentsAdapter, NseIndexDefinition>((
      ref,
      definition,
    ) async {
      final cache = await ref.watch(responseCacheProvider.future);
      return NseIndexConstituentsAdapter(
        indexDefinition: definition,
        httpClient: ref.watch(httpClientProvider),
        cache: cache,
      );
    });

final phase4DataRepositoryProvider = Provider<Phase4DataRepository>((ref) {
  return Phase4DataRepository(
    ref.watch(appDatabaseProvider),
    marketDataRepo: ref.watch(marketDataRepositoryProvider),
  );
});

final nseIndexHistoryAdapterProvider = FutureProvider<NseIndexHistoryAdapter>((
  ref,
) async {
  final cache = await ref.watch(responseCacheProvider.future);
  return NseIndexHistoryAdapter(
    httpClient: ref.watch(httpClientProvider),
    cache: cache,
  );
});
