import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/intelligence_repository.dart';
import '../../../domain/analytics/models/analytics_result.dart';
import '../../../shared/components/financial_charts.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';
import '../providers/sectors_providers.dart';
import '../widgets/sector_rotation_chart.dart';

enum _ConstituentSort { return1d, return1m, rs3m, volumeRatio }

class SectorDetailScreen extends ConsumerStatefulWidget {
  const SectorDetailScreen({super.key, required this.sectorId});
  final int sectorId;

  @override
  ConsumerState<SectorDetailScreen> createState() => _SectorDetailScreenState();
}

class _SectorDetailScreenState extends ConsumerState<SectorDetailScreen> {
  _ConstituentSort _sort = _ConstituentSort.return1m;
  ChartTimeRange _range = ChartTimeRange.m3;

  List<SectorConstituentItem> _sortConstituents(
    List<SectorConstituentItem> list,
  ) {
    final copy = List<SectorConstituentItem>.from(list);
    copy.sort((a, b) {
      double val(SectorConstituentItem item) => switch (_sort) {
        _ConstituentSort.return1d =>
          item.return1dPct ?? double.negativeInfinity,
        _ConstituentSort.return1m =>
          item.return1mPct ?? double.negativeInfinity,
        _ConstituentSort.rs3m => item.rs3mVsNifty ?? double.negativeInfinity,
        _ConstituentSort.volumeRatio =>
          item.volumeRatio20d ?? double.negativeInfinity,
      };
      return val(b).compareTo(val(a));
    });
    return copy;
  }

  List<PriceObservation> _sliceSeries(List<PriceObservation> obs) {
    if (_range == ChartTimeRange.all || obs.length <= _range.sessions) {
      return obs;
    }
    return obs.sublist(obs.length - _range.sessions);
  }

  @override
  Widget build(BuildContext context) {
    final asyncDetail = ref.watch(sectorDetailProvider(widget.sectorId));

    return Scaffold(
      appBar: AppBar(title: const Text('Sector Detail')),
      body: SafeArea(
        child: asyncDetail.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(20),
            child: StateMessageCard(
              icon: Icons.error_outline_rounded,
              title: 'Failed to Load Sector Detail',
              message: DataErrorDiagnostic.fromError(
                error,
                source: 'local_database',
                operation: 'sector detail',
              ).userMessage,
              accentColor: AppColors.negative,
              actionLabel: 'Retry',
              onAction: () =>
                  ref.invalidate(sectorDetailProvider(widget.sectorId)),
            ),
          ),
          data: (detail) {
            if (detail == null) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: StateMessageCard(
                  icon: Icons.info_outline_rounded,
                  title: 'Sector Data Unavailable',
                  message:
                      'No stored EOD observations were found for this sector.',
                ),
              );
            }

            final p = detail.summary.performance;
            final rot = detail.summary.rotation;
            final sorted = _sortConstituents(detail.constituents);
            final chartObs = _sliceSeries(
              detail.priceSeries.isNotEmpty
                  ? detail.priceSeries
                  : detail.benchmarkSeries,
            );
            final isBenchmarkFallback = detail.priceSeries.isEmpty;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                NeomorphicSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.sectorName,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          StatusPill(
                            label: rot.state.label,
                            color: SectorRotationChart.colorForState(rot.state),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      StatusPill(
                        label: p.methodology.label,
                        color: AppColors.accent,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'As of: ${p.asOfDate} · Coverage: '
                        '${p.coverage.validObservations}/${p.coverage.totalConstituents} '
                        '(${p.coverage.coveragePct.toStringAsFixed(0)}%)',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const Divider(height: 20),
                      Wrap(
                        spacing: 16,
                        runSpacing: 10,
                        children: [
                          for (final period in AnalyticsPeriod.values)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  period.label,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                                MetricValueText(
                                  value: p.returns[period]?.value,
                                  fontSize: 13,
                                ),
                              ],
                            ),
                        ],
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Adv/Dec: ${p.advancers}/${p.decliners}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '>SMA50: ${FinanceFormat.percent(p.pctAboveSma50, decimals: 0)?.replaceFirst('+', '') ?? '—'}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '>SMA200: ${FinanceFormat.percent(p.pctAboveSma200, decimals: 0)?.replaceFirst('+', '') ?? '—'}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                NeomorphicSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isBenchmarkFallback
                                  ? 'NIFTY 50 BENCHMARK HISTORY'
                                  : 'SECTOR INDEX HISTORY',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                          for (final r in ChartTimeRange.values)
                            InkWell(
                              onTap: () => setState(() => _range = r),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                child: Text(
                                  r.label,
                                  style: TextStyle(
                                    color: _range == r
                                        ? AppColors.accent
                                        : AppColors.textMuted,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      EodLineChart(
                        observations: chartObs,
                        primaryLabel: isBenchmarkFallback
                            ? 'Nifty 50'
                            : p.sectorName,
                      ),
                      if (chartObs.isNotEmpty &&
                          chartObs.any((o) => o.volume > 0)) ...[
                        const SizedBox(height: 10),
                        VolumeBarChart(observations: chartObs, height: 70),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'CONSTITUENT LEADERSHIP',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    DropdownButton<_ConstituentSort>(
                      value: _sort,
                      dropdownColor: AppColors.elevatedSurface,
                      underline: const SizedBox.shrink(),
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: _ConstituentSort.return1d,
                          child: Text('Sort: 1D'),
                        ),
                        DropdownMenuItem(
                          value: _ConstituentSort.return1m,
                          child: Text('Sort: 1M'),
                        ),
                        DropdownMenuItem(
                          value: _ConstituentSort.rs3m,
                          child: Text('Sort: RS 3M'),
                        ),
                        DropdownMenuItem(
                          value: _ConstituentSort.volumeRatio,
                          child: Text('Sort: Vol Ratio'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _sort = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (sorted.isEmpty)
                  const StateMessageCard(
                    icon: Icons.people_outline_rounded,
                    title: 'No Constituents Classified',
                    message:
                        'No active constituent mappings exist for this sector.',
                  )
                else
                  for (final c in sorted) ...[
                    NeomorphicSurface(
                      padding: const EdgeInsets.all(12),
                      onTap: () => context.push('/company/${c.symbol}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${c.symbol} · ${c.companyName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                FinanceFormat.number(c.latestClose) ?? '—',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _InlineStat(
                                label: '1D',
                                child: MetricValueText(
                                  value: c.return1dPct,
                                  fontSize: 11.5,
                                ),
                              ),
                              _InlineStat(
                                label: '1M',
                                child: MetricValueText(
                                  value: c.return1mPct,
                                  fontSize: 11.5,
                                ),
                              ),
                              _InlineStat(
                                label: 'RS 3M',
                                child: MetricValueText(
                                  value: c.rs3mVsNifty,
                                  fontSize: 11.5,
                                ),
                              ),
                              _InlineStat(
                                label: 'Vol R',
                                child: Text(
                                  FinanceFormat.ratio(c.volumeRatio20d) ?? '—',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              _InlineStat(
                                label: 'Deliv',
                                child: Text(
                                  FinanceFormat.percent(
                                        c.deliveryPct,
                                        decimals: 1,
                                      )?.replaceFirst('+', '') ??
                                      '—',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (c.hasCorporateActionFlag) ...[
                            const SizedBox(height: 4),
                            const Text(
                              '⚠ Corporate action in lookback window (unadjusted)',
                              style: TextStyle(
                                color: AppColors.accent,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 10),
                Text(
                  'Source: ${detail.sourceLabel}\n'
                  'All returns are unadjusted EOD observations.',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5),
        ),
        child,
      ],
    );
  }
}
