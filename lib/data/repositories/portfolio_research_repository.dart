import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

class PortfolioPositionView {
  const PortfolioPositionView({
    required this.instrumentId,
    required this.symbol,
    required this.companyName,
    this.sectorName,
    this.industryName,
    required this.quantity,
    required this.avgPurchasePrice,
    required this.investedValue,
    this.latestClose,
    this.priceDate,
    this.marketValue,
    this.unrealizedPnl,
    this.unrealizedReturnPct,
    this.weightPct,
    this.hasMissingPrice = false,
  });

  final int instrumentId;
  final String symbol;
  final String companyName;
  final String? sectorName;
  final String? industryName;
  final double quantity;
  final double avgPurchasePrice;
  final double investedValue;
  final double? latestClose;
  final String? priceDate;
  final double? marketValue;
  final double? unrealizedPnl;
  final double? unrealizedReturnPct;
  final double? weightPct;
  final bool hasMissingPrice;
}

class PortfolioSummaryView {
  const PortfolioSummaryView({
    required this.id,
    required this.name,
    required this.description,
    required this.positions,
    required this.totalInvestedValue,
    this.totalMarketValue,
    this.totalUnrealizedPnl,
    this.totalUnrealizedReturnPct,
    this.realizedPnl = 0.0,
    this.totalFees = 0.0,
    this.totalReturn,
    required this.sectorAllocationPct,
    required this.industryAllocationPct,
    this.topPositionWeightPct,
    required this.warnings,
    required this.missingPriceCount,
  });

  final int id;
  final String name;
  final String description;
  final List<PortfolioPositionView> positions;
  final double totalInvestedValue;
  final double? totalMarketValue;
  final double? totalUnrealizedPnl;
  final double? totalUnrealizedReturnPct;

  /// Cumulative realized P&L across all SELL transactions:
  /// `(sellQty * sellPrice) - sellFees - (avgCost * sellQty)`.
  final double realizedPnl;

  /// Cumulative fees across all BUY and SELL transactions.
  final double totalFees;

  /// `realizedPnl + totalUnrealizedPnl` when market value is complete.
  final double? totalReturn;

  final Map<String, double> sectorAllocationPct;
  final Map<String, double> industryAllocationPct;
  final double? topPositionWeightPct;
  final List<String> warnings;
  final int missingPriceCount;
}

/// Manual research portfolio analytics repository (no broker integration).
class PortfolioResearchRepository {
  PortfolioResearchRepository(this._db);
  final AppDatabase _db;

  Future<int> createPortfolio({required String name, String description = ''}) {
    final now = DateTime.now().toUtc();
    return _db
        .into(_db.researchPortfolios)
        .insert(
          ResearchPortfoliosCompanion.insert(
            name: name.trim(),
            description: Value(description.trim()),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> deletePortfolio(int portfolioId) async {
    await _db.runInTransaction(() async {
      await (_db.delete(
        _db.portfolioTransactions,
      )..where((t) => t.portfolioId.equals(portfolioId))).go();
      await (_db.delete(
        _db.portfolioPositions,
      )..where((t) => t.portfolioId.equals(portfolioId))).go();
      await (_db.delete(
        _db.researchPortfolios,
      )..where((t) => t.id.equals(portfolioId))).go();
    });
  }

  Future<void> recordTransaction({
    required int portfolioId,
    required int instrumentId,
    required String transactionType, // BUY or SELL
    required String tradeDate, // ISO YYYY-MM-DD
    required double quantity,
    required double price,
    double fees = 0.0,
    String? notes,
  }) async {
    final type = transactionType.trim().toUpperCase();
    if (type != 'BUY' && type != 'SELL') {
      throw ArgumentError('transactionType must be BUY or SELL');
    }
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(tradeDate.trim())) {
      throw ArgumentError('tradeDate must be ISO YYYY-MM-DD');
    }
    if (quantity.isNaN || quantity.isInfinite || quantity <= 0) {
      throw ArgumentError('quantity must be a finite positive number');
    }
    if (price.isNaN || price.isInfinite || price <= 0) {
      throw ArgumentError('price must be a finite positive number');
    }
    if (fees.isNaN || fees.isInfinite || fees < 0) {
      throw ArgumentError('fees must be a finite non-negative number');
    }

    await _db.runInTransaction(() async {
      await _db
          .into(_db.portfolioTransactions)
          .insert(
            PortfolioTransactionsCompanion.insert(
              portfolioId: portfolioId,
              instrumentId: instrumentId,
              transactionType: type,
              tradeDate: tradeDate.trim(),
              quantity: quantity,
              price: price,
              fees: Value(fees),
              notes: Value(notes),
              createdAt: Value(DateTime.now().toUtc()),
            ),
          );
      await _recomputePosition(portfolioId, instrumentId);
    });
  }

  Future<void> _recomputePosition(int portfolioId, int instrumentId) async {
    final txRows =
        await (_db.select(_db.portfolioTransactions)
              ..where(
                (t) =>
                    t.portfolioId.equals(portfolioId) &
                    t.instrumentId.equals(instrumentId),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(t.tradeDate),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get();

    double qty = 0.0;
    double invested = 0.0;
    for (final tx in txRows) {
      if (tx.transactionType == 'BUY') {
        qty += tx.quantity;
        invested += (tx.quantity * tx.price) + tx.fees;
      } else if (tx.transactionType == 'SELL') {
        if (tx.quantity > qty + 1e-9) {
          throw StateError(
            'Cannot sell ${tx.quantity} shares when only ${qty.toStringAsFixed(4)} are held '
            '(short positions are not supported).',
          );
        }
        final avg = invested / qty;
        final sellQty = tx.quantity > qty ? qty : tx.quantity;
        qty -= sellQty;
        invested -= avg * sellQty;
      }
    }

    if (qty <= 1e-9) {
      await (_db.delete(_db.portfolioPositions)..where(
            (t) =>
                t.portfolioId.equals(portfolioId) &
                t.instrumentId.equals(instrumentId),
          ))
          .go();
      return;
    }

    final avgPrice = invested / qty;
    final now = DateTime.now().toUtc();
    final existing =
        await (_db.select(_db.portfolioPositions)..where(
              (t) =>
                  t.portfolioId.equals(portfolioId) &
                  t.instrumentId.equals(instrumentId),
            ))
            .getSingleOrNull();
    if (existing == null) {
      await _db
          .into(_db.portfolioPositions)
          .insert(
            PortfolioPositionsCompanion.insert(
              portfolioId: portfolioId,
              instrumentId: instrumentId,
              quantity: qty,
              avgPurchasePrice: avgPrice,
              investedValue: invested,
              updatedAt: Value(now),
            ),
          );
    } else {
      await (_db.update(
        _db.portfolioPositions,
      )..where((t) => t.id.equals(existing.id))).write(
        PortfolioPositionsCompanion(
          quantity: Value(qty),
          avgPurchasePrice: Value(avgPrice),
          investedValue: Value(invested),
          updatedAt: Value(now),
        ),
      );
    }
  }

  Future<List<PortfolioSummaryView>> loadPortfolios() async {
    final portfolios = await (_db.select(
      _db.researchPortfolios,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    if (portfolios.isEmpty) return const [];

    final instruments = await _db.select(_db.instruments).get();
    final instById = {for (final i in instruments) i.id: i};
    final sectors = await _db.select(_db.sectors).get();
    final sectorById = {for (final s in sectors) s.id: s.name};
    final industries = await _db.select(_db.industries).get();
    final industryById = {for (final i in industries) i.id: i.name};
    final clsRows = await (_db.select(
      _db.instrumentClassifications,
    )..where((t) => t.effectiveTo.isNull())).get();
    final clsByInst = {for (final c in clsRows) c.instrumentId: c};

    final summaries = <PortfolioSummaryView>[];
    for (final pf in portfolios) {
      final posRows = await (_db.select(
        _db.portfolioPositions,
      )..where((t) => t.portfolioId.equals(pf.id))).get();

      final rawPositions = <PortfolioPositionView>[];
      double totalInvested = 0.0;
      double totalMarket = 0.0;
      int missingPrices = 0;
      final warnings = <String>[];

      for (final p in posRows) {
        final inst = instById[p.instrumentId];
        if (inst == null) continue;
        final cls = clsByInst[inst.id];
        final secName = cls != null ? sectorById[cls.sectorId] : null;
        final indName = (cls != null && cls.industryId != null)
            ? industryById[cls.industryId!]
            : null;

        final latestP =
            await (_db.select(_db.dailyPrices)
                  ..where((t) => t.instrumentId.equals(inst.id))
                  ..orderBy([(t) => OrderingTerm.desc(t.tradeDate)])
                  ..limit(1))
                .getSingleOrNull();

        totalInvested += p.investedValue;
        double? mv;
        double? pnl;
        double? retPct;
        bool missing = latestP == null;
        if (latestP != null) {
          mv = _round2(p.quantity * latestP.close);
          pnl = _round2(mv - p.investedValue);
          retPct = p.investedValue > 0
              ? _round2((pnl / p.investedValue) * 100.0)
              : null;
          totalMarket += mv;
        } else {
          missingPrices++;
          warnings.add('${inst.symbol}: missing EOD close price.');
        }

        rawPositions.add(
          PortfolioPositionView(
            instrumentId: inst.id,
            symbol: inst.symbol,
            companyName: inst.name,
            sectorName: secName,
            industryName: indName,
            quantity: p.quantity,
            avgPurchasePrice: _round2(p.avgPurchasePrice),
            investedValue: _round2(p.investedValue),
            latestClose: latestP?.close,
            priceDate: latestP?.tradeDate,
            marketValue: mv,
            unrealizedPnl: pnl,
            unrealizedReturnPct: retPct,
            hasMissingPrice: missing,
          ),
        );
      }

      final denom = totalMarket > 0 ? totalMarket : totalInvested;
      final sectorTotals = <String, double>{};
      final industryTotals = <String, double>{};
      double? topWeight;

      final weightedPositions =
          rawPositions.map((p) {
              final basis = p.marketValue ?? p.investedValue;
              final wt = denom > 0 ? _round2((basis / denom) * 100.0) : null;
              if (wt != null && (topWeight == null || wt > topWeight!)) {
                topWeight = wt;
              }
              final secKey = p.sectorName ?? 'Unclassified';
              sectorTotals[secKey] = (sectorTotals[secKey] ?? 0.0) + basis;
              final indKey = p.industryName ?? 'Unclassified';
              industryTotals[indKey] = (industryTotals[indKey] ?? 0.0) + basis;
              return PortfolioPositionView(
                instrumentId: p.instrumentId,
                symbol: p.symbol,
                companyName: p.companyName,
                sectorName: p.sectorName,
                industryName: p.industryName,
                quantity: p.quantity,
                avgPurchasePrice: p.avgPurchasePrice,
                investedValue: p.investedValue,
                latestClose: p.latestClose,
                priceDate: p.priceDate,
                marketValue: p.marketValue,
                unrealizedPnl: p.unrealizedPnl,
                unrealizedReturnPct: p.unrealizedReturnPct,
                weightPct: wt,
                hasMissingPrice: p.hasMissingPrice,
              );
            }).toList()
            ..sort((a, b) => (b.weightPct ?? 0).compareTo(a.weightPct ?? 0));

      final sectorPct = {
        for (final e in sectorTotals.entries)
          e.key: denom > 0 ? _round2((e.value / denom) * 100.0) : 0.0,
      };
      final industryPct = {
        for (final e in industryTotals.entries)
          e.key: denom > 0 ? _round2((e.value / denom) * 100.0) : 0.0,
      };

      if (topWeight != null && topWeight! >= 30.0) {
        warnings.add(
          'High single-position concentration (${topWeight!.toStringAsFixed(1)}%).',
        );
      }

      // Compute realized P&L and total fees from chronological transaction ledger.
      final txRows =
          await (_db.select(_db.portfolioTransactions)
                ..where((t) => t.portfolioId.equals(pf.id))
                ..orderBy([
                  (t) => OrderingTerm.asc(t.tradeDate),
                  (t) => OrderingTerm.asc(t.id),
                ]))
              .get();
      final qtyByInst = <int, double>{};
      final invByInst = <int, double>{};
      double realizedPnl = 0.0;
      double totalFees = 0.0;
      for (final tx in txRows) {
        totalFees += tx.fees;
        final curQty = qtyByInst[tx.instrumentId] ?? 0.0;
        final curInv = invByInst[tx.instrumentId] ?? 0.0;
        if (tx.transactionType == 'BUY') {
          qtyByInst[tx.instrumentId] = curQty + tx.quantity;
          invByInst[tx.instrumentId] =
              curInv + (tx.quantity * tx.price) + tx.fees;
        } else if (tx.transactionType == 'SELL' && curQty > 0) {
          final avgCost = curInv / curQty;
          final sellQty = tx.quantity > curQty ? curQty : tx.quantity;
          final costBasisSold = avgCost * sellQty;
          final grossProceeds = sellQty * tx.price;
          final netProceeds = grossProceeds - tx.fees;
          realizedPnl += netProceeds - costBasisSold;
          final remQty = curQty - sellQty;
          if (remQty <= 1e-9) {
            qtyByInst[tx.instrumentId] = 0.0;
            invByInst[tx.instrumentId] = 0.0;
          } else {
            qtyByInst[tx.instrumentId] = remQty;
            invByInst[tx.instrumentId] = curInv - costBasisSold;
          }
        }
      }

      final hasCompleteMarketValue =
          rawPositions.isNotEmpty && missingPrices == 0;
      final totalPnl = hasCompleteMarketValue
          ? _round2(totalMarket - totalInvested)
          : null;
      final totalRetPct = (hasCompleteMarketValue && totalInvested > 0)
          ? _round2((totalPnl! / totalInvested) * 100.0)
          : null;
      final roundedRealized = _round2(realizedPnl);
      final roundedFees = _round2(totalFees);
      final totalReturn = hasCompleteMarketValue
          ? _round2(roundedRealized + totalPnl!)
          : (rawPositions.isEmpty ? roundedRealized : null);

      summaries.add(
        PortfolioSummaryView(
          id: pf.id,
          name: pf.name,
          description: pf.description,
          positions: weightedPositions,
          totalInvestedValue: _round2(totalInvested),
          totalMarketValue: hasCompleteMarketValue
              ? _round2(totalMarket)
              : null,
          totalUnrealizedPnl: totalPnl,
          totalUnrealizedReturnPct: totalRetPct,
          realizedPnl: roundedRealized,
          totalFees: roundedFees,
          totalReturn: totalReturn,
          sectorAllocationPct: sectorPct,
          industryAllocationPct: industryPct,
          topPositionWeightPct: topWeight,
          warnings: warnings,
          missingPriceCount: missingPrices,
        ),
      );
    }
    return summaries;
  }

  double _round2(double v) => (v * 100.0).roundToDouble() / 100.0;
}
