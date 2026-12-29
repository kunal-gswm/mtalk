import 'package:drift/drift.dart';

import 'master_tables.dart';

/// Public RSS news article metadata (headline, link, summary only).
@TableIndex(name: 'idx_news_articles_published', columns: {#publishedAt})
class NewsArticles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get url => text().unique()();
  TextColumn get title => text()();
  TextColumn get summary => text().nullable()();
  TextColumn get publisher => text()();
  TextColumn get category => text().nullable()();
  DateTimeColumn get publishedAt => dateTime()();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();
}

/// Links news articles to related instruments and/or sectors.
@TableIndex(name: 'idx_news_entities_article', columns: {#articleId})
@TableIndex(name: 'idx_news_entities_instrument', columns: {#instrumentId})
class NewsEntities extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get articleId => integer().references(NewsArticles, #id)();
  IntColumn get instrumentId =>
      integer().nullable().references(Instruments, #id)();
  IntColumn get sectorId => integer().nullable().references(Sectors, #id)();
  RealColumn get relevanceScore => real().nullable()();
  TextColumn get matchMethod => text().withDefault(const Constant('RULE'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Official company announcements, board meetings, and regulatory filings.
@TableIndex(
  name: 'idx_corporate_events_instrument_date',
  columns: {#instrumentId, #eventDate},
)
class CorporateEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get instrumentId => integer().references(Instruments, #id)();
  TextColumn get eventType => text()(); // FILING, EARNINGS, BOARD_MEETING, NEWS
  TextColumn get eventDate => text()(); // ISO YYYY-MM-DD
  TextColumn get headline => text()();
  TextColumn get details => text().nullable()();
  TextColumn get referenceUrl => text().nullable()();
  TextColumn get source => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {instrumentId, eventType, eventDate, source, headline},
  ];
}
