import 'package:dartz/dartz.dart';
import 'package:linkshelfai/core/data/preference/base_cache.dart';

import '../error/failures.dart'; // Assuming you have this from core/error

// Abstract base for local (cache) datasources
abstract class BaseLocalDataSource {

  Future<Either<Failure, T>> safeExecute<T>(
    Future<T> Function() operation, {
    String? context,
  }) async {
    try {
      final result = await operation();
      return Right(result);
    } on Exception catch (e) {
      return Left(
        CacheFailure('Local cache error in $context: ${e.toString()}'),
      );
    }
  }

  // Add more shared methods as needed, e.g., clearAll(), migrateData()
}
