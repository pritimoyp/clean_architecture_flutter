import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../../../../core/data/api_client.dart';
import '../../../../core/data/base_remote_datasource.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart' show Failure;
import '../models/todo_model.dart'; // Optional: Add for logging (pubspec: pretty_dio_logger: ^1.3.1)

abstract class TodoRemoteDataSource {
  Future<Either<Failure, List<TodoModel>>> getTodos();
  Future<Either<Failure, Unit>> addTodo(TodoModel todo);
}

class TodoRemoteDataSourceImpl extends BaseRemoteDataSource implements TodoRemoteDataSource {
  final ApiClient apiClient;

  TodoRemoteDataSourceImpl({required this.apiClient});

  @override
  Future<Either<Failure, List<TodoModel>>> getTodos() async {
    return safeExecute<List<TodoModel>>(
          () async {
        final result = await apiClient.invokeApi(
          '/todos?_limit=10',
          HTTPType.get,
          isAuth: false,
        );
        return result.fold(
              (apiFailure) => throw APIException(apiFailure.message, code: apiFailure.statusCode, details: apiFailure.details),
              (response) {
            if (response is List) {
              return response.map((json) => TodoModel.fromJson(json as Map<String, dynamic>)).toList();
            }
            throw APIException('Unexpected response format');
          },
        );
      },
      context: 'getTodos',
    );
  }

  @override
  Future<Either<Failure, Unit>> addTodo(TodoModel todo) async {
    return safeExecute<Unit>(
          () async {
        final result = await apiClient.invokeApi(
          '/todos',
          HTTPType.post,
          data: todo.toJson(),
          isAuth: true,
        );
        return result.fold(
              (apiFailure) => throw APIException(apiFailure.message, code: apiFailure.statusCode),
              (_) => unit,
        );
      },
      context: 'addTodo',
    );
  }
}