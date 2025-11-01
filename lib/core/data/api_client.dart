import 'dart:io';
import 'dart:ui';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // For dialogs (optional; extract if possible)
import 'package:logger/logger.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../error/failures.dart';
import 'auth_retry_interceptor.dart';
import 'network_config.dart';

enum HTTPType { get, post, put, delete, patch, download }

class ApiClient {
  final Dio _dio;
  final FlutterSecureStorage secureStorage;
  final Logger _logger = Logger();
  final VoidCallback? onAuthFailure; // Callback for logout (injected)

  ApiClient(this._dio, {required this.secureStorage, this.onAuthFailure}) {
    _setupInterceptors();
  }

  void _setupInterceptors() {
    // Logging interceptor
    if (NetworkConfig.enableLogging) {
      _dio.interceptors.add(
        PrettyDioLogger(
          requestHeader: true,
          requestBody: true,
          responseBody: true,
          responseHeader: false,
          error: true,
          compact: true,
          maxWidth: 90,
        ),
      );
    }

    // Auth & Retry interceptor
    _dio.interceptors.add(
      AuthRetryInterceptor(
        secureStorage: secureStorage,
        logger: _logger,
        onAuthFailure: onAuthFailure,
        maxRetries: NetworkConfig.maxRetries,
        dio: _dio,
      ),
    );
  }

  Future<Either<APIFailure, dynamic>> invokeApi(
    String path,
    HTTPType method, {
    Map<String, dynamic>? data,
    bool? isAuth,
    bool? isXApi,
    bool? isPaymentXApi,
    bool? isRefresh,
    bool isFile = false,
    Map<String, dynamic>? queryParams,
    String? saveFilePath,
    void Function(int? received, int? total)? onReceiveProgress,
    CancelToken? cancelToken, // For cancellation
    void Function(APIFailure)?
    onError, // Custom error handler (overrides dialogs)
  }) async {
    final options = Options(
      method: method.name.toUpperCase(),
      extra: <String, dynamic>{
        'isAuth': isAuth ?? false,
        'isFile': isFile,
        'isRefresh': isRefresh ?? false,
        'isXApi': isXApi ?? false,
        'isPaymentXApi': isPaymentXApi ?? false,
      },
    );

    try {
      if (method == HTTPType.download) {
        return _downloadFile(
          path: path,
          saveFilePath: saveFilePath,
          queryParams: queryParams,
          onReceiveProgress: onReceiveProgress,
          options: options,
          cancelToken: cancelToken,
        );
      }

      // Generic request execution
      final response = await _executeRequest(
        path,
        data: isFile
            ? (data != null ? FormData.fromMap(data) : <String, dynamic>{})
            : data,
        queryParams: queryParams,
        options: options,
        cancelToken: cancelToken,
      );

      _logger.i('Success: ${method.name.toUpperCase()} $path');
      return Right(response.data);
    } on DioException catch (error) {
      final apiFailure = _handleError(error, onError: onError);
      return Left(apiFailure);
    } on Exception catch (e) {
      _logger.e('Unexpected exception: $e');
      return Left(APIFailure('Unexpected error: $e', statusCode: 800));
    }
  }

  Future<Response<dynamic>> _executeRequest(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParams,
    required Options options,
    CancelToken? cancelToken,
  }) async {
    return await _dio.request(
      path,
      data: data,
      queryParameters: queryParams,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<Either<APIFailure, dynamic>> _downloadFile({
    required String path,
    String? saveFilePath,
    Map<String, dynamic>? queryParams,
    void Function(int? received, int? total)? onReceiveProgress,
    required Options options,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParams,
        onReceiveProgress: onReceiveProgress,
        options: options.copyWith(responseType: ResponseType.bytes),
        cancelToken: cancelToken,
      );

      if (response.data != null && response.data!.isNotEmpty) {
        if (saveFilePath != null) {
          await _saveFile(response.data!, saveFilePath);
        }
        return Right(response.data);
      } else {
        return Left(
          const APIFailure('Download failed: Empty response', statusCode: 600),
        );
      }
    } on DioException catch (error) {
      return Left(
        _handleError(error).copyWith('Download error: ${error.message}'),
      );
    }
  }

  Future<void> _saveFile(List<int> bytes, String filePath) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$filePath');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  APIFailure _handleError(
    DioException error, {
    void Function(APIFailure)? onError,
  }) {
    _logger.e(
      'DioError: ${error.message}',
      error: error,
      stackTrace: error.stackTrace,
    );
    final failure = switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => APIFailure(
        'Request timeout',
        statusCode: 600,
      ),
      DioExceptionType.badResponse => _handleBadResponse(error),
      DioExceptionType.cancel => APIFailure(
        'Request cancelled',
        statusCode: 700,
      ),
      DioExceptionType.connectionError => _handleConnectionError(onError),
      DioExceptionType.unknown => APIFailure('Unknown error', statusCode: 600),
      DioExceptionType.badCertificate => APIFailure(
        'Bad certificate',
        statusCode: 900,
      ),
      _ => APIFailure(error.message ?? 'Unknown Dio error', statusCode: 500),
    };
    return failure;
  }

  APIFailure _handleBadResponse(DioException error) {
    final statusCode = error.response?.statusCode ?? 500;
    final data = error.response?.data;
    if (statusCode >= 500 && statusCode < 600) {
      // Server error: Show dialog if no custom handler
      // if (Get.isDialogOpen ?? false) Get.back();
      // Use callback instead of direct dialog
      // showCustomDialog(dialogChild: const ServerError()); // Commented for separation
      return APIFailure(
        data?['error'] ?? 'Server error',
        statusCode: statusCode,
      );
    }
    return APIFailure(
      data?['message'] ?? 'Bad response: ${error.message}',
      statusCode: statusCode,
    );
  }

  APIFailure _handleConnectionError(void Function(APIFailure)? onError) {
    // Custom handler or default dialog
    onError?.call(const APIFailure('No connection', statusCode: 800));
    // showCustomTopDialog(title: "No Internet", message: "Check connection", isIcon: true);
    return const APIFailure('No internet connection', statusCode: 800);
  }
}
