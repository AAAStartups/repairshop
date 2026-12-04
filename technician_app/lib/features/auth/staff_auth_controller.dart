import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_client.dart';

class StaffUser {
  final String id;
  final String phoneNumber;
  final String fullName;
  final String role;

  const StaffUser({
    required this.id,
    required this.phoneNumber,
    required this.fullName,
    required this.role,
  });

  factory StaffUser.fromJson(Map<String, dynamic> json) {
    return StaffUser(
      id: (json['id'] ?? '').toString(),
      phoneNumber: (json['phoneNumber'] ?? '').toString(),
      fullName: (json['fullName'] ?? 'KaptonLab Technician').toString(),
      role: (json['role'] ?? 'CUSTOMER').toString(),
    );
  }
}

class StaffAuthState {
  final bool isLoading;
  final bool isInitializing;
  final bool otpSent;
  final String? pendingPhone;
  final StaffUser? user;
  final String? error;

  const StaffAuthState({
    this.isLoading = false,
    this.isInitializing = true,
    this.otpSent = false,
    this.pendingPhone,
    this.user,
    this.error,
  });

  bool get isAuthenticated =>
      user != null && (user!.role == 'TECHNICIAN' || user!.role == 'ADMIN');

  StaffAuthState copyWith({
    bool? isLoading,
    bool? isInitializing,
    bool? otpSent,
    String? pendingPhone,
    StaffUser? user,
    bool clearUser = false,
    String? error,
    bool clearError = false,
  }) {
    return StaffAuthState(
      isLoading: isLoading ?? this.isLoading,
      isInitializing: isInitializing ?? this.isInitializing,
      otpSent: otpSent ?? this.otpSent,
      pendingPhone: pendingPhone ?? this.pendingPhone,
      user: clearUser ? null : (user ?? this.user),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class StaffAuthController extends StateNotifier<StaffAuthState> {
  final TechApiClient _client;
  StreamSubscription<void>? _unauthSub;

  StaffAuthController(this._client) : super(const StaffAuthState()) {
    _unauthSub = TechApiClient.onUnauthorized.listen((_) {
      handleUnauthorized();
    });
    restoreSession();
  }

  @override
  void dispose() {
    _unauthSub?.cancel();
    super.dispose();
  }

  Future<void> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(TechApiConfig.tokenKey);
      if (token == null || token.isEmpty) {
        state = state.copyWith(isInitializing: false, clearUser: true);
        return;
      }

      final res = await _client.get('/auth/me');
      if (res.statusCode == 200 && res.data['success'] == true) {
        final user = StaffUser.fromJson(res.data['user'] as Map<String, dynamic>);
        if (user.role == 'TECHNICIAN' || user.role == 'ADMIN') {
          state = state.copyWith(isInitializing: false, user: user, clearError: true);
          return;
        }
      }
      await prefs.remove(TechApiConfig.tokenKey);
      state = state.copyWith(isInitializing: false, clearUser: true);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(TechApiConfig.tokenKey);
      state = state.copyWith(isInitializing: false, clearUser: true);
    }
  }

  Future<bool> directLogin(String phone) async {
    final trimmed = phone.trim();
    if (trimmed.replaceAll(RegExp(r'\D'), '').length < 10) {
      state = state.copyWith(error: 'Please enter a valid 10-digit registered mobile number.');
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _client.post('/auth/staff/direct-login', data: {
        'phoneNumber': trimmed,
        'portal': 'TECHNICIAN',
      });
      if (res.statusCode == 200 && res.data is Map && res.data['success'] == true) {
        final token = res.data['token']?.toString();
        final userMap = res.data['user'];
        if (token == null || userMap is! Map<String, dynamic>) {
          state = state.copyWith(isLoading: false, error: 'Invalid server response.');
          return false;
        }
        final user = StaffUser.fromJson(userMap);
        if (user.role != 'TECHNICIAN' && user.role != 'ADMIN') {
          state = state.copyWith(isLoading: false, error: 'Technician role required.');
          return false;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(TechApiConfig.tokenKey, token);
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
        error: res.data is Map ? (res.data['message']?.toString() ?? 'Unauthorized staff number') : 'Unauthorized staff number',
      );
      return false;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      if (status == 403 && msg != null && msg.toLowerCase().contains('otp')) {
        return sendOtp(trimmed);
      }
      state = state.copyWith(
        isLoading: false,
        error: msg ?? 'Unable to sign in',
      );
      return false;
    } catch (_) {
      state = state.copyWith(isLoading: false, error: 'Unable to complete sign in.');
      return false;
    }
  }

  Future<bool> sendOtp(String phone) async {
    final trimmed = phone.trim();
    if (trimmed.replaceAll(RegExp(r'\D'), '').length < 10) {
      state = state.copyWith(error: 'Please enter a valid 10-digit registered mobile number.');
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _client.post('/auth/staff/send-otp', data: {
        'phoneNumber': trimmed,
        'portal': 'TECHNICIAN',
      });
      if (res.statusCode == 200 && res.data is Map && res.data['success'] == true) {
        state = state.copyWith(
          isLoading: false,
          otpSent: true,
          pendingPhone: trimmed,
        );
        return true;
      }
      state = state.copyWith(
        isLoading: false,
        error: res.data is Map ? (res.data['message']?.toString() ?? 'Unauthorized staff number') : 'Unauthorized staff number',
      );
      return false;
    } on DioException catch (e) {
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      state = state.copyWith(
        isLoading: false,
        error: msg ?? 'Unable to verify technician phone',
      );
      return false;
    } catch (_) {
      state = state.copyWith(isLoading: false, error: 'Unable to send OTP.');
      return false;
    }
  }

  Future<bool> verifyOtp(String otp) async {
    final phone = state.pendingPhone;
    if (phone == null) return false;
    if (otp.trim().length < 6) {
      state = state.copyWith(error: 'Enter the 6-digit OTP.');
      return false;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _client.post('/auth/staff/verify-otp', data: {
        'phoneNumber': phone,
        'otp': otp.trim(),
        'portal': 'TECHNICIAN',
      });
      if (res.statusCode == 200 && res.data is Map && res.data['success'] == true) {
        final token = res.data['token']?.toString();
        final userMap = res.data['user'];
        if (token == null || userMap is! Map<String, dynamic>) {
          state = state.copyWith(isLoading: false, error: 'Invalid verification response.');
          return false;
        }
        final user = StaffUser.fromJson(userMap);
        if (user.role != 'TECHNICIAN' && user.role != 'ADMIN') {
          state = state.copyWith(isLoading: false, error: 'Technician role required.');
          return false;
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(TechApiConfig.tokenKey, token);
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
        error: res.data is Map ? (res.data['message']?.toString() ?? 'Invalid OTP') : 'Invalid OTP',
      );
      return false;
    } on DioException catch (e) {
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      state = state.copyWith(
        isLoading: false,
        error: msg ?? 'Verification failed',
      );
      return false;
    } catch (_) {
      state = state.copyWith(isLoading: false, error: 'Verification failed.');
      return false;
    }
  }

  void handleUnauthorized() {
    state = const StaffAuthState(isInitializing: false);
  }

  void resetOtpStep() {
    state = state.copyWith(otpSent: false, clearError: true);
  }

  Future<void> logout() async {
    try {
      await _client.post('/auth/logout');
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(TechApiConfig.tokenKey);
    state = const StaffAuthState(isInitializing: false);
  }
}

final staffAuthProvider =
    StateNotifierProvider<StaffAuthController, StaffAuthState>((ref) {
  return StaffAuthController(ref.watch(techApiClientProvider));
});
