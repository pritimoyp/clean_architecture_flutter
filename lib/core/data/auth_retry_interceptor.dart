import 'dart:math';
import 'dart:ui';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:logger/logger.dart';

class AuthRetryInterceptor extends Interceptor {
  final FlutterSecureStorage secureStorage;
  final Logger logger;
  final VoidCallback? onAuthFailure;
  final int maxRetries;
  int _retryCount = 0;
  final Dio dio;

  AuthRetryInterceptor({
    required this.secureStorage,
    required this.logger,
    this.onAuthFailure,
    this.maxRetries = 3,
    required this.dio,
  });

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final isAuth = options.extra['isAuth'] as bool? ?? false;
    if (isAuth) {
      final token = await secureStorage.read(key: 'auth_token');
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
        logger.i('Auth header added for: ${options.path}');
      } else {
        logger.w('No token found for auth request: ${options.path}');
      }
    }

    // Custom headers
    if (options.extra['isXApi'] == true) {
      options.headers['X-API-Key'] = 'your_x_api_key';
    }
    if (options.extra['isPaymentXApi'] == true) {
      options.headers['Payment-X-API'] = 'your_payment_key';
    }

    super.onRequest(options, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;

    // Retry logic
    if (_shouldRetry(err) && _retryCount < maxRetries) {
      _retryCount++;
      final delay =
          Duration(
            milliseconds: (1000 * pow(2, _retryCount)).toInt(),
          ) + // Exponential
          Duration(milliseconds: Random().nextInt(1000)); // Jitter
      logger.i(
        'Retrying ${options.path} (attempt $_retryCount) in ${delay.inMilliseconds}ms',
      );

      await Future.delayed(delay);

      // Refresh auth for retry
      if (options.extra['isAuth'] == true) {
        await _addAuthHeader(options);
      }

      try {
        final response = await dio.fetch(options);
        _retryCount = 0;
        return handler.resolve(response);
      } catch (_) {
        // Continue to next retry or fail
      }
    }

    // Token refresh on 401
    if (err.response?.statusCode == 401 && options.extra['isRefresh'] == true) {
      final refreshResult = await _refreshToken();
      refreshResult.fold((error) => logger.e('Refresh failed: $error'), (
        newToken,
      ) async {
        await secureStorage.write(key: 'auth_token', value: newToken);
        await _addAuthHeader(options);
        try {
          final response = await dio.fetch(options);
          return handler.resolve(response);
        } catch (e) {
          logger.e('Retry after refresh failed: $e');
          _handleAuthFailure(); // Trigger logout
        }
      });
    }

    _retryCount = 0;
    return handler.next(err);
  }

  bool _shouldRetry(DioException err) {
    final statusCode = err.response?.statusCode;
    return err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        (statusCode != null && statusCode >= 500 && statusCode < 600);
  }

  Future<void> _addAuthHeader(RequestOptions options) async {
    final token = await secureStorage.read(key: 'auth_token');
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
  }

  void _handleAuthFailure() {
    onAuthFailure?.call(); // e.g., Navigate to login
  }

  Future<Either<String, String>> _refreshToken() async {
    try {
      final refreshToken = await secureStorage.read(key: 'refresh_token');
      if (refreshToken == null) return Left('No refresh token');

      final tempDio = Dio(); // Isolated for refresh
      final response = await tempDio.post(
        '/auth/refresh', // Your endpoint
        data: {'refresh_token': refreshToken},
        options: Options(contentType: 'application/json'),
      );

      if (response.statusCode == 200) {
        final newToken = response.data['access_token'] as String;
        return Right(newToken);
      }
      return Left('Refresh API error');
    } catch (e) {
      return Left('Refresh exception: $e');
    }
  }
}
