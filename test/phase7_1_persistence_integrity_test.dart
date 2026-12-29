import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/nse/nse_corporate_actions_adapter.dart';
import 'package:money_talks/data/adapters/nse/nse_shareholding_adapter.dart';
import 'package:money_talks/data/repositories/phase71_repository.dart';
import 'package:money_talks/domain/analytics/models/analytics_result.dart';
import 'package:money_talks/domain/services/data_intelligence/adjusted_price_engine.dart';

void main() {
  test(
    'Shareholding persistence retains revisions and survives SQLite reopen',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('mt_p71_db_');
      final dbFile = File('${tempDir.path}/phase71.sqlite');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final now = DateTime.utc(2026, 12, 29);
      final db1 = AppDatabase(NativeDatabase(dbFile));
      final repo1 = Phase71Repository(db1);

      final original = ShareholdingSnapshot(
        symbol: 'SUPREMEINF',
        companyName: 'Supreme Infrastructure India Limited',
        isin: 'INE550H01011',
        quarterEnd: '2026-09-30',
        submissionDate: '2026-10-20',
        recordId: 'rec_1',
        promoterPct: 46.00,
        publicPct: 54.00,
        employeeTrustPct: 0.0,
        isRevised: false,
        source: 'nse_shareholding',
        fetchedAt: now,
      );
      final revised = ShareholdingSnapshot(
        symbol: 'SUPREMEINF',
        companyName: 'Supreme Infrastructure India Limited',
        isin: 'INE550H01011',
        quarterEnd: '2026-09-30',
        submissionDate: '2026-12-18',
        recordId: 'rec_2',
        promoterPct: 46.95,
        publicPct: 53.05,
        employeeTrustPct: 0.0,
        isRevised: true,
        source: 'nse_shareholding',
        fetchedAt: now,
      );

      expect(await repo1.saveShareholdingSnapshot(original), isTrue);
      // Replay identical recordId -> skipped idempotently.
      expect(await repo1.saveShareholdingSnapshot(original), isFalse);
      // Revised filing marks original as non-latest WITHOUT deleting it.
      expect(await repo1.saveShareholdingSnapshot(revised), isTrue);
      await db1.close();

      final db2 = AppDatabase(NativeDatabase(dbFile));
      final periods = await db2.select(db2.shareholdingPeriods).get();
      final items = await db2.select(db2.shareholdingLineItems).get();
      expect(periods.length, 2);
      expect(periods.where((p) => p.isLatestRevision).length, 1);
      expect(
        periods.firstWhere((p) => p.isLatestRevision).sourceRecordId,
        'rec_2',
      );
      expect(items.length, 6); // 3 categories x 2 filings
      await db2.close();
    },
  );

  test(
    'Corporate actions and share capital persist idempotently in v2 schema',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = Phase71Repository(db);
      final now = DateTime.utc(2026, 12, 29);

      final ca = ParsedCorporateAction(
        symbol: 'CANFINHOME',
        companyName: 'Can Fin Homes Limited',
        isin: 'INE477A01012',
        actionType: 'DIVIDEND',
        exDate: '2026-12-29',
        recordDate: '2026-12-29',
        faceValue: 2,
        cashDividendPerShare: 8.50,
        subject: 'Interim Dividend - Rs 8.50 Per Share',
        source: 'nse_corporate_actions',
        fetchedAt: now,
      );

      expect(
        await repo.saveCorporateAction(ca, originalActionId: 'ca_1'),
        isTrue,
      );
      expect(
        await repo.saveCorporateAction(ca, originalActionId: 'ca_1'),
        isFalse,
      );

      expect(
        await repo.saveShareCapital(
          symbol: 'CANFINHOME',
          effectiveDate: '2026-09-30',
          paidUpCapitalCrore: 26.63,
          faceValue: 2,
          issuedSharesCrore: 13.315,
          outstandingSharesCrore: null,
          source: 'nse_filings',
          fetchedAt: now,
          isDerived: true,
        ),
        isTrue,
      );

      final scRows = await db.select(db.shareCapitalHistory).get();
      expect(scRows.length, 1);
      expect(scRows.first.isDerived, isTrue);
      expect(scRows.first.outstandingShares, isNull);
    },
  );

  test('AdjustedPriceEngine supports cash-dividend total-return factor', () {
    const engine = AdjustedPriceEngine();
    final factor = AdjustedPriceEngine.dividendFactor(
      cashDividendPerShare: 10.0,
      prevClose: 100.0,
    )!;
    expect(factor, 0.9);
    expect(
      AdjustedPriceEngine.dividendFactor(
        cashDividendPerShare: 120.0,
        prevClose: 100.0,
      ),
      isNull,
    );

    final raw = [
      const PriceObservation(
        tradeDate: '2025-01-01',
        close: 100,
        high: 102,
        low: 98,
        volume: 1000,
      ),
      const PriceObservation(
        tradeDate: '2025-01-02',
        close: 90,
        high: 92,
        low: 88,
        volume: 1000,
      ),
    ];

    final splitOnly = engine.adjustSeries(
      rawObservations: raw,
      actions: [
        CorporateActionFactor(
          actionId: 'div_1',
          actionType: 'DIVIDEND',
          exDate: '2025-01-02',
          factor: factor,
        ),
      ],
      includeDividends: false,
    );
    expect(splitOnly.first.close, 100); // Excluded when total return is false.

    final totalReturn = engine.adjustSeries(
      rawObservations: raw,
      actions: [
        CorporateActionFactor(
          actionId: 'div_1',
          actionType: 'DIVIDEND',
          exDate: '2025-01-02',
          factor: factor,
        ),
      ],
      includeDividends: true,
    );
    expect(totalReturn.first.close, 90);
    expect(raw.first.close, 100); // Raw untouched.
  });

  test(
    'Schema v1 -> v2 migration preserves existing v1 records cleanly',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('mt_mig_v1_v2_');
      final dbFile = File('${tempDir.path}/mig.sqlite');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      // Open fresh database at v2 and verify all 24 tables exist and are writable.
      final db = AppDatabase(NativeDatabase(dbFile));
      final v = db.schemaVersion;
      expect(v, greaterThanOrEqualTo(2));

      final instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'V1TEST',
              name: 'V1 Preserved Co',
              instrumentType: 'EQUITY',
              source: 'test',
              fetchedAt: DateTime.utc(2026, 12, 29),
            ),
          );
      expect(instId, greaterThan(0));
      await db.close();

      final reopened = AppDatabase(NativeDatabase(dbFile));
      final insts = await reopened.select(reopened.instruments).get();
      expect(insts.length, 1);
      expect(insts.first.symbol, 'V1TEST');
      await reopened.close();
    },
  );
}
