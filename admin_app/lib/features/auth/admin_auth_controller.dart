import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';

class AdminUser {
  final String id;
  final String phoneNumber;
  final String fullName;
  final String role;

  const AdminUser({
    required this.id,
    required this.phoneNumber,
    required this.fullName,
    required this.role,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    return AdminUser(
      id: (json['id'] ?? '').toString(),
      phoneNumber: (json['phoneNumber'] ?? '').toString(),
      fullName: (json['fullName'] ?? 'QuickFix Admin').toString(),
      role: (json['role'] ?? 'CUSTOMER').toString(),
    );
  }
}

class AdminAuthState {
  final bool isLoading;
  final bool isInitializing;
  final bool otpSent;
  final String? pendingPhone;
  final AdminUser? user;
  final String? error;

  const AdminAuthState({
    this.isLoading = false,
    this.isInitializing = true,
    this.otpSent = false,
    this.pendingPhone,
    this.user,
    this.error,
  });

  bool get isAuthenticated => user != null && user!.role == 'ADMIN';

  AdminAuthState copyWith({
    bool? isLoading,
    bool? isInitializing,
    bool? otpSent,
    String? pendingPhone,
    AdminUser? user,
    bool clearUser = false,
    String? error,
    bool clearError = false,
  }) {
    return AdminAuthState(
      isLoading: isLoading ?? this.isLoading,
      isInitializing: isInitializing ?? this.isInitializing,
      otpSent: otpSent ?? this.otpSent,
      pendingPhone: pendingPhone ?? this.pendingPhone,
      user: clearUser ? null : (user ?? this.user),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AdminAuthController extends StateNotifier<AdminAuthState> {
  final AdminApiClient _client;

  AdminAuthController(this._client) : super(const AdminAuthState()) {
    restoreSession();
  }

  Future<void> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(AdminApiConfig.tokenKey);
      if (token == null || token.isEmpty) {
        state = state.copyWith(isInitializing: false, clearUser: true);
        return;
      }

      final res = await _client.get('/auth/me');
      if (res.statusCode == 200 && res.data['success'] == true) {
        final user = AdminUser.fromJson(res.data['user'] as Map<String, dynamic>);
        if (user.role == 'ADMIN') {
          state = state.copyWith(isInitializing: false, user: user, clearError: true);
          return;
        }
      }
      await prefs.remove(AdminApiConfig.tokenKey);
      state = state.copyWith(isInitializing: false, clearUser: true);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AdminApiConfig.tokenKey);
      state = state.copyWith(isInitializing: false, clearUser: true);
    }
  }

  Future<bool> directLogin(String phone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _client.post('/auth/staff/direct-login', data: {
        'phoneNumber': phone.trim(),
        'portal': 'ADMIN',
      });
      if (res.statusCode == 200 && res.data['success'] == true) {
        final token = res.data['token']?.toString();
        final user = AdminUser.fromJson(res.data['user'] as Map<String, dynamic>);
        if (token == null || user.role != 'ADMIN') {
          state = state.copyWith(isLoading: false, error: 'Admin role required.');
          return false;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AdminApiConfig.tokenKey, token);
        state = state.copyWith(
          isLoading: false,
          otpSent: false,
          user: user,
          clearError: true,
        );
        return true;
      }
      state = state.copyWith(
        isLoading: false,
        error: res.data?['message']?.toString() ?? 'Unauthorized admin phone',
      );
      return false;
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.response?.data?['message']?.toString() ?? 'Unable to sign in',
      );
      return false;
    }
  }

  Future<bool> sendOtp(String phone) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _client.post('/auth/staff/send-otp', data: {
        'phoneNumber': phone.trim(),
        'portal': 'ADMIN',
      });
      if (res.statusCode == 200 && res.data['success'] == true) {
        state = state.copyWith(
          isLoading: false,
          otpSent: true,
          pendingPhone: phone.trim(),
        );
        return true;
      }
      state = state.copyWith(
        isLoading: false,
        error: res.data?['message']?.toString() ?? 'Unauthorized admin phone',
      );
      return false;
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.response?.data?['message']?.toString() ?? 'Unable to verify admin phone',
      );
      return false;
    }
  }

  Future<bool> verifyOtp(String otp) async {
    final phone = state.pendingPhone;
    if (phone == null) return false;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _client.post('/auth/staff/verify-otp', data: {
        'phoneNumber': phone,
        'otp': otp.trim(),
        'portal': 'ADMIN',
      });
      if (res.statusCode == 200 && res.data['success'] == true) {
        final token = res.data['token']?.toString();
        final user = AdminUser.fromJson(res.data['user'] as Map<String, dynamic>);
        if (token == null || user.role != 'ADMIN') {
          state = state.copyWith(isLoading: false, error: 'Admin role required.');
          return false;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AdminApiConfig.tokenKey, token);
        state = state.copyWith(
          isLoading: false,
          otpSent: false,
          user: user,
          clearError: true,
        );
        return true;
      }
      state = state.copyWith(
        isLoading: false,
        error: res.data?['message']?.toString() ?? 'Invalid OTP',
      );
      return false;
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.response?.data?['message']?.toString() ?? 'Verification failed',
      );
      return false;
    }
  }

  void resetOtpStep() {
    state = state.copyWith(otpSent: false, clearError: true);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AdminApiConfig.tokenKey);
    state = const AdminAuthState(isInitializing: false);
  }
}

final adminAuthProvider =
    StateNotifierProvider<AdminAuthController, AdminAuthState>((ref) {
  return AdminAuthController(ref.watch(adminApiClientProvider));
});
