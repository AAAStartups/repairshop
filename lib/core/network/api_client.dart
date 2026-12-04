import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_endpoints.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

class ApiClient {
  late final Dio _dio;
  static SharedPreferences? _cachedPrefs;

  String get baseUrl => _dio.options.baseUrl;

  ApiClient({String? customBaseUrl}) {
    final String baseUrl = customBaseUrl ?? ApiEndpoints.defaultBaseUrl;

    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          _cachedPrefs ??= await SharedPreferences.getInstance();
          final token = _cachedPrefs?.getString('quickfix_jwt_token');
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          final opts = e.requestOptions;
          final status = e.response?.statusCode;
          final isNetworkOrGateway = e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.connectionError ||
              (status != null && status >= 500);
          if (opts.extra['_retried'] != true &&
              isNetworkOrGateway &&
              opts.baseUrl.contains('workers.dev')) {
            try {
              final retryOpts = opts.copyWith(
                baseUrl: 'https://backend-five-eta-72.vercel.app/api',
                extra: {...opts.extra, '_retried': true},
              );
              final response = await _dio.fetch(retryOpts);
              return handler.resolve(response);
            } catch (_) {}
          }
          debugPrint('⚠️ [KaptonLab API Error] ${opts.method} ${opts.uri}: ${e.message}');
          return handler.next(e);
        },
      ),
    );
  }

  Dio get dio => _dio;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.get<T>(path, queryParameters: queryParameters, options: options);
  }

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.post<T>(path, data: data, queryParameters: queryParameters, options: options);
  }

  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return _dio.patch<T>(path, data: data, queryParameters: queryParameters, options: options);
  }
}
