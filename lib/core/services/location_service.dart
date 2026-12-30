import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QuickFixLocationResult {
  final bool isSuccess;
  final String? flatOrPremises;
  final String? street;
  final String? subLocality;
  final String? city;
  final String? state;
  final String? postalCode;
  final double? latitude;
  final double? longitude;
  final String? errorMessage;
  final bool isServiceable;
  final String? hubName;

  const QuickFixLocationResult({
    required this.isSuccess,
    this.flatOrPremises,
    this.street,
    this.subLocality,
    this.city,
    this.state,
    this.postalCode,
    this.latitude,
    this.longitude,
    this.errorMessage,
    this.isServiceable = true,
    this.hubName,
  });

  String get streetAndArea {
    final seen = <String>{};
    return [street ?? '', subLocality ?? '']
        .expand((part) => part.split(','))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty && seen.add(part.toLowerCase()))
        .join(', ');
  }

  String get fullAddressText {
    final parts = [
      if (streetAndArea.isNotEmpty) streetAndArea,
      if (city != null && city!.isNotEmpty) city,
      if (postalCode != null && postalCode!.isNotEmpty) postalCode,
    ];
    return parts.join(', ');
  }

  /// Short display label for headers (e.g. "Kurla West, Mumbai" or "Mumbai")
  String get shortDisplayLabel {
    final area = subLocality?.trim() ?? '';
    final c = city?.trim() ?? '';
    if (area.isNotEmpty && c.isNotEmpty && area.toLowerCase() != c.toLowerCase()) {
      return '$area, $c';
    }
    if (c.isNotEmpty) return c;
    if (area.isNotEmpty) return area;
    if (street != null && street!.trim().isNotEmpty) return street!.trim();
    return 'Current Location';
  }
}

class UserLocationState {
  final bool isLoading;
  final bool hasLocation;
  final String displayLabel;
  final String? area;
  final String? city;
  final String? postalCode;
  final String? street;
  final String? errorMessage;

  const UserLocationState({
    this.isLoading = false,
    this.hasLocation = false,
    this.displayLabel = 'Current Location',
    this.area,
    this.city,
    this.postalCode,
    this.street,
    this.errorMessage,
  });

  UserLocationState copyWith({
    bool? isLoading,
    bool? hasLocation,
    String? displayLabel,
    String? area,
    String? city,
    String? postalCode,
    String? street,
    String? errorMessage,
    bool clearError = false,
  }) {
    return UserLocationState(
      isLoading: isLoading ?? this.isLoading,
      hasLocation: hasLocation ?? this.hasLocation,
      displayLabel: displayLabel ?? this.displayLabel,
      area: area ?? this.area,
      city: city ?? this.city,
      postalCode: postalCode ?? this.postalCode,
      street: street ?? this.street,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final userLocationProvider =
    StateNotifierProvider<UserLocationNotifier, UserLocationState>((ref) {
  return UserLocationNotifier();
});

class UserLocationNotifier extends StateNotifier<UserLocationState> {
  static const _keyLabel = 'qf_loc_label';
  static const _keyArea = 'qf_loc_area';
  static const _keyCity = 'qf_loc_city';
  static const _keyPostal = 'qf_loc_postal';
  static const _keyStreet = 'qf_loc_street';

  bool _initialized = false;

  UserLocationNotifier() : super(const UserLocationState());

  Future<void> initIfNeeded() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLabel = prefs.getString(_keyLabel);
      if (savedLabel != null && savedLabel.trim().isNotEmpty) {
        state = UserLocationState(
          hasLocation: true,
          displayLabel: savedLabel.trim(),
          area: prefs.getString(_keyArea),
          city: prefs.getString(_keyCity),
          postalCode: prefs.getString(_keyPostal),
          street: prefs.getString(_keyStreet),
        );
        return;
      }

      // Silently acquire current location only if permission is already granted
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
        await detectCurrentLocation();
      }
    } catch (_) {
      // Safe fallback: leave unset until user taps location pill
    }
  }

  Future<bool> detectCurrentLocation() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final res = await QuickFixLocationService.getCurrentAddress();
    if (!res.isSuccess) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: res.errorMessage ?? 'Unable to detect your current location.',
      );
      return false;
    }

    final label = res.shortDisplayLabel;
    state = UserLocationState(
      isLoading: false,
      hasLocation: true,
      displayLabel: label,
      area: res.subLocality,
      city: res.city,
      postalCode: res.postalCode,
      street: res.street,
    );
    await _persist(state);
    return true;
  }

  Future<void> setManualLocation(String rawInput) async {
    final cleaned = rawInput.trim();
    if (cleaned.isEmpty) return;

    final pinMatch = RegExp(r'\b(\d{6})\b').firstMatch(cleaned);
    final extractedPin = pinMatch?.group(1);

    final parts = cleaned
        .replaceAll(RegExp(r'\b\d{6}\b'), '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final city = parts.isNotEmpty ? parts.last : cleaned;
    final area = parts.length > 1 ? parts.first : null;

    state = UserLocationState(
      isLoading: false,
      hasLocation: true,
      displayLabel: cleaned,
      area: area,
      city: city,
      postalCode: extractedPin,
      street: area,
    );
    await _persist(state);
  }

  Future<void> clearLocation() async {
    state = const UserLocationState();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyLabel);
      await prefs.remove(_keyArea);
      await prefs.remove(_keyCity);
      await prefs.remove(_keyPostal);
      await prefs.remove(_keyStreet);
    } catch (_) {}
  }

  Future<void> _persist(UserLocationState loc) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLabel, loc.displayLabel);
      if (loc.area != null) await prefs.setString(_keyArea, loc.area!);
      if (loc.city != null) await prefs.setString(_keyCity, loc.city!);
      if (loc.postalCode != null) await prefs.setString(_keyPostal, loc.postalCode!);
      if (loc.street != null) await prefs.setString(_keyStreet, loc.street!);
    } catch (_) {}
  }
}

class QuickFixLocationService {
  static final Dio _geoDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
    ),
  );

  /// Request real GPS location and reverse-geocode on both Mobile & Web
  static Future<QuickFixLocationResult> getCurrentAddress() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const QuickFixLocationResult(
          isSuccess: false,
          errorMessage: 'Location services are turned off. Please enable GPS or enter your area manually.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const QuickFixLocationResult(
            isSuccess: false,
            errorMessage: 'Location permission denied. Allow access or enter your area below.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const QuickFixLocationResult(
          isSuccess: false,
          errorMessage: 'Location permission blocked in browser/app settings. Enter your city manually below.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );

      // Native mobile reverse geocoding
      if (!kIsWeb) {
        try {
          final placemarks = await placemarkFromCoordinates(
            position.latitude,
            position.longitude,
          );
          if (placemarks.isNotEmpty) {
            final place = placemarks.first;
            final street = [place.street, place.subLocality]
                .where((s) => s != null && s.isNotEmpty)
                .join(', ');
            final city = place.locality ?? place.subAdministrativeArea ?? place.administrativeArea;
            final subLocality = place.subLocality;
            final state = place.administrativeArea;
            final postalCode = place.postalCode;

            if ((city != null && city.isNotEmpty) || (subLocality != null && subLocality.isNotEmpty)) {
              return QuickFixLocationResult(
                isSuccess: true,
                flatOrPremises: place.name,
                street: street.isNotEmpty ? street : subLocality ?? city,
                subLocality: subLocality,
                city: city ?? subLocality,
                state: state,
                postalCode: postalCode,
                latitude: position.latitude,
                longitude: position.longitude,
                isServiceable: true,
                hubName: city != null ? '$city Doorstep Service' : 'Doorstep Service',
              );
            }
          }
        } catch (_) {
          // Fall through to CORS-enabled web reverse geocoder
        }
      }

      // Cross-platform Web & fallback reverse geocoding via BigDataCloud
      final webResult = await _reverseGeocodeViaBigDataCloud(
        position.latitude,
        position.longitude,
      );
      if (webResult != null) return webResult;

      // Exact coordinate fallback if reverse geocode unreachable
      return QuickFixLocationResult(
        isSuccess: true,
        street: '${position.latitude.toStringAsFixed(2)}, ${position.longitude.toStringAsFixed(2)}',
        city: 'Current GPS Location',
        latitude: position.latitude,
        longitude: position.longitude,
        isServiceable: true,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[Fixilex Location] unavailable');
      return const QuickFixLocationResult(
        isSuccess: false,
        errorMessage: 'Could not detect GPS location automatically. Please type your area or pincode below.',
      );
    }
  }

  static Future<QuickFixLocationResult?> _reverseGeocodeViaBigDataCloud(
    double lat,
    double lng,
  ) async {
    try {
      final res = await _geoDio.get(
        'https://api.bigdatacloud.net/data/reverse-geocode-client',
        queryParameters: {
          // Rounded to ~1km precision: never send precise GPS to third parties.
          'latitude': double.parse(lat.toStringAsFixed(2)),
          'longitude': double.parse(lng.toStringAsFixed(2)),
          'localityLanguage': 'en',
        },
      );
      if (res.statusCode == 200 && res.data is Map) {
        final data = Map<String, dynamic>.from(res.data as Map);
        final rawLocality = (data['locality'] ?? '').toString().trim();
        final rawCity = (data['city'] ?? '').toString().trim();
        final state = (data['principalSubdivision'] ?? '').toString().trim();
        final postcode = (data['postcode'] ?? '').toString().trim();

        // Pick finest administrative neighbourhood if locality equals city
        String subLocality = rawLocality;
        final localityInfo = data['localityInfo'];
        if ((subLocality.isEmpty || subLocality == rawCity) && localityInfo is Map) {
          final admin = localityInfo['administrative'];
          if (admin is List) {
            for (final item in admin.reversed) {
              if (item is Map) {
                final order = (item['order'] as num?)?.toInt() ?? 0;
                final name = (item['name'] ?? '').toString().trim();
                if (order >= 6 && name.isNotEmpty && name != rawCity) {
                  subLocality = name;
                  break;
                }
              }
            }
          }
        }

        final resolvedCity = rawCity.isNotEmpty ? rawCity : (rawLocality.isNotEmpty ? rawLocality : state);
        if (resolvedCity.isNotEmpty) {
          return QuickFixLocationResult(
            isSuccess: true,
            street: subLocality.isNotEmpty && subLocality != resolvedCity
                ? subLocality
                : resolvedCity,
            subLocality: subLocality.isNotEmpty ? subLocality : resolvedCity,
            city: resolvedCity,
            state: state.isNotEmpty ? state : null,
            postalCode: postcode.isNotEmpty ? postcode : null,
            latitude: lat,
            longitude: lng,
            isServiceable: true,
            hubName: '$resolvedCity Doorstep Service',
          );
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[Fixilex Location] reverse geocode unavailable');
    }
    return null;
  }
}
