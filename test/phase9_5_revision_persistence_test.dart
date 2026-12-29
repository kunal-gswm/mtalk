import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/domain/services/company_intelligence/point_in_time_financial_service.dart';

void main() {
  group('Phase 9.5 — Drift v4 -> v5 Revision-Safe Migration', () {
    test(
      'Preserves v4 rows + FKs and allows multiple revisions to coexist',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('mt_v4_v5_');
        final dbFile = File('${tempDir.path}/mig_v4_v5.sqlite');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final now = DateTime.now().toUtc();
        var db = AppDatabase(NativeDatabase(dbFile));
        final instId = await db
            .into(db.instruments)
            .insert(
              InstrumentsCompanion.insert(
                exchange: 'NSE',
                symbol: 'ACC',
                name: 'ACC Limited',
                instrumentType: 'EQUITY',
                source: 'nse_financial_results',
                fetchedAt: now,
              ),
            );

        // Recreate exact v4 financial_periods table (without revision_identifier in UNIQUE).
        await db.customStatement('PRAGMA foreign_keys = OFF');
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
            filing_date TEXT,
            publication_timestamp TEXT,
            source_announcement_id TEXT,
            source_url TEXT,
            revision_identifier TEXT NOT NULL DEFAULT '1',
            availability_date_confidence TEXT NOT NULL DEFAULT 'UNKNOWN',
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
        await db.customStatement('''
          INSERT INTO financial_periods (
            id, instrument_id, period_end, period_type, scope, source,
            fetched_at, filing_date, publication_timestamp,
            source_announcement_id, revision_identifier, availability_date_confidence
          ) VALUES (
            1, $instId, '2024-12-31', 'Q3', 'CONSOLIDATED',
            'nse_financial_results', ${now.millisecondsSinceEpoch ~/ 1000},
            '2025-01-28', '2025-01-28T11:50:47', '1190839', '1190839',
            'EXCHANGE_PUBLICATION_TS'
          )
        ''');
        await db.customStatement('''
          INSERT INTO financial_line_items (
            period_id, statement_type, line_code, display_label, value, source, fetched_at
          ) VALUES (
            1, 'PNL', 'PAT', 'Profit After Tax', 100.0,
            'nse_financial_results', ${now.millisecondsSinceEpoch ~/ 1000}
          )
        ''');
        await db.customStatement('PRAGMA user_version = 4');
        await db.customStatement('PRAGMA foreign_keys = ON');
        await db.close();

        // Reopen -> triggers onUpgrade(4 -> 5)
        db = AppDatabase(NativeDatabase(dbFile));
        final rev2Id = await db
            .into(db.financialPeriods)
            .insert(
              FinancialPeriodsCompanion.insert(
                instrumentId: instId,
                periodEnd: '2024-12-31',
                periodType: 'Q3',
                scope: 'CONSOLIDATED',
                source: 'nse_financial_results',
                fetchedAt: now,
                filingDate: const Value('2025-01-31'),
                publicationTimestamp: const Value('2025-01-31T18:45:17'),
                sourceAnnouncementId: const Value('1191885'),
                revisionIdentifier: const Value('1191885'),
                availabilityDateConfidence: const Value(
                  'EXCHANGE_PUBLICATION_TS',
                ),
              ),
            );
        await db
            .into(db.financialLineItems)
            .insert(
              FinancialLineItemsCompanion.insert(
                periodId: rev2Id,
                statementType: 'PNL',
                lineCode: 'PAT',
                displayLabel: 'Profit After Tax',
                value: 105.0,
                source: 'nse_financial_results',
                fetchedAt: now,
              ),
            );

        // Duplicate of same revision MUST fail UNIQUE constraint
        await expectLater(
          () => db
              .into(db.financialPeriods)
              .insert(
                FinancialPeriodsCompanion.insert(
                  instrumentId: instId,
                  periodEnd: '2024-12-31',
                  periodType: 'Q3',
                  scope: 'CONSOLIDATED',
                  source: 'nse_financial_results',
                  fetchedAt: now,
                  revisionIdentifier: const Value('1191885'),
                ),
              ),
          throwsA(isA<SqliteException>()),
        );

        await db.close();

        // Reopen and verify both revisions & separate line items persist intact
        db = AppDatabase(NativeDatabase(dbFile));
        final periods = await db.select(db.financialPeriods).get();
        expect(periods.length, 2);
        final items = await db.select(db.financialLineItems).get();
        expect(items.length, 2);
        expect(items.firstWhere((i) => i.periodId == 1).value, 100.0);
        expect(items.firstWhere((i) => i.periodId == rev2Id).value, 105.0);
        await db.close();
      },
    );
  });

  group('Phase 9.5 — Temporal Revision Selection & Tie Ambiguity', () {
    const svc = PointInTimeFinancialService();

    test(
      'Orders by availability date/timestamp, never lexicographic revision ID',
      () {
        final r2 = const PointInTimeFilingRecord(
          periodId: 1,
          periodEnd: '2024-12-31',
          periodType: 'Q3',
          scope: FinancialScope.consolidated,
          currency: 'INR',
          unit: 'CRORE',
          revisionIdentifier: '2',
          availabilityDateConfidence:
              AvailabilityDateConfidence.exchangePublicationTs,
          publicationTimestamp: '2025-01-28T11:50:47',
        );
        final r10 = const PointInTimeFilingRecord(
          periodId: 2,
          periodEnd: '2024-12-31',
          periodType: 'Q3',
          scope: FinancialScope.consolidated,
          currency: 'INR',
          unit: 'CRORE',
          revisionIdentifier: '10',
          availabilityDateConfidence:
              AvailabilityDateConfidence.exchangePublicationTs,
          publicationTimestamp: '2025-01-31T18:45:17',
        );

        // On Jan 29, only r2 is visible
        expect(
          svc
              .selectFilingWithDiagnostics(
                filings: [r10, r2],
                asOfDate: '2025-01-29',
                scope: FinancialScope.consolidated,
                periodType: 'Q3',
              )
              .selected
              ?.revisionIdentifier,
          '2',
        );
        // On Feb 01, r10 is selected via timestamp (NOT lexicographic '10' < '2')
        final res = svc.selectFilingWithDiagnostics(
          filings: [r10, r2],
          asOfDate: '2025-02-01',
          scope: FinancialScope.consolidated,
          periodType: 'Q3',
        );
        expect(res.selected?.revisionIdentifier, '10');
        expect(res.hasAmbiguousTie, isFalse);
      },
    );

    test(
      'Flags ambiguous tie when two revisions share exact availability date',
      () {
        const a = PointInTimeFilingRecord(
          periodId: 1,
          periodEnd: '2024-12-31',
          periodType: 'Q3',
          scope: FinancialScope.consolidated,
          currency: 'INR',
          unit: 'CRORE',
          revisionIdentifier: 'R1',
          availabilityDateConfidence: AvailabilityDateConfidence.filingDate,
          filingDate: '2025-01-31',
        );
        const b = PointInTimeFilingRecord(
          periodId: 2,
          periodEnd: '2024-12-31',
          periodType: 'Q3',
          scope: FinancialScope.consolidated,
          currency: 'INR',
          unit: 'CRORE',
          revisionIdentifier: 'R2',
          availabilityDateConfidence: AvailabilityDateConfidence.filingDate,
          filingDate: '2025-01-31',
        );
        final res = svc.selectFilingWithDiagnostics(
          filings: [a, b],
          asOfDate: '2025-02-01',
          scope: FinancialScope.consolidated,
          periodType: 'Q3',
        );
        expect(res.hasAmbiguousTie, isTrue);
        expect(res.tiedCount, 2);
      },
    );
  });
}
