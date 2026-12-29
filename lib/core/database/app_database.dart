import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables/analytics_tables.dart';
import 'tables/financials_tables.dart';
import 'tables/market_data_tables.dart';
import 'tables/master_tables.dart';
import 'tables/news_events_tables.dart';
import 'tables/phase7_tables.dart';
import 'tables/phase9_tables.dart';
import 'tables/workspace_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    // Master & classification
    Instruments,
    Sectors,
    Industries,
    InstrumentClassifications,
    IndexConstituents,
    // Market data & corporate actions
    DailyPrices,
    CorporateActions,
    // Derived analytics
    StockMetrics,
    SectorMetrics,
    MarketMetrics,
    // Financial statements
    FinancialPeriods,
    FinancialLineItems,
    // News & events
    NewsArticles,
    NewsEntities,
    CorporateEvents,
    // User workspace & operations
    Watchlists,
    WatchlistItems,
    ResearchNotes,
    SyncLogs,
    AppMetadata,
    // Phase 7.1 durable ownership, corporate actions & capital structure (v2)
    ShareholdingPeriods,
    ShareholdingLineItems,
    CorporateActionAdjustments,
    ShareCapitalHistory,
    // Phase 9 screening strategies, investment theses & portfolio research (v3)
    SavedScreeningStrategies,
    InvestmentTheses,
    ThesisUpdates,
    ResearchPortfolios,
    PortfolioPositions,
    PortfolioTransactions,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Current schema version. Increment whenever table structure changes and
  /// add a corresponding migration branch in [migration.onUpgrade].
  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await into(appMetadata).insertOnConflictUpdate(
        AppMetadataCompanion.insert(
          key: 'schema_initialized_version',
          value: schemaVersion.toString(),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.createTable(shareholdingPeriods);
        await m.createTable(shareholdingLineItems);
        await m.createTable(corporateActionAdjustments);
        await m.createTable(shareCapitalHistory);
      }
      if (from < 3) {
        await m.createTable(savedScreeningStrategies);
        await m.createTable(investmentTheses);
        await m.createTable(thesisUpdates);
        await m.createTable(researchPortfolios);
        await m.createTable(portfolioPositions);
        await m.createTable(portfolioTransactions);
      }
      if (from < 4) {
        await m.addColumn(financialPeriods, financialPeriods.filingDate);
        await m.addColumn(
          financialPeriods,
          financialPeriods.publicationTimestamp,
        );
        await m.addColumn(
          financialPeriods,
          financialPeriods.sourceAnnouncementId,
        );
        await m.addColumn(financialPeriods, financialPeriods.sourceUrl);
        await m.addColumn(
          financialPeriods,
          financialPeriods.revisionIdentifier,
        );
        await m.addColumn(
          financialPeriods,
          financialPeriods.availabilityDateConfidence,
        );
        await m.createIndex(idxFinancialPeriodsInstFiling);
      }
      if (from < 5) {
        // Non-destructive rebuild of financial_periods to include
        // revision_identifier in the UNIQUE constraint while preserving all
        // existing row IDs, line-item FKs, and v4 filing metadata.
        await customStatement('PRAGMA foreign_keys = OFF');
        try {
          await customStatement('''
            CREATE TABLE financial_periods_v5 (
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
              UNIQUE(instrument_id, period_end, period_type, scope, source, revision_identifier)
            )
          ''');
          await customStatement('''
            INSERT INTO financial_periods_v5 (
              id, instrument_id, period_start, period_end, period_type, scope,
              currency, unit, is_audited, source, fetched_at, filing_date,
              publication_timestamp, source_announcement_id, source_url,
              revision_identifier, availability_date_confidence
            )
            SELECT
              id, instrument_id, period_start, period_end, period_type, scope,
              currency, unit, is_audited, source, fetched_at, filing_date,
              publication_timestamp, source_announcement_id, source_url,
              revision_identifier, availability_date_confidence
            FROM financial_periods
          ''');
          await customStatement('DROP TABLE financial_periods');
          await customStatement(
            'ALTER TABLE financial_periods_v5 RENAME TO financial_periods',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_financial_periods_instrument '
            'ON financial_periods (instrument_id, period_end)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_financial_periods_inst_filing '
            'ON financial_periods (instrument_id, filing_date)',
          );
        } finally {
          await customStatement('PRAGMA foreign_keys = ON');
        }
      }
      await into(appMetadata).insertOnConflictUpdate(
        AppMetadataCompanion.insert(
          key: 'schema_initialized_version',
          value: to.toString(),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Executes a write block atomically inside a SQLite transaction.
  Future<T> runInTransaction<T>(Future<T> Function() action) =>
      transaction(action);
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'money_talks.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
