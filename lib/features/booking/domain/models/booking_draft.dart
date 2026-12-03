class BookingDraft {
  final String? preselectedCategory;
  final String? brandId;
  final String? brandName;
  final String? modelId;
  final String? modelName;
  final String partTier; // 'OEM' | 'COMPATIBLE'
  final List<String> selectedServiceIds;
  final List<String> selectedServiceNames;
  final Map<String, double> selectedServicePrices;
  final double estimatedCost;
  final String? problemDescription;
  final List<String> issuePhotoPaths;
  final String? flatNo;
  final String? streetAddress;
  final String? landmark;
  final String? city;
  final String? pincode;
  final String? contactPhone;
  final String? addressType;
  final DateTime? pickupDate;
  final String? pickupTimeSlot;

  const BookingDraft({
    this.preselectedCategory,
    this.brandId,
    this.brandName,
    this.modelId,
    this.modelName,
    this.partTier = 'OEM',
    this.selectedServiceIds = const [],
    this.selectedServiceNames = const [],
    this.selectedServicePrices = const {},
    this.estimatedCost = 0.0,
    this.problemDescription,
    this.issuePhotoPaths = const [],
    this.flatNo,
    this.streetAddress,
    this.landmark,
    this.city,
    this.pincode,
    this.contactPhone,
    this.addressType = 'Home',
    this.pickupDate,
    this.pickupTimeSlot,
  });

  BookingDraft copyWith({
    String? preselectedCategory,
    bool clearPreselectedCategory = false,
    String? brandId,
    String? brandName,
    String? modelId,
    String? modelName,
    String? partTier,
    List<String>? selectedServiceIds,
    List<String>? selectedServiceNames,
    Map<String, double>? selectedServicePrices,
    double? estimatedCost,
    String? problemDescription,
    List<String>? issuePhotoPaths,
    String? flatNo,
    String? streetAddress,
    String? landmark,
    String? city,
    String? pincode,
    String? contactPhone,
    String? addressType,
    DateTime? pickupDate,
    String? pickupTimeSlot,
  }) {
    return BookingDraft(
      preselectedCategory: clearPreselectedCategory
          ? null
          : (preselectedCategory ?? this.preselectedCategory),
      brandId: brandId ?? this.brandId,
      brandName: brandName ?? this.brandName,
      modelId: modelId ?? this.modelId,
      modelName: modelName ?? this.modelName,
      partTier: partTier ?? this.partTier,
      selectedServiceIds: selectedServiceIds ?? this.selectedServiceIds,
      selectedServiceNames: selectedServiceNames ?? this.selectedServiceNames,
      selectedServicePrices: selectedServicePrices ?? this.selectedServicePrices,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      problemDescription: problemDescription ?? this.problemDescription,
      issuePhotoPaths: issuePhotoPaths ?? this.issuePhotoPaths,
      flatNo: flatNo ?? this.flatNo,
      streetAddress: streetAddress ?? this.streetAddress,
      landmark: landmark ?? this.landmark,
      city: city ?? this.city,
      pincode: pincode ?? this.pincode,
      contactPhone: contactPhone ?? this.contactPhone,
      addressType: addressType ?? this.addressType,
      pickupDate: pickupDate ?? this.pickupDate,
      pickupTimeSlot: pickupTimeSlot ?? this.pickupTimeSlot,
    );
  }

  String get fullAddress {
    final parts = [flatNo, streetAddress, landmark, city, pincode]
        .where((e) => e != null && e.isNotEmpty)
        .toList();
    return parts.join(', ');
  }

  bool get isComplete =>
      brandId != null &&
      modelId != null &&
      selectedServiceIds.isNotEmpty &&
      streetAddress != null &&
      streetAddress!.isNotEmpty &&
      contactPhone != null &&
      contactPhone!.isNotEmpty &&
      pickupDate != null &&
      pickupTimeSlot != null;
}
