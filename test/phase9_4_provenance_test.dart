import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/repositories/company_intelligence_repository.dart';
import 'package:money_talks/domain/services/company_intelligence/point_in_time_financial_service.dart';

void main() {
  group('Phase 9.4 — PointInTimeFinancialService', () {
    const svc = PointInTimeFinancialService();

    test('Revision is invisible until its own verified availability date', () {
      final orig = const PointInTimeFilingRecord(
        periodId: 1,
        periodEnd: '2026-03-31',
        periodType: 'FY',
        scope: FinancialScope.consolidated,
        currency: 'INR',
        unit: 'CRORE',
        revisionIdentifier: '1',
        availabilityDateConfidence: AvailabilityDateConfidence.filingDate,
        filingDate: '2026-05-10',
        lineItems: {'PAT': 100.0},
      );
      final revised = const PointInTimeFilingRecord(
        periodId: 2,
        periodEnd: '2026-03-31',
        periodType: 'FY',
        scope: FinancialScope.consolidated,
        currency: 'INR',
        unit: 'CRORE',
        revisionIdentifier: '2',
        availabilityDateConfidence:
            AvailabilityDateConfidence.exchangePublicationTs,
        publicationTimestamp: '2026-06-20T18:30:00Z',
        lineItems: {'PAT': 92.0},
      );

      // Before original filing
      expect(
        svc.selectFilingAsOf(
          filings: [orig, revised],
          asOfDate: '2026-05-09',
          scope: FinancialScope.consolidated,
          periodType: 'FY',
        ),
        isNull,
      );
      // After original, before revision -> sees original PAT = 100
      final beforeRev = svc.selectFilingAsOf(
        filings: [orig, revised],
        asOfDate: '2026-06-19',
        scope: FinancialScope.consolidated,
        periodType: 'FY',
      );
      expect(beforeRev?.periodId, 1);
      expect(beforeRev?.lineItems['PAT'], 100.0);

      // On revision publication date -> sees revised PAT = 92
      final onRev = svc.selectFilingAsOf(
        filings: [orig, revised],
        asOfDate: '2026-06-20',
        scope: FinancialScope.consolidated,
        periodType: 'FY',
      );
      expect(onRev?.periodId, 2);
      expect(onRev?.lineItems['PAT'], 92.0);
    });

    test('Unknown confidence strictly excludes filing even if date is set', () {
      const unknown = PointInTimeFilingRecord(
        periodId: 3,
        periodEnd: '2026-03-31',
        periodType: 'FY',
        scope: FinancialScope.consolidated,
        currency: 'INR',
        unit: 'CRORE',
        revisionIdentifier: '1',
        availabilityDateConfidence: AvailabilityDateConfidence.unknown,
        filingDate: '2026-03-31', // must be ignored when UNKNOWN
      );
      expect(unknown.effectiveAvailableDate, isNull);
      expect(
        svc.selectFilingAsOf(
          filings: [unknown],
          asOfDate: '2026-12-31',
          scope: FinancialScope.consolidated,
          periodType: 'FY',
        ),
        isNull,
      );
    });

    test('Historical share capital requires filingDate <= asOfDate', () {
      final res = svc.selectShareCapitalAsOf(
        records: const [
          PointInTimeShareCapitalRecord(
            effectiveDate: '2025-03-31',
            filingDate: '2025-05-01',
            outstandingShares: 10.0,
          ),
          PointInTimeShareCapitalRecord(
            effectiveDate: '2026-03-31',
            filingDate: '2026-05-15',
            outstandingShares: 20.0, // after 1:1 bonus
          ),
        ],
        asOfDate: '2026-05-01',
      );
      expect(res?.outstandingShares, 10.0);
    });
  });

  group('Phase 9.4 — Drift v3 -> v4 Migration & Provenance', () {
    test(
      'Preserves v3 financial_periods with NULL filingDate and persists verified v4 metadata',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('mt_v3_v4_');
        final dbFile = File('${tempDir.path}/mig_v3_v4.sqlite');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final now = DateTime.now().toUtc();
        // Create v4 DB, insert equity, drop v4 columns by recreating v3 financial_periods table,
        // insert legacy v3 row, set user_version = 3, reopen as v4.
        var db = AppDatabase(NativeDatabase(dbFile));
        final instId = await db
            .into(db.instruments)
            .insert(
              InstrumentsCompanion.insert(
                exchange: 'NSE',
                symbol: 'MIGCO',
                name: 'Migration Co',
                instrumentType: 'EQUITY',
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
        await db.customStatement('DROP TABLE IF EXISTS financial_line_items');
        await db.customStatement('DROP TABLE IF EXISTS financial_periods');
        await db.customStatement('''
        CREATE TABLE financial_periods (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          instrument_id INTEGER NOT NULL REFERENCES instruments(id),
          period_start TEXT,
          period_end TEXT NOT NULL,
          period_type TEXT NOT NULL,
          scope TEXT NOT NULL,
          currency TEXT NOT NULL DEFAULT 'INR',
          unit TEXT NOT NULL DEFAULT 'CRORE',
          is_audited INTEGER NOT NULL DEFAULT 0,
          source TEXT NOT NULL,
          fetched_at INTEGER NOT NULL,
          UNIQUE(instrument_id, period_end, period_type, scope, source)
        )
      ''');
        await db.customStatement('''
        CREATE TABLE financial_line_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          period_id INTEGER NOT NULL REFERENCES financial_periods(id),
          statement_type TEXT NOT NULL,
          line_code TEXT NOT NULL,
          display_label TEXT NOT NULL,
          value REAL NOT NULL,
          currency TEXT NOT NULL DEFAULT 'INR',
          unit TEXT NOT NULL DEFAULT 'CRORE',
          source TEXT NOT NULL,
          fetched_at INTEGER NOT NULL,
          UNIQUE(period_id, statement_type, line_code)
        )
      ''');
        await db.customStatement(
          "INSERT INTO financial_periods (instrument_id, period_end, period_type, scope, source, fetched_at) "
          "VALUES ($instId, '2025-03-31', 'FY', 'CONSOLIDATED', 'legacy_v3', ${now.millisecondsSinceEpoch ~/ 1000})",
        );
        await db.customStatement('PRAGMA user_version = 3');
        await db.close();

        // Reopen -> triggers onUpgrade(3 -> 4)
        db = AppDatabase(NativeDatabase(dbFile));
        final rows = await db.select(db.financialPeriods).get();
        expect(rows.length, 1);
        expect(
          rows.single.filingDate,
          isNull,
        ); // preserved as NULL, never periodEnd
        expect(rows.single.availabilityDateConfidence, 'UNKNOWN');

        // Insert a verified v4 filing and verify repository exposes filingDate
        await db
            .into(db.financialPeriods)
            .insert(
              FinancialPeriodsCompanion.insert(
                instrumentId: instId,
                periodEnd: '2026-03-31',
                periodType: 'FY',
                scope: 'CONSOLIDATED',
                source: 'nse_financial_results',
                fetchedAt: now,
                filingDate: const Value('2026-05-15'),
                sourceAnnouncementId: const Value('SEQ123'),
                sourceUrl: const Value(
                  'https://nsearchives.nseindia.in/corporate/xbrl/sample.xml',
                ),
                availabilityDateConfidence: const Value('FILING_DATE'),
              ),
            );

        final ws = await CompanyIntelligenceRepository(
          db,
        ).loadWorkspace('MIGCO');
        expect(ws, isNotNull);
        final fy26 = ws!.periods.firstWhere((p) => p.periodEnd == '2026-03-31');
        final fy25 = ws.periods.firstWhere((p) => p.periodEnd == '2025-03-31');
        expect(fy26.filingDate, '2026-05-15');
        expect(fy25.filingDate, isNull);

        await db.close();
      },
    );
  });
}
