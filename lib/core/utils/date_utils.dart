/// Date formatting and parsing helpers for Indian exchange files.
abstract final class MarketDateUtils {
  static const Map<String, int> _monthAbbr = {
    'JAN': 1,
    'FEB': 2,
    'MAR': 3,
    'APR': 4,
    'MAY': 5,
    'JUN': 6,
    'JUL': 7,
    'AUG': 8,
    'SEP': 9,
    'OCT': 10,
    'NOV': 11,
    'DEC': 12,
  };

  /// Formats a [DateTime] as ISO `YYYY-MM-DD`.
  static String toIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Formats a [DateTime] as `YYYYMMDD` (used in NSE UDiFF filenames).
  static String toCompactYmd(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  /// Formats a [DateTime] as `DDMMYYYY` (used in NSE `sec_bhavdata_full`).
  static String toCompactDmy(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString().padLeft(4, '0');
    return '$d$m$y';
  }

  /// Parses an exchange date in `YYYY-MM-DD` or `DD-MMM-YYYY` format into
  /// normalized ISO `YYYY-MM-DD`. Returns `null` if invalid.
  static String? parseExchangeDateToIso(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;

    // Case 1: ISO YYYY-MM-DD
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (isoMatch != null) {
      final y = int.parse(isoMatch.group(1)!);
      final m = int.parse(isoMatch.group(2)!);
      final d = int.parse(isoMatch.group(3)!);
      return _validatedIso(y, m, d);
    }

    // Case 2: DD-MMM-YYYY (e.g. 02-Jan-2025)
    final dmyMatch = RegExp(
      r'^(\d{1,2})-([A-Za-z]{3})-(\d{4})$',
    ).firstMatch(value);
    if (dmyMatch != null) {
      final d = int.parse(dmyMatch.group(1)!);
      final mStr = dmyMatch.group(2)!.toUpperCase();
      final y = int.parse(dmyMatch.group(3)!);
      final m = _monthAbbr[mStr];
      if (m == null) return null;
      return _validatedIso(y, m, d);
    }

    // Case 3: DD-MM-YYYY (e.g. 02-01-2025 in NSE ind_close_all CSV)
    final dmyNumMatch = RegExp(
      r'^(\d{1,2})-(\d{1,2})-(\d{4})$',
    ).firstMatch(value);
    if (dmyNumMatch != null) {
      final d = int.parse(dmyNumMatch.group(1)!);
      final m = int.parse(dmyNumMatch.group(2)!);
      final y = int.parse(dmyNumMatch.group(3)!);
      return _validatedIso(y, m, d);
    }

    return null;
  }

  static String? _validatedIso(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return toIsoDate(dt);
  }
}
