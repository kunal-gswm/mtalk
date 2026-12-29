/// Configurable settings for [MoneyTalksHttpClient].
class NetworkConfig {
  const NetworkConfig({
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 30),
    this.minRequestInterval = const Duration(milliseconds: 1500),
    this.pacingJitterMs = 400,
    this.maxRetries = 3,
    this.initialBackoff = const Duration(milliseconds: 800),
    this.maxBackoff = const Duration(seconds: 12),
    this.defaultHeaders = const {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
      'Accept': '*/*',
      'Accept-Language': 'en-US,en;q=0.9',
    },
  });

  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration minRequestInterval;
  final int pacingJitterMs;
  final int maxRetries;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final Map<String, String> defaultHeaders;
}
