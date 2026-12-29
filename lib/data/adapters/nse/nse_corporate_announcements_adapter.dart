import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';
import '../models/corporate_event_model.dart';

/// Adapter for live NSE public corporate announcements JSON API.
///
/// Verified endpoint (HTTP 200 on 2026-12-29, no cookies required):
/// `https://www.nseindia.com/api/corporate-announcements?index=equities`
///
/// Note: BSE public announcements (`api.bseindia.com`) returned HTTP 403
/// Forbidden during Phase 4.1 verification and is intentionally left disabled.
class NseCorporateAnnouncementsAdapter
    implements MarketDataAdapter<NormalizedCorporateEvent> {
  NseCorporateAnnouncementsAdapter({required this.httpClient, this.cache});

  static const String endpointUrl =
      'https://www.nseindia.com/api/corporate-announcements?index=equities';

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;

  @override
  String get sourceId => 'nse_announcements';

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
      endpointUrl,
      headers: const {'Accept': 'application/json, text/plain, */*'},
      cancelToken: cancelToken,
    );
    final hash = HashUtils.sha256Bytes(response.bytes);

    if (cache != null) {
      await cache!.put(
        source: sourceId,
        targetDate: isoDate,
        url: endpointUrl,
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
        sourceUrl: endpointUrl,
        requestedDate: isoDate,
        fetchedAt: response.fetchedAt,
        payloadHash: hash,
      ),
    );
  }

  @override
  List<NormalizedCorporateEvent> parse(RawAdapterPayload payload) {
    final text = utf8.decode(payload.bytes, allowMalformed: true);
    return parseJson(text, fetchedAt: payload.provenance.fetchedAt);
  }

  List<NormalizedCorporateEvent> parseJson(
    String jsonText, {
    required DateTime fetchedAt,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (e) {
      throw FormatChangeFailure(
        'Malformed JSON returned by NSE corporate announcements API.',
        cause: e,
      );
    }

    if (decoded is! List) {
      throw const FormatChangeFailure(
        'Expected JSON array from NSE corporate announcements API.',
      );
    }

    final events = <NormalizedCorporateEvent>[];
    for (final entry in decoded) {
      if (entry is! Map<String, Object?>) continue;

      final symbol = (entry['symbol'] as String?)?.trim() ?? '';
      final desc = (entry['desc'] as String?)?.trim() ?? '';
      final body = (entry['attchmntText'] as String?)?.trim() ?? '';
      final headline = desc.isNotEmpty ? desc : body;
      final sortDate = (entry['sort_date'] as String?)?.trim() ?? '';
      final eventDate = sortDate.length >= 10
          ? sortDate.substring(0, 10)
          : MarketDateUtils.parseExchangeDateToIso(
                  (entry['an_dt'] as String?)?.split(' ').first ?? '',
                ) ??
                '';

      if (symbol.isEmpty || headline.isEmpty || eventDate.isEmpty) {
        continue;
      }

      final seqId = (entry['seq_id'] as String?)?.trim();
      final docUrl = (entry['attchmntFile'] as String?)?.trim();

      events.add(
        NormalizedCorporateEvent(
          symbol: symbol.toUpperCase(),
          category: CorporateEventCategory.classifyFromText('$desc $body'),
          headline: headline,
          description: body.isEmpty ? null : body,
          eventDate: eventDate,
          source: sourceId,
          sourceId: (seqId != null && seqId.isNotEmpty) ? seqId : null,
          documentUrl: (docUrl != null && docUrl.isNotEmpty) ? docUrl : null,
          fetchedAt: fetchedAt.toUtc(),
        ),
      );
    }

    return deduplicateCorporateEvents(events);
  }

  @override
  ValidationResult<NormalizedCorporateEvent> validate(
    List<NormalizedCorporateEvent> records, {
    required String requestedDate,
  }) {
    if (records.isEmpty) {
      return const ValidationResult<NormalizedCorporateEvent>(
        validRecords: [],
        rejectedRecords: [],
        fatalError:
            'NSE corporate announcements response contained zero valid items.',
      );
    }

    final valid = <NormalizedCorporateEvent>[];
    final rejected = <RejectedRecord>[];
    final seen = <String>{};

    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      if (r.symbol.isEmpty || r.headline.isEmpty) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol.isEmpty ? '<empty>' : r.symbol,
            reason: 'Missing symbol or headline',
          ),
        );
      } else if (!seen.add(r.deduplicationKey)) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol,
            reason: 'Duplicate announcement (${r.deduplicationKey})',
          ),
        );
      } else {
        valid.add(r);
      }
    }

    return ValidationResult<NormalizedCorporateEvent>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }
}
