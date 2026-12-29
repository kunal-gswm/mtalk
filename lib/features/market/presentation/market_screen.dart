import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/intelligence_repository.dart';
import '../../../domain/analytics/models/market_breadth.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';
import '../providers/market_providers.dart';

class MarketScreen extends ConsumerWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(marketOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('MoneyTalks'),
            Text(
              'Indian Market Intelligence · EOD',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Data & Sync Settings',
            icon: const Icon(
              Icons.settings_outlined,
              color: AppColors.textSecondary,
            ),
            onPressed: () => context.push('/settings'),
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
        child: asyncData.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
          error: (error, _) {
            final diag = DataErrorDiagnostic.fromError(
              error,
              source: 'local_database',
              operation: 'market overview',
            );
            return Padding(
              padding: const EdgeInsets.all(20),
              child: StateMessageCard(
                icon: Icons.error_outline_rounded,
                title: 'Failed to Load Market Overview',
                message: diag.userMessage,
                accentColor: AppColors.negative,
                actionLabel: diag.retryable ? 'Retry' : null,
                onAction: diag.retryable
                    ? () => ref.invalidate(marketOverviewProvider)
                    : null,
              ),
            );
          },
          data: (data) => RefreshIndicator(
            color: AppColors.accent,
            backgroundColor: AppColors.elevatedSurface,
            onRefresh: () async => ref.invalidate(marketOverviewProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                _DataFreshnessHeader(data: data),
                const SizedBox(height: 16),
                if (!data.hasAnyData) ...[
                  StateMessageCard(
                    icon: Icons.cloud_download_outlined,
                    title: 'No Synced EOD Data Yet',
                    message:
                        'Run a manual sync from Settings to import NSE Bhavcopy '
                        'and Nifty 500 constituents. Offline cached data will '
                        'appear here once synced.',
                    actionLabel: 'Open Data & Sync',
                    onAction: () => context.push('/settings'),
                  ),
                ] else ...[
                  if (data.regime != null) ...[
                    _MarketRegimeCard(regime: data.regime!),
                    const SizedBox(height: 16),
                  ],
                  _MajorIndicesSection(indices: data.indices),
                  const SizedBox(height: 16),
                  if (data.breadth != null) ...[
                    _MarketBreadthCard(breadth: data.breadth!),
                    const SizedBox(height: 16),
                  ],
                  if (data.participation != null)
                    _MarketParticipationCard(
                      participation: data.participation!,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DataFreshnessHeader extends StatelessWidget {
  const _DataFreshnessHeader({required this.data});
  final MarketOverviewData data;

  @override
  Widget build(BuildContext context) {
    final badgeLabel = !data.hasAnyData
        ? 'NO DATA'
        : data.isStale
        ? 'STALE EOD'
        : 'EOD READY';
    final badgeColor = !data.hasAnyData
        ? AppColors.textMuted
        : data.isStale
        ? AppColors.negative
        : AppColors.positive;

    final syncText = data.lastSuccessfulSyncAt != null
        ? data.lastSuccessfulSyncAt!
              .toLocal()
              .toIso8601String()
              .replaceFirst('T', ' ')
              .split('.')
              .first
        : 'Never';

    return NeomorphicSurface(
      style: NeomorphicStyle.recessed,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'As of: ${data.latestTradeDate ?? '—'}',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Last sync: $syncText',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          StatusPill(
            label: badgeLabel,
            color: badgeColor,
            icon: Icons.schedule_rounded,
          ),
        ],
      ),
    );
  }
}

class _MarketRegimeCard extends StatelessWidget {
  const _MarketRegimeCard({required this.regime});
  final MarketRegimeSnapshot regime;

  @override
  Widget build(BuildContext context) {
    final color = switch (regime.state) {
      MarketRegimeState.broadBullish => AppColors.positive,
      MarketRegimeState.broadBearish => AppColors.negative,
      MarketRegimeState.narrowBullish ||
      MarketRegimeState.narrowBearish ||
      MarketRegimeState.mixed => AppColors.accent,
      MarketRegimeState.insufficientData => AppColors.textMuted,
    };

    return NeomorphicSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'MARKET REGIME',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              StatusPill(label: regime.state.label.toUpperCase(), color: color),
              const SizedBox(width: 4),
              const MetricInfoButton(
                title: 'Market Regime Classification',
                explanation:
                    'Descriptive rule-based classification combining Nifty 50 / '
                    'Nifty 500 trend vs SMA 50, market breadth (% above SMA 50 '
                    'and SMA 200), sector participation, and net 52-week highs. '
                    'It describes current conditions and is not predictive.',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            regime.rationale,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _MajorIndicesSection extends StatelessWidget {
  const _MajorIndicesSection({required this.indices});
  final List<IndexSummaryItem> indices;

  @override
  Widget build(BuildContext context) {
    return NeomorphicSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MAJOR INDICES',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 12),
          if (indices.isEmpty)
            const Text(
              'No benchmark index price history stored yet. '
              'Only equities present in synced EOD files are shown below.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                height: 1.4,
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: indices.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.75,
              ),
              itemBuilder: (context, index) {
                final item = indices[index];
                return Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.borderSubtle.withValues(alpha: 0.45),
                      width: 0.75,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.symbol,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        FinanceFormat.number(item.latestClose) ?? '—',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      Row(
                        children: [
                          MetricValueText(
                            value: item.return1dPct,
                            fontSize: 11,
                          ),
                          const Spacer(),
                          const Text(
                            '1M ',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 10,
                            ),
                          ),
                          MetricValueText(
                            value: item.return1mPct,
                            fontSize: 10.5,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _MarketBreadthCard extends StatelessWidget {
  const _MarketBreadthCard({required this.breadth});
  final MarketBreadthSnapshot breadth;

  @override
  Widget build(BuildContext context) {
    final total1d = breadth.advancers + breadth.decliners + breadth.unchanged;
    final advFrac = total1d > 0 ? breadth.advancers / total1d : 0.0;
    final decFrac = total1d > 0 ? breadth.decliners / total1d : 0.0;

    return NeomorphicSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'MARKET BREADTH',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              Text(
                'Coverage: ${breadth.coverage.validObservations}/'
                '${breadth.coverage.totalConstituents} '
                '(${breadth.coverage.coveragePct.toStringAsFixed(0)}%)',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(width: 4),
              const MetricInfoButton(
                title: 'Market Breadth',
                explanation:
                    'Counts advancing, declining, and unchanged equities for '
                    'the latest EOD session, plus % trading above SMA 20/50/200 '
                    'and 52-week highs/lows. Missing history is excluded and '
                    'reported transparently in the coverage ratio.',
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Advance / Decline visual bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  if (advFrac > 0)
                    Expanded(
                      flex: (advFrac * 1000).round().clamp(1, 1000),
                      child: const ColoredBox(color: AppColors.positive),
                    ),
                  if (total1d > 0 && breadth.unchanged > 0)
                    Expanded(
                      flex: ((breadth.unchanged / total1d) * 1000)
                          .round()
                          .clamp(1, 1000),
                      child: const ColoredBox(color: AppColors.textMuted),
                    ),
                  if (decFrac > 0)
                    Expanded(
                      flex: (decFrac * 1000).round().clamp(1, 1000),
                      child: const ColoredBox(color: AppColors.negative),
                    ),
                  if (total1d == 0)
                    const Expanded(
                      child: ColoredBox(color: AppColors.secondarySurface),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _BreadthStat(
                label: 'Advances',
                value: '${breadth.advancers}',
                color: AppColors.positive,
              ),
              _BreadthStat(
                label: 'Declines',
                value: '${breadth.decliners}',
                color: AppColors.negative,
              ),
              _BreadthStat(
                label: 'Unchanged',
                value: '${breadth.unchanged}',
                color: AppColors.textSecondary,
              ),
              _BreadthStat(
                label: 'A/D Ratio',
                value: FinanceFormat.ratio(breadth.advanceDeclineRatio) ?? '—',
                color: AppColors.textPrimary,
              ),
            ],
          ),
          const Divider(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _BreadthStat(
                label: '> SMA 20',
                value:
                    FinanceFormat.percent(
                      breadth.pctAboveSma20,
                      decimals: 1,
                    )?.replaceFirst('+', '') ??
                    '—',
              ),
              _BreadthStat(
                label: '> SMA 50',
                value:
                    FinanceFormat.percent(
                      breadth.pctAboveSma50,
                      decimals: 1,
                    )?.replaceFirst('+', '') ??
                    '—',
              ),
              _BreadthStat(
                label: '> SMA 200',
                value:
                    FinanceFormat.percent(
                      breadth.pctAboveSma200,
                      decimals: 1,
                    )?.replaceFirst('+', '') ??
                    '—',
              ),
              _BreadthStat(
                label: '52W H/L',
                value: '${breadth.new52wHighs}/${breadth.new52wLows}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BreadthStat extends StatelessWidget {
  const _BreadthStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color ?? AppColors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _MarketParticipationCard extends StatelessWidget {
  const _MarketParticipationCard({required this.participation});
  final MarketParticipationSummary participation;

  @override
  Widget build(BuildContext context) {
    return NeomorphicSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SECTOR PARTICIPATION',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _BreadthStat(
                label: 'Outperforming',
                value: '${participation.outperformingSectors}',
                color: AppColors.positive,
              ),
              _BreadthStat(
                label: 'Underperforming',
                value: '${participation.underperformingSectors}',
                color: AppColors.negative,
              ),
              _BreadthStat(
                label: 'Tracked',
                value: '${participation.totalSectorsWithData}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (participation.strongestSectorName != null)
            Text(
              'Strongest: ${participation.strongestSectorName} '
              '(${FinanceFormat.percent(participation.strongestSectorReturnPct) ?? '—'})',
              style: const TextStyle(color: AppColors.positive, fontSize: 12),
            ),
          if (participation.weakestSectorName != null) ...[
            const SizedBox(height: 4),
            Text(
              'Weakest: ${participation.weakestSectorName} '
              '(${FinanceFormat.percent(participation.weakestSectorReturnPct) ?? '—'})',
              style: const TextStyle(color: AppColors.negative, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
