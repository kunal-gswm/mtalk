import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/analytics/models/sector_rotation.dart';
import '../../../shared/components/financial_ui_components.dart';

/// RRG-inspired quadrant plot driven strictly by actual [SectorRotationSnapshot]
/// values (`normalizedRs`, `normalizedMomentum`). Sectors with insufficient
/// history/coverage are excluded from the scatter plot and listed honestly below.
class SectorRotationChart extends StatelessWidget {
  const SectorRotationChart({super.key, required this.rotations});

  final List<SectorRotationSnapshot> rotations;

  static Color colorForState(SectorRotationState state) {
    return switch (state) {
      SectorRotationState.leading => AppColors.positive,
      SectorRotationState.weakening => const Color(0xFFD6B978),
      SectorRotationState.lagging => AppColors.negative,
      SectorRotationState.improving => AppColors.accent,
      SectorRotationState.insufficientData => AppColors.textMuted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final validPoints = rotations
        .where((r) => r.normalizedRs != null && r.normalizedMomentum != null)
        .toList();

    if (validPoints.isEmpty) {
      return const StateMessageCard(
        icon: Icons.scatter_plot_outlined,
        title: 'Rotation Chart Unavailable',
        message:
            'Requires at least 85 trading sessions of sector & Nifty 50 data '
            'and >=60% constituent coverage (`rrg_spread_v1`).',
      );
    }

    var maxDelta = 5.0;
    for (final p in validPoints) {
      final dx = (p.normalizedRs! - 100).abs();
      final dy = (p.normalizedMomentum! - 100).abs();
      if (dx + 2 > maxDelta) maxDelta = dx + 2;
      if (dy + 2 > maxDelta) maxDelta = dy + 2;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 210,
          child: ScatterChart(
            ScatterChartData(
              minX: 100 - maxDelta,
              maxX: 100 + maxDelta,
              minY: 100 - maxDelta,
              maxY: 100 + maxDelta,
              gridData: FlGridData(
                show: true,
                getDrawingHorizontalLine: (v) => FlLine(
                  color: (v - 100).abs() < 0.01
                      ? AppColors.textSecondary.withValues(alpha: 0.6)
                      : AppColors.borderSubtle.withValues(alpha: 0.3),
                  strokeWidth: (v - 100).abs() < 0.01 ? 1.2 : 0.6,
                ),
                getDrawingVerticalLine: (v) => FlLine(
                  color: (v - 100).abs() < 0.01
                      ? AppColors.textSecondary.withValues(alpha: 0.6)
                      : AppColors.borderSubtle.withValues(alpha: 0.3),
                  strokeWidth: (v - 100).abs() < 0.01 ? 1.2 : 0.6,
                ),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border.all(
                  color: AppColors.borderSubtle.withValues(alpha: 0.5),
                ),
              ),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  axisNameWidget: Text(
                    'RS Momentum',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 10),
                  ),
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  axisNameWidget: Text(
                    'Relative Strength (vs Nifty 50)',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 10),
                  ),
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              scatterSpots: [
                for (final p in validPoints)
                  ScatterSpot(
                    p.normalizedRs!,
                    p.normalizedMomentum!,
                    dotPainter: FlDotCirclePainter(
                      radius: 6.5,
                      color: colorForState(p.state),
                      strokeWidth: 1,
                      strokeColor: AppColors.textPrimary.withValues(alpha: 0.6),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            for (final st in const [
              SectorRotationState.leading,
              SectorRotationState.improving,
              SectorRotationState.weakening,
              SectorRotationState.lagging,
            ])
              StatusPill(label: st.label, color: colorForState(st)),
          ],
        ),
      ],
    );
  }
}
