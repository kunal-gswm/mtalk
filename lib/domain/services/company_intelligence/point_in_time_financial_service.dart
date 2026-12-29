import '../../../data/adapters/models/financial_statement_model.dart';

enum AvailabilityDateConfidence {
  exchangePublicationTs('EXCHANGE_PUBLICATION_TS'),
  filingDate('FILING_DATE'),
  announcementDate('ANNOUNCEMENT_DATE'),
  unknown('UNKNOWN');

  const AvailabilityDateConfidence(this.code);
  final String code;

  bool get isVerified => this != AvailabilityDateConfidence.unknown;

  static AvailabilityDateConfidence fromCode(String? code) {
    for (final v in values) {
      if (v.code == code) return v;
    }
    return AvailabilityDateConfidence.unknown;
  }
}

class PointInTimeFilingRecord {
  const PointInTimeFilingRecord({
    required this.periodId,
    required this.periodEnd,
    required this.periodType,
    required this.scope,
    required this.currency,
    required this.unit,
    required this.revisionIdentifier,
    required this.availabilityDateConfidence,
    this.filingDate,
    this.publicationTimestamp,
    this.sourceAnnouncementId,
    this.sourceUrl,
    this.lineItems = const {},
  });

  final int periodId;
  final String periodEnd;
  final String periodType;
  final FinancialScope scope;
  final String currency;
  final String unit;
  final String revisionIdentifier;
  final AvailabilityDateConfidence availabilityDateConfidence;
  final String? filingDate; // ISO YYYY-MM-DD
  final String? publicationTimestamp;
  final String? sourceAnnouncementId;
  final String? sourceUrl;
  final Map<String, double> lineItems;

  /// Resolves the strict availability date following the Phase 9.4 hierarchy:
  /// 1. Verified exchange publication timestamp (date portion YYYY-MM-DD).
  /// 2. Verified filing date from official filing metadata.
  /// 3. Verified announcement date.
  /// 4. `null` (unknown) — NEVER falls back to [periodEnd].
  String? get effectiveAvailableDate {
    if (!availabilityDateConfidence.isVerified) return null;
    if (publicationTimestamp != null &&
        publicationTimestamp!.trim().length >= 10) {
      return publicationTimestamp!.trim().substring(0, 10);
    }
    if (filingDate != null && filingDate!.trim().isNotEmpty) {
      return filingDate!.trim();
    }
    return null;
  }
}

class PointInTimeShareCapitalRecord {
  const PointInTimeShareCapitalRecord({
    required this.effectiveDate,
    this.filingDate,
    this.issuedEquityShares,
    this.outstandingShares,
    this.faceValue,
    this.isDerived = false,
  });

  final String effectiveDate; // ISO YYYY-MM-DD
  final String? filingDate; // ISO YYYY-MM-DD (availability date)
  final double? issuedEquityShares;
  final double? outstandingShares;
  final double? faceValue;
  final bool isDerived;
}

class PointInTimeSelectionResult {
  const PointInTimeSelectionResult({
    this.selected,
    this.hasAmbiguousTie = false,
    this.tiedCount = 0,
  });

  final PointInTimeFilingRecord? selected;

  /// True when multiple filings share the exact same latest `(periodEnd,
  /// effectiveAvailableDate, publicationTimestamp)` without verified ordering.
  final bool hasAmbiguousTie;
  final int tiedCount;
}

/// Pure-Dart point-in-time financial & share-capital selector.
/// Strictly prevents future filing leakage and revision look-ahead bias.
class PointInTimeFinancialService {
  const PointInTimeFinancialService();

  /// Returns the latest verified filing available on or before [asOfDate]
  /// for the requested [scope] and [periodType], along with tie ambiguity diagnostics.
  ///
  /// Availability dates and publication timestamps are the sole temporal ordering.
  /// Lexicographic `revisionIdentifier` ordering is NEVER used to invent chronology.
  PointInTimeSelectionResult selectFilingWithDiagnostics({
    required List<PointInTimeFilingRecord> filings,
    required String asOfDate,
    required FinancialScope scope,
    required String periodType,
  }) {
    final eligible = filings.where((f) {
      if (f.scope != scope || f.periodType != periodType) return false;
      final avail = f.effectiveAvailableDate;
      if (avail == null) return false;
      return avail.compareTo(asOfDate) <= 0;
    }).toList();

    if (eligible.isEmpty) {
      return const PointInTimeSelectionResult();
    }

    eligible.sort((a, b) {
      final byPeriod = a.periodEnd.compareTo(b.periodEnd);
      if (byPeriod != 0) return byPeriod;
      final byAvail = a.effectiveAvailableDate!.compareTo(
        b.effectiveAvailableDate!,
      );
      if (byAvail != 0) return byAvail;
      final aTs = a.publicationTimestamp?.trim() ?? '';
      final bTs = b.publicationTimestamp?.trim() ?? '';
      return aTs.compareTo(bTs);
    });

    final last = eligible.last;
    final lastTs = last.publicationTimestamp?.trim() ?? '';
    final tied = eligible.where((f) {
      return f.periodEnd == last.periodEnd &&
          f.effectiveAvailableDate == last.effectiveAvailableDate &&
          (f.publicationTimestamp?.trim() ?? '') == lastTs;
    }).toList();

    return PointInTimeSelectionResult(
      selected: last,
      hasAmbiguousTie: tied.length > 1,
      tiedCount: tied.length,
    );
  }

  /// Returns the latest verified filing available on or before [asOfDate]
  /// for the requested [scope] and [periodType].
  ///
  /// When both an original and a revised filing exist for the same periodEnd,
  /// the revision is invisible until its own verified availability date.
  PointInTimeFilingRecord? selectFilingAsOf({
    required List<PointInTimeFilingRecord> filings,
    required String asOfDate,
    required FinancialScope scope,
    required String periodType,
  }) {
    return selectFilingWithDiagnostics(
      filings: filings,
      asOfDate: asOfDate,
      scope: scope,
      periodType: periodType,
    ).selected;
  }

  /// Selects the latest share-capital record verified available on or before
  /// [asOfDate]. Never substitutes issued shares for outstanding shares.
  PointInTimeShareCapitalRecord? selectShareCapitalAsOf({
    required List<PointInTimeShareCapitalRecord> records,
    required String asOfDate,
  }) {
    final eligible = records.where((r) {
      final avail = r.filingDate?.trim();
      if (avail == null || avail.isEmpty) return false;
      return avail.compareTo(asOfDate) <= 0;
    }).toList();

    if (eligible.isEmpty) return null;

    eligible.sort((a, b) {
      final byEff = a.effectiveDate.compareTo(b.effectiveDate);
      if (byEff != 0) return byEff;
      return a.filingDate!.compareTo(b.filingDate!);
    });
    return eligible.last;
  }
}
