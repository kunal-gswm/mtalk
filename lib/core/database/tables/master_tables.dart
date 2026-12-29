import 'package:drift/drift.dart';

/// Listed equities, indices, and ETFs across Indian exchanges (NSE/BSE).
@TableIndex(name: 'idx_instruments_isin', columns: {#isin})
@TableIndex(name: 'idx_instruments_type', columns: {#instrumentType})
class Instruments extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get exchange => text()(); // e.g., NSE, BSE
  TextColumn get symbol => text()();
  TextColumn get series => text().withDefault(const Constant('EQ'))();
  TextColumn get isin => text().nullable()();
  TextColumn get name => text()();
  TextColumn get instrumentType => text()(); // EQUITY, INDEX, ETF
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {exchange, symbol, series},
  ];
}

/// Broad market sectors (e.g., Banking, IT, Pharma).
class Sectors extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().unique()();
  TextColumn get name => text().unique()();
  TextColumn get description => text().nullable()();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();
}

/// Specific industries mapped under a parent sector.
class Industries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sectorId => integer().references(Sectors, #id)();
  TextColumn get code => text().nullable()();
  TextColumn get name => text()();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {sectorId, name},
  ];
}

/// Versioned classification of instruments into sector and industry.
@TableIndex(name: 'idx_classifications_instrument', columns: {#instrumentId})
@TableIndex(name: 'idx_classifications_sector', columns: {#sectorId})
class InstrumentClassifications extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  IntColumn get sectorId => integer().references(Sectors, #id)();
  IntColumn get industryId =>
      integer().nullable().references(Industries, #id)();
  TextColumn get effectiveFrom => text()(); // ISO YYYY-MM-DD
  TextColumn get effectiveTo => text().nullable()(); // ISO YYYY-MM-DD
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, source, effectiveFrom},
  ];
}

/// Versioned index membership (e.g., Nifty 500 and sector indices).
@TableIndex(name: 'idx_index_constituents_index', columns: {#indexInstrumentId})
@TableIndex(
  name: 'idx_index_constituents_member',
  columns: {#constituentInstrumentId},
)
class IndexConstituents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get indexInstrumentId => integer().references(Instruments, #id)();
  IntColumn get constituentInstrumentId =>
      integer().references(Instruments, #id)();
  RealColumn get weightPct => real().nullable()();
  TextColumn get effectiveFrom => text()(); // ISO YYYY-MM-DD
  TextColumn get effectiveTo => text().nullable()(); // ISO YYYY-MM-DD
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {indexInstrumentId, constituentInstrumentId, effectiveFrom},
  ];
}
