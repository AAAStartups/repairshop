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
      fullName: (json['fullName'] ?? 'Fixilex Technician').toString(),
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
      var token = await TechApiConfig.secureStorage.read(key: TechApiConfig.tokenKey);
      if (token == null) {
        // One-time migration from the old plain-text token location.
        final legacyToken = prefs.getString(TechApiConfig.legacyTokenKey);
        if (legacyToken != null) {
          await TechApiConfig.secureStorage.write(key: TechApiConfig.tokenKey, value: legacyToken);
          await prefs.remove(TechApiConfig.legacyTokenKey);
          token = legacyToken;
        }
      }
      if (token != null) await prefs.remove(TechApiConfig.legacyTokenKey);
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
      await TechApiConfig.secureStorage.delete(key: TechApiConfig.tokenKey);
      await prefs.remove(TechApiConfig.legacyTokenKey);
      state = state.copyWith(isInitializing: false, clearUser: true);
    } catch (_) {
      await TechApiConfig.secureStorage.delete(key: TechApiConfig.tokenKey);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(TechApiConfig.legacyTokenKey);
      state = state.copyWith(isInitializing: false, clearUser: true);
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
        error: 'If this number is registered for staff access, an OTP has been sent.',
      );
      return false;
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) {
        // Uniform response: do not reveal whether the number is registered.
        state = state.copyWith(isLoading: false, otpSent: true, pendingPhone: trimmed, error: 'If this number is registered for staff access, an OTP has been sent.');
        return true;
      }
      state = state.copyWith(isLoading: false, error: 'Unable to send OTP. Please try again.');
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
        await TechApiConfig.secureStorage.write(key: TechApiConfig.tokenKey, value: token);
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(TechApiConfig.legacyTokenKey);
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
        error: 'Invalid or expired OTP. Please try again.',
      );
      return false;
    } on DioException catch (_) {
      state = state.copyWith(isLoading: false, error: 'Invalid or expired OTP. Please try again.');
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
    await TechApiConfig.secureStorage.delete(key: TechApiConfig.tokenKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(TechApiConfig.legacyTokenKey);
    for (final key in prefs.getKeys().toList()) {
      final k = key.toLowerCase();
      if (k.contains('phone') || k.contains('name') || k.contains('email') ||
          k.contains('location') || k.contains('address') || k.contains('street') ||
          k.contains('postal') || k.contains('city') || k.contains('area') ||
          k.startsWith('qf_loc_')) {
        await prefs.remove(key);
      }
    }
    state = const StaffAuthState(isInitializing: false);
  }
}

final staffAuthProvider =
    StateNotifierProvider<StaffAuthController, StaffAuthState>((ref) {
  return StaffAuthController(ref.watch(techApiClientProvider));
});
