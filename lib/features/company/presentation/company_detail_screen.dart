import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/company_intelligence_repository.dart';
import '../../../domain/services/company_intelligence/company_intelligence_models.dart';
import '../../../domain/services/company_intelligence/historical_valuation_service.dart';
import '../../../shared/components/financial_charts.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';
import '../providers/company_providers.dart';

/// Full 9-section Company Research Workspace powered by normalized XBRL
/// financials, EOD market prices, events, RSS news, and local research notes.
class CompanyDetailScreen extends ConsumerWidget {
  const CompanyDetailScreen({super.key, required this.symbol});
  final String symbol;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(companyWorkspaceProvider(symbol));

    return Scaffold(
      appBar: AppBar(title: Text(symbol)),
      body: SafeArea(
        child: asyncData.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(20),
            child: StateMessageCard(
              icon: Icons.error_outline_rounded,
              title: 'Failed to Load Company',
              message: DataErrorDiagnostic.fromError(
                error,
                source: 'local_database',
                operation: 'company workspace',
              ).userMessage,
              accentColor: AppColors.negative,
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(companyWorkspaceProvider(symbol)),
            ),
          ),
          data: (data) {
            if (data == null) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: StateMessageCard(
                  icon: Icons.business_outlined,
                  title: '$symbol Not Found',
                  message:
                      'No stored instrument record exists yet for $symbol. '
                      'Sync NSE Bhavcopy or filings from Settings first.',
                ),
              );
            }

            final p = data.profile;
            final dqColor = switch (data.dataQuality.status) {
              CompanyDataQualityStatus.complete => AppColors.positive,
              CompanyDataQualityStatus.partial => AppColors.accent,
              CompanyDataQualityStatus.stale => AppColors.negative,
              CompanyDataQualityStatus.unavailable => AppColors.textMuted,
            };

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                // 1. Overview
                NeomorphicSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.name,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          StatusPill(
                            label: data.dataQuality.status.label,
                            color: dqColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.exchange}:${p.symbol}'
                        '${p.isin != null ? ' · ${p.isin}' : ''}'
                        '${p.sectorName != null ? ' · ${p.sectorName}' : ''}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            FinanceFormat.number(p.latestClose) ?? '—',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 10),
                          MetricValueText(
                            value: p.dailyChangePct,
                            fontSize: 13.5,
                          ),
                          const Spacer(),
                          Text(
                            'As of ${p.asOfDate ?? '—'}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      EodLineChart(
                        observations: data.priceSeries,
                        primaryLabel: p.symbol,
                        height: 165,
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _Kv(
                            '52W H/L',
                            '${FinanceFormat.number(p.high52w, decimals: 0) ?? '—'}/${FinanceFormat.number(p.low52w, decimals: 0) ?? '—'}',
                          ),
                          _Kv('SMA 20', FinanceFormat.number(p.dma20) ?? '—'),
                          _Kv('SMA 50', FinanceFormat.number(p.dma50) ?? '—'),
                          _Kv('SMA 200', FinanceFormat.number(p.dma200) ?? '—'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Financials & 3. Profitability
                _SectionCard(
                  title: 'FINANCIALS & PROFITABILITY',
                  child: data.latestPeriod == null
                      ? const Text(
                          'No normalized XBRL financial statements imported yet.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${data.latestPeriod!.scope.dbValue} · '
                              '${data.latestPeriod!.periodType} ending '
                              '${data.latestPeriod!.periodEnd} '
                              '(${data.latestPeriod!.unit})',
                              style: const TextStyle(
                                color: AppColors.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 16,
                              runSpacing: 10,
                              children: [
                                _Kv(
                                  'Revenue',
                                  FinanceFormat.number(
                                        data.latestPeriod!.lineItems['REVENUE'],
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'PAT',
                                  FinanceFormat.number(
                                        data.latestPeriod!.lineItems['PAT'],
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'Basic EPS',
                                  FinanceFormat.number(
                                        data
                                            .latestPeriod!
                                            .lineItems['BASIC_EPS'],
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'Rev Gr',
                                  FinanceFormat.percent(
                                        data.revenueGrowthPct,
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'PAT Gr',
                                  FinanceFormat.percent(data.patGrowthPct) ??
                                      '—',
                                ),
                                _Kv(
                                  'Net Margin',
                                  FinanceFormat.percent(
                                        data.profitability?.netProfitMarginPct,
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'EBITDA Mgn',
                                  FinanceFormat.percent(
                                        data.profitability?.ebitdaMarginPct,
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'ROE',
                                  FinanceFormat.percent(
                                        data.profitability?.roePct,
                                      ) ??
                                      '—',
                                ),
                                _Kv(
                                  'ROCE',
                                  FinanceFormat.percent(
                                        data.profitability?.rocePct,
                                      ) ??
                                      '—',
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 14),

                // 4. Balance Sheet & 5. Cash Flow
                _SectionCard(
                  title: 'BALANCE SHEET & CASH FLOW',
                  child: data.latestPeriod == null
                      ? const Text(
                          'Unavailable until XBRL filings are imported.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        )
                      : Wrap(
                          spacing: 16,
                          runSpacing: 10,
                          children: [
                            _Kv(
                              'Assets',
                              FinanceFormat.number(
                                    data.balanceSheet?.totalAssets,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'Equity',
                              FinanceFormat.number(
                                    data.balanceSheet?.totalEquity,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'Borrowings',
                              FinanceFormat.number(
                                    data.balanceSheet?.borrowings,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'D/E',
                              FinanceFormat.ratio(
                                    data.balanceSheet?.debtToEquity,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'Net Debt',
                              FinanceFormat.number(
                                    data.balanceSheet?.netDebt,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'OCF',
                              FinanceFormat.number(
                                    data.cashFlow?.operatingCashFlow,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'FCF',
                              FinanceFormat.number(
                                    data.cashFlow?.freeCashFlow,
                                  ) ??
                                  '—',
                            ),
                            _Kv(
                              'OCF/PAT',
                              FinanceFormat.ratio(
                                    data.cashFlow?.ocfToPatRatio,
                                  ) ??
                                  '—',
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 14),

                // 6. Valuation
                _SectionCard(
                  title: 'VALUATION',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 10,
                        children: [
                          _Kv(
                            'P/E',
                            FinanceFormat.ratio(data.valuation.peRatio) ?? '—',
                          ),
                          _Kv(
                            'P/B',
                            FinanceFormat.ratio(data.valuation.pbRatio) ?? '—',
                          ),
                          _Kv(
                            'P/S',
                            FinanceFormat.ratio(data.valuation.priceToSales) ??
                                '—',
                          ),
                          _Kv(
                            'EV/EBITDA',
                            FinanceFormat.ratio(data.valuation.evToEbitda) ??
                                '—',
                          ),
                          _Kv(
                            'Earn Yld',
                            FinanceFormat.percent(
                                  data.valuation.earningsYieldPct,
                                ) ??
                                '—',
                          ),
                        ],
                      ),
                      if (data.valuation.note != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          data.valuation.note!,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _HistoricalValuationCard(data: data),
                const SizedBox(height: 14),

                // 7. Peers
                _SectionCard(
                  title: 'PEERS (${data.peers.length})',
                  child: data.peers.isEmpty
                      ? const Text(
                          'No classified peers in the same sector yet.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        )
                      : Column(
                          children: [
                            for (final peer in data.peers)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${peer.symbol} · ${peer.companyName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      FinanceFormat.number(peer.latestClose) ??
                                          '—',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 14),

                // 8. Events & News
                _SectionCard(
                  title: 'EVENTS & NEWS',
                  child: (data.events.isEmpty && data.news.isEmpty)
                      ? const Text(
                          'No company-linked announcements or news yet.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final e in data.events)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  '[OFFICIAL · ${e.eventDate}] ${e.headline}',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            for (final n in data.news)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  '[NEWS · ${n.publisher}] ${n.title}',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 14),

                // 9. Deterministic Research Summary
                _SectionCard(
                  title: 'RESEARCH SUMMARY (RULE-BASED)',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final o in data.summary.strengths)
                        _ObsLine(
                          label: 'Strength',
                          text: o.text,
                          color: AppColors.positive,
                        ),
                      for (final o in data.summary.risks)
                        _ObsLine(
                          label: 'Risk',
                          text: o.text,
                          color: AppColors.negative,
                        ),
                      for (final o in data.summary.dataLimitations)
                        _ObsLine(
                          label: 'Data Gap',
                          text: o.text,
                          color: AppColors.textMuted,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Local Research Notes CRUD
                _NotesSection(
                  symbol: symbol,
                  instrumentId: p.instrumentId,
                  data: data,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NeomorphicSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ObsLine extends StatelessWidget {
  const _ObsLine({
    required this.label,
    required this.text,
    required this.color,
  });
  final String label;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        '$label: $text',
        style: TextStyle(color: color, fontSize: 12, height: 1.35),
      ),
    );
  }
}

class _NotesSection extends ConsumerWidget {
  const _NotesSection({
    required this.symbol,
    required this.instrumentId,
    required this.data,
  });

  final String symbol;
  final int instrumentId;
  final CompanyWorkspaceData data;

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.elevatedSurface,
        title: const Text(
          'Add Research Note',
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Save',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
    if (saved == true &&
        titleCtrl.text.trim().isNotEmpty &&
        bodyCtrl.text.trim().isNotEmpty) {
      await ref
          .read(companyIntelligenceRepositoryProvider)
          .createNote(
            instrumentId: instrumentId,
            title: titleCtrl.text,
            body: bodyCtrl.text,
          );
      ref.invalidate(companyWorkspaceProvider(symbol));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NeomorphicSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'RESEARCH NOTES (LOCAL)',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showAddDialog(context, ref),
                icon: const Icon(Icons.add, size: 16, color: AppColors.accent),
                label: const Text(
                  'Add',
                  style: TextStyle(color: AppColors.accent, fontSize: 12),
                ),
              ),
            ],
          ),
          if (data.notes.isEmpty)
            const Text(
              'No research notes saved for this company yet.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            )
          else
            for (final n in data.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            n.title,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            n.body,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () async {
                        await ref
                            .read(companyIntelligenceRepositoryProvider)
                            .deleteNote(n.id);
                        ref.invalidate(companyWorkspaceProvider(symbol));
                      },
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _HistoricalValuationCard extends StatelessWidget {
  const _HistoricalValuationCard({required this.data});
  final CompanyWorkspaceData data;

  @override
  Widget build(BuildContext context) {
    final prices = data.priceSeries
        .map(
          (p) => HistoricalPricePoint(tradeDate: p.tradeDate, close: p.close),
        )
        .toList();
    // Use non-quarterly periods with verified filing dates only.
    // Never substitute periodEnd for effectiveAvailableDate (prevents look-ahead bias).
    final eligibleFinancials = data.periods
        .where((p) => !p.periodType.startsWith('Q'))
        .map(
          (p) => PointInTimeFinancialPoint(
            periodEnd: p.periodEnd,
            effectiveAvailableDate: p.filingDate,
            scope: p.scope,
            eps: p.lineItems['BASIC_EPS'],
          ),
        )
        .toList();

    final result = const HistoricalValuationService().compute(
      prices: prices,
      financials: eligibleFinancials,
      preferredScope: data.latestPeriod?.scope,
    );

    final latestObs = result.series.isNotEmpty ? result.series.last : null;
    final pe = result.peStats;

    return _SectionCard(
      title: 'HISTORICAL VALUATION (POINT-IN-TIME)',
      child: pe.observationCount == 0
          ? Text(
              result.note ??
                  'Unavailable: requires EOD price history and non-quarterly EPS filings.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _Kv('P/E Current', FinanceFormat.ratio(pe.current) ?? '—'),
                    _Kv('Min', FinanceFormat.ratio(pe.min) ?? '—'),
                    _Kv('Median', FinanceFormat.ratio(pe.median) ?? '—'),
                    _Kv('Max', FinanceFormat.ratio(pe.max) ?? '—'),
                    _Kv(
                      'Percentile',
                      pe.currentPercentile != null
                          ? '${pe.currentPercentile!.toStringAsFixed(1)}%'
                          : '—',
                    ),
                    _Kv('Obs', '${pe.observationCount}'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'As of ${latestObs?.tradeDate ?? "—"} · '
                  'Financial period ending ${latestObs?.sourcePeriodEnd ?? "—"} · '
                  'P/B and P/S require historical per-share book value / revenue inputs.',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Methodology: strictly enforces effectiveAvailableDate <= tradeDate (no future filing leakage).',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 10),
                ),
              ],
            ),
    );
  }
}
