import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/analytics/calculators/moving_average_calculator.dart';
import '../../domain/analytics/models/analytics_result.dart';
import '../../domain/services/company_intelligence/company_data_quality_service.dart';
import '../../domain/services/company_intelligence/company_financial_analyzer.dart';
import '../../domain/services/company_intelligence/company_intelligence_models.dart';
import '../../domain/services/company_intelligence/company_research_summary_service.dart';
import '../../domain/services/company_intelligence/company_valuation_engine.dart';
import '../adapters/models/financial_statement_model.dart';

class CompanyWorkspaceData {
  const CompanyWorkspaceData({
    required this.profile,
    required this.priceSeries,
    required this.periods,
    required this.latestPeriod,
    required this.revenueGrowthPct,
    required this.patGrowthPct,
    required this.profitability,
    required this.balanceSheet,
    required this.cashFlow,
    required this.valuation,
    required this.peers,
    required this.events,
    required this.news,
    required this.notes,
    required this.summary,
    required this.dataQuality,
  });

  final CompanyProfileData profile;
  final List<PriceObservation> priceSeries;
  final List<FinancialPeriodSummary> periods;
  final FinancialPeriodSummary? latestPeriod;
  final double? revenueGrowthPct;
  final double? patGrowthPct;
  final ProfitabilitySnapshot? profitability;
  final BalanceSheetSnapshot? balanceSheet;
  final CashFlowSnapshot? cashFlow;
  final ValuationSnapshot valuation;
  final List<PeerComparisonRow> peers;
  final List<CorporateEvent> events;
  final List<NewsArticle> news;
  final List<ResearchNote> notes;
  final CompanyResearchSummary summary;
  final CompanyDataQualityReport dataQuality;
}

class CompanyIntelligenceRepository {
  CompanyIntelligenceRepository(
    this._db, {
    this.maCalculator = const MovingAverageCalculator(),
    this.financialAnalyzer = const CompanyFinancialAnalyzer(),
    this.valuationEngine = const CompanyValuationEngine(),
    this.summaryService = const CompanyResearchSummaryService(),
    this.qualityService = const CompanyDataQualityService(),
  });

  final AppDatabase _db;
  final MovingAverageCalculator maCalculator;
  final CompanyFinancialAnalyzer financialAnalyzer;
  final CompanyValuationEngine valuationEngine;
  final CompanyResearchSummaryService summaryService;
  final CompanyDataQualityService qualityService;

  Future<CompanyWorkspaceData?> loadWorkspace(String symbol) async {
    final normalized = symbol.trim().toUpperCase();
    final inst =
        await (_db.select(_db.instruments)
              ..where((t) => t.symbol.equals(normalized))
              ..limit(1))
            .getSingleOrNull();
    if (inst == null) return null;

    // Classification (sector / industry)
    final cls =
        await (_db.select(_db.instrumentClassifications)
              ..where(
                (t) => t.instrumentId.equals(inst.id) & t.effectiveTo.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    final sector = cls != null
        ? await (_db.select(
            _db.sectors,
          )..where((t) => t.id.equals(cls.sectorId))).getSingleOrNull()
        : null;
    final industry = (cls != null && cls.industryId != null)
        ? await (_db.select(
            _db.industries,
          )..where((t) => t.id.equals(cls.industryId!))).getSingleOrNull()
        : null;

    // Price series
    final priceRows =
        await (_db.select(_db.dailyPrices)
              ..where((t) => t.instrumentId.equals(inst.id))
              ..orderBy([(t) => OrderingTerm.asc(t.tradeDate)]))
            .get();
    final obs = priceRows
        .map(
          (r) => PriceObservation(
            tradeDate: r.tradeDate,
            open: r.open,
            high: r.high,
            low: r.low,
            close: r.close,
            volume: r.volume,
            deliverablePct: r.deliverablePct,
          ),
        )
        .toList();

    final latestClose = obs.isNotEmpty ? obs.last.close : null;
    final prevClose = obs.length >= 2 ? obs[obs.length - 2].close : null;
    final dailyPct = (latestClose != null && prevClose != null && prevClose > 0)
        ? (((latestClose / prevClose) - 1.0) * 100.0 * 10000).roundToDouble() /
              10000
        : null;
    final asOfDate = obs.isNotEmpty ? obs.last.tradeDate : null;

    double? high52w;
    double? low52w;
    if (obs.isNotEmpty) {
      final start = obs.length > 252 ? obs.length - 252 : 0;
      high52w = obs[start].high;
      low52w = obs[start].low;
      for (var i = start + 1; i < obs.length; i++) {
        if (obs[i].high > high52w!) high52w = obs[i].high;
        if (obs[i].low < low52w!) low52w = obs[i].low;
      }
    }

    final profile = CompanyProfileData(
      instrumentId: inst.id,
      symbol: inst.symbol,
      name: inst.name,
      exchange: inst.exchange,
      isin: inst.isin,
      sectorName: sector?.name,
      industryName: industry?.name,
      latestClose: latestClose,
      prevClose: prevClose,
      dailyChangePct: dailyPct,
      asOfDate: asOfDate,
      high52w: high52w,
      low52w: low52w,
      dma20: asOfDate != null
          ? maCalculator
                .calculateSma(
                  identifier: inst.symbol,
                  asOfDate: asOfDate,
                  sortedObservations: obs,
                  window: 20,
                )
                .value
          : null,
      dma50: asOfDate != null
          ? maCalculator
                .calculateSma(
                  identifier: inst.symbol,
                  asOfDate: asOfDate,
                  sortedObservations: obs,
                  window: 50,
                )
                .value
          : null,
      dma200: asOfDate != null
          ? maCalculator
                .calculateSma(
                  identifier: inst.symbol,
                  asOfDate: asOfDate,
                  sortedObservations: obs,
                  window: 200,
                )
                .value
          : null,
    );

    // Financial statements (strictly separated by period & scope)
    final periodRows =
        await (_db.select(_db.financialPeriods)
              ..where((t) => t.instrumentId.equals(inst.id))
              ..orderBy([(t) => OrderingTerm.desc(t.periodEnd)]))
            .get();
    final periods = <FinancialPeriodSummary>[];
    for (final p in periodRows) {
      final lineRows = await (_db.select(
        _db.financialLineItems,
      )..where((t) => t.periodId.equals(p.id))).get();
      final map = <String, double>{
        for (final li in lineRows) li.lineCode: li.value,
      };
      periods.add(
        FinancialPeriodSummary(
          periodId: p.id,
          periodEnd: p.periodEnd,
          filingDate:
              (p.availabilityDateConfidence != 'UNKNOWN' &&
                  p.filingDate != null)
              ? p.filingDate
              : null,
          periodType: p.periodType,
          scope: p.scope == 'CONSOLIDATED'
              ? FinancialScope.consolidated
              : FinancialScope.standalone,
          currency: p.currency,
          unit: p.unit,
          isAudited: p.isAudited,
          source: p.source,
          lineItems: map,
        ),
      );
    }

    final latestPeriod = periods.isNotEmpty ? periods.first : null;
    FinancialPeriodSummary? prevComparable;
    if (latestPeriod != null) {
      for (var i = 1; i < periods.length; i++) {
        if (periods[i].scope == latestPeriod.scope &&
            periods[i].periodType == latestPeriod.periodType) {
          prevComparable = periods[i];
          break;
        }
      }
    }

    final revGrowth = (latestPeriod != null && prevComparable != null)
        ? financialAnalyzer.revenueGrowthPct(
            current: latestPeriod,
            previous: prevComparable,
          )
        : null;
    final patGrowth = (latestPeriod != null && prevComparable != null)
        ? financialAnalyzer.patGrowthPct(
            current: latestPeriod,
            previous: prevComparable,
          )
        : null;

    final profitability = latestPeriod != null
        ? financialAnalyzer.analyzeProfitability(latestPeriod)
        : null;
    final balanceSheet = latestPeriod != null
        ? financialAnalyzer.analyzeBalanceSheet(latestPeriod)
        : null;
    final cashFlow = latestPeriod != null
        ? financialAnalyzer.analyzeCashFlow(latestPeriod)
        : null;

    final valuation = valuationEngine.compute(
      calculationDate:
          asOfDate ?? DateTime.now().toUtc().toIso8601String().split('T').first,
      latestClosePrice: latestClose,
      priceDate: asOfDate,
      period: latestPeriod,
    );

    // Peers in same sector/industry
    final peers = <PeerComparisonRow>[];
    if (cls != null) {
      final peerClass =
          await (_db.select(_db.instrumentClassifications)
                ..where(
                  (t) =>
                      t.sectorId.equals(cls.sectorId) &
                      t.instrumentId.isNotValue(inst.id) &
                      t.effectiveTo.isNull(),
                )
                ..limit(10))
              .get();
      if (peerClass.isNotEmpty) {
        final peerIds = peerClass.map((e) => e.instrumentId).toList();
        final peerInsts = await (_db.select(
          _db.instruments,
        )..where((t) => t.id.isIn(peerIds))).get();
        for (final pi in peerInsts) {
          final lastP =
              await (_db.select(_db.dailyPrices)
                    ..where((t) => t.instrumentId.equals(pi.id))
                    ..orderBy([(t) => OrderingTerm.desc(t.tradeDate)])
                    ..limit(1))
                  .getSingleOrNull();
          peers.add(
            PeerComparisonRow(
              symbol: pi.symbol,
              companyName: pi.name,
              latestClose: lastP?.close,
            ),
          );
        }
      }
    }

    // Corporate events & linked RSS news
    final events =
        await (_db.select(_db.corporateEvents)
              ..where((t) => t.instrumentId.equals(inst.id))
              ..orderBy([(t) => OrderingTerm.desc(t.eventDate)])
              ..limit(20))
            .get();

    final entityRows = await (_db.select(
      _db.newsEntities,
    )..where((t) => t.instrumentId.equals(inst.id))).get();
    final articleIds = entityRows.map((e) => e.articleId).toList();
    final news = articleIds.isNotEmpty
        ? await (_db.select(_db.newsArticles)
                ..where((t) => t.id.isIn(articleIds))
                ..orderBy([(t) => OrderingTerm.desc(t.publishedAt)])
                ..limit(20))
              .get()
        : <NewsArticle>[];

    // Local research notes
    final notes =
        await (_db.select(_db.researchNotes)
              ..where((t) => t.instrumentId.equals(inst.id))
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();

    final summary = summaryService.build(
      profile: profile,
      latestPeriod: latestPeriod,
      revenueGrowthPct: revGrowth,
      patGrowthPct: patGrowth,
      profitability: profitability,
      balanceSheet: balanceSheet,
      cashFlow: cashFlow,
    );

    final quality = qualityService.evaluate(
      priceSessionCount: obs.length,
      financialPeriodCount: periods.length,
      eventCount: events.length,
      newsCount: news.length,
      latestPriceDate: asOfDate,
      latestPeriodEnd: latestPeriod?.periodEnd,
    );

    return CompanyWorkspaceData(
      profile: profile,
      priceSeries: obs,
      periods: periods,
      latestPeriod: latestPeriod,
      revenueGrowthPct: revGrowth,
      patGrowthPct: patGrowth,
      profitability: profitability,
      balanceSheet: balanceSheet,
      cashFlow: cashFlow,
      valuation: valuation,
      peers: peers,
      events: events,
      news: news,
      notes: notes,
      summary: summary,
      dataQuality: quality,
    );
  }

  /// Research Notes CRUD (strictly local SQLite).
  Future<int> createNote({
    required int instrumentId,
    required String title,
    required String body,
    String noteType = 'THESIS',
  }) {
    final now = DateTime.now().toUtc();
    return _db
        .into(_db.researchNotes)
        .insert(
          ResearchNotesCompanion.insert(
            instrumentId: Value(instrumentId),
            title: title.trim(),
            body: body.trim(),
            noteType: Value(noteType),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> updateNote({
    required int noteId,
    required String title,
    required String body,
  }) {
    return (_db.update(
      _db.researchNotes,
    )..where((t) => t.id.equals(noteId))).write(
      ResearchNotesCompanion(
        title: Value(title.trim()),
        body: Value(body.trim()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> deleteNote(int noteId) {
    return (_db.delete(
      _db.researchNotes,
    )..where((t) => t.id.equals(noteId))).go();
  }
}
