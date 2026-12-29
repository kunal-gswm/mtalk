import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

enum ThesisStatus {
  researching('RESEARCHING', 'Researching'),
  active('ACTIVE', 'Active'),
  underReview('UNDER_REVIEW', 'Under Review'),
  invalidated('INVALIDATED', 'Invalidated'),
  archived('ARCHIVED', 'Archived');

  const ThesisStatus(this.code, this.label);
  final String code;
  final String label;

  static ThesisStatus fromCode(String? code) {
    for (final s in values) {
      if (s.code == code) return s;
    }
    return ThesisStatus.researching;
  }
}

class ThesisView {
  const ThesisView({
    required this.id,
    required this.instrumentId,
    required this.symbol,
    required this.companyName,
    required this.title,
    required this.summary,
    required this.status,
    required this.keyDrivers,
    required this.keyRisks,
    required this.invalidationCriteria,
    this.nextReviewDate,
    required this.createdAt,
    required this.updatedAt,
    required this.updates,
  });

  final int id;
  final int instrumentId;
  final String symbol;
  final String companyName;
  final String title;
  final String summary;
  final ThesisStatus status;
  final String keyDrivers;
  final String keyRisks;
  final String invalidationCriteria;
  final String? nextReviewDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ThesisUpdate> updates;
}

class InvestmentThesisRepository {
  InvestmentThesisRepository(this._db);
  final AppDatabase _db;

  Future<List<ThesisView>> listTheses({
    String query = '',
    ThesisStatus? statusFilter,
  }) async {
    final rows = await (_db.select(
      _db.investmentTheses,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
    if (rows.isEmpty) return const [];

    final instruments = await _db.select(_db.instruments).get();
    final instById = {for (final i in instruments) i.id: i};
    final q = query.trim().toLowerCase();

    final views = <ThesisView>[];
    for (final r in rows) {
      final status = ThesisStatus.fromCode(r.status);
      if (statusFilter != null && status != statusFilter) continue;
      final inst = instById[r.instrumentId];
      if (inst == null) continue;
      if (q.isNotEmpty &&
          !inst.symbol.toLowerCase().contains(q) &&
          !inst.name.toLowerCase().contains(q) &&
          !r.title.toLowerCase().contains(q) &&
          !r.summary.toLowerCase().contains(q)) {
        continue;
      }

      final updates =
          await (_db.select(_db.thesisUpdates)
                ..where((t) => t.thesisId.equals(r.id))
                ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
              .get();

      views.add(
        ThesisView(
          id: r.id,
          instrumentId: r.instrumentId,
          symbol: inst.symbol,
          companyName: inst.name,
          title: r.title,
          summary: r.summary,
          status: status,
          keyDrivers: r.keyDrivers,
          keyRisks: r.keyRisks,
          invalidationCriteria: r.invalidationCriteria,
          nextReviewDate: r.nextReviewDate,
          createdAt: r.createdAt,
          updatedAt: r.updatedAt,
          updates: updates,
        ),
      );
    }
    return views;
  }

  Future<int> createThesis({
    required int instrumentId,
    required String title,
    required String summary,
    ThesisStatus status = ThesisStatus.researching,
    String keyDrivers = '',
    String keyRisks = '',
    String invalidationCriteria = '',
    String? nextReviewDate,
  }) async {
    final now = DateTime.now().toUtc();
    return _db.runInTransaction(() async {
      final id = await _db
          .into(_db.investmentTheses)
          .insert(
            InvestmentThesesCompanion.insert(
              instrumentId: instrumentId,
              title: title.trim(),
              summary: summary.trim(),
              status: Value(status.code),
              keyDrivers: Value(keyDrivers.trim()),
              keyRisks: Value(keyRisks.trim()),
              invalidationCriteria: Value(invalidationCriteria.trim()),
              nextReviewDate: Value(nextReviewDate),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _db
          .into(_db.thesisUpdates)
          .insert(
            ThesisUpdatesCompanion.insert(
              thesisId: id,
              updateType: const Value('STATUS_CHANGE'),
              newStatus: Value(status.code),
              content: 'Thesis created with status ${status.label}.',
              createdAt: Value(now),
            ),
          );
      return id;
    });
  }

  Future<void> editThesis({
    required int thesisId,
    required String title,
    required String summary,
    String keyDrivers = '',
    String keyRisks = '',
    String invalidationCriteria = '',
    String? nextReviewDate,
    String? editNote,
  }) async {
    final now = DateTime.now().toUtc();
    await _db.runInTransaction(() async {
      final existing = await (_db.select(
        _db.investmentTheses,
      )..where((t) => t.id.equals(thesisId))).getSingleOrNull();
      if (existing == null) return;

      await (_db.update(
        _db.investmentTheses,
      )..where((t) => t.id.equals(thesisId))).write(
        InvestmentThesesCompanion(
          title: Value(title.trim()),
          summary: Value(summary.trim()),
          keyDrivers: Value(keyDrivers.trim()),
          keyRisks: Value(keyRisks.trim()),
          invalidationCriteria: Value(invalidationCriteria.trim()),
          nextReviewDate: Value(nextReviewDate),
          updatedAt: Value(now),
        ),
      );
      await _db
          .into(_db.thesisUpdates)
          .insert(
            ThesisUpdatesCompanion.insert(
              thesisId: thesisId,
              updateType: const Value('NOTE'),
              content: (editNote != null && editNote.trim().isNotEmpty)
                  ? editNote.trim()
                  : 'Thesis details updated.',
              createdAt: Value(now),
            ),
          );
    });
  }

  Future<void> updateStatus({
    required int thesisId,
    required ThesisStatus newStatus,
    required String reason,
    String? asOfDate,
  }) async {
    final now = DateTime.now().toUtc();
    await _db.runInTransaction(() async {
      final existing = await (_db.select(
        _db.investmentTheses,
      )..where((t) => t.id.equals(thesisId))).getSingleOrNull();
      if (existing == null) return;
      if (existing.status == newStatus.code && reason.trim().isEmpty) {
        return;
      }

      await (_db.update(
        _db.investmentTheses,
      )..where((t) => t.id.equals(thesisId))).write(
        InvestmentThesesCompanion(
          status: Value(newStatus.code),
          updatedAt: Value(now),
        ),
      );
      await _db
          .into(_db.thesisUpdates)
          .insert(
            ThesisUpdatesCompanion.insert(
              thesisId: thesisId,
              updateType: const Value('STATUS_CHANGE'),
              previousStatus: Value(existing.status),
              newStatus: Value(newStatus.code),
              content: reason.trim().isEmpty
                  ? 'Status changed to ${newStatus.label}.'
                  : reason.trim(),
              asOfDate: Value(asOfDate),
              createdAt: Value(now),
            ),
          );
    });
  }

  Future<void> addUpdate({
    required int thesisId,
    required String content,
    String updateType = 'NOTE',
    String? asOfDate,
  }) async {
    final now = DateTime.now().toUtc();
    await _db.runInTransaction(() async {
      await _db
          .into(_db.thesisUpdates)
          .insert(
            ThesisUpdatesCompanion.insert(
              thesisId: thesisId,
              updateType: Value(updateType),
              content: content.trim(),
              asOfDate: Value(asOfDate),
              createdAt: Value(now),
            ),
          );
      await (_db.update(_db.investmentTheses)
            ..where((t) => t.id.equals(thesisId)))
          .write(InvestmentThesesCompanion(updatedAt: Value(now)));
    });
  }

  Future<void> deleteThesis(int thesisId) async {
    await _db.runInTransaction(() async {
      await (_db.delete(
        _db.thesisUpdates,
      )..where((t) => t.thesisId.equals(thesisId))).go();
      await (_db.delete(
        _db.investmentTheses,
      )..where((t) => t.id.equals(thesisId))).go();
    });
  }
}
