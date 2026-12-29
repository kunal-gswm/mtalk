import 'package:drift/drift.dart';

import 'master_tables.dart';

/// Saved user-defined screening strategies (added in Drift schema v3).
class SavedScreeningStrategies extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get universeType =>
      text().withDefault(const Constant('ALL_EQUITIES'))();
  TextColumn get universeRef => text().nullable()();
  TextColumn get logicOperator => text().withDefault(const Constant('AND'))();
  TextColumn get conditionsJson => text()();
  TextColumn get sortField => text().withDefault(const Constant('RETURN_1D'))();
  BoolColumn get sortDescending =>
      boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Structured investment theses linked to an instrument (Drift schema v3).
@TableIndex(name: 'idx_investment_theses_inst', columns: {#instrumentId})
@TableIndex(name: 'idx_investment_theses_status', columns: {#status})
class InvestmentTheses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get title => text()();
  TextColumn get summary => text()();
  TextColumn get status => text().withDefault(
    const Constant('RESEARCHING'),
  )(); // RESEARCHING, ACTIVE, UNDER_REVIEW, INVALIDATED, ARCHIVED
  TextColumn get keyDrivers => text().withDefault(const Constant(''))();
  TextColumn get keyRisks => text().withDefault(const Constant(''))();
  TextColumn get invalidationCriteria =>
      text().withDefault(const Constant(''))();
  TextColumn get nextReviewDate => text().nullable()(); // ISO YYYY-MM-DD
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Chronological update log entries for an investment thesis (Drift schema v3).
@TableIndex(name: 'idx_thesis_updates_thesis', columns: {#thesisId})
class ThesisUpdates extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get thesisId => integer().references(InvestmentTheses, #id)();
  TextColumn get updateType => text().withDefault(
    const Constant('NOTE'),
  )(); // NOTE, STATUS_CHANGE, FILING, PRICE_REVIEW
  TextColumn get previousStatus => text().nullable()();
  TextColumn get newStatus => text().nullable()();
  TextColumn get content => text()();
  TextColumn get asOfDate => text().nullable()(); // ISO YYYY-MM-DD
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Manual research portfolios without broker integration (Drift schema v3).
class ResearchPortfolios extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get baseCurrency => text().withDefault(const Constant('INR'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Aggregated position state for an instrument inside a research portfolio.
@TableIndex(name: 'idx_portfolio_positions_portfolio', columns: {#portfolioId})
class PortfolioPositions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get portfolioId => integer().references(ResearchPortfolios, #id)();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  RealColumn get quantity => real()();
  RealColumn get avgPurchasePrice => real()();
  RealColumn get investedValue => real()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {portfolioId, instrumentId},
  ];
}

/// Individual manual purchase/sale entries supporting weighted average price.
@TableIndex(
  name: 'idx_portfolio_tx_portfolio_inst',
  columns: {#portfolioId, #instrumentId},
)
class PortfolioTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get portfolioId => integer().references(ResearchPortfolios, #id)();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get transactionType => text()(); // BUY, SELL
  TextColumn get tradeDate => text()(); // ISO YYYY-MM-DD
  RealColumn get quantity => real()();
  RealColumn get price => real()();
  RealColumn get fees => real().withDefault(const Constant(0.0))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
