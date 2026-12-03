import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../catalog/domain/models/repair_service_model.dart';
import '../../domain/models/booking_draft.dart';

class BookingFlowController extends StateNotifier<BookingDraft> {
  BookingFlowController() : super(const BookingDraft());

  void startWithCategory(String? category) {
    state = BookingDraft(preselectedCategory: category);
  }

  void selectBrand(String id, String name) {
    // Preserve optional preselected category while clearing previous model/services
    state = BookingDraft(
      preselectedCategory: state.preselectedCategory,
      brandId: id,
      brandName: name,
    );
  }

  void selectModel(String id, String name) {
    state = state.copyWith(
      modelId: id,
      modelName: name,
      partTier: 'OEM',
      selectedServiceIds: [],
      selectedServiceNames: [],
      selectedServicePrices: const {},
      estimatedCost: 0,
    );
  }

  void setPartTier(String tier, List<RepairServiceModel> availableServices) {
    final normalized = tier.toUpperCase() == 'COMPATIBLE' ? 'COMPATIBLE' : 'OEM';
    final byId = {for (final s in availableServices) s.id: s};
    final updatedPrices = <String, double>{};
    double total = 0;

    for (final id in state.selectedServiceIds) {
      final svc = byId[id];
      final resolved = svc != null
          ? (svc.priceForTier(normalized) ?? 0)
          : (state.selectedServicePrices[id] ?? 0);
      updatedPrices[id] = resolved;
      total += resolved;
    }

    state = state.copyWith(
      partTier: normalized,
      selectedServicePrices: updatedPrices,
      estimatedCost: total,
    );
  }

  void preselectServiceOnce(String serviceId, String serviceName, double cost) {
    if (state.selectedServiceIds.contains(serviceId)) return;
    final prices = Map<String, double>.from(state.selectedServicePrices);
    prices[serviceId] = cost;
    state = state.copyWith(
      clearPreselectedCategory: true,
      selectedServiceIds: [...state.selectedServiceIds, serviceId],
      selectedServiceNames: [...state.selectedServiceNames, serviceName],
      selectedServicePrices: prices,
      estimatedCost: prices.values.fold<double>(0.0, (a, b) => a + b),
    );
  }

  void toggleService(String serviceId, String serviceName, double cost) {
    final ids = List<String>.from(state.selectedServiceIds);
    final names = List<String>.from(state.selectedServiceNames);
    final prices = Map<String, double>.from(state.selectedServicePrices);

    if (ids.contains(serviceId)) {
      ids.remove(serviceId);
      names.remove(serviceName);
      prices.remove(serviceId);
    } else {
      ids.add(serviceId);
      names.add(serviceName);
      prices[serviceId] = cost;
    }

    final newCost = prices.values.fold<double>(0.0, (a, b) => a + b);

    state = state.copyWith(
      clearPreselectedCategory: true,
      selectedServiceIds: ids,
      selectedServiceNames: names,
      selectedServicePrices: prices,
      estimatedCost: newCost,
    );
  }

  void updateProblemDetails({
    required String description,
    required List<String> photos,
  }) {
    state = state.copyWith(
      problemDescription: description,
      issuePhotoPaths: photos,
    );
  }

  void updateAddress({
    String? flatNo,
    String? streetAddress,
    String? landmark,
    String? city,
    String? pincode,
    String? contactPhone,
    String? addressType,
  }) {
    state = state.copyWith(
      flatNo: flatNo,
      streetAddress: streetAddress,
      landmark: landmark,
      city: city,
      pincode: pincode,
      contactPhone: contactPhone,
      addressType: addressType,
    );
  }

  void updateSchedule({required DateTime date, required String slot}) {
    state = state.copyWith(pickupDate: date, pickupTimeSlot: slot);
  }

  void resetDraft() {
    state = const BookingDraft();
  }
}

final bookingFlowProvider =
    StateNotifierProvider<BookingFlowController, BookingDraft>((ref) {
  return BookingFlowController();
});
