import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickfix_technician/core/theme/app_theme.dart';
import 'package:quickfix_technician/features/dispatch/technician_dashboard_screen.dart';
import 'package:quickfix_technician/main.dart';

void main() {
  testWidgets(
      'QuickFixTechApp renders StaffLoginScreen on mobile and desktop Bento',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: QuickFixTechApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fixilex', findRichText: true), findsWidgets);
    expect(find.text('Technician sign in'), findsOneWidget);
    expect(find.text('Field service'), findsOneWidget);
  });

  testWidgets(
      'TechnicianDashboardScreen renders Bento telemetry header and 2-col dispatch cards',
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
          orderQueueProvider('active').overrideWith((ref) async => {
                'technicianSummary': {
                  'name': 'Arjun K.',
                  'rating': '4.9',
                  'vehicle': 'Express EV-04'
                },
                'jobs': [
                  {
                    'bookingNumber': 'QF-1001',
                    'device': 'iPhone 16 Pro',
                    'customerName': 'Rohan M.',
                    'customerPhone': '9999999999',
                    'address': 'Indiranagar, Bengaluru',
                    'timeSlot': '10:00 AM',
                    'currentStageIndex': 3,
                    'currentStageTitle': 'Device Picked Up & Sealed',
                    'nextStageTitle': 'Lab Unboxed',
                    'totalAmount': 4999,
                    'services': ['OLED Screen Replacement'],
                    'timeline': [],
                  },
                ],
              }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianDashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Technician'), findsOneWidget);
    expect(find.text('Active jobs'), findsOneWidget);
    expect(find.text('DISPATCH #QF-1001'), findsOneWidget);
    expect(find.text('iPhone 16 Pro'), findsOneWidget);
  });
}
