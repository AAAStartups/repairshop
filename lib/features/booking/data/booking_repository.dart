import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../domain/models/booking_draft.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return BookingRepository(client);
});

/// Live bookings stream for the currently authenticated user.
final userBookingsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final auth = ref.watch(authProvider);
  if (!auth.isAuthenticated) return [];
  final repo = ref.watch(bookingRepositoryProvider);
  return repo.fetchUserBookings(throwOnError: true);
});

class BookingResult {
  final bool isSuccess;
  final String bookingNumber;
  final String? message;
  final double totalAmount;

  const BookingResult({
    required this.isSuccess,
    required this.bookingNumber,
    this.message,
    required this.totalAmount,
  });
}

class BookingRepository {
  final ApiClient _client;
  String? _pendingIdempotencyKey;
  String? _pendingFingerprint;

  BookingRepository(this._client);

  Future<BookingResult> submitBooking(BookingDraft draft) async {
    try {
      final payload = {
        'deviceModelId': draft.modelId ?? 'model-default',
        'repairServiceIds': draft.selectedServiceIds.isNotEmpty
            ? draft.selectedServiceIds
            : ['screen_replacement'],
        'partTier': draft.partTier,
        'problemNotes': draft.problemDescription,
        if (draft.issuePhotoPaths.isNotEmpty) 'deviceImages': draft.issuePhotoPaths,
        'scheduledDate': (draft.pickupDate ?? DateTime.now().add(const Duration(days: 1)))
            .toIso8601String(),
        'timeSlot': draft.pickupTimeSlot ?? '9:00 AM – 12:00 PM',
        'address': {
          'label': draft.addressType ?? 'Home',
          'addressLine1': '${draft.flatNo ?? ''} ${draft.streetAddress ?? ''}'.trim(),
          'addressLine2': draft.landmark,
          'city': draft.city ?? 'Bengaluru',
          'state': 'Karnataka',
          'postalCode': draft.pincode ?? '560103',
        },
      };

      final fingerprint = payload.toString();
      if (_pendingIdempotencyKey == null || _pendingFingerprint != fingerprint) {
        final rand = Random.secure();
        _pendingIdempotencyKey =
            'bk-${DateTime.now().microsecondsSinceEpoch}-${rand.nextInt(1 << 32).toRadixString(16)}';
        _pendingFingerprint = fingerprint;
      }
      final idempotencyKey = _pendingIdempotencyKey!;
      payload['clientRequestId'] = idempotencyKey;
      final res = await _client.post(
        ApiEndpoints.bookings,
        data: payload,
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      if ((res.statusCode == 200 || res.statusCode == 201) && res.data['success'] == true) {
        _pendingIdempotencyKey = null;
        _pendingFingerprint = null;
        final bookingData = res.data['booking'];
        return BookingResult(
          isSuccess: true,
          bookingNumber: bookingData['bookingNumber']?.toString() ?? '',
          totalAmount: (bookingData['totalAmount'] as num?)?.toDouble() ?? draft.estimatedCost,
          message: res.data['message'],
        );
      }
      return BookingResult(
        isSuccess: false,
        bookingNumber: '',
        totalAmount: draft.estimatedCost,
        message: res.data?['message']?.toString() ?? 'Failed to confirm booking.',
      );
    } catch (e) {
      return BookingResult(
        isSuccess: false,
        bookingNumber: '',
        totalAmount: draft.estimatedCost,
        message: 'Network error: Unable to connect to Fixilex server.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> fetchUserBookings({bool throwOnError = false}) async {
    try {
      final res = await _client.get(ApiEndpoints.bookings);
      if (res.statusCode == 200 && res.data['success'] == true) {
        final List<dynamic> list = res.data['bookings'] ?? [];
        return list.cast<Map<String, dynamic>>();
      }
      if (throwOnError) {
        throw Exception(res.data?['message'] ?? 'Unable to load bookings.');
      }
    } catch (e) {
      if (throwOnError) rethrow;
    }
    return [];
  }

  Future<({bool success, String? message})> cancelBooking(String bookingId) async {
    try {
      final res = await _client.patch(ApiEndpoints.cancelBooking(bookingId));
      if (res.statusCode == 200 && res.data['success'] == true) {
        return (success: true, message: res.data['message']?.toString());
      }
      return (
        success: false,
        message: res.data?['message']?.toString() ?? 'Could not cancel booking.',
      );
    } on DioException catch (e) {
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      return (
        success: false,
        message: msg ?? 'Network error: Unable to reach Fixilex server.',
      );
    } catch (_) {
      return (
        success: false,
        message: 'Network error: Unable to reach Fixilex server.',
      );
    }
  }

  Future<({bool success, String? message})> rescheduleBooking(
    String bookingId, {
    required DateTime scheduledDate,
    required String timeSlot,
  }) async {
    try {
      final res = await _client.patch(
        ApiEndpoints.rescheduleBooking(bookingId),
        data: {
          'scheduledDate': scheduledDate.toIso8601String(),
          'timeSlot': timeSlot,
        },
      );
      if (res.statusCode == 200 && res.data['success'] == true) {
        return (success: true, message: res.data['message']?.toString());
      }
      return (
        success: false,
        message: res.data?['message']?.toString() ?? 'Could not reschedule booking.',
      );
    } on DioException catch (e) {
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      return (
        success: false,
        message: msg ?? 'Network error: Unable to reach Fixilex server.',
      );
    } catch (_) {
      return (
        success: false,
        message: 'Network error: Unable to reach Fixilex server.',
      );
    }
  }
}
