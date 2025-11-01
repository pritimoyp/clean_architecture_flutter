import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:linkshelfai/core/data/preference/base_cache.dart';
import 'package:logger/logger.dart';

import '../../features/todo/data/datasources/todo_local_data_source.dart';
import '../../features/todo/data/datasources/todo_remote_data_source.dart';
import '../../features/todo/data/repositories/todo_repository_impl.dart';
import '../../features/todo/domain/repositories/todo_ropository.dart';
import '../../features/todo/domain/usecases/add_todo_usecase.dart';
import '../../features/todo/domain/usecases/get_todos_usecase.dart';
import '../data/api_client.dart';
import '../data/network_config.dart';
import '../data/preference/local_storage_cache.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // Hive init (from previous)
  // await Hive.initFlutter();
  // Hive.registerAdapter(TodoModelAdapter());

  // Secure Storage
  sl.registerLazySingleton<FlutterSecureStorage>(
    () => const FlutterSecureStorage(),
  );
  sl.registerLazySingleton<Logger>(()=> Logger());

  sl.registerLazySingleton<LocalStorageCache>(
    () => LocalStorageCache(storage: sl(), logger: sl()),
  );
  sl.registerLazySingleton<BaseCache>(
    // Use the already registered LocalStorageCache instance
    () => sl<LocalStorageCache>(),
  );

  // Dio & ApiClient
  final dio = Dio(
    BaseOptions(
      baseUrl: NetworkConfig.baseUrl,
      connectTimeout: NetworkConfig.connectTimeout,
      receiveTimeout: NetworkConfig.receiveTimeout,
    ),
  );
  sl.registerLazySingleton<Dio>(() => dio);
  sl.registerLazySingleton<ApiClient>(
    () => ApiClient(
      sl<Dio>(),
      secureStorage: sl<FlutterSecureStorage>(),
      // onAuthFailure: () => Get.offAllNamed('/login'), // Or your logout logic
      onAuthFailure: () => {print('logout')}, // Or your logout logic
    ),
  );
  //
  // //! Features - Todos
  // // Data sources
  sl.registerLazySingleton<TodoRemoteDataSource>(
        () => TodoRemoteDataSourceImpl(apiClient: sl<ApiClient>()),
  );
  sl.registerLazySingleton<TodoLocalDataSource>(
        () => TodoLocalDataSourceImpl(cache: sl<LocalStorageCache>()),
  );
  //
  // // Repositories
  sl.registerLazySingleton<TodoRepository>(
        () => TodoRepositoryImpl(
      remoteDataSource: sl(),
      localDataSource: sl(),
    ),
  );
  //
  // // Use cases
  sl.registerLazySingleton(() => GetTodosUseCase(sl<TodoRepository>()));
  sl.registerLazySingleton(() => AddTodoUseCase(sl()));
}
