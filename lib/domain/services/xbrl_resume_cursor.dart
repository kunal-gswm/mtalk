import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

enum XbrlJobStatus {
  idle('IDLE'),
  running('RUNNING'),
  paused('PAUSED'),
  completed('COMPLETED'),
  partial('PARTIAL'),
  failed('FAILED'),
  cancelled('CANCELLED');

  const XbrlJobStatus(this.code);
  final String code;

  static XbrlJobStatus fromCode(String? code) {
    for (final v in values) {
      if (v.code == code) return v;
    }
    return XbrlJobStatus.idle;
  }
}

class XbrlResumeState {
  const XbrlResumeState({
    required this.jobId,
    required this.selectionKey,
    this.status = XbrlJobStatus.idle,
    this.lastSuccessfulSeq,
    this.completedSeqs = const {},
    this.failedSeqs = const {},
    this.totalEligible = 0,
    this.succeededCount = 0,
    this.partialCount = 0,
    this.failedCount = 0,
    this.skippedCount = 0,
    this.updatedAt,
  });

  final String jobId;
  final String selectionKey;
  final XbrlJobStatus status;
  final String? lastSuccessfulSeq;
  final Set<String> completedSeqs;
  final Set<String> failedSeqs;
  final int totalEligible;
  final int succeededCount;
  final int partialCount;
  final int failedCount;
  final int skippedCount;
  final DateTime? updatedAt;

  XbrlResumeState copyWith({
    XbrlJobStatus? status,
    String? lastSuccessfulSeq,
    Set<String>? completedSeqs,
    Set<String>? failedSeqs,
    int? totalEligible,
    int? succeededCount,
    int? partialCount,
    int? failedCount,
    int? skippedCount,
    DateTime? updatedAt,
  }) {
    return XbrlResumeState(
      jobId: jobId,
      selectionKey: selectionKey,
      status: status ?? this.status,
      lastSuccessfulSeq: lastSuccessfulSeq ?? this.lastSuccessfulSeq,
      completedSeqs: completedSeqs ?? this.completedSeqs,
      failedSeqs: failedSeqs ?? this.failedSeqs,
      totalEligible: totalEligible ?? this.totalEligible,
      succeededCount: succeededCount ?? this.succeededCount,
      partialCount: partialCount ?? this.partialCount,
      failedCount: failedCount ?? this.failedCount,
      skippedCount: skippedCount ?? this.skippedCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'jobId': jobId,
    'selectionKey': selectionKey,
    'status': status.code,
    if (lastSuccessfulSeq != null) 'lastSuccessfulSeq': lastSuccessfulSeq,
    'completedSeqs': completedSeqs.toList(),
    'failedSeqs': failedSeqs.toList(),
    'totalEligible': totalEligible,
    'succeededCount': succeededCount,
    'partialCount': partialCount,
    'failedCount': failedCount,
    'skippedCount': skippedCount,
    if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
  };

  static XbrlResumeState? tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final jobId = decoded['jobId'] as String?;
      final selectionKey = decoded['selectionKey'] as String?;
      if (jobId == null ||
          jobId.isEmpty ||
          selectionKey == null ||
          selectionKey.isEmpty) {
        return null;
      }
      return XbrlResumeState(
        jobId: jobId,
        selectionKey: selectionKey,
        status: XbrlJobStatus.fromCode(decoded['status'] as String?),
        lastSuccessfulSeq: decoded['lastSuccessfulSeq'] as String?,
        completedSeqs: ((decoded['completedSeqs'] as List?) ?? const [])
            .whereType<String>()
            .toSet(),
        failedSeqs: ((decoded['failedSeqs'] as List?) ?? const [])
            .whereType<String>()
            .toSet(),
        totalEligible: (decoded['totalEligible'] as num?)?.toInt() ?? 0,
        succeededCount: (decoded['succeededCount'] as num?)?.toInt() ?? 0,
        partialCount: (decoded['partialCount'] as num?)?.toInt() ?? 0,
        failedCount: (decoded['failedCount'] as num?)?.toInt() ?? 0,
        skippedCount: (decoded['skippedCount'] as num?)?.toInt() ?? 0,
        updatedAt: decoded['updatedAt'] is String
            ? DateTime.tryParse(decoded['updatedAt'] as String)
            : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Persists [XbrlResumeState] in the existing `app_metadata` table (zero new tables).
class XbrlResumeCursorStore {
  XbrlResumeCursorStore(this._db);
  final AppDatabase _db;

  static const String metadataKey = 'xbrl_batch_resume_cursor';

  /// Loads cursor state safely. Corrupted or unreadable metadata returns `null`
  /// without throwing or touching financial statement tables.
  Future<XbrlResumeState?> load({String? expectedSelectionKey}) async {
    final row = await (_db.select(
      _db.appMetadata,
    )..where((t) => t.key.equals(metadataKey))).getSingleOrNull();
    if (row == null) return null;
    final parsed = XbrlResumeState.tryDecode(row.value);
    if (parsed == null) return null;
    if (expectedSelectionKey != null &&
        parsed.selectionKey != expectedSelectionKey) {
      return null;
    }
    return parsed;
  }

  Future<void> save(XbrlResumeState state) async {
    await _db
        .into(_db.appMetadata)
        .insertOnConflictUpdate(
          AppMetadataCompanion.insert(
            key: metadataKey,
            value: jsonEncode(state.toJson()),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<void> clear() {
    return (_db.delete(
      _db.appMetadata,
    )..where((t) => t.key.equals(metadataKey))).go();
  }
}
