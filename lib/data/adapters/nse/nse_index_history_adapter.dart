import 'package:dio/dio.dart';

import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';
import '../models/index_history_record.dart';
import '../parsers/nse_index_history_parser.dart';
import '../validators/nse_index_history_validator.dart';

/// Adapter for official NSE daily index close files.
///
/// Verified endpoint (HTTP 200 on 2026-12-29):
/// `https://nsearchives.nseindia.com/content/indices/ind_close_all_{DDMMYYYY}.csv`
class NseIndexHistoryAdapter implements MarketDataAdapter<IndexHistoryRecord> {
  NseIndexHistoryAdapter({
    required this.httpClient,
    this.cache,
    this.onlySymbols = defaultTargetSymbols,
    this.parser = const NseIndexHistoryParser(),
    this.validator = const NseIndexHistoryValidator(),
  });

  static const Set<String> defaultTargetSymbols = {
    'NIFTY 50',
    'NIFTY 500',
    'NIFTY BANK',
    'NIFTY IT',
    'NIFTY PHARMA',
    'NIFTY AUTO',
    'NIFTY FMCG',
    'NIFTY METAL',
    'NIFTY REALTY',
    'NIFTY ENERGY',
    'NIFTY FIN SERVICE',
    'NIFTY PSU BANK',
  };

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;
  final Set<String>? onlySymbols;
  final NseIndexHistoryParser parser;
  final NseIndexHistoryValidator validator;

  List<RejectedRecord> _lastParseRejections = const [];

  @override
  String get sourceId => 'nse_index_history';

  @override
  AdapterDataType get dataType => AdapterDataType.equityBhavcopy;

  String buildUrl(DateTime targetDate) {
    final dmy = MarketDateUtils.toCompactDmy(targetDate);
    return 'https://nsearchives.nseindia.com/content/indices/'
        'ind_close_all_$dmy.csv';
  }

  @override
  Future<RawAdapterPayload> fetch(
    DateTime targetDate, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final isoDate = MarketDateUtils.toIsoDate(targetDate);
    final url = buildUrl(targetDate);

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

    final response = await httpClient.getBytes(url, cancelToken: cancelToken);
    final hash = HashUtils.sha256Bytes(response.bytes);

    if (cache != null) {
      await cache!.put(
        source: sourceId,
        targetDate: isoDate,
        url: url,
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
        sourceUrl: url,
        requestedDate: isoDate,
        fetchedAt: response.fetchedAt,
        payloadHash: hash,
      ),
    );
  }

  @override
  List<IndexHistoryRecord> parse(RawAdapterPayload payload) {
    final parsed = parser.parseBytes(payload.bytes, onlySymbols: onlySymbols);
    _lastParseRejections = parsed.parseErrors
        .map(
          (e) => RejectedRecord(
            rowNumber: e.rowNumber,
            identifier: e.identifier,
            reason: e.reason,
          ),
        )
        .toList();
    return parsed.records;
  }

  @override
  ValidationResult<IndexHistoryRecord> validate(
    List<IndexHistoryRecord> records, {
    required String requestedDate,
  }) {
    return validator.validate(
      records,
      requestedDate: requestedDate,
      initialRejections: _lastParseRejections,
    );
  }
}
