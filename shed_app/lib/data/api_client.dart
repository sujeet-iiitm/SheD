import 'package:dio/dio.dart';

import '../app/config.dart';
import 'models.dart';

typedef TokenProvider = Future<String?> Function();

/// Thin Dio wrapper for the SheD backend.
///
/// Security rules:
/// - Never logs request/response bodies (which may contain OTPs, phones, or tokens).
/// - Maps all HTTP and transport errors into user-safe [RepositoryException]s.
/// - Attaches the Firebase ID token as a Bearer header when provided.
class ApiClient {
  ApiClient({
    String? baseUrl,
    TokenProvider? tokenProvider,
    HttpClientAdapter? adapter,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 20),
                sendTimeout: const Duration(seconds: 15),
                headers: const {'Accept': 'application/json'},
              ),
            ) {
    if (adapter != null) {
      _dio.httpClientAdapter = adapter;
    }
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (tokenProvider != null) {
            final token = await tokenProvider();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
      ),
    );
  }

  final Dio _dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) async {
    try {
      final response = await _dio.get<dynamic>(path, queryParameters: queryParameters);
      return _unwrap(response.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> post(
    String path, {
    Object? data,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        options: headers == null ? null : Options(headers: headers),
      );
      return _unwrap(response.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> patch(String path, {Object? data}) async {
    try {
      final response = await _dio.patch<dynamic>(path, data: data);
      return _unwrap(response.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> delete(String path) async {
    try {
      final response = await _dio.delete<dynamic>(path);
      return _unwrap(response.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  dynamic _unwrap(dynamic body) {
    if (body is Map<String, dynamic> && body.containsKey('success')) {
      if (body['success'] == true) return body['data'];
      final err = body['error'];
      if (err is Map<String, dynamic>) {
        throw RepositoryException(
          (err['message'] as String?) ?? 'Request failed.',
          code: err['code'] as String?,
        );
      }
      throw const RepositoryException('Request failed.');
    }
    return body;
  }

  RepositoryException _mapError(DioException e) {
    final data = e.response?.data;
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map<String, dynamic>) {
        final msg = err['message'];
        final code = err['code'];
        if (msg is String && msg.isNotEmpty) {
          return RepositoryException(msg, code: code is String ? code : null);
        }
      }
      final msg = data['message'];
      if (msg is String && msg.isNotEmpty) {
        return RepositoryException(msg, code: '${e.response?.statusCode ?? ''}');
      }
    }

    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        const RepositoryException('Request timed out. Check your internet connection.', code: 'TIMEOUT'),
      DioExceptionType.connectionError =>
        const RepositoryException('Could not reach the SheD server.', code: 'NETWORK'),
      _ => RepositoryException(
          switch (e.response?.statusCode) {
            401 => 'Please sign in again.',
            403 => 'You do not have permission for this action.',
            404 => 'Requested item was not found.',
            429 => 'Too many requests. Please wait a moment and try again.',
            _ => 'Something went wrong. Please try again.',
          },
          code: e.response?.statusCode?.toString(),
        ),
    };
  }
}

