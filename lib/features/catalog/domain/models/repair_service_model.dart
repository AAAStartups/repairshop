import 'package:flutter/material.dart';

class RepairServiceModel {
  final String id;
  final String name;
  final String description;
  final String iconEmoji;
  final double? estimatedPrice;
  final bool isPriceOnInspection;
  final String? estimatedTime;
  final String? warrantyPeriod;
  final String? category;
  final String? badge;
  final double? mrp;
  final String? discount;
  final String? deviceName;

  const RepairServiceModel({
    required this.id,
    required this.name,
    required this.description,
    this.iconEmoji = '',
    this.estimatedPrice,
    this.isPriceOnInspection = false,
    this.estimatedTime,
    this.warrantyPeriod,
    this.category,
    this.badge,
    this.mrp,
    this.discount,
    this.deviceName,
  });

  static const Set<String> _tierEligibleCategories = {
    'SCREEN',
    'BATTERY',
    'CHARGING',
    'CAMERA',
    'BACK_GLASS',
  };

  bool get supportsQualityTier =>
      estimatedPrice != null &&
      estimatedPrice! > 0 &&
      _tierEligibleCategories.contains((category ?? '').toUpperCase());

  double? priceForTier(String partTier) {
    final base = estimatedPrice;
    if (base == null) return null;
    if (partTier.toUpperCase() == 'COMPATIBLE' && supportsQualityTier) {
      return (base * 0.78).roundToDouble();
    }
    return base;
  }

  String priceDisplayForTier(String partTier) {
    if (isPriceOnInspection) return 'Price on Inspection';
    final resolved = priceForTier(partTier);
    if (resolved != null) return '₹${resolved.toInt()}';
    return 'Price on Inspection';
  }

  String warrantyForTier(String partTier) {
    if (partTier.toUpperCase() == 'COMPATIBLE' && supportsQualityTier) {
      return '90d Grade-A';
    }
    return warrantyPeriod ?? 'See service terms';
  }

  String get priceDisplay {
    if (isPriceOnInspection) return 'Price on Inspection';
    if (estimatedPrice != null) return '₹${estimatedPrice!.toInt()}';
    return 'Price on Inspection';
  }

  String? get mrpDisplay {
    if (mrp != null) return '₹${mrp!.toInt()}';
    if (estimatedPrice != null && estimatedPrice! > 0) {
      return '₹${(estimatedPrice! * 1.8).round()}';
    }
    return null;
  }

  IconData get iconData {
    final cat = (category ?? '').toUpperCase();
    final n = name.toLowerCase();
    if (cat.contains('SCREEN') || n.contains('screen') || n.contains('display')) {
      return Icons.smartphone_rounded;
    }
    if (cat.contains('BATTERY') || n.contains('battery')) {
      return Icons.battery_charging_full_rounded;
    }
    if (cat.contains('CHARGING') || n.contains('charging') || n.contains('port')) {
      return Icons.electrical_services_rounded;
    }
    if (cat.contains('WATER') || n.contains('water') || n.contains('liquid')) {
      return Icons.water_drop_rounded;
    }
    if (cat.contains('CAMERA') || n.contains('camera') || n.contains('lens')) {
      return Icons.photo_camera_rounded;
    }
    if (cat.contains('BACK_GLASS') || n.contains('back') || n.contains('glass')) {
      return Icons.flip_to_back_rounded;
    }
    if (cat.contains('MOTHERBOARD') || n.contains('board') || n.contains('ic')) {
      return Icons.memory_rounded;
    }
    if (cat.contains('DIAGNOSTIC') || n.contains('diagnostic')) {
      return Icons.verified_user_rounded;
    }
    return Icons.build_rounded;
  }
}
