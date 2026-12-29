import '../models/financial_statement_model.dart';
import 'xbrl_concept_registry.dart';
import 'xbrl_models.dart';

/// Accounting consistency validator for normalized XBRL statements.
///
/// Tolerates small rounding differences (`decimals`) without rejecting valid
/// filings containing legitimate exceptional items.
class XbrlFinancialValidator {
  const XbrlFinancialValidator();

  List<FinancialValidationFinding> validate(
    List<MappedFinancialFact> mappedFacts, {
    double toleranceCrores = 1.0,
  }) {
    final byCode = <String, double>{
      for (final f in mappedFacts) f.lineCode: f.canonicalValue,
    };
    final findings = <FinancialValidationFinding>[];

    // 1. Income Statement: Total Income ≈ Revenue + Other Income
    final rev = byCode['REVENUE'];
    final otherInc = byCode['OTHER_INCOME'];
    final totInc = byCode['TOTAL_INCOME'];
    if (rev != null && otherInc != null && totInc != null) {
      final diff = (totInc - (rev + otherInc)).abs();
      findings.add(
        FinancialValidationFinding(
          rule: 'PNL_TOTAL_INCOME',
          status: diff <= toleranceCrores
              ? FinancialValidationStatus.valid
              : FinancialValidationStatus.warning,
          message: diff <= toleranceCrores
              ? 'Total income reconciles with revenue + other income.'
              : 'Total income differs from revenue + other income by ${diff.toStringAsFixed(2)} Cr.',
          difference: diff,
        ),
      );
    }

    // 2. Income Statement: PBT ≈ Total Income - Total Expenses (+ exceptional items)
    final totExp = byCode['TOTAL_EXPENSES'];
    final pbt = byCode['PBT'];
    final exceptional = byCode['EXCEPTIONAL_ITEMS'] ?? 0.0;
    if (totInc != null && totExp != null && pbt != null) {
      final expectedPbt = totInc - totExp + exceptional;
      final diff = (pbt - expectedPbt).abs();
      findings.add(
        FinancialValidationFinding(
          rule: 'PNL_PROFIT_BEFORE_TAX',
          status: diff <= toleranceCrores
              ? FinancialValidationStatus.valid
              : FinancialValidationStatus.warning,
          message: diff <= toleranceCrores
              ? 'PBT reconciles with total income - total expenses (+ exceptional).'
              : 'PBT differs by ${diff.toStringAsFixed(2)} Cr (may reflect unmapped exceptional/discontinued/JV items).',
          difference: diff,
        ),
      );
    }

    // 3. Balance Sheet: Total Assets ≈ Total Equity & Liabilities
    final assets = byCode['TOTAL_ASSETS'];
    final eqLiab = byCode['TOTAL_EQUITY_LIABILITIES'];
    if (assets != null && eqLiab != null) {
      final diff = (assets - eqLiab).abs();
      findings.add(
        FinancialValidationFinding(
          rule: 'BS_ACCOUNTING_EQUATION',
          status: diff <= toleranceCrores
              ? FinancialValidationStatus.valid
              : FinancialValidationStatus.invalid,
          message: diff <= toleranceCrores
              ? 'Balance sheet balances (Assets = Equity + Liabilities).'
              : 'Balance sheet imbalance of ${diff.toStringAsFixed(2)} Cr.',
          difference: diff,
        ),
      );
    }

    if (findings.isEmpty) {
      findings.add(
        const FinancialValidationFinding(
          rule: 'GENERAL',
          status: FinancialValidationStatus.notVerifiable,
          message: 'Insufficient line items to run cross-statement checks.',
        ),
      );
    }

    return findings;
  }

  FinancialValidationStatus overallStatus(
    List<FinancialValidationFinding> findings,
  ) {
    if (findings.any((f) => f.status == FinancialValidationStatus.invalid)) {
      return FinancialValidationStatus.invalid;
    }
    if (findings.any((f) => f.status == FinancialValidationStatus.warning)) {
      return FinancialValidationStatus.warning;
    }
    if (findings.any((f) => f.status == FinancialValidationStatus.valid)) {
      return FinancialValidationStatus.valid;
    }
    return FinancialValidationStatus.notVerifiable;
  }
}

/// Normalizes a parsed [XbrlDocument] into canonical MoneyTalks statements
/// (INR monetary facts → `CRORE`, per-share EPS left unscaled).
class XbrlNormalizer {
  const XbrlNormalizer({this.validator = const XbrlFinancialValidator()});

  final XbrlFinancialValidator validator;

  /// Selects the primary reporting context (prefers `OneD` or shortest
  /// non-dimensional duration context matching [periodEnd]) so single-quarter
  /// values are never confused with YTD cumulative values (`FourD`).
  XbrlContext? selectPrimaryDurationContext(
    XbrlDocument doc, {
    required String periodEnd,
    String? periodStart,
  }) {
    final candidates = doc.contexts.values
        .where((c) => !c.hasDimension && c.isDuration && c.endDate == periodEnd)
        .toList();

    if (candidates.isEmpty) return null;

    if (periodStart != null) {
      final exact = candidates
          .where((c) => c.startDate == periodStart)
          .toList();
      if (exact.isNotEmpty) return exact.first;
    }

    // Pure date-based fallback: shortest duration context ending on periodEnd.
    // Never assume context IDs like "OneD" have universal meaning across filings.
    candidates.sort(
      (a, b) => (a.durationDays ?? 9999).compareTo(b.durationDays ?? 9999),
    );
    return candidates.first;
  }

  /// Derives a standalone quarter value from cumulative YTD minus prior cumulative.
  /// Returns `null` if either input is unavailable or non-finite.
  static double? deriveQuarterFromCumulative({
    required double? cumulativeValue,
    required double? priorCumulativeValue,
  }) {
    if (cumulativeValue == null ||
        priorCumulativeValue == null ||
        !cumulativeValue.isFinite ||
        !priorCumulativeValue.isFinite) {
      return null;
    }
    return cumulativeValue - priorCumulativeValue;
  }

  XbrlExtractionResult normalize({
    required XbrlDocument doc,
    required String symbol,
    required String periodStart,
    required String periodEnd,
    required FinancialPeriodType periodType,
    required FinancialScope scope,
    required String source,
    required DateTime fetchedAt,
    bool isAudited = false,
  }) {
    final durationCtx = selectPrimaryDurationContext(
      doc,
      periodEnd: periodEnd,
      periodStart: periodStart,
    );
    final instantCtx = doc.contexts.values
        .where(
          (c) => !c.hasDimension && c.isInstant && c.instantDate == periodEnd,
        )
        .firstOrNull;

    final allowedCtxIds = <String>{?durationCtx?.id, ?instantCtx?.id};

    final mappedFacts = <MappedFinancialFact>[];
    final unmapped = <String>{};
    final lineInputs = <FinancialLineItemInput>[];
    final seenCodes = <String>{};

    for (final fact in doc.facts) {
      if (fact.isNil || fact.numericValue == null) continue;
      if (!allowedCtxIds.contains(fact.contextRef)) continue;

      final mapping = XbrlConceptRegistry.lookup(fact.localName);
      if (mapping == null) {
        unmapped.add(fact.qName);
        continue;
      }

      final unit = fact.unitRef != null ? doc.units[fact.unitRef!] : null;
      final isPerShare = mapping.isPerShare || (unit?.isPerShare ?? false);
      final isMonetary = !isPerShare && (unit?.isMonetary ?? true);

      final canonicalValue = isMonetary
          ? _round4(
              FinancialUnitScale.actual.convertTo(
                fact.numericValue!,
                FinancialUnitScale.crore,
              ),
            )
          : _round4(fact.numericValue!);

      final dedupKey = '${mapping.statementType}|${mapping.lineCode}';
      if (!seenCodes.add(dedupKey)) continue;

      mappedFacts.add(
        MappedFinancialFact(
          statementType: mapping.statementType,
          lineCode: mapping.lineCode,
          displayLabel: mapping.displayLabel,
          canonicalValue: canonicalValue,
          canonicalUnit: isMonetary
              ? FinancialUnitScale.crore
              : FinancialUnitScale.actual,
          originalQName: fact.qName,
          originalUnit: unit?.measure ?? fact.unitRef ?? 'unknown',
          originalValue: fact.numericValue!,
          origin: FactOrigin.direct,
          decimals: fact.decimals,
        ),
      );

      lineInputs.add(
        FinancialLineItemInput(
          statementType: mapping.statementType,
          lineCode: mapping.lineCode,
          displayLabel: mapping.displayLabel,
          value: canonicalValue,
        ),
      );
    }

    final findings = validator.validate(mappedFacts);
    final overall = validator.overallStatus(findings);

    final statement = NormalizedFinancialStatement(
      symbol: symbol.toUpperCase(),
      periodStart: durationCtx?.startDate ?? periodStart,
      periodEnd: durationCtx?.endDate ?? periodEnd,
      periodType: periodType,
      scope: scope,
      currency: 'INR',
      unit: FinancialUnitScale.crore,
      isAudited: isAudited,
      source: source,
      fetchedAt: fetchedAt.toUtc(),
      lineItems: lineInputs,
    );

    return XbrlExtractionResult(
      statement: statement,
      mappedFacts: mappedFacts,
      unmappedConcepts: unmapped.toList()..sort(),
      validationFindings: findings,
      overallValidation: overall,
      duplicateFactCount: doc.duplicateFactCount,
      malformedFactCount: doc.malformedFactCount,
      selectedContextId: durationCtx?.id,
    );
  }

  static double _round4(double v) => (v * 10000.0).roundToDouble() / 10000.0;
}
