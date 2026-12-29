import 'analytics_result.dart';

/// Complete Phase 2 derived metrics snapshot for a single equity instrument.
class ComputedStockMetrics {
  const ComputedStockMetrics({
    required this.instrumentId,
    required this.symbol,
    required this.asOfDate,
    required this.metricVersion,
    required this.returns,
    required this.sma20,
    required this.sma50,
    required this.sma100,
    required this.sma200,
    required this.rsVsNifty50,
    required this.rsVsSector,
    required this.averageVolume20d,
    required this.volumeRatio20d,
    required this.deliveryPct,
    required this.deliveryPctAvg20d,
    required this.pctFrom52wHigh,
    required this.isUnadjusted,
    required this.hasCorporateActionInWindow,
    required this.corporateActionDates,
    required this.validSessionCount,
    required this.validity,
  });

  final int instrumentId;
  final String symbol;
  final String asOfDate;
  final String metricVersion;

  /// Map of period (`1D`, `1W`, `1M`, `3M`, `6M`, `1Y`) to percent return.
  final Map<AnalyticsPeriod, AnalyticsValue<double>> returns;

  final AnalyticsValue<double> sma20;
  final AnalyticsValue<double> sma50;
  final AnalyticsValue<double> sma100;
  final AnalyticsValue<double> sma200;

  /// Relative strength (`Stock Return - Nifty 50 Return`) for 21/63/126 sessions.
  final Map<AnalyticsPeriod, AnalyticsValue<double>> rsVsNifty50;

  /// Relative strength vs sector index (when valid index history exists).
  final Map<AnalyticsPeriod, AnalyticsValue<double>> rsVsSector;

  final AnalyticsValue<double> averageVolume20d;
  final AnalyticsValue<double> volumeRatio20d;
  final double? deliveryPct;
  final AnalyticsValue<double> deliveryPctAvg20d;
  final AnalyticsValue<double> pctFrom52wHigh;

  /// True until a verified corporate-action adjustment pipeline is added.
  final bool isUnadjusted;
  final bool hasCorporateActionInWindow;
  final List<String> corporateActionDates;
  final int validSessionCount;
  final AnalyticsValidity validity;
}
