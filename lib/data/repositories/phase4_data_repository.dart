import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../adapters/models/corporate_event_model.dart';
import '../adapters/models/financial_statement_model.dart';
import '../adapters/models/index_history_record.dart';
import '../adapters/parsers/rss_news_parser.dart';
import 'market_data_repository.dart';

/// Transactional repository for Phase 4 expansion datasets:
/// - Official index EOD OHLC history (`instruments` INDEX + `daily_prices`)
/// - Normalized corporate events (`corporate_events`)
/// - Financial statements (`financial_periods` + `financial_line_items`)
/// - Public RSS news metadata & entity mappings (`news_articles` + `news_entities`)
/// - Per-source enable/disable flags (`app_metadata`)
class Phase4DataRepository {
  Phase4DataRepository(this._db, {MarketDataRepository? marketDataRepo})
    : _marketDataRepo = marketDataRepo ?? MarketDataRepository(_db);

  final AppDatabase _db;
  final MarketDataRepository _marketDataRepo;

  /// Persists official NSE index daily OHLC records with SHA-256 idempotency.
  Future<PersistenceSummary> saveIndexHistoryBatch({
    required List<IndexHistoryRecord> records,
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

      for (final r in records) {
        final instId = await _marketDataRepo.upsertInstrument(
          exchange: 'NSE',
          symbol: r.symbol,
          series: 'IDX',
          name: r.indexName,
          instrumentType: 'INDEX',
          source: source,
          fetchedAt: fetchedAt,
        );

        final existing =
            await (_db.select(_db.dailyPrices)..where(
                  (t) =>
                      t.instrumentId.equals(instId) &
                      t.tradeDate.equals(r.tradeDate) &
                      t.source.equals(source),
                ))
                .getSingleOrNull();

        if (existing == null) {
          await _db
              .into(_db.dailyPrices)
              .insert(
                DailyPricesCompanion.insert(
                  instrumentId: instId,
                  tradeDate: r.tradeDate,
                  open: r.open,
                  high: r.high,
                  low: r.low,
                  close: r.close,
                  volume: r.volume,
                  turnover: Value(r.turnoverInr),
                  currency: const Value('INR'),
                  valueUnit: const Value('ACTUAL'),
                  source: source,
                  payloadHash: Value(payloadHash),
                  fetchedAt: fetchedAt,
                ),
              );
          inserted++;
        } else {
          await (_db.update(
            _db.dailyPrices,
          )..where((t) => t.id.equals(existing.id))).write(
            DailyPricesCompanion(
              open: Value(r.open),
              high: Value(r.high),
              low: Value(r.low),
              close: Value(r.close),
              volume: Value(r.volume),
              turnover: Value(r.turnoverInr),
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

  /// Stores deduplicated corporate events safely without duplicating rows.
  Future<int> saveCorporateEvents(List<NormalizedCorporateEvent> events) async {
    final unique = deduplicateCorporateEvents(events);
    if (unique.isEmpty) return 0;

    return _db.runInTransaction(() async {
      var inserted = 0;
      for (final e in unique) {
        final instId = await _marketDataRepo.upsertInstrument(
          exchange: 'NSE',
          symbol: e.symbol,
          series: 'EQ',
          name: e.symbol,
          instrumentType: 'EQUITY',
          source: e.source,
          fetchedAt: e.fetchedAt,
        );

        final existing =
            await (_db.select(_db.corporateEvents)..where(
                  (t) =>
                      t.instrumentId.equals(instId) &
                      t.eventType.equals(e.category.dbValue) &
                      t.eventDate.equals(e.eventDate) &
                      t.source.equals(e.source) &
                      t.headline.equals(e.headline),
                ))
                .getSingleOrNull();

        if (existing == null) {
          await _db
              .into(_db.corporateEvents)
              .insert(
                CorporateEventsCompanion.insert(
                  instrumentId: instId,
                  eventType: e.category.dbValue,
                  eventDate: e.eventDate,
                  headline: e.headline,
                  details: Value(e.description),
                  referenceUrl: Value(e.documentUrl ?? e.sourceUrl),
                  source: e.source,
                  fetchedAt: e.fetchedAt,
                ),
              );
          inserted++;
        }
      }
      return inserted;
    });
  }

  /// Persists normalized financial statements keeping standalone/consolidated,
  /// period types, and revisions strictly separate (`v5` unique key).
  Future<int> saveFinancialStatement(
    NormalizedFinancialStatement statement, {
    String? filingDate,
    String? publicationTimestamp,
    String? sourceAnnouncementId,
    String? sourceUrl,
    String revisionIdentifier = '1',
    String availabilityDateConfidence = 'UNKNOWN',
  }) async {
    return _db.runInTransaction(() async {
      final instId = await _marketDataRepo.upsertInstrument(
        exchange: 'NSE',
        symbol: statement.symbol,
        series: 'EQ',
        name: statement.symbol,
        instrumentType: 'EQUITY',
        source: statement.source,
        fetchedAt: statement.fetchedAt,
      );

      final existingPeriod =
          await (_db.select(_db.financialPeriods)..where(
                (t) =>
                    t.instrumentId.equals(instId) &
                    t.periodEnd.equals(statement.periodEnd) &
                    t.periodType.equals(statement.periodType.dbValue) &
                    t.scope.equals(statement.scope.dbValue) &
                    t.source.equals(statement.source) &
                    t.revisionIdentifier.equals(revisionIdentifier),
              ))
              .getSingleOrNull();

      final periodId =
          existingPeriod?.id ??
          await _db
              .into(_db.financialPeriods)
              .insert(
                FinancialPeriodsCompanion.insert(
                  instrumentId: instId,
                  periodStart: Value(statement.periodStart),
                  periodEnd: statement.periodEnd,
                  periodType: statement.periodType.dbValue,
                  scope: statement.scope.dbValue,
                  currency: Value(statement.currency),
                  unit: Value(statement.unit.dbValue),
                  isAudited: Value(statement.isAudited),
                  source: statement.source,
                  fetchedAt: statement.fetchedAt,
                  filingDate: Value(filingDate),
                  publicationTimestamp: Value(publicationTimestamp),
                  sourceAnnouncementId: Value(sourceAnnouncementId),
                  sourceUrl: Value(sourceUrl),
                  revisionIdentifier: Value(revisionIdentifier),
                  availabilityDateConfidence: Value(availabilityDateConfidence),
                ),
              );

      var inserted = 0;
      for (final item in statement.lineItems) {
        if (!item.value.isFinite) continue;
        final existingItem =
            await (_db.select(_db.financialLineItems)..where(
                  (t) =>
                      t.periodId.equals(periodId) &
                      t.statementType.equals(item.statementType) &
                      t.lineCode.equals(item.lineCode),
                ))
                .getSingleOrNull();

        if (existingItem == null) {
          await _db
              .into(_db.financialLineItems)
              .insert(
                FinancialLineItemsCompanion.insert(
                  periodId: periodId,
                  statementType: item.statementType,
                  lineCode: item.lineCode,
                  displayLabel: item.displayLabel,
                  value: item.value,
                  currency: Value(statement.currency),
                  unit: Value(statement.unit.dbValue),
                  source: statement.source,
                  fetchedAt: statement.fetchedAt,
                ),
              );
          inserted++;
        }
      }
      return inserted;
    });
  }

  /// Persists deduplicated RSS news metadata and entity links.
  Future<int> saveNewsArticles(
    List<NormalizedNewsArticle> articles, {
    Map<String, int> symbolToId = const {},
    RssNewsParser parser = const RssNewsParser(),
  }) async {
    if (articles.isEmpty) return 0;

    return _db.runInTransaction(() async {
      var inserted = 0;
      for (final a in articles) {
        final existing = await (_db.select(
          _db.newsArticles,
        )..where((t) => t.url.equals(a.url))).getSingleOrNull();
        if (existing != null) continue;

        final articleId = await _db
            .into(_db.newsArticles)
            .insert(
              NewsArticlesCompanion.insert(
                url: a.url,
                title: a.title,
                summary: Value(a.summary),
                publisher: a.publisher,
                category: Value(a.category),
                publishedAt: a.publishedAt,
                source: a.source,
                fetchedAt: a.fetchedAt,
              ),
            );
        inserted++;

        if (symbolToId.isNotEmpty) {
          final matchedIds = parser.matchInstrumentIds(a, symbolToId);
          for (final instId in matchedIds) {
            await _db
                .into(_db.newsEntities)
                .insert(
                  NewsEntitiesCompanion.insert(
                    articleId: articleId,
                    instrumentId: Value(instId),
                    matchMethod: const Value('SYMBOL_REGEX'),
                  ),
                );
          }
        }
      }
      return inserted;
    });
  }

  /// Reads whether a source is enabled (defaults to `true`).
  Future<bool> isSourceEnabled(String sourceKey) async {
    final row =
        await (_db.select(_db.appMetadata)
              ..where((t) => t.key.equals('source_enabled:$sourceKey')))
            .getSingleOrNull();
    if (row == null) return true;
    return row.value == 'true';
  }

  /// Persists user toggle for a source in `app_metadata`.
  Future<void> setSourceEnabled(String sourceKey, bool enabled) {
    return _db
        .into(_db.appMetadata)
        .insertOnConflictUpdate(
          AppMetadataCompanion.insert(
            key: 'source_enabled:$sourceKey',
            value: enabled.toString(),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }
}
