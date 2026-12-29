import '../models/analytics_result.dart';

/// Result of sanitizing and validating a chronological price series.
class ValidatedPriceSeries {
  const ValidatedPriceSeries({
    required this.observations,
    required this.invalidCount,
    required this.duplicateDateCount,
    required this.hasStaleLatestDate,
    required this.latestDate,
  });

  /// Chronologically sorted (oldest -> newest) valid observations with
  /// unique `tradeDate` values.
  final List<PriceObservation> observations;
  final int invalidCount;
  final int duplicateDateCount;
  final bool hasStaleLatestDate;
  final String? latestDate;

  bool get isEmpty => observations.isEmpty;
}

/// Validates raw EOD observations before any calculation executes.
class AnalyticsDataValidator {
  const AnalyticsDataValidator();

  /// Sorts chronologically, rejects invalid/non-positive/non-finite prices,
  /// deduplicates repeated `tradeDate` entries (keeps the first valid record
  /// and counts duplicates), and truncates observations after [asOfDate].
  ValidatedPriceSeries sanitizeSeries(
    List<PriceObservation> raw, {
    required String asOfDate,
  }) {
    final sorted = List<PriceObservation>.from(raw)
      ..sort((a, b) => a.tradeDate.compareTo(b.tradeDate));

    final valid = <PriceObservation>[];
    final seenDates = <String>{};
    var invalidCount = 0;
    var duplicateCount = 0;

    for (final obs in sorted) {
      if (obs.tradeDate.compareTo(asOfDate) > 0) {
        continue; // Never leak future sessions into an as-of calculation.
      }

      final priceValid =
          obs.close.isFinite &&
          obs.high.isFinite &&
          obs.low.isFinite &&
          obs.close > 0 &&
          obs.high > 0 &&
          obs.low > 0 &&
          obs.low <= obs.close &&
          obs.close <= obs.high &&
          obs.volume >= 0;

      if (!priceValid) {
        invalidCount++;
        continue;
      }

      if (seenDates.contains(obs.tradeDate)) {
        duplicateCount++;
        continue;
      }

      seenDates.add(obs.tradeDate);
      valid.add(obs);
    }

    final latestDate = valid.isEmpty ? null : valid.last.tradeDate;
    final hasStaleLatestDate = latestDate == null || latestDate != asOfDate;

    return ValidatedPriceSeries(
      observations: valid,
      invalidCount: invalidCount,
      duplicateDateCount: duplicateCount,
      hasStaleLatestDate: hasStaleLatestDate,
      latestDate: latestDate,
    );
  }

  /// Returns corporate-action dates falling within `[startDate, endDate]`.
  List<String> corporateActionsInWindow(
    List<String> allActionExDates, {
    required String startDate,
    required String endDate,
  }) {
    return allActionExDates
        .where((d) => d.compareTo(startDate) >= 0 && d.compareTo(endDate) <= 0)
        .toList()
      ..sort();
  }
}
