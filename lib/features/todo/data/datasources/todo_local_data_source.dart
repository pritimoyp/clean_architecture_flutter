import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:linkshelfai/core/data/preference/base_cache.dart';
import 'package:linkshelfai/core/data/preference/local_cache_constant.dart';

import '../../../../core/data/base_local_datasource.dart';
import '../../../../core/error/failures.dart';
import '../models/todo_model.dart';

abstract class TodoLocalDataSource {
  Future<Either<Failure, List<TodoModel>>> getTodos();
  Future<Either<Failure, Unit>> cacheTodos(List<TodoModel> todos);
  Future<Either<Failure, Unit>> addTodo(TodoModel todo);
}

class TodoLocalDataSourceImpl extends BaseLocalDataSource implements TodoLocalDataSource {
  static const String _boxName = 'todos_box';

  final BaseCache cache;

  TodoLocalDataSourceImpl({required this.cache});


  @override
  Future<Either<Failure, List<TodoModel>>> getTodos() async {
    return safeExecute<List<TodoModel>>(
      () async {
        String? todoJson = await cache.get(LocalCacheConstant.todoList);
        if (todoJson != null) {
          List<dynamic> jsonList = jsonDecode(todoJson);
          List<TodoModel> todoList =
              jsonList.map((item) => TodoModel.fromJson(item)).toList();
          return todoList;
        }
        return [];
      },
      context: 'getTodos',
    );
  }

  @override
  Future<Either<Failure, Unit>> cacheTodos(List<TodoModel> todos) async {
    return safeExecute<Unit>(
          () async {
            await cache.forever(LocalCacheConstant.todoList, jsonEncode(todos) );
        return unit;
      },
      context: 'cacheTodos',
    );
  }

  @override
  Future<Either<Failure, Unit>> addTodo(TodoModel todo) async {
    return safeExecute<Unit>(
          () async {
            String? todoJson = await cache.get(LocalCacheConstant.todoList);
            if (todoJson != null){
              List<dynamic> jsonList = jsonDecode(todoJson);
              List<TodoModel> todoList = jsonList.map((item) => TodoModel.fromJson(item)).toList();
              todoList.add(todo);
              await cache.forever(LocalCacheConstant.todoList, jsonEncode(todoList));
            } else {
              await cache.forever(LocalCacheConstant.todoList, jsonEncode([todo]));
            }
        return unit;
      },
      context: 'addTodo',
    );
  }
}