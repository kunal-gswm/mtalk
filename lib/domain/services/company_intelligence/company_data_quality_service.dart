import 'company_intelligence_models.dart';

/// Evaluates company-level data coverage honestly without exaggerating readiness.
class CompanyDataQualityService {
  const CompanyDataQualityService();

  CompanyDataQualityReport evaluate({
    required int priceSessionCount,
    required int financialPeriodCount,
    required int eventCount,
    required int newsCount,
    String? latestPriceDate,
    String? latestPeriodEnd,
    DateTime? now,
  }) {
    if (priceSessionCount == 0 && financialPeriodCount == 0) {
      return CompanyDataQualityReport(
        status: CompanyDataQualityStatus.unavailable,
        priceSessionCount: 0,
        financialPeriodCount: 0,
        eventCount: eventCount,
        newsCount: newsCount,
      );
    }

    if (latestPriceDate != null) {
      final dt = DateTime.tryParse(latestPriceDate);
      final current = (now ?? DateTime.now()).toUtc();
      if (dt != null && current.difference(dt.toUtc()).inDays > 7) {
        return CompanyDataQualityReport(
          status: CompanyDataQualityStatus.stale,
          priceSessionCount: priceSessionCount,
          financialPeriodCount: financialPeriodCount,
          eventCount: eventCount,
          newsCount: newsCount,
          latestPriceDate: latestPriceDate,
          latestPeriodEnd: latestPeriodEnd,
        );
      }
    }

    final isComplete = priceSessionCount >= 200 && financialPeriodCount >= 4;
    return CompanyDataQualityReport(
      status: isComplete
          ? CompanyDataQualityStatus.complete
          : CompanyDataQualityStatus.partial,
      priceSessionCount: priceSessionCount,
      financialPeriodCount: financialPeriodCount,
      eventCount: eventCount,
      newsCount: newsCount,
      latestPriceDate: latestPriceDate,
      latestPeriodEnd: latestPeriodEnd,
    );
  }
}
