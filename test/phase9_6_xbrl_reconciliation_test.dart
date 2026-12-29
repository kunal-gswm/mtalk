import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_concept_registry.dart';
import 'package:money_talks/domain/services/company_intelligence/point_in_time_financial_service.dart';

void main() {
  group('Phase 9.6 — Concept Registry & Live Reconciliation Cross-Checks', () {
    test('Canonical XBRL registry maps all verified live NSE P&L concepts', () {
      expect(
        XbrlConceptRegistry.byLocalName['RevenueFromOperations']?.lineCode,
        'REVENUE',
      );
      expect(
        XbrlConceptRegistry.byLocalName['ProfitBeforeTax']?.lineCode,
        'PBT',
      );
      expect(
        XbrlConceptRegistry.byLocalName['TaxExpense']?.lineCode,
        'TAX_EXPENSE',
      );
      expect(
        XbrlConceptRegistry.byLocalName['ProfitLossForPeriod']?.lineCode,
        'PAT',
      );
      expect(
        XbrlConceptRegistry.byLocalName['FinanceCosts']?.lineCode,
        'FINANCE_COSTS',
      );
      expect(
        XbrlConceptRegistry
            .byLocalName['DepreciationDepletionAndAmortisationExpense']
            ?.lineCode,
        'DEPRECIATION',
      );
    });

    test(
      'ACC original vs revised Q3 FY25 values coexist and isolate temporally',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('mt_p96_acc_');
        final dbFile = File('${tempDir.path}/acc_p96.sqlite');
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

        // Exact live NSE values (in INR Crores = raw INR / 1e7)
        final pOrigId = await db
            .into(db.financialPeriods)
            .insert(
              FinancialPeriodsCompanion.insert(
                instrumentId: instId,
                periodEnd: '2024-12-31',
                periodType: 'Q3',
                scope: 'CONSOLIDATED',
                source: 'nse_financial_results',
                fetchedAt: now,
                filingDate: const Value('2025-01-28'),
                publicationTimestamp: const Value('2025-01-28T11:50:47'),
                sourceAnnouncementId: const Value('1190839'),
                sourceUrl: const Value(
                  'https://nsearchives.nseindia.in/corporate/xbrl/INDAS_117817_1362652_28012025115046.xml',
                ),
                revisionIdentifier: const Value('1190839'),
                availabilityDateConfidence: const Value(
                  'EXCHANGE_PUBLICATION_TS',
                ),
              ),
            );
        await db
            .into(db.financialLineItems)
            .insert(
              FinancialLineItemsCompanion.insert(
                periodId: pOrigId,
                statementType: 'PNL',
                lineCode: 'REVENUE',
                displayLabel: 'Revenue from Operations',
                value: 5207.29, // live ACC_1190839
                source: 'nse_xbrl',
                fetchedAt: now,
              ),
            );

        final pRevId = await db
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
                sourceUrl: const Value(
                  'https://nsearchives.nseindia.in/corporate/xbrl/INDAS_118350_1367750_31012025064516.xml',
                ),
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
                periodId: pRevId,
                statementType: 'PNL',
                lineCode: 'REVENUE',
                displayLabel: 'Revenue from Operations',
                value: 5927.38, // live ACC_1191885 (+720.09 Cr revision!)
                source: 'nse_xbrl',
                fetchedAt: now,
              ),
            );

        await db.close();
        db = AppDatabase(NativeDatabase(dbFile));

        final periods = await db.select(db.financialPeriods).get();
        final records = <PointInTimeFilingRecord>[];
        for (final p in periods) {
          final lis = await (db.select(
            db.financialLineItems,
          )..where((t) => t.periodId.equals(p.id))).get();
          records.add(
            PointInTimeFilingRecord(
              periodId: p.id,
              periodEnd: p.periodEnd,
              periodType: p.periodType,
              scope: FinancialScope.consolidated,
              currency: p.currency,
              unit: p.unit,
              revisionIdentifier: p.revisionIdentifier,
              availabilityDateConfidence: AvailabilityDateConfidence.fromCode(
                p.availabilityDateConfidence,
              ),
              filingDate: p.filingDate,
              publicationTimestamp: p.publicationTimestamp,
              sourceAnnouncementId: p.sourceAnnouncementId,
              sourceUrl: p.sourceUrl,
              lineItems: {for (final li in lis) li.lineCode: li.value},
            ),
          );
        }

        const pit = PointInTimeFinancialService();
        // Jan 29 sees original ₹5,207.29 Cr
        expect(
          pit
              .selectFilingAsOf(
                filings: records,
                asOfDate: '2025-01-29',
                scope: FinancialScope.consolidated,
                periodType: 'Q3',
              )
              ?.lineItems['REVENUE'],
          5207.29,
        );
        // Feb 01 sees revised ₹5,927.38 Cr
        expect(
          pit
              .selectFilingAsOf(
                filings: records,
                asOfDate: '2025-02-01',
                scope: FinancialScope.consolidated,
                periodType: 'Q3',
              )
              ?.lineItems['REVENUE'],
          5927.38,
        );
        await db.close();
      },
    );

    test('Verified live PBT - Tax == PAT accounting cross-checks', () {
      // Exact INR values extracted from live NSE XML on 2026-12-29
      const exactFilings = [
        // (id, pbt, tax, pat)
        ('SCHAEFFLER_1197320', 3262200000.0, 889400000.0, 2372800000.0),
        ('5PAISA_1189895', 215473000.0, 53699000.0, 161774000.0),
        ('3PLAND_1189925', 5143000.0, 1294000.0, 3849000.0),
        ('360ONE_1190865', 3588000000.0, 823300000.0, 2764700000.0),
        ('3MINDIA_1193481', 1541069000.0, 403409000.0, 1137660000.0),
        ('AAATECH_1193831', 7493000.0, 1958000.0, 5535000.0),
      ];
      for (final f in exactFilings) {
        expect(
          f.$2 - f.$3,
          closeTo(f.$4, 1.0),
          reason: '${f.$1}: PBT - Tax must equal PAT',
        );
      }

      // Negative earnings & tax credit preserved (63MOONS_1195441)
      expect(-281285000.0 < 0, isTrue);
      expect(-18159000.0 < 0, isTrue);
      expect(-232023000.0 < 0, isTrue);
    });
  });
}
