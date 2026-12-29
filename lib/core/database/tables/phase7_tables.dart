import 'package:drift/drift.dart';

import 'master_tables.dart';

/// Durable historical shareholding filing header (added in Drift schema v2).
@TableIndex(
  name: 'idx_shareholding_periods_inst_period',
  columns: {#instrumentId, #reportingPeriod},
)
class ShareholdingPeriods extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get isin => text().nullable()();
  TextColumn get reportingPeriod => text()(); // ISO YYYY-MM-DD quarter end
  TextColumn get filingDate => text().nullable()(); // ISO YYYY-MM-DD
  TextColumn get source => text()();
  TextColumn get sourceRecordId => text()();
  TextColumn get sourceUrl => text().nullable()();
  DateTimeColumn get retrievalTimestamp => dateTime()();
  TextColumn get revisionIdentifier =>
      text().withDefault(const Constant('1'))();
  BoolColumn get isLatestRevision =>
      boolean().withDefault(const Constant(true))();
  TextColumn get reconciliationStatus =>
      text().withDefault(const Constant('VERIFIED'))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, source, sourceRecordId},
  ];
}

/// Normalized and original ownership line items linked to a shareholding filing.
@TableIndex(
  name: 'idx_shareholding_items_period',
  columns: {#shareholdingPeriodId},
)
class ShareholdingLineItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get shareholdingPeriodId =>
      integer().references(ShareholdingPeriods, #id)();
  TextColumn get originalCategory => text()();
  TextColumn get normalizedCategory =>
      text()(); // PROMOTER, FII, DII, PUBLIC, EMPLOYEE_TRUST
  IntColumn get sharesHeld => integer().nullable()();
  RealColumn get percentageHeld => real().nullable()();
  IntColumn get pledgedShares => integer().nullable()();
  RealColumn get pledgedPercentage => real().nullable()();
  BoolColumn get isDerived => boolean().withDefault(const Constant(false))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {shareholdingPeriodId, originalCategory},
  ];
}

/// Durable corporate-action adjustment records with provenance (schema v2).
@TableIndex(
  name: 'idx_corp_action_adj_inst_exdate',
  columns: {#instrumentId, #exDate},
)
class CorporateActionAdjustments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get originalActionId => text()();
  TextColumn get actionType =>
      text()(); // DIVIDEND, SPLIT, BONUS, RIGHTS, BUYBACK
  TextColumn get announcementDate => text().nullable()();
  TextColumn get exDate => text()(); // ISO YYYY-MM-DD
  TextColumn get recordDate => text().nullable()();
  TextColumn get effectiveDate => text().nullable()();
  RealColumn get ratio => real().nullable()();
  RealColumn get dividendAmount => real().nullable()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get source => text()();
  TextColumn get sourceUrl => text().nullable()();
  DateTimeColumn get retrievalTimestamp => dateTime()();
  TextColumn get validationStatus =>
      text().withDefault(const Constant('VERIFIED'))();
  TextColumn get revisionIdentifier =>
      text().withDefault(const Constant('1'))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, originalActionId, source},
  ];
}

/// Historical share-capital and share-count provenance (schema v2).
@TableIndex(
  name: 'idx_share_capital_inst_date',
  columns: {#instrumentId, #effectiveDate},
)
class ShareCapitalHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get effectiveDate => text()(); // ISO YYYY-MM-DD
  TextColumn get filingDate => text().nullable()();
  RealColumn get paidUpEquityCapital => real().nullable()(); // INR Crore
  RealColumn get faceValue => real().nullable()();
  RealColumn get issuedEquityShares => real().nullable()(); // Crore
  RealColumn get outstandingShares => real().nullable()(); // Crore
  TextColumn get source => text()();
  TextColumn get sourceUrl => text().nullable()();
  DateTimeColumn get retrievalTimestamp => dateTime()();
  BoolColumn get isDerived => boolean().withDefault(const Constant(false))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, effectiveDate, source},
  ];
}
