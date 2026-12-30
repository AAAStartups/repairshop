import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../domain/models/brand_model.dart';
import '../domain/models/device_model.dart';
import '../domain/models/repair_service_model.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CatalogRepository(apiClient);
});

final brandsListProvider = FutureProvider<List<BrandModel>>((ref) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.fetchBrands(throwOnError: true);
});

final deviceModelsListProvider =
    FutureProvider.family<List<DeviceModel>, String>((ref, brandId) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.fetchModels(brandId, throwOnError: true);
});

final repairServicesListProvider =
    FutureProvider.family<List<RepairServiceModel>, String>(
        (ref, modelId) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.fetchRepairs(modelId, throwOnError: true);
});

final popularRepairsProvider =
    FutureProvider<List<RepairServiceModel>>((ref) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.fetchPopularRepairs(throwOnError: true);
});

final flagshipModelsProvider = FutureProvider<List<DeviceModel>>((ref) async {
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.fetchFlagships();
});

final modelSearchProvider =
    FutureProvider.family<List<DeviceModel>, String>((ref, query) async {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return [];
  final repo = ref.watch(catalogRepositoryProvider);
  return repo.searchModels(trimmed);
});

class _CatalogCacheEntry<T> {
  final T value;
  final DateTime fetchedAt;

  _CatalogCacheEntry(this.value, this.fetchedAt);

  bool isFresh(Duration ttl) => DateTime.now().difference(fetchedAt) < ttl;
}

class CatalogRepository {
  final ApiClient _client;
  static const Duration _cacheTtl = Duration(minutes: 10);

  _CatalogCacheEntry<List<BrandModel>>? _brandsCache;
  _CatalogCacheEntry<List<RepairServiceModel>>? _popularCache;
  _CatalogCacheEntry<List<DeviceModel>>? _flagshipsCache;
  final Map<String, _CatalogCacheEntry<List<DeviceModel>>> _modelsCache = {};
  final Map<String, _CatalogCacheEntry<List<DeviceModel>>> _searchCache = {};
  final Map<String, _CatalogCacheEntry<List<RepairServiceModel>>>
      _repairsCache = {};

  CatalogRepository(this._client, {Dio? publicCatalog})
      : _public = publicCatalog ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              headers: {'Accept': 'application/json'},
            ));

  // A separate client keeps credentials off public requests and avoids the
  // authenticated client's retry loop. Never replay writes on another host.
  final Dio _public;
  static const _backup = 'https://backend-five-eta-72.vercel.app/api';

  Future<Response<dynamic>> _read(String path,
      {Map<String, dynamic>? queryParameters}) async {
    if (_client.baseUrl != ApiEndpoints.productionBaseUrl) {
      return _client.get(path, queryParameters: queryParameters);
    }
    Future<Response<dynamic>> read(String base) async {
      final result =
          await _public.get('$base$path', queryParameters: queryParameters);
      if (result.data is! Map) {
        throw DioException.badResponse(
            statusCode: 502,
            requestOptions: result.requestOptions,
            response: result);
      }
      return result;
    }

    try {
      return await read(_client.baseUrl);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (error.type == DioExceptionType.cancel ||
          error.type == DioExceptionType.badCertificate ||
          (status != null && status < 500 && status != 200)) rethrow;
      return read(_backup);
    }
  }

  Future<List<BrandModel>> fetchBrands({bool throwOnError = false}) async {
    if (_brandsCache != null && _brandsCache!.isFresh(_cacheTtl)) {
      return _brandsCache!.value;
    }
    try {
      final res = await _read(ApiEndpoints.brands);
      if (res.statusCode == 200 && res.data['success'] == true) {
        final List<dynamic> list = res.data['brands'] ?? [];
        final brands = list.map((b) {
          final slug = (b['slug'] ?? '').toString().toLowerCase();
          final name = b['name'] ?? '';
          String? subtitle;
          switch (slug) {
            case 'xiaomi':
              subtitle = 'Xiaomi Flagships & Civi';
              break;
            case 'redmi':
              subtitle = 'Note, Number & A Series';
              break;
            case 'poco':
              subtitle = 'F, X, M & C Series';
              break;
            case 'iqoo':
              subtitle = 'Flagship, Neo & Z';
              break;
            case 'nothing':
              subtitle = 'Nothing & CMF';
              break;
            case 'nokia':
              subtitle = 'Nokia & HMD Smartphones';
              break;
          }
          return BrandModel(
            id: slug.isNotEmpty ? slug : b['id'].toString(),
            name: name,
            subtitle: subtitle,
            logoAsset: 'assets/brands/$slug.png',
            logoUrl: b['logoUrl']?.toString(),
            isPopular: (b['popularity'] ?? 0) >= 80,
          );
        }).toList();
        _brandsCache = _CatalogCacheEntry(brands, DateTime.now());
        return brands;
      }
      if (throwOnError) {
        throw Exception(
            res.data?['message'] ?? 'Unable to load supported brands.');
      }
    } catch (e) {
      if (throwOnError) rethrow;
    }
    return [];
  }

  Future<List<DeviceModel>> fetchModels(String brandId,
      {String? series, bool throwOnError = false}) async {
    final cacheKey = '$brandId:${series ?? 'All'}';
    final cached = _modelsCache[cacheKey];
    if (cached != null && cached.isFresh(_cacheTtl)) {
      return cached.value;
    }
    try {
      final res = await _read(
        ApiEndpoints.brandModels(brandId),
        queryParameters:
            series != null && series != 'All' ? {'series': series} : null,
      );
      if (res.statusCode == 200 && res.data['success'] == true) {
        final List<dynamic> list = res.data['models'] ?? [];
        final models = list.map((m) {
          return DeviceModel(
            id: m['id'].toString(),
            brandId: brandId,
            name: m['name'] ?? '',
            series: m['series'],
            imageUrl: m['imageUrl'],
            releaseYear: m['releaseYear'],
          );
        }).toList();
        _modelsCache[cacheKey] = _CatalogCacheEntry(models, DateTime.now());
        return models;
      }
      if (throwOnError) {
        throw Exception(
            res.data?['message'] ?? 'Unable to load device models.');
      }
    } catch (e) {
      if (throwOnError) rethrow;
    }
    return [];
  }

  String _formatWarrantyPeriod(dynamic rawDays) {
    if (rawDays is! num) return 'See service terms';
    final days = rawDays.toInt();
    if (days <= 0) return 'No part warranty';
    return '$days days';
  }

  Future<List<RepairServiceModel>> fetchRepairs(String modelId,
      {bool throwOnError = false}) async {
    final cached = _repairsCache[modelId];
    if (cached != null && cached.isFresh(_cacheTtl)) {
      return cached.value;
    }
    try {
      final res = await _read(ApiEndpoints.modelRepairs(modelId));
      if (res.statusCode == 200 && res.data['success'] == true) {
        final List<dynamic> list = res.data['repairs'] ?? [];
        final repairs = list.map((r) {
          final mins = (r['turnaroundMinutes'] as num?)?.toInt() ?? 120;
          final timeStr =
              mins < 60 ? '$mins mins' : '${(mins / 60).round()} hrs';
          return RepairServiceModel(
            id: r['id'].toString(),
            name: r['title'] ?? '',
            description: r['description'] ?? '',
            category: r['category'],
            badge: r['badge'],
            estimatedPrice: (r['price'] as num?)?.toDouble(),
            estimatedTime: timeStr,
            warrantyPeriod: _formatWarrantyPeriod(r['warrantyDays']),
          );
        }).toList();
        _repairsCache[modelId] = _CatalogCacheEntry(repairs, DateTime.now());
        return repairs;
      }
      if (throwOnError) {
        throw Exception(
            res.data?['message'] ?? 'Unable to load repair services.');
      }
    } catch (e) {
      if (throwOnError) rethrow;
    }
    return [];
  }

  Future<List<RepairServiceModel>> fetchPopularRepairs(
      {bool throwOnError = false}) async {
    if (_popularCache != null && _popularCache!.isFresh(_cacheTtl)) {
      return _popularCache!.value;
    }
    try {
      final res = await _read(ApiEndpoints.popularRepairs);
      if (res.statusCode == 200 && res.data['success'] == true) {
        final List<dynamic> list = res.data['repairs'] ?? [];
        final popular = list.map((r) {
          final mins = (r['turnaroundMinutes'] as num?)?.toInt() ?? 120;
          final timeStr =
              mins < 60 ? '$mins mins' : '${(mins / 60).round()} hrs';
          return RepairServiceModel(
            id: r['id'].toString(),
            name: r['title'] ?? '',
            description: r['description'] ?? '',
            estimatedPrice: (r['price'] as num?)?.toDouble(),
            estimatedTime: timeStr,
            warrantyPeriod: _formatWarrantyPeriod(r['warrantyDays']),
            category: r['category'],
            badge: r['badge'],
            mrp: (r['mrp'] as num?)?.toDouble(),
            discount: r['discount'],
            deviceName: r['device'],
          );
        }).toList();
        _popularCache = _CatalogCacheEntry(popular, DateTime.now());
        return popular;
      }
      if (throwOnError) {
        throw Exception(
            res.data?['message'] ?? 'Unable to load popular services.');
      }
    } catch (e) {
      if (throwOnError) rethrow;
    }
    return [];
  }

  List<DeviceModel> _mapDeviceList(List<dynamic> list) {
    return list.map((m) {
      return DeviceModel(
        id: m['id'].toString(),
        brandId: (m['brandId'] ?? '').toString(),
        brandName: m['brandName']?.toString(),
        name: m['name'] ?? '',
        series: m['series'],
        imageUrl: m['imageUrl'],
        releaseYear: m['releaseYear'],
        startingPrice: (m['startingPrice'] as num?)?.toDouble(),
      );
    }).toList();
  }

  Future<List<DeviceModel>> fetchFlagships() async {
    if (_flagshipsCache != null && _flagshipsCache!.isFresh(_cacheTtl)) {
      return _flagshipsCache!.value;
    }
    try {
      final res = await _read(ApiEndpoints.flagshipModels);
      if (res.statusCode == 200 && res.data['success'] == true) {
        final models = _mapDeviceList(res.data['models'] ?? []);
        _flagshipsCache = _CatalogCacheEntry(models, DateTime.now());
        return models;
      }
    } catch (_) {}
    return [];
  }

  Future<List<DeviceModel>> searchModels(String query, {int limit = 20}) async {
    final key = query.trim().toLowerCase();
    if (key.isEmpty) return [];
    final cached = _searchCache[key];
    if (cached != null && cached.isFresh(const Duration(minutes: 3))) {
      return cached.value;
    }
    try {
      final res = await _read(
        ApiEndpoints.searchModels,
        queryParameters: {'q': query.trim(), 'limit': limit},
      );
      if (res.statusCode == 200 && res.data['success'] == true) {
        final models = _mapDeviceList(res.data['models'] ?? []);
        _searchCache[key] = _CatalogCacheEntry(models, DateTime.now());
        return models;
      }
    } catch (_) {}
    return [];
  }
}
