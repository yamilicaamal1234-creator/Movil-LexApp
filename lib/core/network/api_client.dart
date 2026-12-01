import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_config.dart';
import 'network_resilience.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage() {
    dio.interceptors.add(RetryInterceptor(dio));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token =
              await _storage.read(key: 'access_token') ??
              await _storage.read(key: 'jwt_token');
          if (token != null && _isValidToken(token)) {
            options.headers['Authorization'] = 'Bearer $token';
            handler.next(options);
            return;
          }
          if (token != null) {
            await _storage.delete(key: 'access_token');
            await _storage.delete(key: 'jwt_token');
          }
          if (options.path.toLowerCase().endsWith('/api/auth/login')) {
            handler.next(options);
            return;
          }
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              error: const ApiException('Inicia sesión para continuar.'),
            ),
          );
        },
        onError: (error, handler) async {
          if (error.error is ApiException) {
            handler.next(error);
            return;
          }
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.toLowerCase().endsWith(
                '/api/auth/login',
              )) {
            await clearSession();
            handler.reject(
              DioException(
                requestOptions: error.requestOptions,
                type: DioExceptionType.cancel,
                error: const ApiException('Inicia sesión para continuar.'),
              ),
            );
            return;
          }
          final response = error.response;
          final data = response?.data;
          String message = error.message ?? 'Error de conexión';
          if (data is Map && data['message'] is String) {
            message = data['message'] as String;
          } else if (data is Map && data['error'] is String) {
            message = data['error'] as String;
          }
          handler.next(
            DioException(
              requestOptions: error.requestOptions,
              response: response,
              type: error.type,
              error: ApiException(message, statusCode: response?.statusCode),
            ),
          );
        },
      ),
    );
  }

  final FlutterSecureStorage _storage;
  final Dio dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: networkConnectTimeout,
      receiveTimeout: networkReceiveTimeout,
      headers: {'Accept': 'application/json'},
    ),
  );

  Future<void> saveToken(String token) =>
      _storage.write(key: 'access_token', value: token);
  Future<String?> getToken() => _storage.read(key: 'access_token');
  Future<void> clearSession() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'jwt_token');
  }

  static bool _isValidToken(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map || payload['exp'] is! num) return false;
      final expiration = DateTime.fromMillisecondsSinceEpoch(
        (payload['exp'] as num).toInt() * 1000,
      );
      return expiration.isAfter(DateTime.now());
    } on FormatException {
      return false;
    }
  }
}
