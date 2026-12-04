import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TechApiConfig {
  static const String productionBaseUrl = 'https://kaptonlab-api.akashhga.workers.dev/api';
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: productionBaseUrl,
  );
  static const String tokenKey = 'quickfix_tech_jwt_token';
}

final techApiClientProvider = Provider<TechApiClient>((ref) {
  return TechApiClient();
});

class TechApiClient {
  static final StreamController<void> _unauthorizedController =
      StreamController<void>.broadcast();
  static Stream<void> get onUnauthorized => _unauthorizedController.stream;
  late final Dio _dio;

  TechApiClient({String? baseUrl}) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl ?? TechApiConfig.defaultBaseUrl,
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
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString(TechApiConfig.tokenKey);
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
            } on DioException catch (retryErr) {
              if (retryErr.response?.statusCode == 401) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.remove(TechApiConfig.tokenKey);
                _unauthorizedController.add(null);
              }
              return handler.next(retryErr);
            } catch (_) {}
          }
          if (status == 401) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove(TechApiConfig.tokenKey);
            _unauthorizedController.add(null);
          }
          debugPrint('[KaptonLab Tech API] ${opts.method} ${opts.uri}: $status ${e.message}');
          return handler.next(e);
        },
      ),
    );
  }

  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _dio.get(path, queryParameters: queryParameters);

  Future<Response> post(String path, {dynamic data}) =>
      _dio.post(path, data: data);
}
