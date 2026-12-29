import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../adapters/models/bhavcopy_record.dart';
import '../adapters/models/index_constituent_record.dart';

/// Counts returned by transactional persistence operations.
class PersistenceSummary {
  const PersistenceSummary({
    required this.inserted,
    required this.updated,
    this.isIdenticalReplay = false,
  });

  final int inserted;
  final int updated;
  final bool isIdenticalReplay;
}

/// Summary of stored EOD coverage for diagnostics and UI.
class DataCoverageSummary {
  const DataCoverageSummary({
    required this.instrumentCount,
    required this.dailyPriceCount,
    required this.distinctTradeDates,
    this.latestTradeDate,
    this.earliestTradeDate,
  });

  final int instrumentCount;
  final int dailyPriceCount;
  final int distinctTradeDates;
  final String? latestTradeDate;
  final String? earliestTradeDate;
}

/// Transaction-safe Drift repository for instruments, daily prices, and
/// versioned index constituents.
class MarketDataRepository {
  MarketDataRepository(this._db);

  final AppDatabase _db;

  /// Upserts an instrument inside the caller's transaction (or standalone)
  /// and returns its primary key `id`.
  Future<int> upsertInstrument({
    required String exchange,
    required String symbol,
    required String series,
    required String name,
    required String instrumentType,
    required String source,
    required DateTime fetchedAt,
    String? isin,
  }) async {
    final existing =
        await (_db.select(_db.instruments)..where(
              (t) =>
                  t.exchange.equals(exchange) &
                  t.symbol.equals(symbol) &
                  t.series.equals(series),
            ))
            .getSingleOrNull();

    if (existing != null) {
      final shouldUpdate =
          (isin != null && isin != existing.isin) ||
          (name.isNotEmpty && existing.name != name && name != symbol);
      if (shouldUpdate) {
        await (_db.update(
          _db.instruments,
        )..where((t) => t.id.equals(existing.id))).write(
          InstrumentsCompanion(
            isin: Value(isin ?? existing.isin),
            name: Value(name.isNotEmpty ? name : existing.name),
            updatedAt: Value(fetchedAt),
          ),
        );
      }
      return existing.id;
    }

    return _db
        .into(_db.instruments)
        .insert(
          InstrumentsCompanion.insert(
            exchange: exchange,
            symbol: symbol,
            series: Value(series),
            isin: Value(isin),
            name: name.isNotEmpty ? name : symbol,
            instrumentType: instrumentType,
            source: source,
            fetchedAt: fetchedAt,
          ),
        );
  }

  /// Stores validated Bhavcopy rows atomically.
  ///
  /// Idempotency & Replacement Policy:
  /// - If rows already exist for `(source, tradeDate)` with the **exact same**
  ///   [payloadHash], this is an identical replay → returns 0 inserts/updates.
  /// - If rows exist with a **different** [payloadHash], the payload is treated
  ///   as a corrected file and each matching `(instrumentId, tradeDate, source)`
  ///   is explicitly updated inside the same transaction.
  Future<PersistenceSummary> saveBhavcopyBatch({
    required List<BhavcopyRecord> records,
    required String source,
    required String tradeDate,
    required String payloadHash,
    required DateTime fetchedAt,
  }) async {
    if (records.isEmpty) {
      return const PersistenceSummary(inserted: 0, updated: 0);
    }

    return _db.runInTransaction(() async {
      final existingHashes =
          await (_db.selectOnly(_db.dailyPrices, distinct: true)
                ..addColumns([_db.dailyPrices.payloadHash])
                ..where(
                  _db.dailyPrices.source.equals(source) &
                      _db.dailyPrices.tradeDate.equals(tradeDate),
                ))
              .map((row) => row.read(_db.dailyPrices.payloadHash))
              .get();

      if (existingHashes.length == 1 && existingHashes.first == payloadHash) {
        return const PersistenceSummary(
          inserted: 0,
          updated: 0,
          isIdenticalReplay: true,
        );
      }

      var inserted = 0;
      var updated = 0;

      for (final record in records) {
        final instrumentId = await upsertInstrument(
          exchange: record.exchange,
          symbol: record.symbol,
          series: record.series,
          name: record.instrumentName ?? record.symbol,
          instrumentType: 'EQUITY',
          isin: record.isin,
          source: source,
          fetchedAt: fetchedAt,
        );

        final existingPrice =
            await (_db.select(_db.dailyPrices)..where(
                  (t) =>
                      t.instrumentId.equals(instrumentId) &
                      t.tradeDate.equals(record.tradeDate) &
                      t.source.equals(source),
                ))
                .getSingleOrNull();

        if (existingPrice == null) {
          await _db
              .into(_db.dailyPrices)
              .insert(
                DailyPricesCompanion.insert(
                  instrumentId: instrumentId,
                  tradeDate: record.tradeDate,
                  open: record.open,
                  high: record.high,
                  low: record.low,
                  close: record.close,
                  lastPrice: Value(record.lastPrice),
                  prevClose: Value(record.prevClose),
                  vwap: Value(record.vwap),
                  volume: record.volume,
                  turnover: Value(record.turnover),
                  tradesCount: Value(record.tradesCount),
                  deliverableQty: Value(record.deliverableQty),
                  deliverablePct: Value(record.deliverablePct),
                  currency: Value(record.currency),
                  valueUnit: Value(record.valueUnit),
                  source: source,
                  payloadHash: Value(payloadHash),
                  fetchedAt: fetchedAt,
                ),
              );
          inserted++;
        } else {
          await (_db.update(
            _db.dailyPrices,
          )..where((t) => t.id.equals(existingPrice.id))).write(
            DailyPricesCompanion(
              open: Value(record.open),
              high: Value(record.high),
              low: Value(record.low),
              close: Value(record.close),
              lastPrice: Value(record.lastPrice),
              prevClose: Value(record.prevClose),
              vwap: Value(record.vwap),
              volume: Value(record.volume),
              turnover: Value(record.turnover),
              tradesCount: Value(record.tradesCount),
              deliverableQty: Value(record.deliverableQty),
              deliverablePct: Value(record.deliverablePct),
              payloadHash: Value(payloadHash),
              fetchedAt: Value(fetchedAt),
            ),
          );
          updated++;
        }
      }

      return PersistenceSummary(inserted: inserted, updated: updated);
    });
  }

  /// Stores a versioned snapshot of index constituents for [indexSymbol]
  /// effective on [effectiveFrom].
  ///
  /// - Active members removed from the latest snapshot have `effectiveTo` set
  ///   to [effectiveFrom] (preserving full historical membership).
  /// - Existing unchanged active members are left untouched (idempotent).
  /// - Newly added members are inserted with `effectiveFrom`.
  Future<PersistenceSummary> saveIndexConstituents({
    required String indexSymbol,
    required String indexName,
    required List<IndexConstituentRecord> records,
    required String effectiveFrom,
    required String source,
    required DateTime fetchedAt,
  }) async {
    if (records.isEmpty) {
      return const PersistenceSummary(inserted: 0, updated: 0);
    }

    return _db.runInTransaction(() async {
      final indexId = await upsertInstrument(
        exchange: 'NSE',
        symbol: indexSymbol,
        series: 'IDX',
        name: indexName,
        instrumentType: 'INDEX',
        source: source,
        fetchedAt: fetchedAt,
      );

      final activeRows =
          await (_db.select(_db.indexConstituents)..where(
                (t) =>
                    t.indexInstrumentId.equals(indexId) &
                    t.source.equals(source) &
                    t.effectiveTo.isNull(),
              ))
              .get();

      final activeByInstrumentId = {
        for (final row in activeRows) row.constituentInstrumentId: row,
      };
      final incomingInstrumentIds = <int>{};

      var inserted = 0;
      var updated = 0;

      for (final record in records) {
        final memberId = await upsertInstrument(
          exchange: 'NSE',
          symbol: record.symbol,
          series: record.series,
          name: record.companyName,
          instrumentType: 'EQUITY',
          isin: record.isin,
          source: source,
          fetchedAt: fetchedAt,
        );
        incomingInstrumentIds.add(memberId);

        final existingActive = activeByInstrumentId[memberId];
        if (existingActive == null) {
          final exactSnapshot =
              await (_db.select(_db.indexConstituents)..where(
                    (t) =>
                        t.indexInstrumentId.equals(indexId) &
                        t.constituentInstrumentId.equals(memberId) &
                        t.effectiveFrom.equals(effectiveFrom),
                  ))
                  .getSingleOrNull();

          if (exactSnapshot == null) {
            await _db
                .into(_db.indexConstituents)
                .insert(
                  IndexConstituentsCompanion.insert(
                    indexInstrumentId: indexId,
                    constituentInstrumentId: memberId,
                    weightPct: Value(record.weightPct),
                    effectiveFrom: effectiveFrom,
                    source: source,
                    fetchedAt: fetchedAt,
                  ),
                );
            inserted++;
          }
        } else if (record.weightPct != null &&
            record.weightPct != existingActive.weightPct) {
          await (_db.update(
            _db.indexConstituents,
          )..where((t) => t.id.equals(existingActive.id))).write(
            IndexConstituentsCompanion(
              weightPct: Value(record.weightPct),
              fetchedAt: Value(fetchedAt),
            ),
          );
          updated++;
        }
      }

      // Mark members no longer present as ended on effectiveFrom (do not delete history).
      for (final row in activeRows) {
        if (!incomingInstrumentIds.contains(row.constituentInstrumentId)) {
          await (_db.update(
            _db.indexConstituents,
          )..where((t) => t.id.equals(row.id))).write(
            IndexConstituentsCompanion(
              effectiveTo: Value(effectiveFrom),
              fetchedAt: Value(fetchedAt),
            ),
          );
          updated++;
        }
      }

      return PersistenceSummary(
        inserted: inserted,
        updated: updated,
        isIdenticalReplay: inserted == 0 && updated == 0,
      );
    });
  }

  /// Queries current local EOD storage coverage.
  Future<DataCoverageSummary> getCoverageSummary() async {
    final instrumentsCountExpr = _db.instruments.id.count();
    final instRow = await (_db.selectOnly(
      _db.instruments,
    )..addColumns([instrumentsCountExpr])).getSingle();

    final priceCountExpr = _db.dailyPrices.id.count();
    final minDateExpr = _db.dailyPrices.tradeDate.min();
    final maxDateExpr = _db.dailyPrices.tradeDate.max();
    final priceRow = await (_db.selectOnly(
      _db.dailyPrices,
    )..addColumns([priceCountExpr, minDateExpr, maxDateExpr])).getSingle();

    final distinctDates = await (_db.selectOnly(
      _db.dailyPrices,
      distinct: true,
    )..addColumns([_db.dailyPrices.tradeDate])).get();

    return DataCoverageSummary(
      instrumentCount: instRow.read(instrumentsCountExpr) ?? 0,
      dailyPriceCount: priceRow.read(priceCountExpr) ?? 0,
      distinctTradeDates: distinctDates.length,
      earliestTradeDate: priceRow.read(minDateExpr),
      latestTradeDate: priceRow.read(maxDateExpr),
    );
  }
}
