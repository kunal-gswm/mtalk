import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/cache/response_cache.dart';
import 'package:money_talks/data/adapters/models/adapter_models.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_normalizer.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_parser.dart';
import 'package:money_talks/data/repositories/phase4_data_repository.dart';
import 'package:money_talks/data/repositories/sync_log_repository.dart';
import 'package:money_talks/domain/services/data_health_evaluator.dart';

void main() {
  test('XBRL context selection uses actual dates, not hardcoded OneD ID', () {
    const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<xbrli:xbrl
  xmlns:xbrli="http://www.xbrl.org/2003/instance"
  xmlns:iso4217="http://www.xbrl.org/2003/iso4217"
  xmlns:in-bse-fin="http://www.bseindia.com/xbrl/fin/2020-03-31/in-bse-fin">
  <xbrli:context id="CTX_9M">
    <xbrli:entity><xbrli:identifier scheme="http://www.nseindia.com/NSESymbol">DHARAN</xbrli:identifier></xbrli:entity>
    <xbrli:period><xbrli:startDate>2024-04-01</xbrli:startDate><xbrli:endDate>2024-12-31</xbrli:endDate></xbrli:period>
  </xbrli:context>
  <xbrli:context id="CTX_Q3_RENAMED">
    <xbrli:entity><xbrli:identifier scheme="http://www.nseindia.com/NSESymbol">DHARAN</xbrli:identifier></xbrli:entity>
    <xbrli:period><xbrli:startDate>2024-10-01</xbrli:startDate><xbrli:endDate>2024-12-31</xbrli:endDate></xbrli:period>
  </xbrli:context>
  <xbrli:unit id="INR"><xbrli:measure>iso4217:INR</xbrli:measure></xbrli:unit>
  <xbrli:unit id="INRPerShare"><xbrli:divide><xbrli:unitNumerator><xbrli:measure>iso4217:INR</xbrli:measure></xbrli:unitNumerator><xbrli:unitDenominator><xbrli:measure>xbrli:shares</xbrli:measure></xbrli:unitDenominator></xbrli:divide></xbrli:unit>
  <in-bse-fin:RevenueFromOperations contextRef="CTX_9M" unitRef="INR">999000000</in-bse-fin:RevenueFromOperations>
  <in-bse-fin:RevenueFromOperations contextRef="CTX_Q3_RENAMED" unitRef="INR">10896000.00</in-bse-fin:RevenueFromOperations>
  <in-bse-fin:ProfitLossForPeriod contextRef="CTX_Q3_RENAMED" unitRef="INR">-200270000.00</in-bse-fin:ProfitLossForPeriod>
  <in-bse-fin:BasicEarningsLossPerShareFromContinuingAndDiscontinuedOperations contextRef="CTX_Q3_RENAMED" unitRef="INRPerShare">-0.02</in-bse-fin:BasicEarningsLossPerShareFromContinuingAndDiscontinuedOperations>
</xbrli:xbrl>
''';
    final doc = const XbrlParser().parseXml(xml);
    final result = const XbrlNormalizer().normalize(
      doc: doc,
      symbol: 'DHARAN',
      periodStart: '2024-10-01',
      periodEnd: '2024-12-31',
      periodType: FinancialPeriodType.q3,
      scope: FinancialScope.consolidated,
      source: 'nse_xbrl:1197330',
      fetchedAt: DateTime.utc(2026, 12, 29),
    );

    expect(result.selectedContextId, 'CTX_Q3_RENAMED');
    double? val(String code) => result.mappedFacts
        .where((f) => f.lineCode == code)
        .firstOrNull
        ?.canonicalValue;
    expect(val('REVENUE'), 1.0896);
    expect(val('PAT'), -20.027);
    expect(val('BASIC_EPS'), -0.02);
  });

  test('DataHealthEvaluator never marks 0-record success as healthy', () {
    final now = DateTime.utc(2026, 12, 29, 12);
    final emptyOk = SyncLog(
      id: 1,
      source: 'nse_bhavcopy',
      targetDate: '2026-12-29',
      status: SyncStatus.success.dbValue,
      recordsFetched: 0,
      recordsInserted: 0,
      recordsUpdated: 0,
      recordsRejected: 0,
      startedAt: now,
      finishedAt: now,
    );
    final report = DataHealthEvaluator.evaluate(
      sourceKey: 'nse_bhavcopy',
      isEnabled: true,
      latestLog: emptyOk,
      lastSuccessfulLog: emptyOk,
      now: now,
    );
    expect(report.status, SourceHealthStatus.failed);

    final disabledReport = DataHealthEvaluator.evaluate(
      sourceKey: 'bse_announcements',
      isEnabled: false,
      latestLog: null,
      lastSuccessfulLog: null,
      now: now,
    );
    expect(disabledReport.status, SourceHealthStatus.disabled);
  });

  test(
    'Database reopen preserves persisted financial statements and provenance',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('mt_reopen_test_');
      final dbFile = File('${tempDir.path}/money_talks_test.sqlite');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final now = DateTime.utc(2026, 12, 29);
      final db1 = AppDatabase(NativeDatabase(dbFile));
      final repo1 = Phase4DataRepository(db1);
      final stmt = NormalizedFinancialStatement(
        symbol: 'SCHAEFFLER',
        periodStart: '2024-01-01',
        periodEnd: '2024-12-31',
        periodType: FinancialPeriodType.fy,
        scope: FinancialScope.consolidated,
        currency: 'INR',
        unit: FinancialUnitScale.crore,
        source: 'nse_xbrl:1197320',
        fetchedAt: now,
        lineItems: const [
          FinancialLineItemInput(
            statementType: 'PNL',
            lineCode: 'REVENUE',
            displayLabel: 'Revenue from Operations',
            value: 2136.06,
          ),
        ],
      );
      expect(await repo1.saveFinancialStatement(stmt), 1);
      await db1.close();

      // Reopen SQLite file and confirm data + provenance survived intact.
      final db2 = AppDatabase(NativeDatabase(dbFile));
      final periods = await db2.select(db2.financialPeriods).get();
      final items = await db2.select(db2.financialLineItems).get();
      expect(periods.length, 1);
      expect(periods.first.source, 'nse_xbrl:1197320');
      expect(items.length, 1);
      expect(items.first.value, 2136.06);
      await db2.close();
    },
  );

  test('Corrupted cached XML is detected and deleted safely', () async {
    final tempDir = await Directory.systemTemp.createTemp('mt_xml_cache_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final cache = ResponseCache(rootDir: tempDir);
    await cache.put(
      source: 'xbrl_TEST_1',
      targetDate: '2024-12-31',
      url: 'https://example.test/filing.xml',
      bytes: Uint8List.fromList(utf8.encode('<xbrl><ok/></xbrl>')),
      fetchedAt: DateTime.utc(2026, 12, 29),
    );

    final binFile = File('${tempDir.path}/xbrl_TEST_1_2024-12-31.bin');
    await binFile.writeAsString('<corrupt');

    expect(await cache.get('xbrl_TEST_1', '2024-12-31'), isNull);
    expect(await binFile.exists(), isFalse);
  });

  test('Large multi-context XBRL parsing completes well under 500ms', () {
    final buf = StringBuffer()
      ..writeln(
        '<xbrli:xbrl xmlns:xbrli="http://www.xbrl.org/2003/instance" '
        'xmlns:iso4217="http://www.xbrl.org/2003/iso4217" '
        'xmlns:in-bse-fin="http://www.bseindia.com/xbrl/fin/2020-03-31/in-bse-fin">',
      )
      ..writeln(
        '<xbrli:context id="C1"><xbrli:entity><xbrli:identifier scheme="s">BIG</xbrli:identifier></xbrli:entity>'
        '<xbrli:period><xbrli:startDate>2024-10-01</xbrli:startDate><xbrli:endDate>2024-12-31</xbrli:endDate></xbrli:period></xbrli:context>',
      )
      ..writeln(
        '<xbrli:unit id="INR"><xbrli:measure>iso4217:INR</xbrli:measure></xbrli:unit>',
      );
    for (var i = 0; i < 400; i++) {
      buf.writeln(
        '<in-bse-fin:CustomFact$i contextRef="C1" unitRef="INR">$i.25</in-bse-fin:CustomFact$i>',
      );
    }
    buf.writeln('</xbrli:xbrl>');

    final sw = Stopwatch()..start();
    final doc = const XbrlParser().parseXml(buf.toString());
    sw.stop();

    expect(doc.facts.length, 400);
    expect(sw.elapsedMilliseconds, lessThan(500));
  });

  test(
    'SyncLogRepository stale recovery preserves healthy historical logs',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final logRepo = SyncLogRepository(db);
      final now = DateTime.utc(2026, 12, 29, 15);

      final okId = await logRepo.startLog(
        source: 'nse_bhavcopy',
        targetDate: '2026-12-28',
        startedAt: now.subtract(const Duration(hours: 24)),
      );
      await logRepo.finishLog(
        logId: okId,
        status: SyncStatus.success,
        recordsFetched: 100,
        recordsInserted: 100,
        recordsUpdated: 0,
        recordsRejected: 0,
        finishedAt: now.subtract(const Duration(hours: 24)),
      );

      final stuckId = await logRepo.startLog(
        source: 'nse_bhavcopy',
        targetDate: '2026-12-29',
        startedAt: now.subtract(const Duration(hours: 2)),
      );

      expect(await logRepo.recoverStaleRunningLogs(now: now), 1);

      final rows = await db.select(db.syncLogs).get();
      expect(
        rows.firstWhere((r) => r.id == okId).status,
        SyncStatus.success.dbValue,
      );
      expect(
        rows.firstWhere((r) => r.id == stuckId).status,
        SyncStatus.failed.dbValue,
      );
    },
  );
}
