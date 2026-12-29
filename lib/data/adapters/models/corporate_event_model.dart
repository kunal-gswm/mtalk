/// Normalized categories for official corporate announcements and filings.
enum CorporateEventCategory {
  quarterlyResults('EARNINGS'),
  boardMeeting('BOARD_MEETING'),
  dividend('DIVIDEND'),
  bonus('BONUS'),
  split('SPLIT'),
  rights('RIGHTS'),
  mergerAcquisition('MNA'),
  shareholding('SHAREHOLDING'),
  orderWin('ORDER_WIN'),
  materialUpdate('FILING');

  const CorporateEventCategory(this.dbValue);
  final String dbValue;

  static CorporateEventCategory classifyFromText(String headline) {
    final h = headline.toLowerCase();
    if (h.contains('financial result') || h.contains('quarterly result')) {
      return CorporateEventCategory.quarterlyResults;
    }
    if (h.contains('board meeting')) return CorporateEventCategory.boardMeeting;
    if (h.contains('dividend')) return CorporateEventCategory.dividend;
    if (h.contains('bonus')) return CorporateEventCategory.bonus;
    if (h.contains('split') || h.contains('sub-division')) {
      return CorporateEventCategory.split;
    }
    if (h.contains('rights issue')) return CorporateEventCategory.rights;
    if (h.contains('merger') ||
        h.contains('acquisition') ||
        h.contains('amalgamation')) {
      return CorporateEventCategory.mergerAcquisition;
    }
    if (h.contains('shareholding')) return CorporateEventCategory.shareholding;
    if (h.contains('order') || h.contains('contract')) {
      return CorporateEventCategory.orderWin;
    }
    return CorporateEventCategory.materialUpdate;
  }
}

/// Normalized corporate event produced by NSE or BSE adapters.
class NormalizedCorporateEvent {
  const NormalizedCorporateEvent({
    required this.symbol,
    required this.category,
    required this.headline,
    required this.eventDate,
    required this.source,
    required this.fetchedAt,
    this.sourceId,
    this.description,
    this.sourceUrl,
    this.documentUrl,
    this.isConfirmedCorporateAction = false,
  });

  final String symbol;
  final CorporateEventCategory category;
  final String headline;
  final String? description;
  final String eventDate; // ISO YYYY-MM-DD
  final String source; // e.g., 'nse_announcements', 'bse_announcements'
  final String? sourceId;
  final String? sourceUrl;
  final String? documentUrl;
  final DateTime fetchedAt;

  /// Never auto-set true from a headline alone; requires explicit confirmation.
  final bool isConfirmedCorporateAction;

  /// Deterministic deduplication key using:
  /// 1. Original source ID if present
  /// 2. Source URL if present
  /// 3. Normalized `(symbol, eventDate, headline)` fallback
  String get deduplicationKey {
    if (sourceId != null && sourceId!.trim().isNotEmpty) {
      return 'id:$source:${sourceId!.trim()}';
    }
    if (sourceUrl != null && sourceUrl!.trim().isNotEmpty) {
      return 'url:${sourceUrl!.trim()}';
    }
    final normalizedHeadline = headline
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return 'fallback:${symbol.toUpperCase()}|$eventDate|$normalizedHeadline';
  }
}

/// Deduplicates normalized corporate events without merging distinct items.
List<NormalizedCorporateEvent> deduplicateCorporateEvents(
  List<NormalizedCorporateEvent> events,
) {
  final seen = <String>{};
  final unique = <NormalizedCorporateEvent>[];
  for (final e in events) {
    if (seen.add(e.deduplicationKey)) {
      unique.add(e);
    }
  }
  return unique;
}
