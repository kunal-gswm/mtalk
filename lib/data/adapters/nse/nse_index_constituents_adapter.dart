import 'package:dio/dio.dart';

import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';
import '../models/index_constituent_record.dart';
import '../parsers/nse_constituents_parser.dart';
import '../validators/constituents_validator.dart';

/// Adapter for an official NSE index constituent CSV (Nifty 500 and sectors).
class NseIndexConstituentsAdapter
    implements MarketDataAdapter<IndexConstituentRecord> {
  NseIndexConstituentsAdapter({
    required this.indexDefinition,
    required this.httpClient,
    this.cache,
    this.parser = const NseConstituentsParser(),
    this.validator = const ConstituentsValidator(),
  });

  final NseIndexDefinition indexDefinition;
  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;
  final NseConstituentsParser parser;
  final ConstituentsValidator validator;

  @override
  String get sourceId =>
      'nse_index_${indexDefinition.symbol.toLowerCase().replaceAll(' ', '_')}';

  @override
  AdapterDataType get dataType => AdapterDataType.indexConstituents;

  @override
  Future<RawAdapterPayload> fetch(
    DateTime targetDate, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    final isoDate = MarketDateUtils.toIsoDate(targetDate);
    final url = indexDefinition.url;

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
  List<IndexConstituentRecord> parse(RawAdapterPayload payload) {
    return parser.parseBytes(
      payload.bytes,
      indexSymbol: indexDefinition.symbol,
      effectiveFrom: payload.provenance.requestedDate,
    );
  }

  @override
  ValidationResult<IndexConstituentRecord> validate(
    List<IndexConstituentRecord> records, {
    required String requestedDate,
  }) {
    return validator.validate(records, requestedDate: requestedDate);
  }
}
