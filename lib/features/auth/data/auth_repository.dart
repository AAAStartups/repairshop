import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/user_model.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthRepository(apiClient);
});

class AuthRepository {
  static const _secureStorage = FlutterSecureStorage();
  static const _tokenKey = 'fixilex_jwt_token';
  static const _legacyTokenKey = 'quickfix_jwt_token';

  final ApiClient _client;
  String? lastError;

  AuthRepository(this._client);

  String _extractErrorMessage(Object error, String fallback) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return 'Unable to reach Fixilex server. Check your internet connection.';
      }
    }
    return fallback;
  }

  Future<bool> sendOtp(String phoneNumber) async {
    lastError = null;
    try {
      final res = await _client.post(
        ApiEndpoints.sendOtp,
        data: {'phoneNumber': phoneNumber},
      );
      if (res.statusCode == 200 && res.data['success'] == true) {
        return true;
      }
      lastError = res.data?['message']?.toString() ?? 'Failed to send verification code.';
      return false;
    } catch (e) {
      lastError = _extractErrorMessage(e, 'Failed to send verification code.');
      return false;
    }
  }

  Future<UserModel?> verifyOtp({
    required String phoneNumber,
    required String otp,
    String? fullName,
  }) async {
    lastError = null;
    try {
      final trimmedName = fullName?.trim();
      final res = await _client.post(
        ApiEndpoints.verifyOtp,
        data: {
          'phoneNumber': phoneNumber,
          'otp': otp,
          if (trimmedName != null && trimmedName.isNotEmpty) 'fullName': trimmedName,
        },
      );

      if (res.statusCode == 200 && res.data['success'] == true) {
        final token = res.data['token'] as String?;
        final userData = res.data['user'];

        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await _secureStorage.write(key: _tokenKey, value: token);
          await prefs.remove(_legacyTokenKey);
        }

        return UserModel(
          uid: userData['id'] ?? 'user_${DateTime.now().millisecondsSinceEpoch}',
          phone: userData['phoneNumber'] ?? phoneNumber,
          name: userData['fullName'],
          email: userData['email'],
          createdAt: DateTime.now(),
        );
      }
      lastError = res.data?['message']?.toString() ?? 'Invalid verification code.';
    } catch (e) {
      lastError = _extractErrorMessage(e, 'Invalid verification code. Please try again.');
    }

    return null;
  }

  Future<UserModel?> getSavedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var token = await _secureStorage.read(key: _tokenKey);
      if (token == null) {
        // One-time migration from the old plain-text token location.
        final legacyToken = prefs.getString(_legacyTokenKey);
        if (legacyToken != null) {
          await _secureStorage.write(key: _tokenKey, value: legacyToken);
          await prefs.remove(_legacyTokenKey);
          token = legacyToken;
        }
      }
      final phone = prefs.getString('quickfix_user_phone');
      if (token == null) return null;

      try {
        final res = await _client.get(ApiEndpoints.me);
        if (res.statusCode == 200 && res.data['success'] == true) {
          await prefs.remove('quickfix_user_phone');
          final userData = res.data['user'];
          return UserModel(
            uid: userData['id'] ?? 'user_saved',
            phone: userData['phoneNumber'] ?? phone ?? '',
            name: userData['fullName'],
            email: userData['email'],
            createdAt: DateTime.now(),
          );
        }
        await _secureStorage.delete(key: _tokenKey);
        await prefs.remove(_legacyTokenKey);
        await prefs.remove('quickfix_user_phone');
        return null;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 401 || status == 403 || status == 404) {
          await _secureStorage.delete(key: _tokenKey);
          await prefs.remove(_legacyTokenKey);
          await prefs.remove('quickfix_user_phone');
          return null;
        }
      } catch (_) {}

      if (phone == null) return null;
      return UserModel(
        uid: 'user_saved',
        phone: phone,
        name: 'Fixilex Member',
        createdAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<UserModel?> updateProfile({
    String? fullName,
    String? email,
  }) async {
    lastError = null;
    try {
      final res = await _client.patch(
        ApiEndpoints.profile,
        data: {
          if (fullName != null && fullName.trim().isNotEmpty) 'fullName': fullName.trim(),
          if (email != null) 'email': email.trim(),
        },
      );
      if (res.statusCode == 200 && res.data['success'] == true) {
        final u = res.data['user'];
        return UserModel(
          uid: u['id'] ?? 'user_updated',
          phone: u['phoneNumber'] ?? '',
          name: u['fullName'],
          email: u['email'],
          createdAt: DateTime.now(),
        );
      }
      lastError = res.data?['message']?.toString() ?? 'Unable to update profile.';
    } catch (e) {
      lastError = _extractErrorMessage(e, 'Unable to update profile right now.');
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchSavedAddresses() async {
    try {
      final res = await _client.get(ApiEndpoints.addresses);
      if (res.statusCode == 200 && res.data['success'] == true) {
        final list = res.data['addresses'] as List<dynamic>? ?? [];
        return list.cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  Future<bool> saveAddress({
    required String label,
    required String addressLine1,
    String? addressLine2,
    required String city,
    required String postalCode,
  }) async {
    try {
      final res = await _client.post(
        ApiEndpoints.addresses,
        data: {
          'label': label,
          'addressLine1': addressLine1,
          if (addressLine2 != null && addressLine2.isNotEmpty) 'addressLine2': addressLine2,
          'city': city,
          'postalCode': postalCode,
        },
      );
      return (res.statusCode == 200 || res.statusCode == 201) && res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut() async {
    try {
      await _client.post('/auth/logout');
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await _secureStorage.delete(key: _tokenKey);
    await prefs.remove(_legacyTokenKey);
    await prefs.remove('quickfix_user_phone');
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
}
