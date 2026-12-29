import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/screener_repository.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';

final screenerRepositoryProvider = Provider<ScreenerRepository>(
  (ref) => ScreenerRepository(ref.watch(appDatabaseProvider)),
);

final screenerResultsProvider =
    FutureProvider.family<List<ScreenerResultRow>, ScreenerFilter>(
      (ref, filter) => ref.watch(screenerRepositoryProvider).screen(filter),
    );

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _searchCtrl = TextEditingController();
  ScreenerFilter _filter = const ScreenerFilter();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncRows = ref.watch(screenerResultsProvider(_filter));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover'),
        actions: [
          IconButton(
            tooltip: 'Peer Comparison',
            icon: const Icon(
              Icons.compare_arrows_rounded,
              color: AppColors.accent,
            ),
            onPressed: () => context.push('/compare'),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            color: AppColors.borderSubtle.withValues(alpha: 0.5),
            height: 1,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            NeomorphicSurface(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) =>
                        setState(() => _filter = _filter.copyWith(query: v)),
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Search symbol or company...',
                      hintStyle: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.textMuted,
                        size: 18,
                      ),
                      filled: true,
                      fillColor: AppColors.secondarySurface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text(
                        'Sort: ',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      DropdownButton<ScreenerSortBy>(
                        value: _filter.sortBy,
                        dropdownColor: AppColors.elevatedSurface,
                        underline: const SizedBox.shrink(),
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: ScreenerSortBy.return1d,
                            child: Text('1D Return'),
                          ),
                          DropdownMenuItem(
                            value: ScreenerSortBy.close,
                            child: Text('Close'),
                          ),
                          DropdownMenuItem(
                            value: ScreenerSortBy.volume,
                            child: Text('Volume'),
                          ),
                          DropdownMenuItem(
                            value: ScreenerSortBy.symbol,
                            child: Text('Symbol'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(
                              () => _filter = _filter.copyWith(sortBy: v),
                            );
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Toggle sort direction',
                        icon: Icon(
                          _filter.descending
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => setState(
                          () => _filter = _filter.copyWith(
                            descending: !_filter.descending,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _filter = const ScreenerFilter());
                        },
                        child: const Text(
                          'Clear',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            asyncRows.when(
              loading: () => const Column(
                children: [
                  SkeletonCard(height: 62),
                  SizedBox(height: 8),
                  SkeletonCard(height: 62),
                  SizedBox(height: 8),
                  SkeletonCard(height: 62),
                ],
              ),
              error: (err, _) => StateMessageCard(
                icon: Icons.error_outline_rounded,
                title: 'Screener Error',
                message: DataErrorDiagnostic.fromError(
                  err,
                  source: 'local_database',
                  operation: 'stock screener',
                ).userMessage,
                accentColor: AppColors.negative,
                actionLabel: 'Retry',
                onAction: () =>
                    ref.invalidate(screenerResultsProvider(_filter)),
              ),
              data: (rows) {
                if (rows.isEmpty) {
                  return const StateMessageCard(
                    icon: Icons.explore_outlined,
                    title: 'No Matching Companies',
                    message:
                        'Sync NSE Bhavcopy from Settings or relax your filters '
                        'to discover stored equities.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '${rows.length} matching equities (stored EOD data)',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    for (final r in rows) ...[
                      NeomorphicSurface(
                        padding: const EdgeInsets.all(12),
                        onTap: () => context.push('/company/${r.symbol}'),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.symbol,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    r.companyName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  FinanceFormat.number(r.latestClose) ?? '—',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                MetricValueText(
                                  value: r.return1dPct,
                                  fontSize: 11.5,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
