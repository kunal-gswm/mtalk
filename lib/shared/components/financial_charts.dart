import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/analytics/models/analytics_result.dart';
import 'financial_ui_components.dart';

enum ChartTimeRange {
  m1('1M', 21),
  m3('3M', 63),
  m6('6M', 126),
  y1('1Y', 252),
  all('ALL', 0);

  const ChartTimeRange(this.label, this.sessions);
  final String label;
  final int sessions;
}

/// Reusable `fl_chart` line chart strictly driven by stored EOD observations.
class EodLineChart extends StatelessWidget {
  const EodLineChart({
    super.key,
    required this.observations,
    this.comparisonObservations,
    this.height = 190,
    this.primaryLabel = 'Close',
    this.comparisonLabel = 'Benchmark',
  });

  final List<PriceObservation> observations;
  final List<PriceObservation>? comparisonObservations;
  final double height;
  final String primaryLabel;
  final String comparisonLabel;

  @override
  Widget build(BuildContext context) {
    if (observations.length < 2) {
      return const StateMessageCard(
        icon: Icons.show_chart_rounded,
        title: 'Insufficient Chart History',
        message: 'At least 2 valid EOD sessions are required to draw a chart.',
      );
    }

    final isPositive = observations.last.close >= observations.first.close;
    final lineColor = isPositive ? AppColors.positive : AppColors.negative;

    final spots = <FlSpot>[
      for (var i = 0; i < observations.length; i++)
        FlSpot(i.toDouble(), observations[i].close),
    ];

    final bars = <LineChartBarData>[
      LineChartBarData(
        spots: spots,
        isCurved: false,
        color: lineColor,
        barWidth: 2,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
          show: true,
          color: lineColor.withValues(alpha: 0.08),
        ),
      ),
    ];

    if (comparisonObservations != null &&
        comparisonObservations!.length == observations.length &&
        comparisonObservations!.first.close > 0 &&
        observations.first.close > 0) {
      final basePrimary = observations.first.close;
      final baseComp = comparisonObservations!.first.close;
      bars.add(
        LineChartBarData(
          spots: [
            for (var i = 0; i < comparisonObservations!.length; i++)
              FlSpot(
                i.toDouble(),
                (comparisonObservations![i].close / baseComp) * basePrimary,
              ),
          ],
          isCurved: false,
          color: AppColors.accent.withValues(alpha: 0.8),
          barWidth: 1.5,
          dashArray: const [4, 4],
          dotData: const FlDotData(show: false),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: AppColors.borderSubtle.withValues(alpha: 0.4),
              strokeWidth: 0.75,
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.elevatedSurface,
              getTooltipItems: (touchedSpots) {
                return touchedSpots.map((spot) {
                  final idx = spot.x.toInt().clamp(0, observations.length - 1);
                  final date = observations[idx].tradeDate;
                  final label = spot.barIndex == 0
                      ? primaryLabel
                      : comparisonLabel;
                  return LineTooltipItem(
                    '$date\n$label: ${spot.y.toStringAsFixed(2)}',
                    const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                getTitlesWidget: (value, meta) => Text(
                  value.toStringAsFixed(0),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: (observations.length / 3).clamp(1, double.infinity),
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= observations.length) {
                    return const SizedBox.shrink();
                  }
                  final iso = observations[idx].tradeDate;
                  final label = iso.length >= 10 ? iso.substring(5) : iso;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 9.5,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: bars,
        ),
      ),
    );
  }
}

/// Reusable `fl_chart` volume histogram using actual stored EOD volume.
class VolumeBarChart extends StatelessWidget {
  const VolumeBarChart({
    super.key,
    required this.observations,
    this.height = 100,
  });

  final List<PriceObservation> observations;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (observations.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.elevatedSurface,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final idx = group.x.clamp(0, observations.length - 1);
                return BarTooltipItem(
                  '${observations[idx].tradeDate}\n'
                  'Vol: ${FinanceFormat.compactVolume(observations[idx].volume)}',
                  const TextStyle(color: AppColors.textPrimary, fontSize: 10.5),
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < observations.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: observations[i].volume.toDouble(),
                    width: observations.length > 60 ? 2 : 4,
                    color: AppColors.accent.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
