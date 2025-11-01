import 'package:dartz/dartz.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/todo.dart';

import '../../domain/repositories/todo_ropository.dart';
import '../datasources/todo_local_data_source.dart';

import '../datasources/todo_remote_data_source.dart';
import '../models/todo_model.dart';

class TodoRepositoryImpl implements TodoRepository {
  final TodoRemoteDataSource remoteDataSource;
  final TodoLocalDataSource localDataSource;

  TodoRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  @override
  Future<Either<Failure, List<Todo>>> getTodos() async {
    try {
      final localResult = await localDataSource.getTodos();
      return localResult.fold((failure) => Left(failure), (cachedTodos) {
        _updateCacheFromRemote();
        return Right(cachedTodos);
      });
    } on CacheException catch (e) {
      return Left(mapExceptionToFailure(e));
    } catch (e) {
      return Left(UnexpectedFailure(e.toString()));
    }
  }

  Future<void> _updateCacheFromRemote() async {
    try {
      final remoteResult = await remoteDataSource.getTodos();
      remoteResult.fold(
        (_) => null,
        (remoteTodos) => localDataSource.cacheTodos(remoteTodos),
      );
    } on ServerException catch (e) {
      print('Remote sync failed: ${mapExceptionToFailure(e).message}');
    }
  }

  @override
  Future<Either<Failure, Unit>> addTodo(Todo todo) async {
    final model = TodoModel(title: todo.title, completed: todo.completed);

    final cacheResult = await localDataSource.addTodo(model);
    if (cacheResult.isLeft()) return cacheResult;

    try {
      final remoteResult = await remoteDataSource.addTodo(model);
      return remoteResult;
    } on ServerException catch (e) {
      await _removeLastTodoFromCache();
      return Left(mapExceptionToFailure(e));
    }
  }

  Future<void> _removeLastTodoFromCache() async {
    final box = await Hive.openBox<TodoModel>('todos_box');
    if (box.isNotEmpty) {
      await box.deleteAt(box.length - 1);
    }
  }
}
