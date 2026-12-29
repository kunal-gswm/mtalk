import 'package:drift/drift.dart';

import 'master_tables.dart';

/// Raw immutable end-of-day OHLCV and delivery statistics.
@TableIndex(name: 'idx_daily_prices_date', columns: {#tradeDate})
@TableIndex(
  name: 'idx_daily_prices_instrument_date',
  columns: {#instrumentId, #tradeDate},
)
class DailyPrices extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get tradeDate => text()(); // ISO YYYY-MM-DD
  RealColumn get open => real()();
  RealColumn get high => real()();
  RealColumn get low => real()();
  RealColumn get close => real()();
  RealColumn get lastPrice => real().nullable()();
  RealColumn get prevClose => real().nullable()();
  RealColumn get vwap => real().nullable()();
  IntColumn get volume => integer()();
  RealColumn get turnover => real().nullable()();
  IntColumn get tradesCount => integer().nullable()();
  IntColumn get deliverableQty => integer().nullable()();
  RealColumn get deliverablePct => real().nullable()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get valueUnit => text().withDefault(const Constant('ACTUAL'))();
  TextColumn get source => text()();
  TextColumn get payloadHash => text().nullable()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, tradeDate, source},
  ];
}

/// Splits, bonuses, dividends, rights issues, and mergers.
@TableIndex(
  name: 'idx_corporate_actions_instrument_exdate',
  columns: {#instrumentId, #exDate},
)
class CorporateActions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get actionType => text()(); // DIVIDEND, SPLIT, BONUS, RIGHTS
  TextColumn get exDate => text()(); // ISO YYYY-MM-DD
  TextColumn get recordDate => text().nullable()(); // ISO YYYY-MM-DD
  RealColumn get ratioNumerator => real().nullable()();
  RealColumn get ratioDenominator => real().nullable()();
  RealColumn get amount => real().nullable()();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get description => text()();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, actionType, exDate, source},
  ];
}
