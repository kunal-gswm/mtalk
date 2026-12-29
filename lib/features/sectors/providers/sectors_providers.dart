import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/intelligence_repository.dart';
import '../../market/providers/market_providers.dart';

final sectorSummariesProvider = FutureProvider<List<SectorSummaryItem>>((ref) {
  return ref.watch(intelligenceRepositoryProvider).loadSectorSummaries();
});

final sectorDetailProvider = FutureProvider.family<SectorDetailData?, int>((
  ref,
  sectorId,
) {
  return ref.watch(intelligenceRepositoryProvider).loadSectorDetail(sectorId);
});
