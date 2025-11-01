import 'package:equatable/equatable.dart'; // For easy equality (add to pubspec if needed)

import 'exceptions.dart'; // Import for mapping

// Abstract base for domain failures
abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object?> get props => [message];
}

// Map exceptions to failures (utility function)
Failure mapExceptionToFailure(AppException exception) {
  if (exception is ServerException || exception is APIException) {
    return ServerFailure(exception.message);
  } else if (exception is CacheException) {
    return CacheFailure(exception.message);
  } else if (exception is ConnectionException) {
    return ConnectionFailure(exception.message);
  } else if (exception is ValidationException) {
    return ValidationFailure(exception.message);
  }
  return UnexpectedFailure(
    'An unexpected error occurred: ${exception.message}',
  );
}

// Remote/Server Failures
class ServerFailure extends Failure {
  const ServerFailure(super.message);
}

// Local/Cache Failures
class CacheFailure extends Failure {
  const CacheFailure(super.message);
}

// Connection Failures
class ConnectionFailure extends Failure {
  const ConnectionFailure(super.message);
}

// Validation Failures
class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

// Unexpected Failures
class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}

// API-Specific Failure (for ApiClient errors)
class APIFailure extends Failure {
  final Map<String, dynamic>? details; // API error details
  final int statusCode;

  const APIFailure(super.message, {this.details, required this.statusCode});

  factory APIFailure.fromException(APIException exception) {
    return APIFailure(
      exception.message,
      details: exception.details,
      statusCode: exception.code ?? 500,
    );
  }

  @override
  List<Object?> get props => [message, details, statusCode];

  APIFailure copyWith(String s) {
    return APIFailure(s, details: details, statusCode: statusCode);
  }
}
