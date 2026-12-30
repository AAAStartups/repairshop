import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickfix_admin/core/theme/app_theme.dart';
import 'package:quickfix_admin/features/dashboard/admin_dashboard_screen.dart';
import 'package:quickfix_admin/main.dart';

void main() {
  testWidgets('QuickFixAdminApp renders AdminLoginScreen on mobile and desktop Bento', (WidgetTester tester) async {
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
    expect(find.text('Live Operations Command.'), findsOneWidget);
  });

  testWidgets('AdminDashboardScreen renders asymmetric Bento KPIs and order cards', (WidgetTester tester) async {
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
          adminOrdersProvider((status: 'ALL', query: '')).overrideWith((ref) async => [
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

    expect(find.text('LIVE OPERATIONS'), findsOneWidget);
    expect(find.text('PAID REVENUE'), findsOneWidget);
    expect(find.text('Revenue, parts & earnings'), findsOneWidget);
    expect(find.text('TOTAL ORDERS'), findsOneWidget);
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
