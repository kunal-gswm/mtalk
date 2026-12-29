import 'package:dio/dio.dart';

import 'models/adapter_models.dart';

/// Common interface implemented by all MoneyTalks market-data adapters.
abstract interface class MarketDataAdapter<T> {
  /// Stable source identifier stored in `source` and `sync_logs.source`.
  String get sourceId;

  /// Dataset category produced by this adapter.
  AdapterDataType get dataType;

  /// Fetches raw bytes (with caching if configured) for [targetDate].
  Future<RawAdapterPayload> fetch(
    DateTime targetDate, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  });

  /// Parses raw downloaded bytes into typed domain-neutral adapter records.
  List<T> parse(RawAdapterPayload payload);

  /// Validates parsed records against domain invariants and [requestedDate].
  ValidationResult<T> validate(
    List<T> records, {
    required String requestedDate,
  });
}
