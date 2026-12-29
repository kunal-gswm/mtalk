import 'package:drift/drift.dart';

import 'master_tables.dart';

/// User-defined watchlists.
class Watchlists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get description => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Instruments belonging to a watchlist.
@TableIndex(name: 'idx_watchlist_items_watchlist', columns: {#watchlistId})
class WatchlistItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get watchlistId => integer().references(Watchlists, #id)();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {watchlistId, instrumentId},
  ];
}

/// Personal investment research notes linked to an instrument or sector.
@TableIndex(name: 'idx_research_notes_instrument', columns: {#instrumentId})
@TableIndex(name: 'idx_research_notes_updated', columns: {#updatedAt})
class ResearchNotes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId =>
      integer().nullable().references(Instruments, #id)();
  IntColumn get sectorId => integer().nullable().references(Sectors, #id)();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get noteType => text().withDefault(const Constant('THESIS'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Audit trail of every data synchronization attempt.
@TableIndex(
  name: 'idx_sync_logs_source_started',
  columns: {#source, #startedAt},
)
class SyncLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get source => text()(); // e.g., nse_bhavcopy, nse_indices, rss
  TextColumn get targetDate => text().nullable()(); // ISO YYYY-MM-DD
  TextColumn get status => text()(); // RUNNING, SUCCESS, SKIPPED, FAILED
  IntColumn get recordsFetched => integer().withDefault(const Constant(0))();
  IntColumn get recordsInserted => integer().withDefault(const Constant(0))();
  IntColumn get recordsUpdated => integer().withDefault(const Constant(0))();
  IntColumn get recordsRejected => integer().withDefault(const Constant(0))();
  TextColumn get payloadHash => text().nullable()();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
}

/// Operational key-value metadata (schema version markers, sync cursors).
class AppMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {key};
}
