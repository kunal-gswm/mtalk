import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/http_client.dart';
import '../cache/response_cache.dart';
import '../nse/nse_financial_results_adapter.dart';
import 'xbrl_models.dart';
import 'xbrl_normalizer.dart';
import 'xbrl_parser.dart';

/// Downloads, caches (SHA-256), parses, normalizes, and validates an NSE
/// Ind-AS XBRL filing document.
class XbrlExtractorAdapter {
  XbrlExtractorAdapter({
    required this.httpClient,
    this.cache,
    this.parser = const XbrlParser(),
    this.normalizer = const XbrlNormalizer(),
  });

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;
  final XbrlParser parser;
  final XbrlNormalizer normalizer;

  Future<XbrlExtractionResult> extractFromFiling(
    NseFinancialResultFiling filing, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final url = filing.xbrlUrl?.trim();
    if (url == null || url.isEmpty || url.endsWith('/-')) {
      throw ArgumentError(
        'Filing ${filing.seqNumber} has no valid downloadable xbrlUrl.',
      );
    }

    final cacheKey = 'xbrl_${filing.symbol}_${filing.seqNumber}';
    String xmlText;
    DateTime fetchedAt;

    final cached = (!forceRefresh && cache != null)
        ? await cache!.get(cacheKey, filing.periodEnd)
        : null;
    if (cached != null) {
      xmlText = utf8.decode(cached.bytes, allowMalformed: true);
      fetchedAt = cached.metadata.fetchedAt;
    } else {
      final resp = await httpClient.getBytes(
        url,
        headers: const {'Accept': 'application/xml, text/xml, */*'},
        cancelToken: cancelToken,
      );
      if (cache != null) {
        await cache!.put(
          source: cacheKey,
          targetDate: filing.periodEnd,
          url: url,
          bytes: resp.bytes,
          fetchedAt: resp.fetchedAt,
          contentType: resp.contentType,
        );
      }
      xmlText = utf8.decode(resp.bytes, allowMalformed: true);
      fetchedAt = resp.fetchedAt;
    }

    final doc = parser.parseXml(xmlText);
    return normalizer.normalize(
      doc: doc,
      symbol: filing.symbol,
      periodStart: filing.periodStart,
      periodEnd: filing.periodEnd,
      periodType: filing.periodType,
      scope: filing.scope,
      source: 'nse_xbrl:${filing.seqNumber}',
      fetchedAt: fetchedAt,
      isAudited: filing.isAudited,
    );
  }
}
