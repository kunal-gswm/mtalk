import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/company_intelligence_repository.dart';
import '../../../domain/services/company_intelligence/peer_comparison_service.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';

final peerInstrumentsProvider = FutureProvider<List<(String, String)>>((
  ref,
) async {
  final db = ref.watch(appDatabaseProvider);
  final rows = await db.select(db.instruments).get();
  return rows
      .where((i) => i.instrumentType == 'EQUITY')
      .map((i) => (i.symbol, i.name))
      .toList()
    ..sort((a, b) => a.$1.compareTo(b.$1));
});

class PeerComparisonScreen extends ConsumerStatefulWidget {
  const PeerComparisonScreen({super.key});

  @override
  ConsumerState<PeerComparisonScreen> createState() =>
      _PeerComparisonScreenState();
}

class _PeerComparisonScreenState extends ConsumerState<PeerComparisonScreen> {
  final List<String> _selected = [];
  PeerComparisonResult? _result;
  bool _loading = false;

  Future<void> _runComparison() async {
    if (_selected.length < 2) return;
    setState(() => _loading = true);
    final repo = CompanyIntelligenceRepository(ref.read(appDatabaseProvider));
    final inputs = <PeerCompanyInput>[];
    for (final sym in _selected) {
      final ws = await repo.loadWorkspace(sym);
      if (ws == null) continue;
      final li = ws.latestPeriod?.lineItems ?? const {};
      inputs.add(
        PeerCompanyInput(
          symbol: ws.profile.symbol,
          companyName: ws.profile.name,
          sectorName: ws.profile.sectorName,
          industryName: ws.profile.industryName,
          scope: ws.latestPeriod?.scope,
          periodType: ws.latestPeriod?.periodType,
          periodEnd: ws.latestPeriod?.periodEnd,
          currency: ws.latestPeriod?.currency,
          unit: ws.latestPeriod?.unit,
          metrics: {
            'revenue': li['REVENUE'] ?? li['TOTAL_INCOME'],
            'revenueGrowthPct': ws.revenueGrowthPct,
            'ebitdaMarginPct': ws.profitability?.ebitdaMarginPct,
            'operatingMarginPct': ws.profitability?.operatingMarginPct,
            'netProfitMarginPct': ws.profitability?.netProfitMarginPct,
            'pat': li['PAT'],
            'patGrowthPct': ws.patGrowthPct,
            'eps': li['BASIC_EPS'] ?? li['EPS'],
            'ocf': ws.cashFlow?.operatingCashFlow,
            'fcf': ws.cashFlow?.freeCashFlow,
            'roePct': ws.profitability?.roePct,
            'rocePct': ws.profitability?.rocePct,
            'debtToEquity': ws.balanceSheet?.debtToEquity,
            'interestCoverage': ws.profitability?.interestCoverage,
            'marketCapCrore': ws.valuation.marketCapCrore,
            'peRatio': ws.valuation.peRatio,
            'pbRatio': ws.valuation.pbRatio,
            'evToEbitda': ws.valuation.evToEbitda,
          },
        ),
      );
    }
    setState(() {
      _result = const PeerComparisonService().compare(inputs);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final asyncInstruments = ref.watch(peerInstrumentsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Peer Comparison')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            NeomorphicSurface(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select 2–6 Stored Equities',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  asyncInstruments.when(
                    loading: () => const CircularProgressIndicator(
                      color: AppColors.accent,
                    ),
                    error: (e, _) => Text(
                      DataErrorDiagnostic.fromError(
                        e,
                        source: 'local_database',
                        operation: 'peer comparison',
                      ).userMessage,
                      style: const TextStyle(color: AppColors.negative),
                    ),
                    data: (items) {
                      if (items.isEmpty) {
                        return const Text(
                          'No equities stored yet. Sync data from Settings first.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        );
                      }
                      return Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final item in items.take(30))
                            FilterChip(
                              label: Text(
                                item.$1,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              selected: _selected.contains(item.$1),
                              onSelected: (sel) {
                                setState(() {
                                  if (sel && _selected.length < 6) {
                                    _selected.add(item.$1);
                                  } else {
                                    _selected.remove(item.$1);
                                  }
                                });
                              },
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: (_selected.length >= 2 && !_loading)
                        ? _runComparison
                        : null,
                    child: Text(
                      _loading
                          ? 'Comparing...'
                          : 'Compare (${_selected.length})',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_result != null) ...[
              if (!_result!.isValid)
                StateMessageCard(
                  icon: Icons.warning_amber_rounded,
                  title: 'Validation Error',
                  message: _result!.validationError ?? 'Invalid selection.',
                  accentColor: AppColors.negative,
                )
              else ...[
                for (final w in _result!.compatibilityWarnings) ...[
                  NeomorphicSurface(
                    style: NeomorphicStyle.recessed,
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      'Note: $w',
                      style: const TextStyle(
                        color: AppColors.negative,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                NeomorphicSurface(
                  padding: const EdgeInsets.all(12),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 16,
                      columns: [
                        const DataColumn(label: Text('Metric')),
                        for (final c in _result!.companies)
                          DataColumn(label: Text(c.symbol)),
                      ],
                      rows: [
                        for (final row in _result!.comparisons)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  row.label,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              for (final c in _result!.companies)
                                DataCell(
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (row.leaderSymbol == c.symbol) ...[
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 12,
                                            color: AppColors.positive,
                                          ),
                                          const SizedBox(width: 2),
                                        ],
                                        Text(
                                          FinanceFormat.number(
                                                row.valuesBySymbol[c.symbol],
                                              ) ??
                                              '—',
                                          style: TextStyle(
                                            color: row.leaderSymbol == c.symbol
                                                ? AppColors.positive
                                                : AppColors.textPrimary,
                                            fontWeight:
                                                row.leaderSymbol == c.symbol
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                            fontSize: 11.5,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
