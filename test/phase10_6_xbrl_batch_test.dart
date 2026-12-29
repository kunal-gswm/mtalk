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

class _FakeExtractor extends XbrlExtractorAdapter {
  _FakeExtractor({required this.failSeqs, required super.httpClient});
  final Set<String> failSeqs;
  final List<String> calls = [];

  @override
  Future<XbrlExtractionResult> extractFromFiling(
    NseFinancialResultFiling filing, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    calls.add(filing.seqNumber);
    if (failSeqs.contains(filing.seqNumber)) {
      throw StateError('Simulated download failure for ${filing.seqNumber}');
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
        isAudited: filing.isAudited,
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
      unmappedConcepts: filing.seqNumber == 'PARTIAL'
          ? const ['CustomExtensionConcept']
          : const [],
      validationFindings: const [],
      overallValidation: FinancialValidationStatus.valid,
      duplicateFactCount: 0,
      malformedFactCount: 0,
      selectedContextId: 'OneD',
    );
  }
}

void main() {
  NseFinancialResultFiling mkFiling(String seq, String? url) {
    return NseFinancialResultFiling(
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
  }

  test(
    'Skips placeholder /-, respects maxBatchSize, continues after failure, and persists ACC revisions separately',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => db.close());

      final httpClient = MoneyTalksHttpClient();
      addTearDown(httpClient.close);

      final repo = Phase4DataRepository(db);
      final extractor = _FakeExtractor(
        failSeqs: {'FAIL1'},
        httpClient: httpClient,
      );
      final service = XbrlBatchIngestionService(
        extractor: extractor,
        repository: repo,
        defaultMaxBatchSize: 4,
      );

      final report = await service.ingestBatch([
        mkFiling('SKIP1', 'https://nsearchives.nseindia.in/corporate/xbrl/-'),
        mkFiling('1190839', 'https://example.com/orig.xml'),
        mkFiling('FAIL1', 'https://example.com/fail.xml'),
        mkFiling('1191885', 'https://example.com/rev.xml'),
        mkFiling('PARTIAL', 'https://example.com/partial.xml'),
        mkFiling('LATER1', 'https://example.com/later.xml'),
      ]);

      expect(report.skipped, 1);
      expect(report.succeeded, 2); // 1190839 + 1191885
      expect(report.failed, 1); // FAIL1
      expect(report.partial, 1); // PARTIAL
      expect(report.remainingCount, 2); // FAIL1 (retryable) + LATER1 left for next batch
      expect(extractor.calls, ['1190839', 'FAIL1', '1191885', 'PARTIAL']);

      final periods = await db.select(db.financialPeriods).get();
      expect(
        periods.length,
        3,
      ); // 1190839, 1191885, PARTIAL coexist separately!
      final orig = periods.firstWhere((p) => p.revisionIdentifier == '1190839');
      final rev = periods.firstWhere((p) => p.revisionIdentifier == '1191885');
      expect(orig.availabilityDateConfidence, 'EXCHANGE_PUBLICATION_TS');
      expect(rev.availabilityDateConfidence, 'EXCHANGE_PUBLICATION_TS');
      expect(orig.filingDate, '2025-01-28');
      expect(rev.filingDate, '2025-01-31');

      final items = await db.select(db.financialLineItems).get();
      expect(items.firstWhere((i) => i.periodId == orig.id).value, 5207.29);
      expect(items.firstWhere((i) => i.periodId == rev.id).value, 5927.38);

      // CancelToken stops batch cleanly
      final token = CancelToken()..cancel();
      final cancelled = await service.ingestBatch([
        mkFiling('LATER1', 'https://example.com/later.xml'),
      ], cancelToken: token);
      expect(cancelled.cancelled, isTrue);
      expect(cancelled.items, isEmpty);
    },
  );
}
