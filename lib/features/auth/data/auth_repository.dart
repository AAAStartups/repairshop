import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/user_model.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthRepository(apiClient);
});

class AuthRepository {
  final ApiClient _client;

  AuthRepository(this._client);

  Future<bool> sendOtp(String phoneNumber) async {
    try {
      final res = await _client.post(
        ApiEndpoints.sendOtp,
        data: {'phoneNumber': phoneNumber},
      );
      return res.statusCode == 200 && res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<UserModel?> verifyOtp({
    required String phoneNumber,
    required String otp,
    String? fullName,
  }) async {
    try {
      final res = await _client.post(
        ApiEndpoints.verifyOtp,
        data: {
          'phoneNumber': phoneNumber,
          'otp': otp,
          'fullName': fullName,
        },
      );

      if (res.statusCode == 200 && res.data['success'] == true) {
        final token = res.data['token'] as String?;
        final userData = res.data['user'];

        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('quickfix_jwt_token', token);
          await prefs.setString('quickfix_user_phone', phoneNumber);
        }

        return UserModel(
          uid: userData['id'] ?? 'user_${DateTime.now().millisecondsSinceEpoch}',
          phone: userData['phoneNumber'] ?? phoneNumber,
          name: userData['fullName'],
          email: userData['email'],
          createdAt: DateTime.now(),
        );
      }
    } catch (_) {}

    return null;
  }

  Future<UserModel?> getSavedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('quickfix_jwt_token');
      final phone = prefs.getString('quickfix_user_phone');
      if (token == null || phone == null) return null;

      try {
        final res = await _client.get(ApiEndpoints.me);
        if (res.statusCode == 200 && res.data['success'] == true) {
          final userData = res.data['user'];
          return UserModel(
            uid: userData['id'] ?? 'user_saved',
            phone: userData['phoneNumber'] ?? phone,
            name: userData['fullName'],
            email: userData['email'],
            createdAt: DateTime.now(),
          );
        }
        await prefs.remove('quickfix_jwt_token');
        await prefs.remove('quickfix_user_phone');
        return null;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 401 || status == 403 || status == 404) {
          await prefs.remove('quickfix_jwt_token');
          await prefs.remove('quickfix_user_phone');
          return null;
        }
      } catch (_) {}

      return UserModel(
        uid: 'user_saved',
        phone: phone,
        name: 'QuickFix Member',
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
    try {
      final res = await _client.patch(
        ApiEndpoints.profile,
        data: {
          if (fullName != null) 'fullName': fullName.trim(),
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
    } catch (_) {}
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
    await prefs.remove('quickfix_jwt_token');
    await prefs.remove('quickfix_user_phone');
  }
}
