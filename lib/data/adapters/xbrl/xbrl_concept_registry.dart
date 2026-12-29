/// Metadata mapping a standardized XBRL local concept name to a canonical
/// MoneyTalks financial line item.
class ConceptMappingEntry {
  const ConceptMappingEntry({
    required this.statementType,
    required this.lineCode,
    required this.displayLabel,
    this.isPerShare = false,
  });

  final String statementType; // PNL, BALANCE_SHEET, CASH_FLOW
  final String lineCode;
  final String displayLabel;
  final bool isPerShare;
}

/// Normalized concept registry for Indian Ind-AS / `in-bse-fin` XBRL filings.
///
/// Unknown concepts are NEVER silently mapped to unrelated line items; they
/// are recorded in `unmappedConcepts` for future review.
abstract final class XbrlConceptRegistry {
  static const Map<String, ConceptMappingEntry> byLocalName = {
    // Income Statement (PNL)
    'RevenueFromOperations': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'REVENUE',
      displayLabel: 'Revenue from Operations',
    ),
    'OtherIncome': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'OTHER_INCOME',
      displayLabel: 'Other Income',
    ),
    'Income': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'TOTAL_INCOME',
      displayLabel: 'Total Income',
    ),
    'CostOfMaterialsConsumed': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'COST_OF_MATERIALS',
      displayLabel: 'Cost of Materials Consumed',
    ),
    'PurchasesOfStockInTrade': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'PURCHASES_STOCK_IN_TRADE',
      displayLabel: 'Purchases of Stock-in-Trade',
    ),
    'ChangesInInventoriesOfFinishedGoodsWorkInProgressAndStockInTrade':
        ConceptMappingEntry(
          statementType: 'PNL',
          lineCode: 'INVENTORY_CHANGES',
          displayLabel: 'Changes in Inventories',
        ),
    'EmployeeBenefitExpense': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'EMPLOYEE_EXPENSE',
      displayLabel: 'Employee Benefit Expense',
    ),
    'FinanceCosts': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'FINANCE_COSTS',
      displayLabel: 'Finance Costs',
    ),
    'DepreciationDepletionAndAmortisationExpense': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'DEPRECIATION',
      displayLabel: 'Depreciation and Amortisation',
    ),
    'OtherExpenses': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'OTHER_EXPENSES',
      displayLabel: 'Other Expenses',
    ),
    'Expenses': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'TOTAL_EXPENSES',
      displayLabel: 'Total Expenses',
    ),
    'ProfitBeforeExceptionalItemsAndTax': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'PROFIT_BEFORE_EXCEPTIONAL_TAX',
      displayLabel: 'Profit Before Exceptional Items and Tax',
    ),
    'ExceptionalItemsBeforeTax': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'EXCEPTIONAL_ITEMS',
      displayLabel: 'Exceptional Items',
    ),
    'ProfitBeforeTax': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'PBT',
      displayLabel: 'Profit Before Tax',
    ),
    'TaxExpense': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'TAX_EXPENSE',
      displayLabel: 'Tax Expense',
    ),
    'ProfitLossForPeriod': ConceptMappingEntry(
      statementType: 'PNL',
      lineCode: 'PAT',
      displayLabel: 'Profit After Tax',
    ),
    'BasicEarningsLossPerShareFromContinuingAndDiscontinuedOperations':
        ConceptMappingEntry(
          statementType: 'PNL',
          lineCode: 'BASIC_EPS',
          displayLabel: 'Basic EPS',
          isPerShare: true,
        ),
    'DilutedEarningsLossPerShareFromContinuingAndDiscontinuedOperations':
        ConceptMappingEntry(
          statementType: 'PNL',
          lineCode: 'DILUTED_EPS',
          displayLabel: 'Diluted EPS',
          isPerShare: true,
        ),

    // Balance Sheet
    'PropertyPlantAndEquipment': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'PPE',
      displayLabel: 'Property, Plant and Equipment',
    ),
    'CapitalWorkInProgress': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'CWIP',
      displayLabel: 'Capital Work in Progress',
    ),
    'NoncurrentInvestments': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'INVESTMENTS',
      displayLabel: 'Investments',
    ),
    'Inventories': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'INVENTORIES',
      displayLabel: 'Inventories',
    ),
    'TradeReceivablesCurrent': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'TRADE_RECEIVABLES',
      displayLabel: 'Trade Receivables',
    ),
    'CashAndCashEquivalents': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'CASH_AND_EQUIVALENTS',
      displayLabel: 'Cash and Cash Equivalents',
    ),
    'Assets': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'TOTAL_ASSETS',
      displayLabel: 'Total Assets',
    ),
    'EquityShareCapital': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'SHARE_CAPITAL',
      displayLabel: 'Share Capital',
    ),
    'OtherEquity': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'OTHER_EQUITY',
      displayLabel: 'Other Equity',
    ),
    'Equity': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'TOTAL_EQUITY',
      displayLabel: 'Total Equity',
    ),
    'BorrowingsNoncurrent': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'BORROWINGS',
      displayLabel: 'Borrowings',
    ),
    'TradePayablesCurrent': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'TRADE_PAYABLES',
      displayLabel: 'Trade Payables',
    ),
    'EquityAndLiabilities': ConceptMappingEntry(
      statementType: 'BALANCE_SHEET',
      lineCode: 'TOTAL_EQUITY_LIABILITIES',
      displayLabel: 'Total Equity and Liabilities',
    ),

    // Cash Flow Statement
    'CashFlowsFromUsedInOperatingActivities': ConceptMappingEntry(
      statementType: 'CASH_FLOW',
      lineCode: 'OCF',
      displayLabel: 'Cash Flow from Operating Activities',
    ),
    'CashFlowsFromUsedInInvestingActivities': ConceptMappingEntry(
      statementType: 'CASH_FLOW',
      lineCode: 'ICF',
      displayLabel: 'Cash Flow from Investing Activities',
    ),
    'CashFlowsFromUsedInFinancingActivities': ConceptMappingEntry(
      statementType: 'CASH_FLOW',
      lineCode: 'FCF',
      displayLabel: 'Cash Flow from Financing Activities',
    ),
    'IncreaseDecreaseInCashAndCashEquivalents': ConceptMappingEntry(
      statementType: 'CASH_FLOW',
      lineCode: 'NET_CASH_CHANGE',
      displayLabel: 'Net Increase/Decrease in Cash',
    ),
    'CashAndCashEquivalentsCashFlowStatement': ConceptMappingEntry(
      statementType: 'CASH_FLOW',
      lineCode: 'CLOSING_CASH',
      displayLabel: 'Closing Cash Balance',
    ),
  };

  static ConceptMappingEntry? lookup(String localName) =>
      byLocalName[localName];
}
