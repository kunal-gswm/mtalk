import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/data_error_diagnostic.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/intelligence_repository.dart';
import '../../../domain/analytics/models/analytics_result.dart';
import '../../../shared/components/financial_ui_components.dart';
import '../../../shared/components/neomorphic_surface.dart';
import '../providers/sectors_providers.dart';
import '../widgets/sector_rotation_chart.dart';

enum SectorSortField {
  return1d('1D'),
  return1m('1M'),
  return3m('3M'),
  relativeStrength('RS 3M'),
  rotation('Rotation');

  const SectorSortField(this.label);
  final String label;
}

class SectorsScreen extends ConsumerStatefulWidget {
  const SectorsScreen({super.key});

  @override
  ConsumerState<SectorsScreen> createState() => _SectorsScreenState();
}

class _SectorsScreenState extends ConsumerState<SectorsScreen> {
  SectorSortField _sortField = SectorSortField.return1m;
  AnalyticsPeriod _displayPeriod = AnalyticsPeriod.m1;

  List<SectorSummaryItem> _sorted(List<SectorSummaryItem> items) {
    final copy = List<SectorSummaryItem>.from(items);
    copy.sort((a, b) {
      double valueOf(SectorSummaryItem s) => switch (_sortField) {
        SectorSortField.return1d =>
          s.performance.returns[AnalyticsPeriod.d1]?.value ??
              double.negativeInfinity,
        SectorSortField.return1m =>
          s.performance.returns[AnalyticsPeriod.m1]?.value ??
              double.negativeInfinity,
        SectorSortField.return3m =>
          s.performance.returns[AnalyticsPeriod.m3]?.value ??
              double.negativeInfinity,
        SectorSortField.relativeStrength =>
          s.performance.relativeStrengthVsNifty50[AnalyticsPeriod.m3]?.value ??
              double.negativeInfinity,
        SectorSortField.rotation => -s.rotation.state.index.toDouble(),
      };
      return valueOf(b).compareTo(valueOf(a));
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final asyncSectors = ref.watch(sectorSummariesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sectors'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            color: AppColors.borderSubtle.withValues(alpha: 0.5),
            height: 1,
          ),
        ),
      ),
      body: SafeArea(
        child: asyncSectors.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(20),
            child: StateMessageCard(
              icon: Icons.error_outline_rounded,
              title: 'Failed to Load Sectors',
              message: DataErrorDiagnostic.fromError(
                error,
                source: 'local_database',
                operation: 'sector intelligence',
              ).userMessage,
              accentColor: AppColors.negative,
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(sectorSummariesProvider),
            ),
          ),
          data: (rawItems) {
            if (rawItems.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: StateMessageCard(
                  icon: Icons.grid_view_outlined,
                  title: 'No Sector Data Available',
                  message:
                      'Sync NSE Bhavcopy and sector index constituents from '
                      'Settings to populate sector performance and rotation.',
                  actionLabel: 'Open Data & Sync',
                  onAction: () => context.push('/settings'),
                ),
              );
            }

            final items = _sorted(rawItems);

            return RefreshIndicator(
              color: AppColors.accent,
              backgroundColor: AppColors.elevatedSurface,
              onRefresh: () async => ref.invalidate(sectorSummariesProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  NeomorphicSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              child: Text(
                                'SECTOR ROTATION (RRG-INSPIRED)',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ),
                            MetricInfoButton(
                              title: 'Sector Rotation (`rrg_spread_v1`)',
                              explanation:
                                  'Classifies sectors relative to Nifty 50 '
                                  'into Leading, Weakening, Lagging, and '
                                  'Improving using 63-session RS spread and '
                                  '21-session RS momentum. Descriptive only; '
                                  'does not predict future returns.',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SectorRotationChart(
                          rotations: items.map((e) => e.rotation).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'SECTOR LEADERBOARD',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      DropdownButton<SectorSortField>(
                        value: _sortField,
                        dropdownColor: AppColors.elevatedSurface,
                        underline: const SizedBox.shrink(),
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        items: SectorSortField.values
                            .map(
                              (f) => DropdownMenuItem(
                                value: f,
                                child: Text('Sort: ${f.label}'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _sortField = v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final p in AnalyticsPeriod.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(p.label),
                              selected: _displayPeriod == p,
                              selectedColor: AppColors.accent,
                              backgroundColor: AppColors.secondarySurface,
                              labelStyle: TextStyle(
                                color: _displayPeriod == p
                                    ? const Color(0xFF1B1B22)
                                    : AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  setState(() => _displayPeriod = p),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final item in items) ...[
                    _SectorCard(
                      item: item,
                      displayPeriod: _displayPeriod,
                      onTap: () =>
                          context.push('/sectors/${item.performance.sectorId}'),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SectorCard extends StatelessWidget {
  const _SectorCard({
    required this.item,
    required this.displayPeriod,
    required this.onTap,
  });

  final SectorSummaryItem item;
  final AnalyticsPeriod displayPeriod;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = item.performance;
    final ret = p.returns[displayPeriod]?.value;
    final rs3m = p.relativeStrengthVsNifty50[AnalyticsPeriod.m3]?.value;
    final rotColor = SectorRotationChart.colorForState(item.rotation.state);

    return NeomorphicSurface(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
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
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              StatusPill(label: item.rotation.state.label, color: rotColor),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _MiniMetric(
                label: displayPeriod.label,
                child: MetricValueText(value: ret, fontSize: 13),
              ),
              _MiniMetric(
                label: '1D',
                child: MetricValueText(
                  value: p.returns[AnalyticsPeriod.d1]?.value,
                  fontSize: 12,
                ),
              ),
              _MiniMetric(
                label: 'RS 3M',
                child: MetricValueText(value: rs3m, fontSize: 12),
              ),
              _MiniMetric(
                label: 'Coverage',
                child: Text(
                  '${p.coverage.coveragePct.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.child});
  final String label;
  final Widget child;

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
        child,
      ],
    );
  }
}
