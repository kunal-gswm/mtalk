import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../data/repositories/intelligence_repository.dart';

final intelligenceRepositoryProvider = Provider<IntelligenceRepository>((ref) {
  return IntelligenceRepository(ref.watch(appDatabaseProvider));
});

final marketOverviewProvider = FutureProvider<MarketOverviewData>((ref) {
  return ref.watch(intelligenceRepositoryProvider).loadMarketOverview();
});
