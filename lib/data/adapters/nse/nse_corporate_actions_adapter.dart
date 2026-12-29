import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';

class ParsedCorporateAction {
  const ParsedCorporateAction({
    required this.symbol,
    required this.companyName,
    required this.actionType, // DIVIDEND, SPLIT, BONUS, RIGHTS, BUYBACK, OTHER
    required this.exDate,
    required this.subject,
    required this.source,
    required this.fetchedAt,
    this.isin,
    this.recordDate,
    this.faceValue,
    this.cashDividendPerShare,
  });

  final String symbol;
  final String companyName;
  final String? isin;
  final String actionType;
  final String exDate; // ISO YYYY-MM-DD
  final String? recordDate;
  final double? faceValue;
  final double? cashDividendPerShare;
  final String subject;
  final String source;
  final DateTime fetchedAt;
}

/// Verified NSE Corporate Actions API adapter:
/// `https://www.nseindia.com/api/corporates-corporateActions?index=equities`
class NseCorporateActionsAdapter
    implements MarketDataAdapter<ParsedCorporateAction> {
  NseCorporateActionsAdapter({required this.httpClient, this.cache});

  static const String endpointUrl =
      'https://www.nseindia.com/api/corporates-corporateActions?index=equities';

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;

  @override
  String get sourceId => 'nse_corporate_actions';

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
  List<ParsedCorporateAction> parse(RawAdapterPayload payload) {
    final text = utf8.decode(payload.bytes, allowMalformed: true);
    return parseJson(text, fetchedAt: payload.provenance.fetchedAt);
  }

  List<ParsedCorporateAction> parseJson(
    String jsonText, {
    required DateTime fetchedAt,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (e) {
      throw FormatChangeFailure(
        'Malformed JSON returned by NSE corporate actions API.',
        cause: e,
      );
    }
    if (decoded is! List) {
      throw const FormatChangeFailure(
        'Expected JSON array from NSE corporate actions API.',
      );
    }

    final results = <ParsedCorporateAction>[];
    for (final entry in decoded) {
      if (entry is! Map<String, Object?>) continue;
      final symbol = (entry['symbol'] as String?)?.trim() ?? '';
      final subject = (entry['subject'] as String?)?.trim() ?? '';
      final exDate = MarketDateUtils.parseExchangeDateToIso(
        (entry['exDate'] as String?) ?? '',
      );
      if (symbol.isEmpty || subject.isEmpty || exDate == null) continue;

      final recDate = MarketDateUtils.parseExchangeDateToIso(
        (entry['recDate'] as String?) ?? '',
      );
      final faceVal = double.tryParse((entry['faceVal'] as String?) ?? '');
      final type = _classifyType(subject);
      final divAmt = type == 'DIVIDEND'
          ? _extractDividendAmount(subject)
          : null;

      results.add(
        ParsedCorporateAction(
          symbol: symbol.toUpperCase(),
          companyName: (entry['comp'] as String?)?.trim() ?? symbol,
          isin: (entry['isin'] as String?)?.trim(),
          actionType: type,
          exDate: exDate,
          recordDate: recDate,
          faceValue: faceVal,
          cashDividendPerShare: divAmt,
          subject: subject,
          source: sourceId,
          fetchedAt: fetchedAt.toUtc(),
        ),
      );
    }
    return results;
  }

  @override
  ValidationResult<ParsedCorporateAction> validate(
    List<ParsedCorporateAction> records, {
    required String requestedDate,
  }) {
    final valid = <ParsedCorporateAction>[];
    final rejected = <RejectedRecord>[];
    final seen = <String>{};

    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      if (r.cashDividendPerShare != null && r.cashDividendPerShare! < 0) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol,
            reason: 'Negative dividend amount',
          ),
        );
      } else if (!seen.add(
        '${r.symbol}|${r.actionType}|${r.exDate}|${r.subject}',
      )) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol,
            reason: 'Duplicate corporate action',
          ),
        );
      } else {
        valid.add(r);
      }
    }
    return ValidationResult<ParsedCorporateAction>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }

  static String _classifyType(String subject) {
    final s = subject.toLowerCase();
    if (s.contains('dividend')) return 'DIVIDEND';
    if (s.contains('bonus')) return 'BONUS';
    if (s.contains('split') || s.contains('sub-division')) return 'SPLIT';
    if (s.contains('rights')) return 'RIGHTS';
    if (s.contains('buyback') || s.contains('buy back')) return 'BUYBACK';
    return 'OTHER';
  }

  static double? _extractDividendAmount(String subject) {
    final m = RegExp(
      r'(?:Rs|Re)\.?\s*([0-9]+(?:\.[0-9]+)?)',
      caseSensitive: false,
    ).firstMatch(subject);
    if (m == null) return null;
    return double.tryParse(m.group(1)!);
  }
}
