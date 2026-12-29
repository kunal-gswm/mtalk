import 'package:drift/drift.dart';

import 'master_tables.dart';

/// Financial statement reporting periods with explicit scope, currency, and unit.
@TableIndex(
  name: 'idx_financial_periods_instrument',
  columns: {#instrumentId, #periodEnd},
)
@TableIndex(
  name: 'idx_financial_periods_inst_filing',
  columns: {#instrumentId, #filingDate},
)
class FinancialPeriods extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get periodStart => text().nullable()(); // ISO YYYY-MM-DD
  TextColumn get periodEnd => text()(); // ISO YYYY-MM-DD
  TextColumn get periodType => text()(); // Q1, Q2, Q3, Q4, FY, H1, TTM
  TextColumn get scope => text()(); // STANDALONE, CONSOLIDATED
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get unit => text().withDefault(const Constant('CRORE'))();
  BoolColumn get isAudited => boolean().withDefault(const Constant(false))();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  // Phase 9.4 verified filing availability & revision provenance (added in v4).
  // Existing v3 rows preserve NULL for unknown dates (never defaulted to periodEnd).
  TextColumn get filingDate => text().nullable()(); // ISO YYYY-MM-DD
  TextColumn get publicationTimestamp => text().nullable()();
  TextColumn get sourceAnnouncementId => text().nullable()();
  TextColumn get sourceUrl => text().nullable()();
  TextColumn get revisionIdentifier =>
      text().withDefault(const Constant('1'))();
  TextColumn get availabilityDateConfidence =>
      text().withDefault(const Constant('UNKNOWN'))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, periodEnd, periodType, scope, source, revisionIdentifier},
  ];
}

/// Individual line items inside a financial reporting period.
@TableIndex(name: 'idx_financial_line_items_period', columns: {#periodId})
class FinancialLineItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get periodId => integer().references(FinancialPeriods, #id)();
  TextColumn get statementType => text()(); // PNL, BALANCE_SHEET, CASH_FLOW
  TextColumn get lineCode => text()(); // e.g., REVENUE, EBITDA, PAT, TOTAL_DEBT
  TextColumn get displayLabel => text()();
  RealColumn get value => real()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get unit => text().withDefault(const Constant('CRORE'))();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {periodId, statementType, lineCode},
  ];
}
