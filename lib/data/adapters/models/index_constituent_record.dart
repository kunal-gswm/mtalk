/// Definition of a supported NSE index constituent list.
class NseIndexDefinition {
  const NseIndexDefinition({
    required this.symbol,
    required this.name,
    required this.csvFileName,
    this.sectorCode,
    this.sectorName,
  });

  final String symbol;
  final String name;
  final String csvFileName;
  final String? sectorCode;
  final String? sectorName;

  String get url =>
      'https://nsearchives.nseindia.com/content/indices/$csvFileName';
}

/// Verified NSE constituent CSV endpoints (all returned HTTP 200 on 2026-12-29).
abstract final class NseSupportedIndices {
  static const NseIndexDefinition nifty500 = NseIndexDefinition(
    symbol: 'NIFTY 500',
    name: 'Nifty 500',
    csvFileName: 'ind_nifty500list.csv',
  );

  static const List<NseIndexDefinition> all = [
    nifty500,
    NseIndexDefinition(
      symbol: 'NIFTY BANK',
      name: 'Nifty Bank',
      csvFileName: 'ind_niftybanklist.csv',
      sectorCode: 'BANK',
      sectorName: 'Banking',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY IT',
      name: 'Nifty IT',
      csvFileName: 'ind_niftyitlist.csv',
      sectorCode: 'IT',
      sectorName: 'Information Technology',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY PHARMA',
      name: 'Nifty Pharma',
      csvFileName: 'ind_niftypharmalist.csv',
      sectorCode: 'PHARMA',
      sectorName: 'Pharmaceuticals',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY AUTO',
      name: 'Nifty Auto',
      csvFileName: 'ind_niftyautolist.csv',
      sectorCode: 'AUTO',
      sectorName: 'Automobile',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY FMCG',
      name: 'Nifty FMCG',
      csvFileName: 'ind_niftyfmcglist.csv',
      sectorCode: 'FMCG',
      sectorName: 'FMCG',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY METAL',
      name: 'Nifty Metal',
      csvFileName: 'ind_niftymetallist.csv',
      sectorCode: 'METAL',
      sectorName: 'Metals & Mining',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY REALTY',
      name: 'Nifty Realty',
      csvFileName: 'ind_niftyrealtylist.csv',
      sectorCode: 'REALTY',
      sectorName: 'Realty',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY ENERGY',
      name: 'Nifty Energy',
      csvFileName: 'ind_niftyenergylist.csv',
      sectorCode: 'ENERGY',
      sectorName: 'Energy',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY FIN SERVICE',
      name: 'Nifty Financial Services',
      csvFileName: 'ind_niftyfinancelist.csv',
      sectorCode: 'FIN_SERVICES',
      sectorName: 'Financial Services',
    ),
    NseIndexDefinition(
      symbol: 'NIFTY PSU BANK',
      name: 'Nifty PSU Bank',
      csvFileName: 'ind_niftypsubanklist.csv',
      sectorCode: 'PSU_BANK',
      sectorName: 'PSU Bank',
    ),
  ];
}

/// Parsed index constituent row before database insertion.
class IndexConstituentRecord {
  const IndexConstituentRecord({
    required this.rowNumber,
    required this.indexSymbol,
    required this.companyName,
    required this.symbol,
    required this.series,
    required this.effectiveFrom,
    this.industryName,
    this.isin,
    this.weightPct,
  });

  final int rowNumber;
  final String indexSymbol;
  final String companyName;
  final String symbol;
  final String series;
  final String? industryName;
  final String? isin;
  final double? weightPct; // Null when not supplied by source.
  final String effectiveFrom; // ISO YYYY-MM-DD

  String get uniqueKey => '$indexSymbol|$symbol|$series|$effectiveFrom';
}
