import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/http_client.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/hash_utils.dart';
import '../cache/response_cache.dart';
import '../market_data_adapter.dart';
import '../models/adapter_models.dart';
import '../models/financial_statement_model.dart';

/// Parsed filing metadata record from NSE's public financial results API.
///
/// Verified endpoint (HTTP 200 on 2026-12-29, no cookies required):
/// `https://www.nseindia.com/api/corporates-financial-results?index=equities&period=Quarterly`
///
/// Note: The JSON feed supplies period/scope/XBRL filing metadata rather than
/// pre-parsed P&L/balance-sheet line items. Numeric line items require parsing
/// the linked official `xbrlUrl` XML document.
class NseFinancialResultFiling {
  const NseFinancialResultFiling({
    required this.seqNumber,
    required this.symbol,
    required this.companyName,
    required this.periodStart,
    required this.periodEnd,
    required this.periodType,
    required this.scope,
    required this.isAudited,
    required this.isRevised,
    required this.filingDate,
    this.isin,
    this.xbrlUrl,
  });

  final String seqNumber;
  final String symbol;
  final String companyName;
  final String? isin;
  final String periodStart; // ISO YYYY-MM-DD
  final String periodEnd; // ISO YYYY-MM-DD
  final FinancialPeriodType periodType;
  final FinancialScope scope;
  final bool isAudited;
  final bool isRevised;
  final String filingDate;
  final String? xbrlUrl;
}

class NseFinancialResultsAdapter
    implements MarketDataAdapter<NseFinancialResultFiling> {
  NseFinancialResultsAdapter({
    required this.httpClient,
    this.cache,
    this.periodQuery = 'Quarterly',
  });

  final MoneyTalksHttpClient httpClient;
  final ResponseCache? cache;
  final String periodQuery;

  String get endpointUrl =>
      'https://www.nseindia.com/api/corporates-financial-results'
      '?index=equities&period=$periodQuery';

  @override
  String get sourceId => 'nse_financial_results';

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
  List<NseFinancialResultFiling> parse(RawAdapterPayload payload) {
    final text = utf8.decode(payload.bytes, allowMalformed: true);
    return parseJson(text);
  }

  List<NseFinancialResultFiling> parseJson(String jsonText) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (e) {
      throw FormatChangeFailure(
        'Malformed JSON returned by NSE financial results API.',
        cause: e,
      );
    }
    if (decoded is! List) {
      throw const FormatChangeFailure(
        'Expected JSON array from NSE financial results API.',
      );
    }

    final filings = <NseFinancialResultFiling>[];
    for (final entry in decoded) {
      if (entry is! Map<String, Object?>) continue;

      final symbol = (entry['symbol'] as String?)?.trim() ?? '';
      final seq = (entry['seqNumber'] as String?)?.trim() ?? '';
      final fromIso = MarketDateUtils.parseExchangeDateToIso(
        (entry['fromDate'] as String?) ?? '',
      );
      final toIso = MarketDateUtils.parseExchangeDateToIso(
        (entry['toDate'] as String?) ?? '',
      );

      if (symbol.isEmpty || seq.isEmpty || fromIso == null || toIso == null) {
        continue;
      }

      final consolidatedStr = ((entry['consolidated'] as String?) ?? '')
          .toLowerCase();
      final scope = consolidatedStr.contains('consolidated')
          ? FinancialScope.consolidated
          : FinancialScope.standalone;

      final relating = ((entry['relatingTo'] as String?) ?? '').toLowerCase();
      final periodType = relating.contains('first')
          ? FinancialPeriodType.q1
          : relating.contains('second')
          ? FinancialPeriodType.q2
          : relating.contains('third')
          ? FinancialPeriodType.q3
          : relating.contains('fourth')
          ? FinancialPeriodType.q4
          : relating.contains('half')
          ? FinancialPeriodType.h1
          : FinancialPeriodType.fy;

      final auditedStr = ((entry['audited'] as String?) ?? '').toLowerCase();
      final isAudited =
          auditedStr.contains('audited') && !auditedStr.contains('un-audited');
      final isRevised =
          ((entry['reInd'] as String?) ?? '').toUpperCase() == 'Y';

      filings.add(
        NseFinancialResultFiling(
          seqNumber: seq,
          symbol: symbol.toUpperCase(),
          companyName: (entry['companyName'] as String?)?.trim() ?? symbol,
          isin: (entry['isin'] as String?)?.trim(),
          periodStart: fromIso,
          periodEnd: toIso,
          periodType: periodType,
          scope: scope,
          isAudited: isAudited,
          isRevised: isRevised,
          filingDate: (entry['filingDate'] as String?)?.trim() ?? toIso,
          xbrlUrl: (entry['xbrl'] as String?)?.trim(),
        ),
      );
    }
    return filings;
  }

  @override
  ValidationResult<NseFinancialResultFiling> validate(
    List<NseFinancialResultFiling> records, {
    required String requestedDate,
  }) {
    if (records.isEmpty) {
      return const ValidationResult<NseFinancialResultFiling>(
        validRecords: [],
        rejectedRecords: [],
        fatalError:
            'NSE financial results response contained zero valid filings.',
      );
    }
    final valid = <NseFinancialResultFiling>[];
    final rejected = <RejectedRecord>[];
    final seen = <String>{};

    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      final key = '${r.symbol}|${r.seqNumber}';
      if (!seen.add(key)) {
        rejected.add(
          RejectedRecord(
            rowNumber: i + 1,
            identifier: r.symbol,
            reason: 'Duplicate filing sequence ${r.seqNumber}',
          ),
        );
      } else {
        valid.add(r);
      }
    }

    return ValidationResult<NseFinancialResultFiling>(
      validRecords: valid,
      rejectedRecords: rejected,
    );
  }
}
