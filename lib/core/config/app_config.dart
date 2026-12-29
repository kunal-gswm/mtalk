/// Static application configuration for MoneyTalks.
abstract final class AppConfig {
  static const String appName = 'MoneyTalks';
  static const String appVersion = '0.1.0';
  static const String marketScope = 'Nifty 500 + Sector Indices';
  static const String dataFrequency = 'End-of-Day';

  /// Conservative request pacing bounds for future exchange adapters.
  static const Duration minRequestDelay = Duration(milliseconds: 1500);
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const int maxRetries = 3;
}
