import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/network/http_client.dart';
import 'package:money_talks/core/network/network_config.dart';
import 'package:money_talks/data/adapters/models/adapter_models.dart';
import 'package:money_talks/data/adapters/models/index_constituent_record.dart';
import 'package:money_talks/data/adapters/nse/nse_bhavcopy_adapter.dart';
import 'package:money_talks/data/adapters/nse/nse_index_constituents_adapter.dart';
import 'package:money_talks/data/repositories/market_data_repository.dart';
import 'package:money_talks/data/repositories/sync_log_repository.dart';
import 'package:money_talks/domain/services/sync_service.dart';

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.responder);
  final String Function() responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      responder(),
      200,
      headers: {
        Headers.contentTypeHeader: ['text/csv'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late AppDatabase db;
  late MarketDataRepository marketRepo;
  late SyncLogRepository syncLogRepo;
  late SyncService syncService;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    marketRepo = MarketDataRepository(db);
    syncLogRepo = SyncLogRepository(db);
    syncService = SyncService(
      marketDataRepository: marketRepo,
      syncLogRepository: syncLogRepo,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'Idempotent replay skips identical payload and replaces corrected file',
    () async {
      var payload = '''
SYMBOL, SERIES, DATE1, PREV_CLOSE, OPEN_PRICE, HIGH_PRICE, LOW_PRICE, LAST_PRICE, CLOSE_PRICE, AVG_PRICE, TTL_TRD_QNTY, TURNOVER_LACS, NO_OF_TRADES, DELIV_QTY, DELIV_PER
ALPHA, EQ, 02-Jan-2025, 100, 101, 105, 99, 104, 103, 102, 50000, 51.0, 1200, 25000, 50.0
''';
      final dio = Dio()..httpClientAdapter = _ScriptedAdapter(() => payload);
      final http = MoneyTalksHttpClient(
        dio: dio,
        config: const NetworkConfig(minRequestInterval: Duration.zero),
        wait: (_) async {},
      );
      final adapter = NseBhavcopyAdapter(httpClient: http);
      final targetDate = DateTime.utc(2025, 1, 2);

      // 1. Initial sync inserts 1 row.
      final r1 = await syncService.syncBhavcopy(
        adapter: adapter,
        targetDate: targetDate,
      );
      expect(r1.status, SyncStatus.success);
      expect(r1.recordsInserted, 1);
      expect(r1.recordsUpdated, 0);

      // 2. Identical replay produces 0 inserts/updates.
      final r2 = await syncService.syncBhavcopy(
        adapter: adapter,
        targetDate: targetDate,
      );
      expect(r2.status, SyncStatus.success);
      expect(r2.isIdenticalReplay, isTrue);
      expect(r2.recordsInserted, 0);
      expect(r2.recordsUpdated, 0);

      // 3. Corrected payload with different SHA-256 updates existing row safely.
      payload = '''
SYMBOL, SERIES, DATE1, PREV_CLOSE, OPEN_PRICE, HIGH_PRICE, LOW_PRICE, LAST_PRICE, CLOSE_PRICE, AVG_PRICE, TTL_TRD_QNTY, TURNOVER_LACS, NO_OF_TRADES, DELIV_QTY, DELIV_PER
ALPHA, EQ, 02-Jan-2025, 100, 101, 106, 99, 104.5, 104.5, 102.5, 52000, 53.3, 1250, 26000, 50.0
''';
      final r3 = await syncService.syncBhavcopy(
        adapter: adapter,
        targetDate: targetDate,
      );
      expect(r3.status, SyncStatus.success);
      expect(r3.recordsInserted, 0);
      expect(r3.recordsUpdated, 1);

      final prices = await db.select(db.dailyPrices).get();
      expect(prices.length, 1);
      expect(prices.first.close, 104.5);

      // 4. Stale holiday payload fails and does NOT overwrite existing valid row.
      payload = '''
SYMBOL, SERIES, DATE1, PREV_CLOSE, OPEN_PRICE, HIGH_PRICE, LOW_PRICE, LAST_PRICE, CLOSE_PRICE, AVG_PRICE, TTL_TRD_QNTY, TURNOVER_LACS, NO_OF_TRADES, DELIV_QTY, DELIV_PER
ALPHA, EQ, 01-Jan-2025, 99, 99, 101, 98, 100, 100, 99.5, 10000, 9.95, 200, 5000, 50.0
''';
      final r4 = await syncService.syncBhavcopy(
        adapter: adapter,
        targetDate: targetDate,
      );
      expect(r4.status, SyncStatus.failed);

      final stillValid = await db.select(db.dailyPrices).get();
      expect(stillValid.length, 1);
      expect(stillValid.first.close, 104.5);

      // Verify sync logs recorded all 4 attempts.
      final logs = await db.select(db.syncLogs).get();
      expect(logs.length, 4);
    },
  );

  test(
    'Index constituent versioning preserves historical membership',
    () async {
      var csv = '''
Company Name,Industry,Symbol,Series,ISIN Code
Alpha Ltd.,Finance,ALPHA,EQ,INE000A01001
Beta Ltd.,IT,BETA,EQ,INE000B01002
''';
      final dio = Dio()..httpClientAdapter = _ScriptedAdapter(() => csv);
      final http = MoneyTalksHttpClient(
        dio: dio,
        config: const NetworkConfig(minRequestInterval: Duration.zero),
        wait: (_) async {},
      );
      final adapter = NseIndexConstituentsAdapter(
        indexDefinition: NseSupportedIndices.nifty500,
        httpClient: http,
      );

      final d1 = DateTime.utc(2025, 1, 2);
      final r1 = await syncService.syncIndexConstituents(
        adapter: adapter,
        effectiveDate: d1,
      );
      expect(r1.status, SyncStatus.success);
      expect(r1.recordsInserted, 2);

      // Rebalance: BETA removed, GAMMA added.
      csv = '''
Company Name,Industry,Symbol,Series,ISIN Code
Alpha Ltd.,Finance,ALPHA,EQ,INE000A01001
Gamma Ltd.,Auto,GAMMA,EQ,INE000C01003
''';
      final d2 = DateTime.utc(2025, 4, 1);
      final r2 = await syncService.syncIndexConstituents(
        adapter: adapter,
        effectiveDate: d2,
      );
      expect(r2.status, SyncStatus.success);
      expect(r2.recordsInserted, 1); // GAMMA
      expect(r2.recordsUpdated, 1); // BETA effectiveTo set

      final allRows = await db.select(db.indexConstituents).get();
      expect(allRows.length, 3);
      final closed = allRows
          .where((r) => r.effectiveTo == '2025-04-01')
          .toList();
      expect(closed.length, 1);
    },
  );
}
