import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';

/// Normalized shareholding snapshot from NSE `corporate-share-holdings-master`.
///
/// Verified endpoint (HTTP 200 on 2026-12-29, 2,383 rows, no cookies):
/// `https://www.nseindia.com/api/corporate-share-holdings-master?index=equities`
class ShareholdingSnapshot {
  const ShareholdingSnapshot({
    required this.symbol,
    required this.companyName,
    required this.quarterEnd,
    required this.recordId,
    required this.promoterPct,
    required this.publicPct,
    required this.employeeTrustPct,
    required this.isRevised,
    required this.source,
    required this.fetchedAt,
    this.isin,
    this.submissionDate,
    this.xbrlUrl,
  });

  final String symbol;
  final String companyName;
  final String? isin;
  final String quarterEnd; // ISO YYYY-MM-DD
  final String? submissionDate;
  final String recordId;
  final double promoterPct;
  final double publicPct;
  final double employeeTrustPct;
  final bool isRevised;
  final String? xbrlUrl;
  final String source;
  final DateTime fetchedAt;

  double get totalReportedPct => promoterPct + publicPct + employeeTrustPct;

  /// Reconciles ownership total within tolerance (default ±0.5 percentage points).
  bool isTotalReconciled({double tolerancePct = 0.5}) =>
      (totalReportedPct - 100.0).abs() <= tolerancePct;

  /// Percentage-point delta between two quarters (NOT relative % growth).
  static double promoterChangePp({
    required ShareholdingSnapshot current,
    required ShareholdingSnapshot previous,
  }) =>
      (((current.promoterPct - previous.promoterPct) * 10000).roundToDouble()) /
      10000;
}

class NseShareholdingAdapter
    implements MarketDataAdapter<ShareholdingSnapshot> {
  NseShareholdingAdapter({required this.httpClient, this.cache});

  static const String endpointUrl =
      'https://www.nseindia.com/api/corporate-share-holdings-master?index=equities';

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;

  @override
  String get sourceId => 'nse_shareholding';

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
  List<ShareholdingSnapshot> parse(RawAdapterPayload payload) {
    final text = utf8.decode(payload.bytes, allowMalformed: true);
    return parseJson(text, fetchedAt: payload.provenance.fetchedAt);
  }

  List<ShareholdingSnapshot> parseJson(
    String jsonText, {
    required DateTime fetchedAt,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (e) {
      throw FormatChangeFailure(
        'Malformed JSON returned by NSE shareholding API.',
        cause: e,
      );
    }
    if (decoded is! List) {
      throw const FormatChangeFailure(
        'Expected JSON array from NSE shareholding API.',
      );
    }

    final results = <ShareholdingSnapshot>[];
    for (final entry in decoded) {
      if (entry is! Map<String, Object?>) continue;
      final symbol = (entry['symbol'] as String?)?.trim() ?? '';
      final recordId = (entry['recordId'] as String?)?.trim() ?? '';
      final quarterEnd = MarketDateUtils.parseExchangeDateToIso(
        (entry['date'] as String?) ?? '',
      );
      final promoter = _parsePct(entry['pr_and_prgrp']);
      final publicVal = _parsePct(entry['public_val']);
      final employee = _parsePct(entry['employeeTrusts']) ?? 0.0;

      if (symbol.isEmpty ||
          recordId.isEmpty ||
          quarterEnd == null ||
          promoter == null ||
          publicVal == null) {
        continue;
      }

      results.add(
        ShareholdingSnapshot(
          symbol: symbol.toUpperCase(),
          companyName: (entry['name'] as String?)?.trim() ?? symbol,
          isin: (entry['isin'] as String?)?.trim(),
          quarterEnd: quarterEnd,
          submissionDate: (entry['submissionDate'] as String?)?.trim(),
          recordId: recordId,
          promoterPct: promoter,
          publicPct: publicVal,
          employeeTrustPct: employee,
          isRevised:
              ((entry['revisedData'] as String?) ?? '').trim().toUpperCase() ==
                  'Y' ||
              ((entry['revisedData'] as String?) ?? '').trim().toUpperCase() ==
                  'REVISED',
          xbrlUrl: (entry['xbrl'] as String?)?.trim(),
          source: sourceId,
          fetchedAt: fetchedAt.toUtc(),
        ),
      );
    }
    return results;
  }

  @override
  ValidationResult<ShareholdingSnapshot> validate(
    List<ShareholdingSnapshot> records, {
    required String requestedDate,
  }) {
    if (records.isEmpty) {
      return const ValidationResult<ShareholdingSnapshot>(
        validRecords: [],
        rejectedRecords: [],
        fatalError: 'NSE shareholding response contained zero valid snapshots.',
      );
    }
    final valid = <ShareholdingSnapshot>[];
    final rejected = <RejectedRecord>[];
    final seen = <String>{};

    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      if (r.promoterPct < 0 ||
          r.promoterPct > 100 ||
          r.publicPct < 0 ||
          r.publicPct > 100 ||
          r.employeeTrustPct < 0 ||
          r.employeeTrustPct > 100) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol,
            reason: 'Ownership percentage out of [0, 100] range',
          ),
        );
      } else if (!seen.add('${r.symbol}|${r.recordId}')) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol,
            reason: 'Duplicate shareholding recordId ${r.recordId}',
          ),
        );
      } else {
        valid.add(r);
      }
    }
    return ValidationResult<ShareholdingSnapshot>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }

  static double? _parsePct(Object? raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s == '-') return null;
    final v = double.tryParse(s);
    return (v != null && v.isFinite) ? v : null;
  }
}
