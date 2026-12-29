import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/network/http_client.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/adapters/nse/nse_financial_results_adapter.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_extractor_adapter.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_models.dart';
import 'package:money_talks/data/repositories/phase4_data_repository.dart';
import 'package:money_talks/domain/services/xbrl_batch_ingestion_service.dart';
import 'package:money_talks/domain/services/xbrl_resume_cursor.dart';

class _StubExtractor extends XbrlExtractorAdapter {
  _StubExtractor({required this.failSeqs, required super.httpClient});
  final Set<String> failSeqs;
  final List<String> fetched = [];

  @override
  Future<XbrlExtractionResult> extractFromFiling(
    NseFinancialResultFiling filing, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    fetched.add(filing.seqNumber);
    if (failSeqs.contains(filing.seqNumber)) {
      throw StateError('Temporary failure for ${filing.seqNumber}');
    }
    return XbrlExtractionResult(
      statement: NormalizedFinancialStatement(
        symbol: filing.symbol,
        periodStart: filing.periodStart,
        periodEnd: filing.periodEnd,
        periodType: filing.periodType,
        scope: filing.scope,
        currency: 'INR',
        unit: FinancialUnitScale.crore,
        isAudited: false,
        source: 'nse_xbrl',
        fetchedAt: DateTime.utc(2025, 2, 1),
        lineItems: [
          FinancialLineItemInput(
            statementType: 'PNL',
            lineCode: 'REVENUE',
            displayLabel: 'Revenue from Operations',
            value: filing.seqNumber == '1191885' ? 5927.38 : 5207.29,
          ),
        ],
      ),
      mappedFacts: const [],
      unmappedConcepts: const [],
      validationFindings: const [],
      overallValidation: FinancialValidationStatus.valid,
      duplicateFactCount: 0,
      malformedFactCount: 0,
    );
  }
}

void main() {
  NseFinancialResultFiling mk(String seq, String url) =>
      NseFinancialResultFiling(
        seqNumber: seq,
        symbol: 'ACC',
        companyName: 'ACC Limited',
        periodStart: '2024-10-01',
        periodEnd: '2024-12-31',
        periodType: FinancialPeriodType.q3,
        scope: FinancialScope.consolidated,
        isAudited: false,
        isRevised: false,
        filingDate: seq == '1191885' ? '2025-01-31 18:45' : '2025-01-28 11:50',
        xbrlUrl: url,
      );

  test(
    'Persists cursor across DB reopen, skips completed filings, retries failed ones, and recovers from corrupt cursor',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('mt_p107_');
      final dbFile = File('${tempDir.path}/p107.sqlite');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final httpClient = MoneyTalksHttpClient();
      addTearDown(httpClient.close);

      final filings = [
        mk('1190839', 'https://example.com/1190839.xml'),
        mk('FAIL_TEMP', 'https://example.com/fail.xml'),
        mk('1191885', 'https://example.com/1191885.xml'),
      ];

      // Run 1: batch of 2 -> 1190839 succeeds, FAIL_TEMP fails, 1191885 remains
      var db = AppDatabase(NativeDatabase(dbFile));
      var ext1 = _StubExtractor(
        failSeqs: {'FAIL_TEMP'},
        httpClient: httpClient,
      );
      final svc1 = XbrlBatchIngestionService(
        extractor: ext1,
        repository: Phase4DataRepository(db),
        cursorStore: XbrlResumeCursorStore(db),
        defaultMaxBatchSize: 2,
      );
      final r1 = await svc1.ingestBatch(filings);
      expect(r1.succeeded, 1);
      expect(r1.failed, 1);
      expect(r1.remainingCount, 2); // FAIL_TEMP + 1191885
      expect(ext1.fetched, ['1190839', 'FAIL_TEMP']);
      await db.close();

      // Reopen DB (simulating app restart / force-stop)
      db = AppDatabase(NativeDatabase(dbFile));
      final loaded = await XbrlResumeCursorStore(
        db,
      ).load(expectedSelectionKey: 'quarterly_default');
      expect(loaded, isNotNull);
      expect(loaded!.lastSuccessfulSeq, '1190839');
      expect(loaded.completedSeqs, contains('1190839'));
      expect(loaded.status, XbrlJobStatus.paused);

      // Run 2: FAIL_TEMP now succeeds; 1190839 MUST NOT be redownloaded!
      final ext2 = _StubExtractor(failSeqs: {}, httpClient: httpClient);
      final svc2 = XbrlBatchIngestionService(
        extractor: ext2,
        repository: Phase4DataRepository(db),
        cursorStore: XbrlResumeCursorStore(db),
        defaultMaxBatchSize: 5,
      );
      final r2 = await svc2.ingestBatch(filings);
      expect(ext2.fetched, ['FAIL_TEMP', '1191885']);
      expect(r2.remainingCount, 0);

      final finalCursor = await XbrlResumeCursorStore(
        db,
      ).load(expectedSelectionKey: 'quarterly_default');
      expect(finalCursor?.status, XbrlJobStatus.completed);

      // All 3 filings persisted separately with zero duplicates
      final periods = await db.select(db.financialPeriods).get();
      expect(periods.length, 3);

      // Corrupted cursor JSON recovers safely without deleting financial data
      await db
          .into(db.appMetadata)
          .insertOnConflictUpdate(
            AppMetadataCompanion.insert(
              key: XbrlResumeCursorStore.metadataKey,
              value: '{corrupt-json',
            ),
          );
      expect(await XbrlResumeCursorStore(db).load(), isNull);
      expect((await db.select(db.financialPeriods).get()).length, 3);

      await db.close();
    },
  );
}
