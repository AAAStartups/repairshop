import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdminApiConfig {
  static const String productionBaseUrl = 'https://kaptonlab-api.akashhga.workers.dev/api';
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: productionBaseUrl,
  );
  static const String tokenKey = 'fixilex_admin_jwt_token';
  static const String legacyTokenKey = 'quickfix_admin_jwt_token';
  static const FlutterSecureStorage secureStorage = FlutterSecureStorage();
}

final adminApiClientProvider = Provider<AdminApiClient>((ref) {
  return AdminApiClient();
});

class AdminApiClient {
  static final StreamController<void> _unauthorizedController =
      StreamController<void>.broadcast();
  static Stream<void> get onUnauthorized => _unauthorizedController.stream;
  static bool _migrationDone = false;
  late final Dio _dio;

  /// One-time legacy plaintext token migration, then legacy key deleted.
  static Future<String?> _readToken() async {
    var token = await AdminApiConfig.secureStorage.read(key: AdminApiConfig.tokenKey);
    if (!_migrationDone) {
      _migrationDone = true;
      final prefs = await SharedPreferences.getInstance();
      final legacyToken = prefs.getString(AdminApiConfig.legacyTokenKey);
      if (token == null && legacyToken != null && legacyToken.isNotEmpty) {
        await AdminApiConfig.secureStorage.write(key: AdminApiConfig.tokenKey, value: legacyToken);
        token = legacyToken;
      }
      await prefs.remove(AdminApiConfig.legacyTokenKey);
    }
    return token;
  }

  static Future<void> clearLocalSession() async {
    await AdminApiConfig.secureStorage.delete(key: AdminApiConfig.tokenKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AdminApiConfig.legacyTokenKey);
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
    return opts.headers.keys.any((k) => k.toLowerCase() == 'idempotency-key');
  }

  AdminApiClient({String? baseUrl}) {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl ?? AdminApiConfig.defaultBaseUrl,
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
          // OTP requests are public. A stale session or unavailable browser
          // storage must not stop the request or attach an old bearer token.
          if (options.path == '/auth/staff/send-otp' || options.path == '/auth/staff/verify-otp') {
            return handler.next(options);
          }
          final token = await _readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          final opts = e.requestOptions;
          final status = e.response?.statusCode;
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
          if (status == 401 &&
              !opts.path.contains('/auth/staff/send-otp') &&
              !opts.path.contains('/auth/staff/verify-otp')) {
            await clearLocalSession();
            _unauthorizedController.add(null);
          }
          if (kDebugMode) {
            debugPrint('[Fixilex Admin API] ${opts.method} ${opts.path}: $status');
          }
          return handler.next(e);
        },
      ),
    );
  }

  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _dio.get(path, queryParameters: queryParameters);

  Future<Response> post(String path, {dynamic data, Options? options}) =>
      _dio.post(path, data: data, options: options);

  Future<Response> patch(String path, {dynamic data, Options? options}) =>
      _dio.patch(path, data: data, options: options);
}
