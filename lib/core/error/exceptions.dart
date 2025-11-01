// Exceptions are specific to data operations (e.g., network, DB errors)
// Throw these in datasources; catch and map to Failures in repositories

abstract class AppException implements Exception {
  final String message;
  final int? code; // Optional error code (e.g., HTTP status)

  const AppException(this.message, {this.code});
}

// Network/Remote Exceptions
class ServerException extends AppException {
  const ServerException(String message, {super.code}) : super(message);
}

// Local/Cache Exceptions
class CacheException extends AppException {
  const CacheException(String message, {super.code}) : super(message);
}

// API-Specific Exception (from your ApiClient)
class APIException extends AppException {
  final Map<String, dynamic>?
  details; // API error body (e.g., {"error": "Invalid token"})

  const APIException(super.message, {super.code, this.details});
}

// Other Common Exceptions (extend as needed)
class ConnectionException extends AppException {
  const ConnectionException(super.message, {super.code});
}

class ValidationException extends AppException {
  const ValidationException(super.message, {super.code});
}
