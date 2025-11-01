import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/todo.dart';
import '../repositories/todo_ropository.dart';


class AddTodoUseCase implements UseCase<Unit, Todo> {
  final TodoRepository repository;

  AddTodoUseCase(this.repository);

  @override
  Future<Either<Failure, Unit>> call(Todo params) async {
    return await repository.addTodo(params);
  }
}
