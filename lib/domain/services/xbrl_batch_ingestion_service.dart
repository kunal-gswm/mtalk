import 'package:dio/dio.dart';

import '../../core/errors/data_error_diagnostic.dart';
import '../../data/adapters/nse/nse_financial_results_adapter.dart';
import '../../data/adapters/xbrl/xbrl_extractor_adapter.dart';
import '../../data/repositories/phase4_data_repository.dart';
import 'xbrl_resume_cursor.dart';

enum XbrlBatchItemStatus { success, partial, failed, skipped }

class XbrlBatchItemResult {
  const XbrlBatchItemResult({
    required this.symbol,
    required this.seqNumber,
    required this.status,
    this.insertedItems = 0,
    this.unmappedConcepts = 0,
    this.errorMessage,
  });

  final String symbol;
  final String seqNumber;
  final XbrlBatchItemStatus status;
  final int insertedItems;
  final int unmappedConcepts;
  final String? errorMessage;
}

class XbrlBatchReport {
  const XbrlBatchReport({
    required this.items,
    required this.remainingCount,
    this.cancelled = false,
  });

  final List<XbrlBatchItemResult> items;
  final int remainingCount;
  final bool cancelled;

  int get succeeded =>
      items.where((i) => i.status == XbrlBatchItemStatus.success).length;
  int get partial =>
      items.where((i) => i.status == XbrlBatchItemStatus.partial).length;
  int get failed =>
      items.where((i) => i.status == XbrlBatchItemStatus.failed).length;
  int get skipped =>
      items.where((i) => i.status == XbrlBatchItemStatus.skipped).length;
}

/// Bounded, sequential, cancellable XBRL batch ingestion runner.
///
/// Reuses [XbrlExtractorAdapter] and [Phase4DataRepository.saveFinancialStatement]
/// with strict `v5` revision-safe provenance persistence.
class XbrlBatchIngestionService {
  const XbrlBatchIngestionService({
    required this.extractor,
    required this.repository,
    this.cursorStore,
    this.defaultMaxBatchSize = 5,
  });

  final XbrlExtractorAdapter extractor;
  final Phase4DataRepository repository;
  final XbrlResumeCursorStore? cursorStore;
  final int defaultMaxBatchSize;

  static bool isValidXbrlUrl(String? url) {
    final trimmed = url?.trim();
    return trimmed != null && trimmed.isNotEmpty && !trimmed.endsWith('/-');
  }

  Future<XbrlBatchReport> ingestBatch(
    List<NseFinancialResultFiling> filings, {
    int? maxBatchSize,
    String jobId = 'nse_xbrl_default',
    String selectionKey = 'quarterly_default',
    CancelToken? cancelToken,
    void Function(XbrlBatchItemResult result, int index, int total)? onProgress,
  }) async {
    final limit = (maxBatchSize ?? defaultMaxBatchSize).clamp(1, 25);
    final results = <XbrlBatchItemResult>[];
    var downloaded = 0;
    var cancelled = false;

    final prior = await cursorStore?.load(expectedSelectionKey: selectionKey);
    final completedSeqs = <String>{...?prior?.completedSeqs};
    final failedSeqs = <String>{...?prior?.failedSeqs};
    var cursorState =
        prior?.copyWith(
          status: XbrlJobStatus.running,
          totalEligible: filings.length,
          updatedAt: DateTime.now().toUtc(),
        ) ??
        XbrlResumeState(
          jobId: jobId,
          selectionKey: selectionKey,
          status: XbrlJobStatus.running,
          totalEligible: filings.length,
          updatedAt: DateTime.now().toUtc(),
        );
    if (cursorStore != null) {
      await cursorStore!.save(cursorState);
    }

    for (var i = 0; i < filings.length; i++) {
      if (cancelToken?.isCancelled ?? false) {
        cancelled = true;
        break;
      }
      final filing = filings[i];
      if (completedSeqs.contains(filing.seqNumber)) {
        continue; // Already persisted or terminally skipped in a prior run.
      }
      if (downloaded >= limit) {
        break;
      }

      if (!isValidXbrlUrl(filing.xbrlUrl)) {
        final r = XbrlBatchItemResult(
          symbol: filing.symbol,
          seqNumber: filing.seqNumber,
          status: XbrlBatchItemStatus.skipped,
          errorMessage: 'Placeholder or missing XBRL URL.',
        );
        results.add(r);
        completedSeqs.add(filing.seqNumber);
        cursorState = cursorState.copyWith(
          completedSeqs: completedSeqs,
          skippedCount: cursorState.skippedCount + 1,
          updatedAt: DateTime.now().toUtc(),
        );
        if (cursorStore != null) await cursorStore!.save(cursorState);
        onProgress?.call(r, i + 1, filings.length);
        continue;
      }

      downloaded++;
      try {
        final extraction = await extractor.extractFromFiling(
          filing,
          cancelToken: cancelToken,
        );
        final inserted = await repository.saveFinancialStatement(
          extraction.statement,
          filingDate: filing.filingDate.length >= 10
              ? filing.filingDate.substring(0, 10)
              : null,
          publicationTimestamp: filing.filingDate.contains(' ')
              ? filing.filingDate
              : null,
          sourceAnnouncementId: filing.seqNumber,
          sourceUrl: filing.xbrlUrl,
          revisionIdentifier: filing.seqNumber,
          availabilityDateConfidence: filing.filingDate.contains(' ')
              ? 'EXCHANGE_PUBLICATION_TS'
              : (filing.filingDate.length >= 10 ? 'FILING_DATE' : 'UNKNOWN'),
        );
        final status = extraction.unmappedConcepts.isEmpty
            ? XbrlBatchItemStatus.success
            : XbrlBatchItemStatus.partial;
        final r = XbrlBatchItemResult(
          symbol: filing.symbol,
          seqNumber: filing.seqNumber,
          status: status,
          insertedItems: inserted,
          unmappedConcepts: extraction.unmappedConcepts.length,
        );
        results.add(r);
        completedSeqs.add(filing.seqNumber);
        failedSeqs.remove(filing.seqNumber);
        cursorState = cursorState.copyWith(
          lastSuccessfulSeq: filing.seqNumber,
          completedSeqs: completedSeqs,
          failedSeqs: failedSeqs,
          succeededCount: status == XbrlBatchItemStatus.success
              ? cursorState.succeededCount + 1
              : cursorState.succeededCount,
          partialCount: status == XbrlBatchItemStatus.partial
              ? cursorState.partialCount + 1
              : cursorState.partialCount,
          updatedAt: DateTime.now().toUtc(),
        );
        if (cursorStore != null) await cursorStore!.save(cursorState);
        onProgress?.call(r, i + 1, filings.length);
      } catch (e) {
        final diag = DataErrorDiagnostic.fromError(
          e,
          source: 'nse_xbrl',
          operation: '${filing.symbol} (${filing.seqNumber})',
        );
        final r = XbrlBatchItemResult(
          symbol: filing.symbol,
          seqNumber: filing.seqNumber,
          status: XbrlBatchItemStatus.failed,
          errorMessage: diag.userMessage,
        );
        results.add(r);
        failedSeqs.add(filing.seqNumber);
        cursorState = cursorState.copyWith(
          failedSeqs: failedSeqs,
          failedCount: cursorState.failedCount + 1,
          updatedAt: DateTime.now().toUtc(),
        );
        if (cursorStore != null) await cursorStore!.save(cursorState);
        onProgress?.call(r, i + 1, filings.length);
      }
    }

    final remaining = filings
        .where((f) => !completedSeqs.contains(f.seqNumber))
        .length;
    final finalStatus = cancelled
        ? XbrlJobStatus.cancelled
        : (remaining == 0
              ? (failedSeqs.isNotEmpty
                    ? XbrlJobStatus.partial
                    : XbrlJobStatus.completed)
              : XbrlJobStatus.paused);
    if (cursorStore != null) {
      await cursorStore!.save(
        cursorState.copyWith(
          status: finalStatus,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    }

    return XbrlBatchReport(
      items: results,
      remainingCount: remaining < 0 ? 0 : remaining,
      cancelled: cancelled,
    );
  }
}
