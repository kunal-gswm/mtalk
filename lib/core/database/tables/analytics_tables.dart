import 'package:drift/drift.dart';

import 'master_tables.dart';

/// Daily derived analytics metrics per stock.
@TableIndex(name: 'idx_stock_metrics_date', columns: {#asOfDate})
class StockMetrics extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get asOfDate => text()(); // ISO YYYY-MM-DD
  TextColumn get metricVersion => text().withDefault(const Constant('v1'))();
  RealColumn get return1dPct => real().nullable()();
  RealColumn get return1wPct => real().nullable()();
  RealColumn get return1mPct => real().nullable()();
  RealColumn get return3mPct => real().nullable()();
  RealColumn get return6mPct => real().nullable()();
  RealColumn get return1yPct => real().nullable()();
  RealColumn get relativeStrengthScore => real().nullable()();
  RealColumn get dma20 => real().nullable()();
  RealColumn get dma50 => real().nullable()();
  RealColumn get dma200 => real().nullable()();
  RealColumn get volumeRatio20d => real().nullable()();
  RealColumn get deliveryPctAvg20d => real().nullable()();
  RealColumn get pctFrom52wHigh => real().nullable()();
  TextColumn get source => text()();
  DateTimeColumn get computedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, asOfDate, metricVersion},
  ];
}

/// Daily derived strength and breadth metrics per sector.
@TableIndex(name: 'idx_sector_metrics_date', columns: {#asOfDate})
class SectorMetrics extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sectorId => integer().references(Sectors, #id)();
  TextColumn get asOfDate => text()(); // ISO YYYY-MM-DD
  TextColumn get metricVersion => text().withDefault(const Constant('v1'))();
  RealColumn get return1dPct => real().nullable()();
  RealColumn get return1wPct => real().nullable()();
  RealColumn get return1mPct => real().nullable()();
  RealColumn get return3mPct => real().nullable()();
  RealColumn get relativeStrengthVsNifty => real().nullable()();
  IntColumn get advancers => integer().nullable()();
  IntColumn get decliners => integer().nullable()();
  RealColumn get pctAboveDma50 => real().nullable()();
  RealColumn get pctAboveDma200 => real().nullable()();
  TextColumn get source => text()();
  DateTimeColumn get computedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {sectorId, asOfDate, metricVersion},
  ];
}

/// Daily broad Indian market breadth and regime metrics.
@TableIndex(name: 'idx_market_metrics_date', columns: {#asOfDate})
class MarketMetrics extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get marketScope => text()(); // e.g., NIFTY_500, NSE_ALL
  TextColumn get asOfDate => text()(); // ISO YYYY-MM-DD
  TextColumn get metricVersion => text().withDefault(const Constant('v1'))();
  IntColumn get totalIssues => integer().nullable()();
  IntColumn get advancers => integer().nullable()();
  IntColumn get decliners => integer().nullable()();
  IntColumn get unchanged => integer().nullable()();
  RealColumn get advanceDeclineRatio => real().nullable()();
  RealColumn get pctAboveDma50 => real().nullable()();
  RealColumn get pctAboveDma200 => real().nullable()();
  IntColumn get new52wHighs => integer().nullable()();
  IntColumn get new52wLows => integer().nullable()();
  RealColumn get indiaVixClose => real().nullable()();
  TextColumn get source => text()();
  DateTimeColumn get computedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {marketScope, asOfDate, metricVersion},
  ];
}
