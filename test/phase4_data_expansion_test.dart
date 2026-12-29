import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/errors/app_failure.dart';
import 'package:money_talks/data/adapters/models/adapter_models.dart';
import 'package:money_talks/data/adapters/models/corporate_event_model.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/adapters/parsers/nse_index_history_parser.dart';
import 'package:money_talks/data/adapters/parsers/rss_news_parser.dart';
import 'package:money_talks/data/adapters/validators/nse_index_history_validator.dart';
import 'package:money_talks/data/repositories/phase4_data_repository.dart';
import 'package:money_talks/data/repositories/sync_log_repository.dart';
import 'package:money_talks/domain/services/eod_pipeline_orchestrator.dart';

void main() {
  late AppDatabase db;
  late Phase4DataRepository repo;
  late SyncLogRepository logRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = Phase4DataRepository(db);
    logRepo = SyncLogRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Workstream A: Official Index History', () {
    const parser = NseIndexHistoryParser();
    const validator = NseIndexHistoryValidator();

    const sampleCsv = '''
Index Name,Index Date,Open Index Value,High Index Value,Low Index Value,Closing Index Value,Points Change,Change(%),Volume,Turnover (Rs. Cr.),P/E,P/B,Div Yield
Nifty 50,02-01-2025,23783,24226.7,23751.55,24188.65,445.75,1.88,283200811,32237.25,22.29,3.61,1.25
Nifty Financial Services,02-01-2025,23500,23800,23450,23750,250,1.06,12000000,1500.50,18.5,2.9,1.1
''';

    test(
      'Parses ind_close_all CSV, normalizes names, and persists idempotently',
      () async {
        final parsed = parser.parseCsv(sampleCsv);
        expect(parsed.parseErrors, isEmpty);
        expect(parsed.records.length, 2);
        expect(parsed.records[1].symbol, 'NIFTY FIN SERVICE');
        expect(parsed.records.first.tradeDate, '2025-01-02');

        final validated = validator.validate(
          parsed.records,
          requestedDate: '2025-01-02',
        );
        expect(validated.hasFatalError, isFalse);
        expect(validated.validRecords.length, 2);

        final s1 = await repo.saveIndexHistoryBatch(
          records: validated.validRecords,
          source: 'nse_index_history',
          tradeDate: '2025-01-02',
          payloadHash: 'hash_v1',
          fetchedAt: DateTime.utc(2025, 1, 2, 18),
        );
        expect(s1.inserted, 2);

        final s2 = await repo.saveIndexHistoryBatch(
          records: validated.validRecords,
          source: 'nse_index_history',
          tradeDate: '2025-01-02',
          payloadHash: 'hash_v1',
          fetchedAt: DateTime.utc(2025, 1, 2, 19),
        );
        expect(s2.isIdenticalReplay, isTrue);
        expect(s2.inserted, 0);

        final indices = await (db.select(
          db.instruments,
        )..where((t) => t.instrumentType.equals('INDEX'))).get();
        expect(indices.length, 2);
      },
    );

    test('Rejects stale index date mismatch', () {
      final parsed = parser.parseCsv(sampleCsv);
      final validated = validator.validate(
        parsed.records,
        requestedDate: '2025-01-03',
      );
      expect(validated.hasFatalError, isTrue);
      expect(validated.validRecords, isEmpty);
    });
  });

  group('Workstream B: Corporate Events', () {
    test(
      'Categorizes, deduplicates, and persists without duplicate rows',
      () async {
        final now = DateTime.utc(2025, 1, 2);
        final e1 = NormalizedCorporateEvent(
          symbol: 'TCS',
          category: CorporateEventCategory.classifyFromText(
            'Outcome of Board Meeting - Interim Dividend declared',
          ),
          headline: 'Outcome of Board Meeting - Interim Dividend declared',
          eventDate: '2025-01-02',
          source: 'nse_announcements',
          sourceId: 'ann-001',
          fetchedAt: now,
        );
        final dup = NormalizedCorporateEvent(
          symbol: 'TCS',
          category: e1.category,
          headline: e1.headline,
          eventDate: '2025-01-02',
          source: 'nse_announcements',
          sourceId: 'ann-001',
          fetchedAt: now,
        );
        final distinct = NormalizedCorporateEvent(
          symbol: 'TCS',
          category: CorporateEventCategory.quarterlyResults,
          headline: 'Quarterly results for Q3 FY25',
          eventDate: '2025-01-09',
          source: 'nse_announcements',
          sourceId: 'ann-002',
          fetchedAt: now,
        );

        final inserted = await repo.saveCorporateEvents([e1, dup, distinct]);
        expect(inserted, 2);
        final insertedAgain = await repo.saveCorporateEvents([e1, distinct]);
        expect(insertedAgain, 0);
      },
    );
  });

  group('Workstream C: Financial Statements & Ratios', () {
    test(
      'Keeps standalone/consolidated separate and computes ratios safely',
      () async {
        final now = DateTime.utc(2025, 1, 15);
        expect(
          FinancialUnitScale.crore.convertTo(1, FinancialUnitScale.lakh),
          100.0,
        );
        expect(
          FundamentalRatiosCalculator.growthPct(current: 120, prior: 100),
          20.0,
        );
        expect(
          FundamentalRatiosCalculator.growthPct(current: 100, prior: -50),
          isNull,
        );
        expect(
          FundamentalRatiosCalculator.marginPct(numerator: 25, revenue: 100),
          25.0,
        );
        expect(
          FundamentalRatiosCalculator.debtToEquity(
            totalBorrowings: 50,
            totalEquity: 100,
          ),
          0.5,
        );
        expect(FundamentalRatiosCalculator.roePct(pat: 15, equity: 100), 15.0);
        expect(
          FundamentalRatiosCalculator.rocePct(ebit: 20, capitalEmployed: 100),
          20.0,
        );

        final consolidated = NormalizedFinancialStatement(
          symbol: 'INFY',
          periodEnd: '2024-12-31',
          periodType: FinancialPeriodType.q3,
          scope: FinancialScope.consolidated,
          currency: 'INR',
          unit: FinancialUnitScale.crore,
          source: 'nse_filings',
          fetchedAt: now,
          lineItems: const [
            FinancialLineItemInput(
              statementType: 'PNL',
              lineCode: 'REVENUE',
              displayLabel: 'Revenue from Operations',
              value: 41000,
            ),
            FinancialLineItemInput(
              statementType: 'PNL',
              lineCode: 'PAT',
              displayLabel: 'Profit After Tax',
              value: 6800,
            ),
          ],
        );
        final standalone = NormalizedFinancialStatement(
          symbol: 'INFY',
          periodEnd: '2024-12-31',
          periodType: FinancialPeriodType.q3,
          scope: FinancialScope.standalone,
          currency: 'INR',
          unit: FinancialUnitScale.crore,
          source: 'nse_filings',
          fetchedAt: now,
          lineItems: const [
            FinancialLineItemInput(
              statementType: 'PNL',
              lineCode: 'REVENUE',
              displayLabel: 'Revenue from Operations',
              value: 35000,
            ),
          ],
        );

        expect(await repo.saveFinancialStatement(consolidated), 2);
        expect(await repo.saveFinancialStatement(standalone), 1);
        // Repeated import is idempotent.
        expect(await repo.saveFinancialStatement(consolidated), 0);

        final periods = await db.select(db.financialPeriods).get();
        expect(periods.length, 2);
      },
    );
  });

  group('Workstream D: RSS News Foundation', () {
    const parser = RssNewsParser();

    test(
      'Parses valid RSS XML, deduplicates URLs, and links symbols',
      () async {
        const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Test</title>
<item>
  <title><![CDATA[TCS reports strong Q3 profit growth]]></title>
  <description><![CDATA[TCS beat consensus estimates.]]></description>
  <link>https://example.test/news/1</link>
  <pubDate>Tue, 29 Dec 2026 12:15:11 +0530</pubDate>
</item>
<item>
  <title>Duplicate link item</title>
  <link>https://example.test/news/1</link>
</item>
</channel></rss>
''';
        final articles = parser.parseXml(
          xml,
          publisher: 'Test Publisher',
          source: 'rss_test',
          fetchedAt: DateTime.utc(2026, 12, 29, 13),
        );
        expect(articles.length, 1);
        expect(articles.first.category, 'COMPANY_RESULTS');

        final tcsId = await db
            .into(db.instruments)
            .insert(
              InstrumentsCompanion.insert(
                exchange: 'NSE',
                symbol: 'TCS',
                name: 'TCS Ltd',
                instrumentType: 'EQUITY',
                source: 'test',
                fetchedAt: DateTime.utc(2026, 12, 29),
              ),
            );

        final inserted = await repo.saveNewsArticles(
          articles,
          symbolToId: {'TCS': tcsId},
        );
        expect(inserted, 1);
        expect(await repo.saveNewsArticles(articles), 0);

        final links = await db.select(db.newsEntities).get();
        expect(links.length, 1);
        expect(links.first.instrumentId, tcsId);
      },
    );

    test('Rejects malformed RSS XML safely', () {
      expect(
        () => parser.parseXml(
          '<html><body>Not RSS</body></html>',
          publisher: 'Bad',
          source: 'bad',
          fetchedAt: DateTime.utc(2026, 12, 29),
        ),
        throwsA(isA<FormatChangeFailure>()),
      );
    });
  });

  group('Workstream E: Pipeline Orchestrator', () {
    test('Supports partial success and respects disabled sources', () async {
      await repo.setSourceEnabled('disabled_source', false);

      final orchestrator = EodPipelineOrchestrator(
        syncLogRepository: logRepo,
        isSourceEnabled: repo.isSourceEnabled,
      );

      final summary = await orchestrator.run(
        targetDate: DateTime.utc(2025, 1, 2),
        steps: [
          PipelineStep(
            sourceKey: 'ok_source',
            label: 'OK',
            run: (d) async => AdapterSyncResult(
              source: 'ok_source',
              targetDate: '2025-01-02',
              status: SyncStatus.success,
              recordsFetched: 10,
              recordsInserted: 10,
              recordsUpdated: 0,
              recordsRejected: 0,
              startedAt: d,
              finishedAt: d,
            ),
          ),
          PipelineStep(
            sourceKey: 'disabled_source',
            label: 'Disabled',
            run: (_) async => throw StateError('Should not run'),
          ),
          PipelineStep(
            sourceKey: 'failing_source',
            label: 'Fail',
            run: (_) async => throw StateError('boom'),
          ),
        ],
      );

      expect(summary.overallStatus, SyncStatus.partialSuccess);
      expect(summary.succeededCount, 1);
      expect(summary.failedCount, 1);
      expect(summary.stepResults[1].status, SyncStatus.skipped);
    });
  });
}
