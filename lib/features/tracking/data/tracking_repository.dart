import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

final trackingRepositoryProvider = Provider<TrackingRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return TrackingRepository(client);
});

final orderTrackingProvider = FutureProvider.family<Map<String, dynamic>?, String>((ref, orderId) async {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.fetchOrderTracking(orderId);
});

final warrantyProvider = FutureProvider.family<Map<String, dynamic>?, String>((ref, orderId) async {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.fetchWarranty(orderId);
});

final orderQueueProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.fetchOrderQueue();
});

class TrackingRepository {
  final ApiClient _client;

  TrackingRepository(this._client);

  Future<Map<String, dynamic>> fetchOrderQueue() async {
    try {
      final res = await _client.get(ApiEndpoints.orderQueue);
      if (res.statusCode == 200 && res.data['success'] == true) {
        return {
          'jobs': (res.data['jobs'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>(),
          'technicianSummary': res.data['technicianSummary'],
        };
      }
    } catch (_) {}
    return const {'jobs': <Map<String, dynamic>>[], 'technicianSummary': null};
  }

  Future<Map<String, dynamic>?> fetchOrderTracking(String orderId) async {
    try {
      final res = await _client.get(ApiEndpoints.trackOrder(orderId));
      if (res.statusCode == 200 && res.data['success'] == true) {
        return res.data['order'] as Map<String, dynamic>?;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> confirmPayment(String id, num amount) async {
    try {
      final res = await _client.post('/orders/${Uri.encodeComponent(id)}/confirm-payment',
          data: {'amount': amount});
      return res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> advanceStage(
    String orderId, {
    String? sealCode,
    String? checklistSummary,
    double? paymentAmount,
    String? paymentMethod,
  }) async {
    try {
      final res = await _client.post(
        ApiEndpoints.advanceOrderStage(orderId),
        data: {
          if (sealCode != null && sealCode.trim().isNotEmpty) 'sealCode': sealCode.trim(),
          if (checklistSummary != null && checklistSummary.trim().isNotEmpty)
            'checklistSummary': checklistSummary.trim(),
          if (paymentAmount != null) 'paymentAmount': paymentAmount,
          if (paymentMethod != null) 'paymentMethod': paymentMethod,
        },
      );
      return res.statusCode == 200 && res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> claimOrder(String orderId) async {
    try {
      final res = await _client.post(ApiEndpoints.claimOrder(orderId));
      return res.statusCode == 200 && res.data['success'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Server-verified warranty only; null when not yet completed+paid (409).
  Future<Map<String, dynamic>?> fetchWarranty(String orderId) async {
    try {
      final res = await _client.get(ApiEndpoints.warranty(orderId));
      if (res.statusCode == 200 && res.data['success'] == true) {
        final w = res.data['warranty'];
        if (w is Map) return Map<String, dynamic>.from(w);
      }
    } catch (_) {}
    return null;
  }
}
