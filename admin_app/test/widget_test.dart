import 'package:dio/dio.dart';
import 'package:quickfix_admin/features/auth/admin_auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickfix_admin/core/theme/app_theme.dart';
import 'package:quickfix_admin/features/dashboard/admin_dashboard_screen.dart';
import 'package:quickfix_admin/main.dart';

void main() {
  testWidgets(
      'QuickFixAdminApp renders AdminLoginScreen on mobile and desktop Bento',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: QuickFixAdminApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fixilex', findRichText: true), findsWidgets);
    expect(find.text('Admin Sign In'), findsOneWidget);
    expect(find.text('Operations'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '+91 90000 00000');
    await tester.tap(find.text('I already have an OTP'));
    await tester.pumpAndSettle();
    expect(find.text('Verify & Enter Console'), findsOneWidget);
    expect(find.text('Send OTP to Sign In'), findsNothing);
    await tester.tap(find.text('Use different phone number'));
    await tester.pumpAndSettle();
    expect(find.text('Send OTP to Sign In'), findsOneWidget);
  });

  test('Admin sign-in accepts Indian number formats and rejects invalid input',
      () {
    for (final value in ['9000000000', '+91 90000-00000', '09123456789']) {
      expect(normalizeAdminPhone(value), isNotNull);
    }
    expect(normalizeAdminPhone('9000000000abc'), isNull);
    expect(normalizeAdminPhone('0000000000'), isNull);
  });

  test('A timeout offers code recovery and a rate limit reports the wait', () {
    final opts = RequestOptions(path: '/auth/staff/send-otp');
    expect(
        adminOtpError(DioException(
            requestOptions: opts, type: DioExceptionType.receiveTimeout)),
        contains('I already have an OTP'));
    final limited = Response(
        requestOptions: opts,
        statusCode: 429,
        headers: Headers.fromMap({
          'retry-after': ['45']
        }));
    expect(adminOtpError(DioException(requestOptions: opts, response: limited)),
        contains('45 seconds'));
  });

  testWidgets(
      'AdminDashboardScreen renders asymmetric Bento KPIs and order cards',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminOverviewProvider.overrideWith((ref) async => {
                'activeOrders': 4,
                'totalOrders': 28,
                'totalRevenue': 142500,
                'activeTechnicians': 6,
                'totalCustomers': 19,
                'totalRepairs': 420,
              }),
          adminOrdersProvider((status: 'ALL', query: ''))
              .overrideWith((ref) async => [
                    {
                      'id': 'o1',
                      'bookingNumber': 'QF-2026-88',
                      'device': 'Samsung Galaxy S24 Ultra',
                      'status': 'CONFIRMED',
                      'paymentStatus': 'PENDING',
                      'currentStageIndex': 2,
                      'customerName': 'Meera S.',
                      'customerPhone': '9888888888',
                      'address': 'Koramangala',
                      'timeSlot': '12:00 PM',
                      'totalAmount': 6999,
                      'services': ['Battery Replacement'],
                    },
                  ]),
          adminBrandsProvider.overrideWith((ref) async => [
                {
                  'id': 'apple',
                  'name': 'Apple',
                  'modelCount': 30,
                  'popularity': 100,
                  'isActive': true,
                },
              ]),
          adminTechniciansProvider.overrideWith((ref) async => [
                {
                  'id': 't1',
                  'fullName': 'Arjun K.',
                  'phoneNumber': '9535847861',
                  'rating': 4.9,
                  'vehicleType': 'Fixilex EV-01',
                  'assignedCount': 3,
                  'isActive': true,
                },
              ]),
          adminCustomersProvider.overrideWith((ref) async => [
                {
                  'id': 'c1',
                  'fullName': 'Meera S.',
                  'phoneNumber': '9888888888',
                  'role': 'CUSTOMER',
                  'bookingCount': 2,
                },
              ]),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const AdminDashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Live operations'), findsOneWidget);
    expect(find.text('Paid revenue'), findsOneWidget);
    expect(find.text('Revenue, parts & earnings'), findsOneWidget);
    expect(find.text('Total orders'), findsOneWidget);
    expect(find.text('Samsung Galaxy S24 Ultra'), findsOneWidget);

    await tester.tap(find.text('Pricing'));
    await tester.pump();
    expect(find.text('Catalog & Pricing Control'), findsOneWidget);

    await tester.tap(find.text('Techs'));
    await tester.pump();
    expect(find.text('Technicians & Staff Access'), findsOneWidget);

    await tester.tap(find.text('Users'));
    await tester.pump();
    expect(find.text('Registered Users & Roles'), findsOneWidget);
  });
}
