import 'package:dio/dio.dart';

import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';
import '../models/bhavcopy_record.dart';
import '../parsers/nse_bhavcopy_parser.dart';
import '../validators/bhavcopy_validator.dart';

/// Adapter for NSE public equity Bhavcopy files.
///
/// Primary verified format (HTTP 200 on 2026-12-29):
/// `https://nsearchives.nseindia.com/products/content/sec_bhavdata_full_{DDMMYYYY}.csv`
///
/// Also supports UDiFF ZIP archives via [useUdiffZip]:
/// `https://nsearchives.nseindia.com/content/cm/BhavCopy_NSE_CM_0_0_0_{YYYYMMDD}_F_0000.csv.zip`
class NseBhavcopyAdapter implements MarketDataAdapter<BhavcopyRecord> {
  NseBhavcopyAdapter({
    required this.httpClient,
    this.cache,
    this.useUdiffZip = false,
    this.parser = const NseBhavcopyParser(),
    this.validator = const BhavcopyValidator(),
  });

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;
  final bool useUdiffZip;
  final NseBhavcopyParser parser;
  final BhavcopyValidator validator;

  List<RejectedRecord> _lastParseRejections = const [];

  @override
  String get sourceId => useUdiffZip ? 'nse_bhavcopy_udiff' : 'nse_bhavcopy';

  @override
  AdapterDataType get dataType => AdapterDataType.equityBhavcopy;

  String buildUrl(DateTime targetDate) {
    if (useUdiffZip) {
      final ymd = MarketDateUtils.toCompactYmd(targetDate);
      return 'https://nsearchives.nseindia.com/content/cm/'
          'BhavCopy_NSE_CM_0_0_0_${ymd}_F_0000.csv.zip';
    }
    final dmy = MarketDateUtils.toCompactDmy(targetDate);
    return 'https://nsearchives.nseindia.com/products/content/'
        'sec_bhavdata_full_$dmy.csv';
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
  List<BhavcopyRecord> parse(RawAdapterPayload payload) {
    final parsed = parser.parseBytes(
      payload.bytes,
      contentType: payload.contentType,
    );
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
  ValidationResult<BhavcopyRecord> validate(
    List<BhavcopyRecord> records, {
    required String requestedDate,
  }) {
    return validator.validate(
      records,
      requestedDate: requestedDate,
      initialRejections: _lastParseRejections,
    );
  }
}
