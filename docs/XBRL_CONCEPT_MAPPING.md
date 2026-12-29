# MoneyTalks — XBRL Concept Mapping (`in-bse-fin` / Ind-AS)

| XBRL Local Name | Statement | Canonical Code | Canonical Unit |
| --- | --- | --- | --- |
| `RevenueFromOperations` | `PNL` | `REVENUE` | `CRORE` |
| `OtherIncome` | `PNL` | `OTHER_INCOME` | `CRORE` |
| `Income` | `PNL` | `TOTAL_INCOME` | `CRORE` |
| `CostOfMaterialsConsumed` | `PNL` | `COST_OF_MATERIALS` | `CRORE` |
| `PurchasesOfStockInTrade` | `PNL` | `PURCHASES_STOCK_IN_TRADE` | `CRORE` |
| `ChangesInInventoriesOfFinishedGoodsWorkInProgressAndStockInTrade` | `PNL` | `INVENTORY_CHANGES` | `CRORE` |
| `EmployeeBenefitExpense` | `PNL` | `EMPLOYEE_EXPENSE` | `CRORE` |
| `FinanceCosts` | `PNL` | `FINANCE_COSTS` | `CRORE` |
| `DepreciationDepletionAndAmortisationExpense` | `PNL` | `DEPRECIATION` | `CRORE` |
| `OtherExpenses` | `PNL` | `OTHER_EXPENSES` | `CRORE` |
| `Expenses` | `PNL` | `TOTAL_EXPENSES` | `CRORE` |
| `ProfitBeforeExceptionalItemsAndTax` | `PNL` | `PROFIT_BEFORE_EXCEPTIONAL_TAX` | `CRORE` |
| `ExceptionalItemsBeforeTax` | `PNL` | `EXCEPTIONAL_ITEMS` | `CRORE` |
| `ProfitBeforeTax` | `PNL` | `PBT` | `CRORE` |
| `TaxExpense` | `PNL` | `TAX_EXPENSE` | `CRORE` |
| `ProfitLossForPeriod` | `PNL` | `PAT` | `CRORE` |
| `BasicEarningsLossPerShareFromContinuingAndDiscontinuedOperations` | `PNL` | `BASIC_EPS` | `ACTUAL` (INR/share) |
| `DilutedEarningsLossPerShareFromContinuingAndDiscontinuedOperations` | `PNL` | `DILUTED_EPS` | `ACTUAL` (INR/share) |
| `PropertyPlantAndEquipment` | `BALANCE_SHEET` | `PPE` | `CRORE` |
| `CapitalWorkInProgress` | `BALANCE_SHEET` | `CWIP` | `CRORE` |
| `NoncurrentInvestments` | `BALANCE_SHEET` | `INVESTMENTS` | `CRORE` |
| `Inventories` | `BALANCE_SHEET` | `INVENTORIES` | `CRORE` |
| `TradeReceivablesCurrent` | `BALANCE_SHEET` | `TRADE_RECEIVABLES` | `CRORE` |
| `CashAndCashEquivalents` | `BALANCE_SHEET` | `CASH_AND_EQUIVALENTS` | `CRORE` |
| `Assets` | `BALANCE_SHEET` | `TOTAL_ASSETS` | `CRORE` |
| `EquityShareCapital` | `BALANCE_SHEET` | `SHARE_CAPITAL` | `CRORE` |
| `OtherEquity` | `BALANCE_SHEET` | `OTHER_EQUITY` | `CRORE` |
| `Equity` | `BALANCE_SHEET` | `TOTAL_EQUITY` | `CRORE` |
| `BorrowingsNoncurrent` | `BALANCE_SHEET` | `BORROWINGS` | `CRORE` |
| `TradePayablesCurrent` | `BALANCE_SHEET` | `TRADE_PAYABLES` | `CRORE` |
| `EquityAndLiabilities` | `BALANCE_SHEET` | `TOTAL_EQUITY_LIABILITIES` | `CRORE` |
| `CashFlowsFromUsedInOperatingActivities` | `CASH_FLOW` | `OCF` | `CRORE` |
| `CashFlowsFromUsedInInvestingActivities` | `CASH_FLOW` | `ICF` | `CRORE` |
| `CashFlowsFromUsedInFinancingActivities` | `CASH_FLOW` | `FCF` | `CRORE` |
| `IncreaseDecreaseInCashAndCashEquivalents` | `CASH_FLOW` | `NET_CASH_CHANGE` | `CRORE` |
| `CashAndCashEquivalentsCashFlowStatement` | `CASH_FLOW` | `CLOSING_CASH` | `CRORE` |

Unmapped concepts are preserved in `XbrlExtractionResult.unmappedConcepts` and never silently coerced to unrelated fields.
