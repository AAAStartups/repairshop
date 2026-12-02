class DeviceModel {
  final String id;
  final String brandId;
  final String? brandName;
  final String name;
  final String? series;
  final String? imageUrl;
  final int? releaseYear;
  final double? startingPrice;

  const DeviceModel({
    required this.id,
    required this.brandId,
    this.brandName,
    required this.name,
    this.series,
    this.imageUrl,
    this.releaseYear,
    this.startingPrice,
  });
}
