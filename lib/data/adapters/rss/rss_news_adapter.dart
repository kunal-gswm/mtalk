import 'package:dio/dio.dart';

import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';
import '../parsers/rss_news_parser.dart';

/// HTTP adapter wrapping [RssNewsParser] for public financial RSS feeds.
///
/// Verified default feed (HTTP 200 on 2026-12-29):
/// `https://economictimes.indiatimes.com/markets/rssfeeds/1977021501.cms`
class RssNewsAdapter implements MarketDataAdapter<NormalizedNewsArticle> {
  RssNewsAdapter({
    required this.httpClient,
    this.cache,
    this.feedUrl = economicTimesMarketsUrl,
    this.publisher = 'Economic Times',
    this.parser = const RssNewsParser(),
  });

  static const String economicTimesMarketsUrl =
      'https://economictimes.indiatimes.com/markets/rssfeeds/1977021501.cms';

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;
  final String feedUrl;
  final String publisher;
  final RssNewsParser parser;

  @override
  String get sourceId =>
      'rss_${publisher.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';

  @override
  AdapterDataType get dataType => AdapterDataType.equityBhavcopy;

  @override
  Future<RawAdapterPayload> fetch(
    DateTime targetDate, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final isoDate = MarketDateUtils.toIsoDate(targetDate);

    if (!forceRefresh && cache != null) {
      final cached = await cache!.get(sourceId, isoDate);
      if (cached != null) {
        return RawAdapterPayload(
          bytes: cached.bytes,
          contentType: cached.metadata.contentType,
          provenance: DataProvenance(
            source: sourceId,
            sourceUrl: cached.metadata.url,
            requestedDate: isoDate,
            fetchedAt: cached.metadata.fetchedAt,
            payloadHash: cached.metadata.sha256,
            fromCache: true,
          ),
        );
      }
    }

    final response = await httpClient.getBytes(
      feedUrl,
      headers: const {
        'Accept': 'application/rss+xml, application/xml, text/xml',
      },
      cancelToken: cancelToken,
    );
    final hash = HashUtils.sha256Bytes(response.bytes);

    if (cache != null) {
      await cache!.put(
        source: sourceId,
        targetDate: isoDate,
        url: feedUrl,
        bytes: response.bytes,
        fetchedAt: response.fetchedAt,
        contentType: response.contentType,
      );
    }

    return RawAdapterPayload(
      bytes: response.bytes,
      contentType: response.contentType,
      provenance: DataProvenance(
        source: sourceId,
        sourceUrl: feedUrl,
        requestedDate: isoDate,
        fetchedAt: response.fetchedAt,
        payloadHash: hash,
      ),
    );
  }

  @override
  List<NormalizedNewsArticle> parse(RawAdapterPayload payload) {
    return parser.parseBytes(
      payload.bytes,
      publisher: publisher,
      source: sourceId,
      fetchedAt: payload.provenance.fetchedAt,
    );
  }

  @override
  ValidationResult<NormalizedNewsArticle> validate(
    List<NormalizedNewsArticle> records, {
    required String requestedDate,
  }) {
    if (records.isEmpty) {
      return const ValidationResult<NormalizedNewsArticle>(
        validRecords: [],
        rejectedRecords: [],
        fatalError: 'RSS feed contained zero valid articles.',
      );
    }
    return ValidationResult<NormalizedNewsArticle>(
      validRecords: records,
      rejectedRecords: const [],
    );
  }
}
