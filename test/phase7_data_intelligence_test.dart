import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/network/http_client.dart';
import 'package:money_talks/core/network/network_config.dart';
import 'package:money_talks/data/adapters/nse/nse_corporate_actions_adapter.dart';
import 'package:money_talks/data/adapters/nse/nse_shareholding_adapter.dart';
import 'package:money_talks/domain/analytics/models/analytics_result.dart';
import 'package:money_talks/domain/services/data_intelligence/adjusted_price_engine.dart';
import 'package:money_talks/domain/services/data_intelligence/phase7_anomaly_detector.dart';
import 'package:money_talks/domain/services/data_intelligence/share_capital_valuation_service.dart';

void main() {
  test(
    'NseShareholdingAdapter parses real-shaped JSON and reconciles totals',
    () {
      const json = '''
[
  {
    "recordId": "216496",
    "symbol": "SUPREMEINF",
    "name": "Supreme Infrastructure India Limited",
    "isin": "INE550H01011",
    "date": "30-SEP-2026",
    "submissionDate": "18-DEC-2026",
    "pr_and_prgrp": "46.95",
    "public_val": "53.05",
    "employeeTrusts": "0",
    "revisedData": "N",
    "xbrl": "https://nsearchives.nseindia.in/corporate/xbrl/SHP_sample.xml"
  },
  {
    "recordId": "216496",
    "symbol": "SUPREMEINF",
    "date": "30-SEP-2026",
    "pr_and_prgrp": "46.95",
    "public_val": "53.05"
  },
  {
    "recordId": "999",
    "symbol": "BAD",
    "date": "30-SEP-2026",
    "pr_and_prgrp": "120.0",
    "public_val": "10.0"
  }
]
''';
      final adapter = NseShareholdingAdapter(
        httpClient: MoneyTalksHttpClient(
          dio: Dio(),
          config: const NetworkConfig(minRequestInterval: Duration.zero),
        ),
      );
      final parsed = adapter.parseJson(
        json,
        fetchedAt: DateTime.utc(2026, 12, 29),
      );
      final validated = adapter.validate(parsed, requestedDate: '2026-12-29');

      expect(validated.validRecords.length, 1);
      expect(validated.rejectedRecords.length, 2);
      final s = validated.validRecords.first;
      expect(s.isTotalReconciled(), isTrue);
      expect(s.quarterEnd, '2026-09-30');

      final prev = ShareholdingSnapshot(
        symbol: 'SUPREMEINF',
        companyName: 'Supreme',
        quarterEnd: '2026-06-30',
        recordId: '1',
        promoterPct: 45.0,
        publicPct: 55.0,
        employeeTrustPct: 0.0,
        isRevised: false,
        source: 'test',
        fetchedAt: DateTime.utc(2026, 7, 1),
      );
      expect(
        ShareholdingSnapshot.promoterChangePp(current: s, previous: prev),
        1.95,
      );
    },
  );

  test(
    'NseCorporateActionsAdapter parses dividend amount and rejects duplicates',
    () {
      const json = '''
[
  {
    "symbol": "CANFINHOME",
    "comp": "Can Fin Homes Limited",
    "isin": "INE477A01012",
    "exDate": "29-Dec-2026",
    "recDate": "29-Dec-2026",
    "faceVal": "2",
    "subject": "Interim Dividend - Rs 8.50 Per Share"
  },
  {
    "symbol": "CANFINHOME",
    "comp": "Can Fin Homes Limited",
    "exDate": "29-Dec-2026",
    "subject": "Interim Dividend - Rs 8.50 Per Share"
  }
]
''';
      final adapter = NseCorporateActionsAdapter(
        httpClient: MoneyTalksHttpClient(
          dio: Dio(),
          config: const NetworkConfig(minRequestInterval: Duration.zero),
        ),
      );
      final parsed = adapter.parseJson(
        json,
        fetchedAt: DateTime.utc(2026, 12, 29),
      );
      final validated = adapter.validate(parsed, requestedDate: '2026-12-29');

      expect(validated.validRecords.length, 1);
      expect(validated.rejectedRecords.length, 1);
      expect(validated.validRecords.first.actionType, 'DIVIDEND');
      expect(validated.validRecords.first.cashDividendPerShare, 8.5);
    },
  );

  test(
    'AdjustedPriceEngine preserves raw prices and prevents double application',
    () {
      const engine = AdjustedPriceEngine();
      final raw = [
        const PriceObservation(
          tradeDate: '2025-01-01',
          close: 1000,
          high: 1020,
          low: 980,
          volume: 100,
        ),
        const PriceObservation(
          tradeDate: '2025-01-05',
          close: 510,
          high: 520,
          low: 500,
          volume: 200,
        ),
      ];

      final splitF = AdjustedPriceEngine.splitFactor(
        oldFaceValue: 10,
        newFaceValue: 5,
      )!;
      final adjusted = engine.adjustSeries(
        rawObservations: raw,
        actions: [
          CorporateActionFactor(
            actionId: 'split_1',
            actionType: 'SPLIT',
            exDate: '2025-01-05',
            factor: splitF,
          ),
          // Duplicate actionId must NOT be applied twice.
          CorporateActionFactor(
            actionId: 'split_1',
            actionType: 'SPLIT',
            exDate: '2025-01-05',
            factor: splitF,
          ),
        ],
      );

      expect(raw.first.close, 1000); // Raw untouched!
      expect(adjusted.first.close, 500); // Adjusted once (NOT 250)
      expect(adjusted.first.volume, 200);
      expect(adjusted[1].close, 510);
    },
  );

  test(
    'Share capital derivation, TTM sum, FCF yield, and anomaly detection',
    () {
      const cap = ShareCapitalSnapshot(
        symbol: 'ALPHA',
        effectiveDate: '2026-09-30',
        faceValue: 2,
        paidUpCapitalCrore: 20,
      );
      expect(cap.isDerived, isTrue);
      expect(cap.derivedIssuedSharesCrore, 10.0);

      final mcap = Phase7ValuationCalculator.marketCapCrore(
        price: 500,
        sharesCrore: cap.effectiveSharesCrore,
      );
      expect(mcap, 5000.0);
      expect(
        Phase7ValuationCalculator.fcfYieldPct(
          freeCashFlowCrore: 250,
          marketCapCrore: mcap,
        ),
        5.0,
      );

      expect(Phase7ValuationCalculator.ttmSum([10, 12, 14, 16]), 52.0);
      expect(Phase7ValuationCalculator.ttmSum([10, 12, 14]), isNull);

      final jump = Phase7AnomalyDetector.checkShareCountJump(
        symbol: 'ALPHA',
        previousSharesCrore: 10,
        currentSharesCrore: 15,
      );
      expect(jump?.code, 'UNEXPLAINED_SHARE_COUNT_JUMP');
    },
  );
}
