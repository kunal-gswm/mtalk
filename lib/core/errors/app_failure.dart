/// Base failure hierarchy shared across data, domain, and presentation layers.
sealed class AppFailure {
  const AppFailure(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message, {this.statusCode, super.cause});
  final int? statusCode;
}

final class FormatChangeFailure extends AppFailure {
  const FormatChangeFailure(super.message, {super.cause});
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {super.cause});
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure(super.message, {super.cause});
}

final class SourceUnavailableFailure extends AppFailure {
  const SourceUnavailableFailure(super.message, {super.cause});
}
