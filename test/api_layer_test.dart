import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickfix/core/network/api_client.dart';
import 'package:quickfix/core/network/api_endpoints.dart';
import 'package:quickfix/core/services/location_service.dart';
import 'package:quickfix/features/catalog/data/catalog_repository.dart';
import 'package:quickfix/features/catalog/domain/models/repair_service_model.dart';
import 'package:quickfix/features/booking/data/booking_repository.dart';
import 'package:quickfix/features/booking/domain/models/booking_draft.dart';
import 'package:quickfix/features/tracking/data/tracking_repository.dart';

void main() {
  for (final status in [503, 429, 0]) {
    test('public catalog recovery for status $status', () async {
      final calls = <String>[];
      final dio = Dio();
      dio.interceptors.add(InterceptorsWrapper(onRequest: (req, handler) {
        calls.add(req.uri.host);
        expect(req.headers.containsKey('Authorization'), isFalse);
        expect(req.uri.path, '/api/catalog/brands');
        if (calls.length == 1) {
          handler.reject(DioException(
              requestOptions: req,
              type: status == 0
                  ? DioExceptionType.connectionTimeout
                  : DioExceptionType.badResponse,
              response: status == 0
                  ? null
                  : Response(requestOptions: req, statusCode: status)));
        } else {
          handler.resolve(Response(requestOptions: req, statusCode: 200, data: {
            'success': true,
            'brands': [
              {'id': 'apple', 'slug': 'apple', 'name': 'Apple'}
            ]
          }));
        }
      }));
      final brands = await CatalogRepository(ApiClient(), publicCatalog: dio)
          .fetchBrands();
      expect(calls, [
        'kaptonlab-api.akashhga.workers.dev',
        if (status != 429) 'backend-five-eta-72.vercel.app'
      ]);
      expect(brands.length, status == 429 ? 0 : 1);
    });
  }
  group('QuickFix API Layer & Repository Tests', () {
    test(
        'ApiClient uses unified production endpoint across Web, iOS, and Android by default',
        () {
      final client = ApiClient();
      expect(ApiEndpoints.defaultBaseUrl,
          equals('https://kaptonlab-api.akashhga.workers.dev/api'));
      expect(client.baseUrl,
          equals('https://kaptonlab-api.akashhga.workers.dev/api'));
    });

    test(
        'RepairServiceModel computes OEM vs Grade-A Compatible tier pricing and warranty accurately',
        () {
      const screen = RepairServiceModel(
        id: 'r1',
        name: 'Display Replacement',
        description: 'Calibrated assembly',
        category: 'SCREEN',
        estimatedPrice: 5000,
      );
      expect(screen.supportsQualityTier, isTrue);
      expect(screen.priceForTier('OEM'), equals(5000));
      expect(screen.priceForTier('COMPATIBLE'), equals(3900));
      expect(screen.warrantyForTier('COMPATIBLE'), equals('90d Grade-A'));
    });

    test('CatalogRepository handles offline error and returns empty list',
        () async {
      final client =
          ApiClient(customBaseUrl: 'http://localhost:59999/api'); // unreachable
      final repo = CatalogRepository(client);

      final brands = await repo.fetchBrands();
      expect(brands, isEmpty);
    });

    test('BookingRepository handles offline network error safely', () async {
      final client =
          ApiClient(customBaseUrl: 'http://localhost:59999/api'); // unreachable
      final repo = BookingRepository(client);

      const draft = BookingDraft(
        brandId: 'apple',
        brandName: 'Apple',
        modelId: 'iphone15pro',
        modelName: 'iPhone 15 Pro',
        selectedServiceIds: ['screen_replacement'],
        estimatedCost: 3899.0,
        flatNo: '#402',
        streetAddress: 'Green Glen Layout',
        city: 'Bengaluru',
        pincode: '560103',
        pickupTimeSlot: '10:00 AM - 12:00 PM',
      );

      final result = await repo.submitBooking(draft);
      expect(result.isSuccess, isFalse);
    });

    test(
        'QuickFixLocationResult constructs address text and short label correctly',
        () async {
      const loc = QuickFixLocationResult(
        isSuccess: true,
        street: 'Bandra West',
        subLocality: 'Bandra West',
        city: 'Mumbai',
        postalCode: '400050',
      );
      expect(loc.fullAddressText,
          equals('Bandra West, Bandra West, Mumbai, 400050'));
      expect(loc.shortDisplayLabel, equals('Bandra West, Mumbai'));
      expect(loc.isServiceable, isTrue);

      final notifier = UserLocationNotifier();
      await notifier.setManualLocation('Kurla West, Mumbai 400070');
      expect(notifier.state.hasLocation, isTrue);
      expect(notifier.state.city, equals('Mumbai'));
      expect(notifier.state.postalCode, equals('400070'));
    });

    test('TrackingRepository handles offline track calls gracefully', () async {
      final client =
          ApiClient(customBaseUrl: 'http://localhost:59999/api'); // unreachable
      final repo = TrackingRepository(client);

      final tracking = await repo.fetchOrderTracking('QF-89421');
      expect(tracking, isNull);

      final advanced = await repo.advanceStage('QF-89421');
      expect(advanced, isFalse);
    });
  });
}
