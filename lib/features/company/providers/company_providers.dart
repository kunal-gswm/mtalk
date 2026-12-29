import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../data/repositories/company_intelligence_repository.dart';

final companyIntelligenceRepositoryProvider =
    Provider<CompanyIntelligenceRepository>((ref) {
      return CompanyIntelligenceRepository(ref.watch(appDatabaseProvider));
    });

final companyWorkspaceProvider =
    FutureProvider.family<CompanyWorkspaceData?, String>((ref, symbol) {
      return ref
          .watch(companyIntelligenceRepositoryProvider)
          .loadWorkspace(symbol);
    });
