import 'package:dartz/dartz.dart';

import '../error/failures.dart';

// Abstract base for remote datasources
abstract class BaseRemoteDataSource {
  Future<Either<Failure, T>> safeExecute<T>(
    Future<T> Function() operation, {
    String? context,
  }) async {
    try {
      final result = await operation();
      return Right(result);
    } on Exception catch (e) {
      return Left(
        ServerFailure('Remote server error in $context: ${e.toString()}'),
      );
    }
  }

  // Add more shared methods, e.g., retryOnFailure(), getHeaders()
}
