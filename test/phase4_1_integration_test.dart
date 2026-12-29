import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/errors/app_failure.dart';
import 'package:money_talks/core/network/http_client.dart';
import 'package:money_talks/core/network/network_config.dart';
import 'package:money_talks/data/adapters/models/adapter_models.dart';
import 'package:money_talks/data/adapters/models/corporate_event_model.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/adapters/nse/nse_corporate_announcements_adapter.dart';
import 'package:money_talks/data/adapters/nse/nse_financial_results_adapter.dart';
import 'package:money_talks/data/adapters/rss/rss_news_adapter.dart';
import 'package:money_talks/data/repositories/phase4_data_repository.dart';
import 'package:money_talks/data/repositories/sync_log_repository.dart';
import 'package:money_talks/domain/services/eod_pipeline_orchestrator.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(
    this.body, {
    this.status = 200,
    this.contentType = 'application/json',
  });
  final String body;
  final int status;
  final String contentType;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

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

  group('NSE Corporate Announcements Adapter', () {
    const validJson = '''
[
  {
    "seq_id": "106902041",
    "symbol": "TESTCO",
    "sm_isin": "INE000T01012",
    "desc": "Interim Dividend",
    "attchmntText": "Board declared interim dividend of Rs 5 per share.",
    "attchmntFile": "https://nsearchives.nseindia.in/corporate/sample.pdf",
    "sort_date": "2026-12-29 14:09:05"
  },
  {
    "seq_id": "106902041",
    "symbol": "TESTCO",
    "desc": "Duplicate sequence item",
    "sort_date": "2026-12-29 14:09:05"
  },
  {
    "seq_id": "999",
    "symbol": "",
    "desc": "Missing symbol row",
    "sort_date": "2026-12-29 14:09:05"
  }
]
''';

    test('Fetches, deduplicates, skips missing fields, and persists', () async {
      final dio = Dio()..httpClientAdapter = _MockAdapter(validJson);
      final http = MoneyTalksHttpClient(
        dio: dio,
        config: const NetworkConfig(minRequestInterval: Duration.zero),
        wait: (_) async {},
      );
      final adapter = NseCorporateAnnouncementsAdapter(httpClient: http);

      final payload = await adapter.fetch(DateTime.utc(2026, 12, 29));
      final parsed = adapter.parse(payload);
      final validated = adapter.validate(parsed, requestedDate: '2026-12-29');

      expect(validated.hasFatalError, isFalse);
      expect(validated.validRecords.length, 1);
      expect(
        validated.validRecords.first.category,
        CorporateEventCategory.dividend,
      );

      expect(await repo.saveCorporateEvents(validated.validRecords), 1);
      expect(await repo.saveCorporateEvents(validated.validRecords), 0);
    });

    test('Rejects malformed JSON and propagates HTTP 403 cleanly', () async {
      final dioBad = Dio()..httpClientAdapter = _MockAdapter('{not-json');
      final adapterBad = NseCorporateAnnouncementsAdapter(
        httpClient: MoneyTalksHttpClient(
          dio: dioBad,
          config: const NetworkConfig(minRequestInterval: Duration.zero),
          wait: (_) async {},
        ),
      );
      final payload = await adapterBad.fetch(DateTime.utc(2026, 12, 29));
      expect(
        () => adapterBad.parse(payload),
        throwsA(isA<FormatChangeFailure>()),
      );

      final dio403 = Dio()
        ..httpClientAdapter = _MockAdapter('forbidden', status: 403);
      final adapter403 = NseCorporateAnnouncementsAdapter(
        httpClient: MoneyTalksHttpClient(
          dio: dio403,
          config: const NetworkConfig(minRequestInterval: Duration.zero),
          wait: (_) async {},
        ),
      );
      expect(
        () => adapter403.fetch(DateTime.utc(2026, 12, 29)),
        throwsA(
          isA<NetworkFailure>().having((f) => f.statusCode, 'statusCode', 403),
        ),
      );
    });
  });

  group('NSE Financial Results Adapter', () {
    const sampleResultsJson = '''
[
  {
    "seqNumber": "1197616",
    "symbol": "VSTTILLERS",
    "companyName": "V.S.T Tillers Tractors Limited",
    "isin": "INE764D01017",
    "fromDate": "01-Oct-2024",
    "toDate": "31-Dec-2024",
    "consolidated": "Consolidated",
    "audited": "Un-Audited",
    "relatingTo": "Third Quarter",
    "filingDate": "30-Jul-2026 17:17",
    "reInd": "Y",
    "xbrl": "https://nsearchives.nseindia.in/corporate/xbrl/sample.xml"
  },
  {
    "seqNumber": "1197616",
    "symbol": "VSTTILLERS",
    "fromDate": "01-Oct-2024",
    "toDate": "31-Dec-2024",
    "consolidated": "Consolidated"
  }
]
''';

    test(
      'Parses scope, period, audit/revision flags, and flags duplicate seq',
      () async {
        final dio = Dio()..httpClientAdapter = _MockAdapter(sampleResultsJson);
        final adapter = NseFinancialResultsAdapter(
          httpClient: MoneyTalksHttpClient(
            dio: dio,
            config: const NetworkConfig(minRequestInterval: Duration.zero),
            wait: (_) async {},
          ),
        );
        final payload = await adapter.fetch(DateTime.utc(2026, 12, 29));
        final parsed = adapter.parse(payload);
        final validated = adapter.validate(parsed, requestedDate: '2026-12-29');

        expect(validated.validRecords.length, 1);
        expect(validated.rejectedRecords.length, 1);
        final f = validated.validRecords.first;
        expect(f.scope, FinancialScope.consolidated);
        expect(f.periodType, FinancialPeriodType.q3);
        expect(f.isAudited, isFalse);
        expect(f.isRevised, isTrue);
        expect(f.xbrlUrl, contains('.xml'));
      },
    );
  });

  group('RSS News Adapter', () {
    test('Fetches, parses, validates, and persists RSS metadata', () async {
      const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Markets</title>
<item>
  <title>Nifty ends higher on bank rally</title>
  <link>https://example.test/r1</link>
  <description>Benchmark indices advanced.</description>
  <pubDate>Tue, 29 Dec 2026 12:00:00 +0530</pubDate>
</item>
</channel></rss>
''';
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter(xml, contentType: 'text/xml');
      final adapter = RssNewsAdapter(
        httpClient: MoneyTalksHttpClient(
          dio: dio,
          config: const NetworkConfig(minRequestInterval: Duration.zero),
          wait: (_) async {},
        ),
      );
      final payload = await adapter.fetch(DateTime.utc(2026, 12, 29));
      final parsed = adapter.parse(payload);
      final validated = adapter.validate(parsed, requestedDate: '2026-12-29');

      expect(validated.validRecords.length, 1);
      expect(await repo.saveNewsArticles(validated.validRecords), 1);
      expect(await repo.saveNewsArticles(validated.validRecords), 0);
    });
  });

  group('Stale RUNNING recovery & retry skipping', () {
    test(
      'Recovers stale RUNNING sync logs and leaves fresh ones untouched',
      () async {
        final now = DateTime.utc(2026, 12, 29, 14, 0);
        final staleId = await logRepo.startLog(
          source: 'nse_bhavcopy',
          targetDate: '2026-12-29',
          startedAt: now.subtract(const Duration(minutes: 45)),
        );
        final freshId = await logRepo.startLog(
          source: 'nse_index_history',
          targetDate: '2026-12-29',
          startedAt: now.subtract(const Duration(minutes: 2)),
        );

        final recovered = await logRepo.recoverStaleRunningLogs(now: now);
        expect(recovered, 1);

        final rows = await db.select(db.syncLogs).get();
        final stale = rows.firstWhere((r) => r.id == staleId);
        final fresh = rows.firstWhere((r) => r.id == freshId);
        expect(stale.status, SyncStatus.failed.dbValue);
        expect(fresh.status, SyncStatus.running.dbValue);
      },
    );

    test(
      'Pipeline skips already-succeeded step when retrying failed run',
      () async {
        final date = DateTime.utc(2026, 12, 29);
        final okId = await logRepo.startLog(
          source: 'step_a',
          targetDate: '2026-12-29',
          startedAt: date,
        );
        await logRepo.finishLog(
          logId: okId,
          status: SyncStatus.success,
          recordsFetched: 10,
          recordsInserted: 10,
          recordsUpdated: 0,
          recordsRejected: 0,
          finishedAt: date,
        );

        var stepACalled = false;
        var stepBCalled = false;
        final orchestrator = EodPipelineOrchestrator(
          syncLogRepository: logRepo,
          isSourceEnabled: (_) async => true,
        );
        final summary = await orchestrator.run(
          targetDate: date,
          skipAlreadySucceeded: true,
          steps: [
            PipelineStep(
              sourceKey: 'step_a',
              label: 'Step A',
              run: (_) async {
                stepACalled = true;
                throw StateError('Should be skipped');
              },
            ),
            PipelineStep(
              sourceKey: 'step_b',
              label: 'Step B',
              run: (d) async {
                stepBCalled = true;
                return AdapterSyncResult(
                  source: 'step_b',
                  targetDate: '2026-12-29',
                  status: SyncStatus.success,
                  recordsFetched: 5,
                  recordsInserted: 5,
                  recordsUpdated: 0,
                  recordsRejected: 0,
                  startedAt: d,
                  finishedAt: d,
                );
              },
            ),
          ],
        );

        expect(stepACalled, isFalse);
        expect(stepBCalled, isTrue);
        expect(summary.stepResults.first.status, SyncStatus.skipped);
        expect(summary.overallStatus, SyncStatus.success);
      },
    );
  });
}
