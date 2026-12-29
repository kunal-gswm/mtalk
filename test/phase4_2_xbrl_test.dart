import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/errors/app_failure.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_models.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_normalizer.dart';
import 'package:money_talks/data/adapters/xbrl/xbrl_parser.dart';
import 'package:money_talks/data/repositories/phase4_data_repository.dart';

const _sampleXbrlXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<xbrli:xbrl
  xmlns:xbrli="http://www.xbrl.org/2003/instance"
  xmlns:iso4217="http://www.xbrl.org/2003/iso4217"
  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xmlns:in-bse-fin="http://www.bseindia.com/xbrl/fin/2020-03-31/in-bse-fin">
  <xbrli:context id="OneD">
    <xbrli:entity><xbrli:identifier scheme="http://www.nseindia.com/NSESymbol">TESTCO</xbrli:identifier></xbrli:entity>
    <xbrli:period><xbrli:startDate>2024-10-01</xbrli:startDate><xbrli:endDate>2024-12-31</xbrli:endDate></xbrli:period>
  </xbrli:context>
  <xbrli:context id="FourD">
    <xbrli:entity><xbrli:identifier scheme="http://www.nseindia.com/NSESymbol">TESTCO</xbrli:identifier></xbrli:entity>
    <xbrli:period><xbrli:startDate>2024-04-01</xbrli:startDate><xbrli:endDate>2024-12-31</xbrli:endDate></xbrli:period>
  </xbrli:context>
  <xbrli:context id="OneI">
    <xbrli:entity><xbrli:identifier scheme="http://www.nseindia.com/NSESymbol">TESTCO</xbrli:identifier></xbrli:entity>
    <xbrli:period><xbrli:instant>2024-12-31</xbrli:instant></xbrli:period>
  </xbrli:context>
  <xbrli:unit id="INR"><xbrli:measure>iso4217:INR</xbrli:measure></xbrli:unit>
  <xbrli:unit id="INRPerShare"><xbrli:divide><xbrli:unitNumerator><xbrli:measure>iso4217:INR</xbrli:measure></xbrli:unitNumerator><xbrli:unitDenominator><xbrli:measure>xbrli:shares</xbrli:measure></xbrli:unitDenominator></xbrli:divide></xbrli:unit>

  <in-bse-fin:RevenueFromOperations contextRef="OneD" unitRef="INR" decimals="-5">2191000000.00</in-bse-fin:RevenueFromOperations>
  <in-bse-fin:RevenueFromOperations contextRef="OneD" unitRef="INR" decimals="-5">2191000000.00</in-bse-fin:RevenueFromOperations>
  <in-bse-fin:OtherIncome contextRef="OneD" unitRef="INR" decimals="-5">-88500000.00</in-bse-fin:OtherIncome>
  <in-bse-fin:Income contextRef="OneD" unitRef="INR" decimals="-5">2102500000.00</in-bse-fin:Income>
  <in-bse-fin:Expenses contextRef="OneD" unitRef="INR" decimals="-5">2064100000.00</in-bse-fin:Expenses>
  <in-bse-fin:ProfitBeforeTax contextRef="OneD" unitRef="INR" decimals="-5">38400000.00</in-bse-fin:ProfitBeforeTax>
  <in-bse-fin:ProfitLossForPeriod contextRef="OneD" unitRef="INR" decimals="-5">12800000.00</in-bse-fin:ProfitLossForPeriod>
  <in-bse-fin:BasicEarningsLossPerShareFromContinuingAndDiscontinuedOperations contextRef="OneD" unitRef="INRPerShare" decimals="INF">1.48</in-bse-fin:BasicEarningsLossPerShareFromContinuingAndDiscontinuedOperations>
  <in-bse-fin:ExceptionalItemsBeforeTax contextRef="OneD" unitRef="INR" decimals="-5" xsi:nil="true"/>
  <in-bse-fin:CustomCompanyExtension contextRef="OneD" unitRef="INR" decimals="-5">5000000</in-bse-fin:CustomCompanyExtension>

  <!-- Cumulative 9M value in FourD must NOT overwrite Q3 OneD value -->
  <in-bse-fin:RevenueFromOperations contextRef="FourD" unitRef="INR" decimals="-5">6500000000.00</in-bse-fin:RevenueFromOperations>

  <!-- Instant Balance Sheet context -->
  <in-bse-fin:Assets contextRef="OneI" unitRef="INR" decimals="-5">1000000000.00</in-bse-fin:Assets>
  <in-bse-fin:EquityAndLiabilities contextRef="OneI" unitRef="INR" decimals="-5">1000000000.00</in-bse-fin:EquityAndLiabilities>
  <in-bse-fin:Equity contextRef="OneI" unitRef="INR" decimals="-5">600000000.00</in-bse-fin:Equity>
  <in-bse-fin:BorrowingsNoncurrent contextRef="OneI" unitRef="INR" decimals="-5">150000000.00</in-bse-fin:BorrowingsNoncurrent>

  <!-- Malformed numeric fact -->
  <in-bse-fin:FinanceCosts contextRef="OneD" unitRef="INR" decimals="-5">NOT_A_NUMBER</in-bse-fin:FinanceCosts>
</xbrli:xbrl>
''';

void main() {
  const parser = XbrlParser();
  const normalizer = XbrlNormalizer();

  test(
    'Parses contexts, units, facts, negatives, nils, duplicates, malformed facts',
    () {
      final doc = parser.parseXml(_sampleXbrlXml);
      expect(doc.namespaces['in-bse-fin'], isNotNull);
      expect(doc.contexts.length, 3);
      expect(doc.contexts['OneI']!.isInstant, isTrue);
      expect(doc.contexts['OneD']!.isDuration, isTrue);
      expect(doc.units['INR']!.isMonetary, isTrue);
      expect(doc.units['INRPerShare']!.isPerShare, isTrue);
      expect(doc.duplicateFactCount, 1);
      expect(doc.malformedFactCount, 1);

      final nilFact = doc.facts.firstWhere(
        (f) => f.localName == 'ExceptionalItemsBeforeTax',
      );
      expect(nilFact.isNil, isTrue);
      expect(nilFact.numericValue, isNull);
    },
  );

  test(
    'Normalizes INR -> CRORE, keeps EPS unscaled, picks OneD over FourD, tracks unknown concepts',
    () {
      final doc = parser.parseXml(_sampleXbrlXml);
      final result = normalizer.normalize(
        doc: doc,
        symbol: 'TESTCO',
        periodStart: '2024-10-01',
        periodEnd: '2024-12-31',
        periodType: FinancialPeriodType.q3,
        scope: FinancialScope.consolidated,
        source: 'nse_xbrl:sample',
        fetchedAt: DateTime.utc(2026, 12, 29),
      );

      expect(result.selectedContextId, 'OneD');
      expect(result.overallValidation, FinancialValidationStatus.valid);
      expect(
        result.unmappedConcepts,
        contains('in-bse-fin:CustomCompanyExtension'),
      );

      double? findValue(String code) => result.mappedFacts
          .where((f) => f.lineCode == code)
          .firstOrNull
          ?.canonicalValue;

      expect(findValue('REVENUE'), 219.1); // NOT 650 Cr from FourD
      expect(findValue('OTHER_INCOME'), -8.85);
      expect(findValue('TOTAL_INCOME'), 210.25);
      expect(findValue('PAT'), 1.28);
      expect(findValue('BASIC_EPS'), 1.48); // Unscaled per-share!
      expect(findValue('EXCEPTIONAL_ITEMS'), isNull); // Nil NOT treated as 0

      // Fundamental ratio integration on normalized values
      expect(
        FundamentalRatiosCalculator.debtToEquity(
          totalBorrowings: findValue('BORROWINGS'),
          totalEquity: findValue('TOTAL_EQUITY'),
        ),
        0.25,
      );
    },
  );

  test(
    'Derives standalone quarter from cumulative YTD minus prior cumulative',
    () {
      expect(
        XbrlNormalizer.deriveQuarterFromCumulative(
          cumulativeValue: 500.0,
          priorCumulativeValue: 220.0,
        ),
        280.0,
      );
      expect(
        XbrlNormalizer.deriveQuarterFromCumulative(
          cumulativeValue: 500.0,
          priorCumulativeValue: null,
        ),
        isNull,
      );
    },
  );

  test('Rejects invalid XML safely with FormatChangeFailure', () {
    expect(
      () => parser.parseXml('<xbrl><unclosed>'),
      throwsA(isA<FormatChangeFailure>()),
    );
  });

  test('Persists normalized XBRL statement idempotently in Drift', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = Phase4DataRepository(db);

    final doc = parser.parseXml(_sampleXbrlXml);
    final result = normalizer.normalize(
      doc: doc,
      symbol: 'TESTCO',
      periodStart: '2024-10-01',
      periodEnd: '2024-12-31',
      periodType: FinancialPeriodType.q3,
      scope: FinancialScope.consolidated,
      source: 'nse_xbrl:sample',
      fetchedAt: DateTime.utc(2026, 12, 29),
    );

    final inserted = await repo.saveFinancialStatement(result.statement);
    expect(inserted, greaterThanOrEqualTo(9));
    // Re-importing the exact same filing inserts 0 duplicate rows.
    expect(await repo.saveFinancialStatement(result.statement), 0);
  });
}
