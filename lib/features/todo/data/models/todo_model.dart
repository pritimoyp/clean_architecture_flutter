import 'package:hive/hive.dart';

import '../../domain/entities/todo.dart';


class TodoModel extends Todo {
  TodoModel({super.id, required super.title, super.completed});

  factory TodoModel.fromJson(Map<String, dynamic> json) {
    return TodoModel(
      id: json['id'] as int?,
      title: json['title'] as String,
      completed: json['completed'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {if (id != null) 'id': id, 'title': title, 'completed': completed};
  }
}
