import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

class WatchlistItemView {
  const WatchlistItemView({
    required this.itemId,
    required this.instrumentId,
    required this.symbol,
    required this.companyName,
    this.latestClose,
    this.asOfDate,
  });

  final int itemId;
  final int instrumentId;
  final String symbol;
  final String companyName;
  final double? latestClose;
  final String? asOfDate;
}

class WatchlistView {
  const WatchlistView({
    required this.id,
    required this.name,
    required this.items,
  });

  final int id;
  final String name;
  final List<WatchlistItemView> items;
}

class WatchlistRepository {
  WatchlistRepository(this._db);
  final AppDatabase _db;

  Future<List<WatchlistView>> loadWatchlists() async {
    final lists =
        await (_db.select(_db.watchlists)..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.name),
            ]))
            .get();
    final views = <WatchlistView>[];

    for (final wl in lists) {
      final rows =
          await (_db.select(_db.watchlistItems)
                ..where((t) => t.watchlistId.equals(wl.id))
                ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
              .get();

      final items = <WatchlistItemView>[];
      for (final row in rows) {
        final inst = await (_db.select(
          _db.instruments,
        )..where((t) => t.id.equals(row.instrumentId))).getSingleOrNull();
        if (inst == null) continue;
        final latestP =
            await (_db.select(_db.dailyPrices)
                  ..where((t) => t.instrumentId.equals(inst.id))
                  ..orderBy([(t) => OrderingTerm.desc(t.tradeDate)])
                  ..limit(1))
                .getSingleOrNull();
        items.add(
          WatchlistItemView(
            itemId: row.id,
            instrumentId: inst.id,
            symbol: inst.symbol,
            companyName: inst.name,
            latestClose: latestP?.close,
            asOfDate: latestP?.tradeDate,
          ),
        );
      }
      views.add(WatchlistView(id: wl.id, name: wl.name, items: items));
    }
    return views;
  }

  Future<int> createWatchlist(String name) {
    final now = DateTime.now().toUtc();
    return _db
        .into(_db.watchlists)
        .insert(
          WatchlistsCompanion.insert(
            name: name.trim(),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> renameWatchlist(int id, String newName) {
    return (_db.update(_db.watchlists)..where((t) => t.id.equals(id))).write(
      WatchlistsCompanion(
        name: Value(newName.trim()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> deleteWatchlist(int id) async {
    await _db.runInTransaction(() async {
      await (_db.delete(
        _db.watchlistItems,
      )..where((t) => t.watchlistId.equals(id))).go();
      await (_db.delete(_db.watchlists)..where((t) => t.id.equals(id))).go();
    });
  }

  Future<void> addInstrument(int watchlistId, int instrumentId) async {
    final existing =
        await (_db.select(_db.watchlistItems)..where(
              (t) =>
                  t.watchlistId.equals(watchlistId) &
                  t.instrumentId.equals(instrumentId),
            ))
            .getSingleOrNull();
    if (existing != null) return;
    await _db
        .into(_db.watchlistItems)
        .insert(
          WatchlistItemsCompanion.insert(
            watchlistId: watchlistId,
            instrumentId: instrumentId,
          ),
        );
  }

  Future<void> removeItem(int itemId) {
    return (_db.delete(
      _db.watchlistItems,
    )..where((t) => t.id.equals(itemId))).go();
  }

  Future<List<ResearchNote>> loadNotes({String query = ''}) async {
    final all = await (_db.select(
      _db.researchNotes,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where(
          (n) =>
              n.title.toLowerCase().contains(q) ||
              n.body.toLowerCase().contains(q),
        )
        .toList();
  }
}
