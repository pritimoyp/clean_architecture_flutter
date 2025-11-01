class NetworkConfig {
  static const String baseUrl =
      'https://jsonplaceholder.typicode.com'; // Or from env
  static const Duration connectTimeout = Duration(seconds: 5);
  static const Duration receiveTimeout = Duration(seconds: 3);
  static const int maxRetries = 3;
  static const bool enableLogging = true; // Toggle for prod
}
