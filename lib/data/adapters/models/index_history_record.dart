/// Parsed official NSE daily index OHLC row from `ind_close_all_DDMMYYYY.csv`.
class IndexHistoryRecord {
  const IndexHistoryRecord({
    required this.rowNumber,
    required this.indexName,
    required this.symbol,
    required this.tradeDate,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume = 0,
    this.turnoverInr,
    this.pe,
    this.pb,
    this.divYield,
  });

  final int rowNumber;
  final String indexName;
  final String symbol; // Uppercase canonical symbol, e.g. 'NIFTY 50'
  final String tradeDate; // ISO YYYY-MM-DD
  final double open;
  final double high;
  final double low;
  final double close;
  final int volume;
  final double? turnoverInr; // Converted from Rs. Cr. (* 1e7)
  final double? pe;
  final double? pb;
  final double? divYield;

  String get uniqueKey => 'NSE|$symbol|IDX|$tradeDate';
}
