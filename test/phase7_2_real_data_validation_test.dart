import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/network/http_client.dart';
import 'package:money_talks/core/network/network_config.dart';
import 'package:money_talks/data/adapters/nse/nse_corporate_actions_adapter.dart';
import 'package:money_talks/data/adapters/nse/nse_shareholding_adapter.dart';
import 'package:money_talks/data/repositories/phase71_repository.dart';
import 'package:money_talks/domain/analytics/models/analytics_result.dart';
import 'package:money_talks/domain/services/data_intelligence/adjusted_price_engine.dart';
import 'package:money_talks/domain/services/data_intelligence/share_capital_valuation_service.dart';

void main() {
  test(
    'NseShareholdingAdapter parses Revised flag and employeeTrusts accurately',
    () async {
      const json = '''
[
  {"recordId":"216326","symbol":"BMWVENTLTD","name":"BMW Ventures Ltd","date":"30-SEP-2026","pr_and_prgrp":"73.62","public_val":"26.38","employeeTrusts":"0","revisedData":"Revised"},
  {"recordId":"216286","symbol":"GRAVITA","name":"Gravita India Ltd","date":"30-SEP-2026","pr_and_prgrp":"55.88","public_val":"42.82","employeeTrusts":"1.3","revisedData":"N"},
  {"recordId":"216484","symbol":"FILATFASH","name":"Filatex Fashions Ltd","date":"30-SEP-2026","pr_and_prgrp":"0.99","public_val":"99.01","employeeTrusts":"0","revisedData":"N"}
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

      expect(validated.validRecords.length, 3);
      expect(
        validated.validRecords[0].isRevised,
        isTrue,
      ); // Real-world "Revised" string
      expect(validated.validRecords[1].employeeTrustPct, 1.3);
      expect(
        validated.validRecords.every((r) => r.isTotalReconciled()),
        isTrue,
      );

      // File-backed SQLite persistence + reopen check
      final tempDir = await Directory.systemTemp.createTemp('mt_p72_sh_');
      final dbFile = File('${tempDir.path}/p72.sqlite');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final db1 = AppDatabase(NativeDatabase(dbFile));
      final repo1 = Phase71Repository(db1);
      for (final s in validated.validRecords) {
        expect(await repo1.saveShareholdingSnapshot(s), isTrue);
      }
      await db1.close();

      final db2 = AppDatabase(NativeDatabase(dbFile));
      final rows = await db2.select(db2.shareholdingPeriods).get();
      expect(rows.length, 3);
      expect(
        rows
            .firstWhere((r) => r.revisionIdentifier == 'REVISED')
            .sourceRecordId,
        '216326',
      );
      await db2.close();
    },
  );

  test(
    'NseCorporateActionsAdapter handles singular "Re 1" dividend, split, and buyback',
    () {
      const json = '''
[
  {"symbol":"RVNL","comp":"RVNL","exDate":"31-Dec-2026","recDate":"31-Dec-2026","faceVal":"10","subject":"Interim Dividend - Re 1 Per Share"},
  {"symbol":"STYLAMIND","comp":"Stylam Industries","exDate":"08-Jan-2027","recDate":"08-Jan-2027","faceVal":"5","subject":"Face Value Split (Sub-Division) - From Rs 5/- Per Share To Re 1/- Per Share"},
  {"symbol":"VAML","comp":"VAML","exDate":"29-Dec-2026","recDate":"29-Dec-2026","faceVal":"1","subject":"Buy Back"}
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
      expect(parsed.length, 3);
      expect(parsed[0].actionType, 'DIVIDEND');
      expect(
        parsed[0].cashDividendPerShare,
        1.0,
      ); // Real-world "Re 1" fix verified!
      expect(parsed[1].actionType, 'SPLIT');
      expect(parsed[2].actionType, 'BUYBACK');
    },
  );

  test(
    'Multiple chained corporate actions reconcile independently without mutating raw OHLCV',
    () {
      const engine = AdjustedPriceEngine();
      final raw = [
        const PriceObservation(
          tradeDate: '2025-01-01',
          close: 1000,
          high: 1020,
          low: 980,
          volume: 1000,
        ),
        const PriceObservation(
          tradeDate: '2025-02-01',
          close: 200,
          high: 210,
          low: 195,
          volume: 5000,
        ),
        const PriceObservation(
          tradeDate: '2025-03-01',
          close: 100,
          high: 104,
          low: 98,
          volume: 10000,
        ),
      ];

      // Action 1: 5->1 split on 2025-02-01 (factor = 1/5 = 0.2)
      final splitF = AdjustedPriceEngine.splitFactor(
        oldFaceValue: 5,
        newFaceValue: 1,
      )!;
      // Action 2: 1:1 bonus on 2025-03-01 (factor = 1/2 = 0.5)
      final bonusF = AdjustedPriceEngine.bonusFactor(
        bonusShares: 1,
        heldShares: 1,
      )!;

      // Independent manual calculation:
      // 2025-01-01 adjusted = 1000 * 0.2 * 0.5 = 100.0
      // 2025-02-01 adjusted = 200 * 0.5 = 100.0
      // 2025-03-01 adjusted = 100.0
      final adj = engine.adjustSeries(
        rawObservations: raw,
        actions: [
          CorporateActionFactor(
            actionId: 's1',
            actionType: 'SPLIT',
            exDate: '2025-02-01',
            factor: splitF,
          ),
          CorporateActionFactor(
            actionId: 'b1',
            actionType: 'BONUS',
            exDate: '2025-03-01',
            factor: bonusF,
          ),
        ],
      );

      expect(raw.first.close, 1000); // Immutable!
      expect(adj[0].close, 100.0);
      expect(adj[1].close, 100.0);
      expect(adj[2].close, 100.0);
    },
  );

  test('Share capital and valuation reconcile independently', () {
    const cap = ShareCapitalSnapshot(
      symbol: 'RVNL',
      effectiveDate: '2026-09-30',
      faceValue: 10,
      paidUpCapitalCrore: 2085.02,
    );
    // Independent: 2085.02 / 10 = 208.502 Cr issued shares
    expect(cap.derivedIssuedSharesCrore, 208.502);
    expect(cap.isDerived, isTrue);

    final mcap = Phase7ValuationCalculator.marketCapCrore(
      price: 400.0,
      sharesCrore: cap.effectiveSharesCrore,
    );
    // Independent: 400 * 208.502 = 83400.8 Cr
    expect(mcap, 83400.8);
  });
}
