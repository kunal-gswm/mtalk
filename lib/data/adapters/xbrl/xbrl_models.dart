import '../models/financial_statement_model.dart';

/// Whether a normalized financial fact was directly reported or derived.
enum FactOrigin {
  direct('DIRECT'),
  derived('DERIVED'),
  unavailable('UNAVAILABLE'),
  rejected('REJECTED');

  const FactOrigin(this.label);
  final String label;
}

/// Validation severity returned by [XbrlFinancialValidator].
enum FinancialValidationStatus {
  valid('VALID'),
  warning('WARNING'),
  invalid('INVALID'),
  notVerifiable('NOT_VERIFIABLE');

  const FinancialValidationStatus(this.label);
  final String label;
}

/// Single validation finding with numeric discrepancy details.
class FinancialValidationFinding {
  const FinancialValidationFinding({
    required this.rule,
    required this.status,
    required this.message,
    this.difference,
  });

  final String rule;
  final FinancialValidationStatus status;
  final String message;
  final double? difference;
}

/// Extracted XBRL context (`xbrli:context`).
class XbrlContext {
  const XbrlContext({
    required this.id,
    required this.entityIdentifier,
    this.instantDate,
    this.startDate,
    this.endDate,
    this.hasDimension = false,
  });

  final String id;
  final String entityIdentifier;
  final String? instantDate; // ISO YYYY-MM-DD (Balance Sheet)
  final String? startDate; // ISO YYYY-MM-DD (Duration)
  final String? endDate; // ISO YYYY-MM-DD (Duration)
  final bool hasDimension;

  bool get isInstant => instantDate != null;
  bool get isDuration => startDate != null && endDate != null;

  /// Approximate calendar duration in days (used to separate Quarter vs YTD).
  int? get durationDays {
    if (!isDuration) return null;
    final s = DateTime.tryParse(startDate!);
    final e = DateTime.tryParse(endDate!);
    if (s == null || e == null) return null;
    return e.difference(s).inDays + 1;
  }
}

/// Extracted XBRL unit (`xbrli:unit`).
class XbrlUnit {
  const XbrlUnit({
    required this.id,
    required this.measure,
    this.isMonetary = false,
    this.isPerShare = false,
    this.isShares = false,
    this.isPure = false,
  });

  final String id;
  final String measure;
  final bool isMonetary;
  final bool isPerShare;
  final bool isShares;
  final bool isPure;
}

/// Raw fact extracted from an XBRL instance document.
class XbrlFact {
  const XbrlFact({
    required this.qName,
    required this.localName,
    required this.contextRef,
    required this.unitRef,
    required this.rawValue,
    required this.isNil,
    this.numericValue,
    this.decimals,
  });

  final String qName;
  final String localName;
  final String contextRef;
  final String? unitRef;
  final String rawValue;
  final double? numericValue;
  final String? decimals;
  final bool isNil;
}

/// Complete parsed XBRL instance document.
class XbrlDocument {
  const XbrlDocument({
    required this.namespaces,
    required this.contexts,
    required this.units,
    required this.facts,
    required this.duplicateFactCount,
    required this.malformedFactCount,
  });

  final Map<String, String> namespaces;
  final Map<String, XbrlContext> contexts;
  final Map<String, XbrlUnit> units;
  final List<XbrlFact> facts;
  final int duplicateFactCount;
  final int malformedFactCount;
}

/// Normalized mapped financial line item retaining original XBRL provenance.
class MappedFinancialFact {
  const MappedFinancialFact({
    required this.statementType,
    required this.lineCode,
    required this.displayLabel,
    required this.canonicalValue,
    required this.canonicalUnit,
    required this.originalQName,
    required this.originalUnit,
    required this.originalValue,
    required this.origin,
    this.decimals,
  });

  final String statementType; // PNL, BALANCE_SHEET, CASH_FLOW
  final String lineCode;
  final String displayLabel;
  final double canonicalValue;
  final FinancialUnitScale
  canonicalUnit; // CRORE for monetary, ACTUAL for EPS/shares
  final String originalQName;
  final String originalUnit;
  final double originalValue;
  final FactOrigin origin;
  final String? decimals;
}

/// Full result of extracting, normalizing, and validating an XBRL filing.
class XbrlExtractionResult {
  const XbrlExtractionResult({
    required this.statement,
    required this.mappedFacts,
    required this.unmappedConcepts,
    required this.validationFindings,
    required this.overallValidation,
    required this.duplicateFactCount,
    required this.malformedFactCount,
    this.selectedContextId,
  });

  final NormalizedFinancialStatement statement;
  final List<MappedFinancialFact> mappedFacts;
  final List<String> unmappedConcepts;
  final List<FinancialValidationFinding> validationFindings;
  final FinancialValidationStatus overallValidation;
  final int duplicateFactCount;
  final int malformedFactCount;
  final String? selectedContextId;
}
