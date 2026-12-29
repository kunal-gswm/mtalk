/// Parsed end-of-day equity Bhavcopy row before database insertion.
class BhavcopyRecord {
  const BhavcopyRecord({
    required this.rowNumber,
    required this.exchange,
    required this.symbol,
    required this.series,
    required this.tradeDate,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
    this.isin,
    this.instrumentName,
    this.prevClose,
    this.lastPrice,
    this.vwap,
    this.turnover,
    this.tradesCount,
    this.deliverableQty,
    this.deliverablePct,
    this.currency = 'INR',
    this.valueUnit = 'ACTUAL',
  });

  final int rowNumber;
  final String exchange;
  final String symbol;
  final String series;
  final String? isin;
  final String? instrumentName;
  final String tradeDate; // ISO YYYY-MM-DD
  final double open;
  final double high;
  final double low;
  final double close;
  final double? prevClose;
  final double? lastPrice;
  final double? vwap;
  final int volume;
  final double? turnover;
  final int? tradesCount;
  final int? deliverableQty;
  final double? deliverablePct;
  final String currency;
  final String valueUnit;

  String get uniqueKey => '$exchange|$symbol|$series|$tradeDate';
}
