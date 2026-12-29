import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/services/company_intelligence/company_financial_analyzer.dart';
import '../../domain/services/company_intelligence/company_intelligence_models.dart';
import '../../domain/services/company_intelligence/company_valuation_engine.dart';
import '../../domain/services/screener/screener_engine.dart';
import '../../domain/services/screener/screener_models.dart';
import '../adapters/models/financial_statement_model.dart';

enum ScreenerSortBy { symbol, close, return1d, volume }

class ScreenerFilter {
  const ScreenerFilter({
    this.query = '',
    this.sectorId,
    this.minClose,
    this.minReturn1dPct,
    this.sortBy = ScreenerSortBy.return1d,
    this.descending = true,
  });

  final String query;
  final int? sectorId;
  final double? minClose;
  final double? minReturn1dPct;
  final ScreenerSortBy sortBy;
  final bool descending;

  ScreenerFilter copyWith({
    String? query,
    int? sectorId,
    bool clearSector = false,
    double? minClose,
    bool clearMinClose = false,
    double? minReturn1dPct,
    bool clearMinReturn = false,
    ScreenerSortBy? sortBy,
    bool? descending,
  }) {
    return ScreenerFilter(
      query: query ?? this.query,
      sectorId: clearSector ? null : (sectorId ?? this.sectorId),
      minClose: clearMinClose ? null : (minClose ?? this.minClose),
      minReturn1dPct: clearMinReturn
          ? null
          : (minReturn1dPct ?? this.minReturn1dPct),
      sortBy: sortBy ?? this.sortBy,
      descending: descending ?? this.descending,
    );
  }
}

class ScreenerResultRow {
  const ScreenerResultRow({
    required this.instrumentId,
    required this.symbol,
    required this.companyName,
    this.sectorName,
    this.asOfDate,
    this.latestClose,
    this.return1dPct,
    this.volume,
    this.deliveryPct,
  });

  final int instrumentId;
  final String symbol;
  final String companyName;
  final String? sectorName;
  final String? asOfDate;
  final double? latestClose;
  final double? return1dPct;
  final int? volume;
  final double? deliveryPct;
}

class ScreenerRepository {
  ScreenerRepository(this._db);
  final AppDatabase _db;

  Future<List<Sector>> loadSectors() => _db.select(_db.sectors).get();

  Future<List<ScreenerResultRow>> screen(ScreenerFilter filter) async {
    final equities = await (_db.select(
      _db.instruments,
    )..where((t) => t.instrumentType.equals('EQUITY'))).get();
    if (equities.isEmpty) return const [];

    final sectors = await _db.select(_db.sectors).get();
    final sectorById = {for (final s in sectors) s.id: s.name};

    final clsRows = await (_db.select(
      _db.instrumentClassifications,
    )..where((t) => t.effectiveTo.isNull())).get();
    final sectorIdByInst = {
      for (final c in clsRows) c.instrumentId: c.sectorId,
    };

    final results = <ScreenerResultRow>[];
    final q = filter.query.trim().toLowerCase();

    for (final inst in equities) {
      final secId = sectorIdByInst[inst.id];
      if (filter.sectorId != null && secId != filter.sectorId) continue;
      if (q.isNotEmpty &&
          !inst.symbol.toLowerCase().contains(q) &&
          !inst.name.toLowerCase().contains(q)) {
        continue;
      }

      final recentPrices =
          await (_db.select(_db.dailyPrices)
                ..where((t) => t.instrumentId.equals(inst.id))
                ..orderBy([(t) => OrderingTerm.desc(t.tradeDate)])
                ..limit(2))
              .get();

      final latest = recentPrices.isNotEmpty ? recentPrices.first : null;
      final prev = recentPrices.length >= 2 ? recentPrices[1] : null;
      final ret1d = (latest != null && prev != null && prev.close > 0)
          ? (((latest.close / prev.close) - 1.0) * 100.0 * 10000)
                    .roundToDouble() /
                10000
          : null;

      if (filter.minClose != null &&
          (latest == null || latest.close < filter.minClose!)) {
        continue;
      }
      if (filter.minReturn1dPct != null &&
          (ret1d == null || ret1d < filter.minReturn1dPct!)) {
        continue;
      }

      results.add(
        ScreenerResultRow(
          instrumentId: inst.id,
          symbol: inst.symbol,
          companyName: inst.name,
          sectorName: secId != null ? sectorById[secId] : null,
          asOfDate: latest?.tradeDate,
          latestClose: latest?.close,
          return1dPct: ret1d,
          volume: latest?.volume,
          deliveryPct: latest?.deliverablePct,
        ),
      );
    }

    results.sort((a, b) {
      final cmp = switch (filter.sortBy) {
        ScreenerSortBy.symbol => a.symbol.compareTo(b.symbol),
        ScreenerSortBy.close =>
          (a.latestClose ?? double.negativeInfinity).compareTo(
            b.latestClose ?? double.negativeInfinity,
          ),
        ScreenerSortBy.return1d =>
          (a.return1dPct ?? double.negativeInfinity).compareTo(
            b.return1dPct ?? double.negativeInfinity,
          ),
        ScreenerSortBy.volume => (a.volume ?? -1).compareTo(b.volume ?? -1),
      };
      return filter.descending ? -cmp : cmp;
    });

    return results;
  }

  /// Phase 9 multi-condition screener backed by [ScreenerEngine].
  Future<ScreenerPageResult> screenAdvanced(
    AdvancedScreenerQuery query, {
    ScreenerEngine engine = const ScreenerEngine(),
    CompanyFinancialAnalyzer financialAnalyzer =
        const CompanyFinancialAnalyzer(),
    CompanyValuationEngine valuationEngine = const CompanyValuationEngine(),
  }) async {
    final equities = await (_db.select(
      _db.instruments,
    )..where((t) => t.instrumentType.equals('EQUITY'))).get();
    if (equities.isEmpty) {
      return ScreenerPageResult(
        items: const [],
        totalMatches: 0,
        totalEvaluated: 0,
        page: query.page,
        pageSize: query.pageSize,
      );
    }

    final sectors = await _db.select(_db.sectors).get();
    final sectorById = {for (final s in sectors) s.id: s.name};
    final industries = await _db.select(_db.industries).get();
    final industryById = {for (final i in industries) i.id: i.name};
    final clsRows = await (_db.select(
      _db.instrumentClassifications,
    )..where((t) => t.effectiveTo.isNull())).get();
    final clsByInst = {for (final c in clsRows) c.instrumentId: c};

    Set<int>? universeIds;
    if (query.universeType == ScreenerUniverseType.marketIndex) {
      final refSymbol = query.universeRef?.trim();
      if (refSymbol == null || refSymbol.isEmpty) {
        universeIds = <int>{};
      } else {
        final indexInst = await (_db.select(
          _db.instruments,
        )..where((t) => t.symbol.equals(refSymbol))).getSingleOrNull();
        if (indexInst != null) {
          final members =
              await (_db.select(_db.indexConstituents)..where(
                    (t) =>
                        t.indexInstrumentId.equals(indexInst.id) &
                        t.effectiveTo.isNull(),
                  ))
                  .get();
          universeIds = members.map((m) => m.constituentInstrumentId).toSet();
        } else {
          universeIds = <int>{};
        }
      }
    } else if (query.universeType == ScreenerUniverseType.watchlist) {
      final wlId = int.tryParse(query.universeRef ?? '');
      if (wlId != null) {
        final items = await (_db.select(
          _db.watchlistItems,
        )..where((t) => t.watchlistId.equals(wlId))).get();
        universeIds = items.map((i) => i.instrumentId).toSet();
      } else {
        universeIds = <int>{};
      }
    }

    final candidates = <ScreenerCandidateSnapshot>[];
    for (final inst in equities) {
      if (universeIds != null && !universeIds.contains(inst.id)) continue;
      final cls = clsByInst[inst.id];
      final secId = cls?.sectorId;
      final indId = cls?.industryId;
      if (query.universeType == ScreenerUniverseType.sector) {
        final wanted = int.tryParse(query.universeRef ?? '');
        if (wanted == null || secId != wanted) continue;
      }
      if (query.universeType == ScreenerUniverseType.industry) {
        final wanted = int.tryParse(query.universeRef ?? '');
        if (wanted == null || indId != wanted) continue;
      }

      final recentPrices =
          await (_db.select(_db.dailyPrices)
                ..where((t) => t.instrumentId.equals(inst.id))
                ..orderBy([(t) => OrderingTerm.desc(t.tradeDate)])
                ..limit(2))
              .get();
      final latest = recentPrices.isNotEmpty ? recentPrices.first : null;
      final prev = recentPrices.length >= 2 ? recentPrices[1] : null;
      final ret1d = (latest != null && prev != null && prev.close > 0)
          ? (((latest.close / prev.close) - 1.0) * 100.0 * 10000)
                    .roundToDouble() /
                10000
          : null;

      // Latest stored stock_metrics if available
      final metricRow =
          await (_db.select(_db.stockMetrics)
                ..where((t) => t.instrumentId.equals(inst.id))
                ..orderBy([(t) => OrderingTerm.desc(t.asOfDate)])
                ..limit(1))
              .getSingleOrNull();

      // Latest 2 shareholding disclosures for level and QoQ pp change
      final shPeriods =
          await (_db.select(_db.shareholdingPeriods)
                ..where(
                  (t) =>
                      t.instrumentId.equals(inst.id) &
                      t.isLatestRevision.equals(true),
                )
                ..orderBy([(t) => OrderingTerm.desc(t.reportingPeriod)])
                ..limit(2))
              .get();
      final shMap = <String, double?>{};
      double? pledgePct;
      double? promoterChangeQoq;
      if (shPeriods.isNotEmpty) {
        final lines =
            await (_db.select(_db.shareholdingLineItems)..where(
                  (t) => t.shareholdingPeriodId.equals(shPeriods.first.id),
                ))
                .get();
        for (final li in lines) {
          shMap[li.normalizedCategory] = li.percentageHeld;
          if (li.normalizedCategory == 'PROMOTER' &&
              li.pledgedPercentage != null) {
            pledgePct = li.pledgedPercentage;
          }
        }
        if (shPeriods.length >= 2 && shMap['PROMOTER'] != null) {
          final prevLines =
              await (_db.select(_db.shareholdingLineItems)..where(
                    (t) => t.shareholdingPeriodId.equals(shPeriods[1].id),
                  ))
                  .get();
          for (final li in prevLines) {
            if (li.normalizedCategory == 'PROMOTER' &&
                li.percentageHeld != null) {
              promoterChangeQoq =
                  ((shMap['PROMOTER']! - li.percentageHeld!) * 100.0)
                      .roundToDouble() /
                  100.0;
              break;
            }
          }
        }
      }

      // Persisted financial statements (quality & growth metrics)
      final finRows =
          await (_db.select(_db.financialPeriods)
                ..where((t) => t.instrumentId.equals(inst.id))
                ..orderBy([(t) => OrderingTerm.desc(t.periodEnd)]))
              .get();
      ProfitabilitySnapshot? prof;
      BalanceSheetSnapshot? bs;
      CashFlowSnapshot? cf;
      ValuationSnapshot? val;
      double? revGrowth;
      double? patGrowth;
      double? ebitdaGrowth;
      double? epsGrowth;
      double? fcfYield;
      if (finRows.isNotEmpty) {
        final summaries = <FinancialPeriodSummary>[];
        for (final fp in finRows.take(5)) {
          final lis = await (_db.select(
            _db.financialLineItems,
          )..where((t) => t.periodId.equals(fp.id))).get();
          summaries.add(
            FinancialPeriodSummary(
              periodId: fp.id,
              periodEnd: fp.periodEnd,
              periodType: fp.periodType,
              scope: fp.scope == 'CONSOLIDATED'
                  ? FinancialScope.consolidated
                  : FinancialScope.standalone,
              currency: fp.currency,
              unit: fp.unit,
              isAudited: fp.isAudited,
              source: fp.source,
              lineItems: {for (final li in lis) li.lineCode: li.value},
            ),
          );
        }
        final latestFin = summaries.first;
        prof = financialAnalyzer.analyzeProfitability(latestFin);
        bs = financialAnalyzer.analyzeBalanceSheet(latestFin);
        cf = financialAnalyzer.analyzeCashFlow(latestFin);

        // Latest explicitly reported outstanding shares only (never substitute issued shares).
        final capRow =
            await (_db.select(_db.shareCapitalHistory)
                  ..where((t) => t.instrumentId.equals(inst.id))
                  ..orderBy([(t) => OrderingTerm.desc(t.effectiveDate)])
                  ..limit(1))
                .getSingleOrNull();
        val = valuationEngine.compute(
          calculationDate: latest?.tradeDate ?? latestFin.periodEnd,
          latestClosePrice: latest?.close,
          priceDate: latest?.tradeDate,
          period: latestFin,
          sharesOutstandingCrore: capRow?.outstandingShares,
        );
        if (!latestFin.periodType.startsWith('Q') &&
            val.marketCapCrore != null &&
            val.marketCapCrore! > 0 &&
            cf.freeCashFlow != null) {
          fcfYield =
              ((cf.freeCashFlow! / val.marketCapCrore!) * 100.0 * 10000)
                  .roundToDouble() /
              10000;
        }

        FinancialPeriodSummary? prevComparable;
        for (var i = 1; i < summaries.length; i++) {
          if (summaries[i].scope == latestFin.scope &&
              summaries[i].periodType == latestFin.periodType &&
              summaries[i].unit == latestFin.unit &&
              summaries[i].currency == latestFin.currency) {
            prevComparable = summaries[i];
            break;
          }
        }
        if (prevComparable != null) {
          revGrowth = financialAnalyzer.revenueGrowthPct(
            current: latestFin,
            previous: prevComparable,
          );
          patGrowth = financialAnalyzer.patGrowthPct(
            current: latestFin,
            previous: prevComparable,
          );
          final curEps = latestFin.lineItems['BASIC_EPS'];
          final prevEps = prevComparable.lineItems['BASIC_EPS'];
          if (curEps != null && prevEps != null && prevEps > 0) {
            epsGrowth =
                (((curEps - prevEps) / prevEps) * 100.0 * 10000)
                    .roundToDouble() /
                10000;
          }
          double? ebitdaOf(FinancialPeriodSummary p) {
            final pbt = p.lineItems['PBT'];
            final fc = p.lineItems['FINANCE_COSTS'];
            final dep = p.lineItems['DEPRECIATION'];
            return (pbt != null && fc != null && dep != null)
                ? pbt + fc + dep
                : null;
          }

          final curEb = ebitdaOf(latestFin);
          final prevEb = ebitdaOf(prevComparable);
          if (curEb != null && prevEb != null && prevEb > 0) {
            ebitdaGrowth =
                (((curEb - prevEb) / prevEb) * 100.0 * 10000).roundToDouble() /
                10000;
          }
        }
      }

      candidates.add(
        ScreenerCandidateSnapshot(
          instrumentId: inst.id,
          symbol: inst.symbol,
          companyName: inst.name,
          sectorId: secId,
          sectorName: secId != null ? sectorById[secId] : null,
          industryId: indId,
          industryName: indId != null ? industryById[indId] : null,
          asOfDate: latest?.tradeDate,
          deliveryPct: latest?.deliverablePct,
          metrics: {
            ScreenerMetric.close: latest?.close,
            ScreenerMetric.return1d: metricRow?.return1dPct ?? ret1d,
            ScreenerMetric.return1m: metricRow?.return1mPct,
            ScreenerMetric.return3m: metricRow?.return3mPct,
            ScreenerMetric.return6m: metricRow?.return6mPct,
            ScreenerMetric.return1y: metricRow?.return1yPct,
            ScreenerMetric.rsNifty50: metricRow?.relativeStrengthScore,
            ScreenerMetric.priceVsSma20:
                (latest != null &&
                    metricRow?.dma20 != null &&
                    metricRow!.dma20! > 0)
                ? ((latest.close / metricRow.dma20!) - 1.0) * 100.0
                : null,
            ScreenerMetric.priceVsSma50:
                (latest != null &&
                    metricRow?.dma50 != null &&
                    metricRow!.dma50! > 0)
                ? ((latest.close / metricRow.dma50!) - 1.0) * 100.0
                : null,
            ScreenerMetric.priceVsSma200:
                (latest != null &&
                    metricRow?.dma200 != null &&
                    metricRow!.dma200! > 0)
                ? ((latest.close / metricRow.dma200!) - 1.0) * 100.0
                : null,
            ScreenerMetric.volume: latest?.volume.toDouble(),
            ScreenerMetric.volumeRatio: metricRow?.volumeRatio20d,
            ScreenerMetric.promoterHolding: shMap['PROMOTER'],
            ScreenerMetric.fiiHolding: shMap['FII'],
            ScreenerMetric.diiHolding: shMap['DII'],
            ScreenerMetric.publicHolding: shMap['PUBLIC'],
            ScreenerMetric.promoterPledge: pledgePct,
            ScreenerMetric.promoterChangeQoq: promoterChangeQoq,
            ScreenerMetric.operatingMargin: prof?.operatingMarginPct,
            ScreenerMetric.netProfitMargin: prof?.netProfitMarginPct,
            ScreenerMetric.roe: prof?.roePct,
            ScreenerMetric.roce: prof?.rocePct,
            ScreenerMetric.assetTurnover: prof?.assetTurnover,
            ScreenerMetric.interestCoverage: prof?.interestCoverage,
            ScreenerMetric.debtToEquity: bs?.debtToEquity,
            ScreenerMetric.currentRatio: bs?.currentRatio,
            ScreenerMetric.operatingCashFlow: cf?.operatingCashFlow,
            ScreenerMetric.freeCashFlow: cf?.freeCashFlow,
            ScreenerMetric.ocfToPat: cf?.ocfToPatRatio,
            ScreenerMetric.revenueGrowthYoy: revGrowth,
            ScreenerMetric.profitGrowthYoy: patGrowth,
            ScreenerMetric.ebitdaGrowth: ebitdaGrowth,
            ScreenerMetric.epsGrowth: epsGrowth,
            ScreenerMetric.pe: val?.peRatio,
            ScreenerMetric.pb: val?.pbRatio,
            ScreenerMetric.ps: val?.priceToSales,
            ScreenerMetric.evToEbitda: val?.evToEbitda,
            ScreenerMetric.earningsYield: val?.earningsYieldPct,
            ScreenerMetric.fcfYield: fcfYield,
            ScreenerMetric.marketCap: val?.marketCapCrore,
          },
        ),
      );
    }

    return engine.evaluate(candidates, query);
  }
}
