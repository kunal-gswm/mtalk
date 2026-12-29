import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../adapters/nse/nse_corporate_actions_adapter.dart';
import '../adapters/nse/nse_shareholding_adapter.dart';
import 'market_data_repository.dart';

/// Explicit reconciliation statuses for Phase 7.1 observations.
enum ReconciliationStatus {
  verified('VERIFIED'),
  reconciliationRequired('RECONCILIATION_REQUIRED'),
  stale('STALE'),
  incomplete('INCOMPLETE'),
  sourceConflict('SOURCE_CONFLICT'),
  unavailable('UNAVAILABLE');

  const ReconciliationStatus(this.dbValue);
  final String dbValue;
}

/// Durable persistence repository for Phase 7.1 schema v2 tables:
/// - `shareholding_periods` + `shareholding_line_items`
/// - `corporate_action_adjustments`
/// - `share_capital_history`
class Phase71Repository {
  Phase71Repository(this._db, {MarketDataRepository? marketDataRepo})
    : _marketDataRepo = marketDataRepo ?? MarketDataRepository(_db);

  final AppDatabase _db;
  final MarketDataRepository _marketDataRepo;

  /// Persists a shareholding snapshot while preserving prior revisions and
  /// flagging `RECONCILIATION_REQUIRED` when reported ownership ≠ ~100%.
  Future<bool> saveShareholdingSnapshot(ShareholdingSnapshot s) {
    return _db.runInTransaction(() async {
      final instId = await _marketDataRepo.upsertInstrument(
        exchange: 'NSE',
        symbol: s.symbol,
        series: 'EQ',
        name: s.companyName,
        instrumentType: 'EQUITY',
        isin: s.isin,
        source: s.source,
        fetchedAt: s.fetchedAt,
      );

      final existing =
          await (_db.select(_db.shareholdingPeriods)..where(
                (t) =>
                    t.instrumentId.equals(instId) &
                    t.source.equals(s.source) &
                    t.sourceRecordId.equals(s.recordId),
              ))
              .getSingleOrNull();
      if (existing != null) return false; // Idempotent replay.

      // Mark older revisions for the same quarter as no longer latest (never delete history).
      await (_db.update(_db.shareholdingPeriods)..where(
            (t) =>
                t.instrumentId.equals(instId) &
                t.reportingPeriod.equals(s.quarterEnd) &
                t.isLatestRevision.equals(true),
          ))
          .write(
            const ShareholdingPeriodsCompanion(isLatestRevision: Value(false)),
          );

      final recon = s.isTotalReconciled()
          ? ReconciliationStatus.verified.dbValue
          : ReconciliationStatus.reconciliationRequired.dbValue;

      final periodId = await _db
          .into(_db.shareholdingPeriods)
          .insert(
            ShareholdingPeriodsCompanion.insert(
              instrumentId: instId,
              isin: Value(s.isin),
              reportingPeriod: s.quarterEnd,
              filingDate: Value(s.submissionDate),
              source: s.source,
              sourceRecordId: s.recordId,
              sourceUrl: Value(s.xbrlUrl),
              retrievalTimestamp: s.fetchedAt,
              revisionIdentifier: Value(s.isRevised ? 'REVISED' : 'ORIGINAL'),
              isLatestRevision: const Value(true),
              reconciliationStatus: Value(recon),
            ),
          );

      final items = [
        ('Promoter & Promoter Group', 'PROMOTER', s.promoterPct),
        ('Public', 'PUBLIC', s.publicPct),
        ('Employee Trusts', 'EMPLOYEE_TRUST', s.employeeTrustPct),
      ];
      for (final (orig, norm, pct) in items) {
        await _db
            .into(_db.shareholdingLineItems)
            .insert(
              ShareholdingLineItemsCompanion.insert(
                shareholdingPeriodId: periodId,
                originalCategory: orig,
                normalizedCategory: norm,
                percentageHeld: Value(pct),
              ),
            );
      }
      return true;
    });
  }

  /// Persists a corporate-action adjustment record idempotently.
  Future<bool> saveCorporateAction(
    ParsedCorporateAction a, {
    required String originalActionId,
    double? ratio,
  }) {
    return _db.runInTransaction(() async {
      final instId = await _marketDataRepo.upsertInstrument(
        exchange: 'NSE',
        symbol: a.symbol,
        series: 'EQ',
        name: a.companyName,
        instrumentType: 'EQUITY',
        isin: a.isin,
        source: a.source,
        fetchedAt: a.fetchedAt,
      );

      final existing =
          await (_db.select(_db.corporateActionAdjustments)..where(
                (t) =>
                    t.instrumentId.equals(instId) &
                    t.originalActionId.equals(originalActionId) &
                    t.source.equals(a.source),
              ))
              .getSingleOrNull();
      if (existing != null) return false;

      await _db
          .into(_db.corporateActionAdjustments)
          .insert(
            CorporateActionAdjustmentsCompanion.insert(
              instrumentId: instId,
              originalActionId: originalActionId,
              actionType: a.actionType,
              exDate: a.exDate,
              recordDate: Value(a.recordDate),
              ratio: Value(ratio),
              dividendAmount: Value(a.cashDividendPerShare),
              source: a.source,
              retrievalTimestamp: a.fetchedAt,
            ),
          );
      return true;
    });
  }

  /// Persists a historical share-capital row preserving derived provenance.
  Future<bool> saveShareCapital({
    required String symbol,
    required String effectiveDate,
    required double? paidUpCapitalCrore,
    required double? faceValue,
    required double? issuedSharesCrore,
    required double? outstandingSharesCrore,
    required String source,
    required DateTime fetchedAt,
    required bool isDerived,
  }) {
    return _db.runInTransaction(() async {
      final instId = await _marketDataRepo.upsertInstrument(
        exchange: 'NSE',
        symbol: symbol,
        series: 'EQ',
        name: symbol,
        instrumentType: 'EQUITY',
        source: source,
        fetchedAt: fetchedAt,
      );

      final existing =
          await (_db.select(_db.shareCapitalHistory)..where(
                (t) =>
                    t.instrumentId.equals(instId) &
                    t.effectiveDate.equals(effectiveDate) &
                    t.source.equals(source),
              ))
              .getSingleOrNull();
      if (existing != null) return false;

      await _db
          .into(_db.shareCapitalHistory)
          .insert(
            ShareCapitalHistoryCompanion.insert(
              instrumentId: instId,
              effectiveDate: effectiveDate,
              paidUpEquityCapital: Value(paidUpCapitalCrore),
              faceValue: Value(faceValue),
              issuedEquityShares: Value(issuedSharesCrore),
              outstandingShares: Value(outstandingSharesCrore),
              source: source,
              retrievalTimestamp: fetchedAt,
              isDerived: Value(isDerived),
            ),
          );
      return true;
    });
  }
}
