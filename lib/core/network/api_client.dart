import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_endpoints.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

class ApiClient {
  late final Dio _dio;
  static const _secureStorage = FlutterSecureStorage();
  static const _tokenKey = 'fixilex_jwt_token';
  static const _legacyTokenKey = 'quickfix_jwt_token';
  static bool _migrationDone = false;
  static final StreamController<void> _unauthorizedController =
      StreamController<void>.broadcast();
  static Stream<void> get onUnauthorized => _unauthorizedController.stream;

  String get baseUrl => _dio.options.baseUrl;

  /// One-time migration of any legacy plaintext token into secure storage,
  /// then the legacy key is deleted. Afterwards secure storage only.
  static Future<String?> _readToken() async {
    var token = await _secureStorage.read(key: _tokenKey);
    if (!_migrationDone) {
      _migrationDone = true;
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_legacyTokenKey);
      if (token == null && legacy != null && legacy.isNotEmpty) {
        await _secureStorage.write(key: _tokenKey, value: legacy);
        token = legacy;
      }
      await prefs.remove(_legacyTokenKey);
    }
    return token;
  }

  static Future<void> clearLocalSession() async {
    await _secureStorage.delete(key: _tokenKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyTokenKey);
    for (final key in prefs.getKeys().toList()) {
      final k = key.toLowerCase();
      if (k.contains('phone') || k.contains('name') || k.contains('email') ||
          k.contains('location') || k.contains('address') || k.contains('street') ||
          k.contains('postal') || k.contains('city') || k.contains('area') ||
          k.startsWith('qf_loc_')) {
        await prefs.remove(key);
      }
    }
  }

  static bool _isRetryable(RequestOptions opts) {
    final method = opts.method.toUpperCase();
    if (method == 'GET' || method == 'HEAD') return true;
    // Never auto-retry non-idempotent requests without an idempotency key.
    return opts.headers.keys.any(
      (k) => k.toLowerCase() == 'idempotency-key',
    );
  }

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
          final token = await _readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          final opts = e.requestOptions;
          final isTransient = e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.connectionError;
          if (opts.extra['_retried'] != true && isTransient && _isRetryable(opts)) {
            try {
              await Future<void>.delayed(const Duration(milliseconds: 300));
              final retryOpts = opts.copyWith(
                extra: {...opts.extra, '_retried': true},
              );
              final response = await _dio.fetch(retryOpts);
              return handler.resolve(response);
            } on DioException catch (retryErr) {
              if (retryErr.response?.statusCode == 401) {
                await clearLocalSession();
                _unauthorizedController.add(null);
              }
              return handler.next(retryErr);
            } catch (_) {}
          }
          if (e.response?.statusCode == 401 &&
              !opts.path.contains('/auth/send-otp') &&
              !opts.path.contains('/auth/verify-otp')) {
            await clearLocalSession();
            _unauthorizedController.add(null);
          }
          if (kDebugMode) {
            debugPrint('[Fixilex API] ${opts.method} ${opts.path}: ${e.response?.statusCode}');
          }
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
