import 'package:quickfix/core/services/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickfix/core/theme/app_theme.dart';
import 'package:quickfix/core/widgets/qf_animated_pulse.dart';
import 'package:quickfix/core/widgets/qf_bento_tile.dart';
import 'package:quickfix/core/widgets/qf_app_bar.dart';
import 'package:quickfix/core/widgets/qf_badge.dart';
import 'package:quickfix/core/widgets/qf_button.dart';
import 'package:quickfix/core/widgets/qf_error_view.dart';
import 'package:quickfix/core/widgets/qf_pressable.dart';
import 'package:quickfix/core/widgets/qf_text_field.dart';
import 'package:quickfix/features/auth/presentation/screens/login_screen.dart';
import 'package:quickfix/features/booking/presentation/screens/booking_summary_screen.dart';
import 'package:quickfix/features/booking/presentation/screens/pickup_address_screen.dart';
import 'package:quickfix/features/booking/presentation/screens/problem_description_screen.dart';
import 'package:quickfix/features/catalog/data/catalog_repository.dart';
import 'package:quickfix/features/catalog/domain/models/brand_model.dart';
import 'package:quickfix/features/catalog/domain/models/device_model.dart';
import 'package:quickfix/features/catalog/domain/models/repair_service_model.dart';
import 'package:quickfix/features/catalog/presentation/screens/brand_selection_screen.dart';
import 'package:quickfix/features/catalog/presentation/screens/model_selection_screen.dart';
import 'package:quickfix/features/catalog/presentation/screens/repair_selection_screen.dart';
import 'package:quickfix/features/home/presentation/screens/home_screen.dart';
import 'package:quickfix/features/orders/presentation/screens/orders_screen.dart';
import 'package:quickfix/features/orders/presentation/screens/warranty_certificate_screen.dart';
import 'package:quickfix/features/splash/presentation/screens/splash_screen.dart';
import 'package:quickfix/features/support/presentation/screens/support_screen.dart';
import 'package:quickfix/features/tracking/data/tracking_repository.dart';
import 'package:quickfix/features/tracking/presentation/screens/repair_tracking_screen.dart';

void main() {
  group('QFButton Tests', () {
    testWidgets(
        'renders primary button with label and responds to tap and Enter key',
        (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      int count = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: QFButton(
                label: 'Book Repair',
                onPressed: () => count++,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Book Repair'), findsOneWidget);
      await tester.tap(find.text('Book Repair'));
      await tester.pump();
      expect(count, 1);

      // Keyboard focus & Enter activation
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(count, 2);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      handle.dispose();
    });

    testWidgets('renders shimmer variant and glass variant without error',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                QFButton.shimmer(
                  label: 'Proceed to Checkout',
                  onPressed: () {},
                ),
                QFButton.glass(
                  label: 'Frosted Glass Action',
                  onPressed: () {},
                ),
                QFButton.pulse(
                  label: 'Emergency Express',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Proceed to Checkout'), findsOneWidget);
      expect(find.text('Frosted Glass Action'), findsOneWidget);
      expect(find.text('Emergency Express'), findsOneWidget);
    });
  });

  group('QFAnimatedPulse Tests', () {
    testWidgets('renders pulse indicator and pulse badge', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                QFAnimatedPulse.live(),
                const QFAnimatedPulseBadge(label: 'LIVE TRACKING'),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(QFAnimatedPulse), findsNWidgets(2));
      expect(find.text('LIVE TRACKING'), findsOneWidget);
    });
  });

  group('Accessibility & Theme Parity Tests', () {
    testWidgets(
        'Shared widgets meet WCAG guidelines in both Light and Dark mode',
        (tester) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              appBar: QFAppBar(title: 'Test Screen', onBack: () {}),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QFPressable(
                      semanticLabel: 'Selectable action',
                      excludeChildSemantics: true,
                      onTap: () {},
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text('Interactive Item'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Wrap(
                      spacing: 8,
                      children: [
                        QFBadge(
                            label: 'Success', variant: QFBadgeVariant.success),
                        QFBadge(
                            label: 'Warning', variant: QFBadgeVariant.warning),
                        QFBadge(label: 'Error', variant: QFBadgeVariant.error),
                        QFBadge(label: 'Info', variant: QFBadgeVariant.info),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const QFTextField(
                        label: 'Phone Number', hint: '9876543210'),
                    const SizedBox(height: 12),
                    QFErrorView(onRetry: () {}),
                  ],
                ),
              ),
            ),
          ),
        );

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        handle.dispose();
      }
    });
  });

  group('Screen Accessibility & Flow Smoke Tests', () {
    Future<void> pumpAndVerifyScreenA11y(
      WidgetTester tester,
      Widget screen, {
      List<Override> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          ProviderScope(
            overrides: overrides,
            child: MaterialApp(
              theme: theme,
              home: screen,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        handle.dispose();
      }
    }

    testWidgets(
        'LoginScreen meets WCAG tap target and contrast guidelines in Light & Dark mode',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const LoginScreen());
      expect(find.text('Welcome to Fixilex'), findsOneWidget);
      expect(find.text('Get Verification Code'), findsOneWidget);
    });

    testWidgets(
        'OrdersScreen (guest state) meets WCAG tap target and contrast guidelines',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const OrdersScreen());
      expect(find.text('Find a booking'), findsOneWidget);
      expect(find.text('Sign in to track your repairs'), findsOneWidget);
      expect(find.text('Sign In to View Orders'), findsOneWidget);
    });

    testWidgets('GPS status stays inline and preserves the pickup action',
        (tester) async {
      await pumpAndVerifyScreenA11y(
          tester,
          PickupAddressScreen(
              locate: () async => const QuickFixLocationResult(
                    isSuccess: true,
                    street: 'Main Road, North Bengaluru',
                    subLocality: 'north bengaluru ',
                    city: 'Bengaluru',
                    postalCode: '560090',
                  )));
      await tester.tap(find.text('Use Current GPS Location'));
      await tester.pumpAndSettle();
      final status = find.textContaining('Detected:');
      final action = find.text('Continue to Slot Selection');
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Main Road, North Bengaluru'), findsOneWidget);
      expect(tester.getBottomLeft(status).dy,
          lessThan(tester.getTopLeft(action).dy));
      expect(action.hitTestable(), findsOneWidget);
    });

    testWidgets(
        'PickupAddressScreen meets WCAG guidelines and validates required inputs',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const PickupAddressScreen());

      final continueButton = find.text('Continue to Slot Selection');
      expect(continueButton, findsOneWidget);
      await tester.tap(continueButton);
      await tester.pump();

      expect(
        find.text('Please fix the highlighted required address fields below.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'ProblemDescriptionScreen meets WCAG guidelines and applies quick tip',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const ProblemDescriptionScreen());

      final tip = find.text('Screen cracked after drop');
      expect(tip, findsOneWidget);
      await tester.tap(tip);
      await tester.pump();

      expect(find.textContaining('Screen cracked after drop'), findsWidgets);
    });

    testWidgets(
        'BrandSelectionScreen renders India brands including POCO/iQOO/Redmi and passes WCAG guidelines',
        (tester) async {
      const mockBrands = [
        BrandModel(id: 'apple', name: 'Apple', isPopular: true),
        BrandModel(
            id: 'poco',
            name: 'POCO',
            subtitle: 'F, X, M & C Series',
            isPopular: true),
        BrandModel(id: 'iqoo', name: 'iQOO', subtitle: 'Flagship, Neo & Z'),
        BrandModel(
            id: 'redmi', name: 'Redmi', subtitle: 'Note, Number & A Series'),
      ];

      await pumpAndVerifyScreenA11y(
        tester,
        const BrandSelectionScreen(),
        overrides: [
          brandsListProvider.overrideWith((ref) async => mockBrands),
        ],
      );

      expect(find.text('POCO'), findsWidgets);
      expect(find.text('iQOO'), findsOneWidget);
      expect(find.text('Redmi'), findsOneWidget);
    });

    testWidgets(
        'ModelSelectionScreen renders grouped series models and passes WCAG guidelines',
        (tester) async {
      const mockModels = [
        DeviceModel(
          id: 'm1',
          brandId: 'apple',
          name: 'iPhone 16 Pro Max',
          series: 'iPhone Pro Series',
          releaseYear: 2024,
        ),
        DeviceModel(
          id: 'm2',
          brandId: 'apple',
          name: 'iPhone 16',
          series: 'iPhone Standard & Plus',
          releaseYear: 2024,
        ),
      ];

      await pumpAndVerifyScreenA11y(
        tester,
        const ModelSelectionScreen(),
        overrides: [
          deviceModelsListProvider('apple')
              .overrideWith((ref) async => mockModels),
        ],
      );

      expect(find.text('iPhone 16 Pro Max'), findsOneWidget);
      expect(find.text('iPhone 16'), findsOneWidget);
    });

    testWidgets(
        'HomeScreen Bento 2.0 passes WCAG tap target and contrast guidelines in Light & Dark',
        (tester) async {
      const mockBrands = [
        BrandModel(id: 'apple', name: 'Apple', isPopular: true),
        BrandModel(id: 'samsung', name: 'Samsung', isPopular: true),
      ];
      const mockRepairs = [
        RepairServiceModel(
          id: 'r1',
          name: 'OLED Screen Replacement',
          description: 'Original calibrated display module',
          estimatedPrice: 6499,
          mrp: 8999,
          estimatedTime: '30 mins',
          warrantyPeriod: '180 days',
          category: 'SCREEN',
        ),
      ];

      const mockFlagships = [
        DeviceModel(
          id: 'f1',
          brandId: 'apple',
          brandName: 'Apple',
          name: 'iPhone 16 Pro',
          series: 'iPhone Pro Series',
          releaseYear: 2024,
          startingPrice: 4999,
        ),
      ];

      await pumpAndVerifyScreenA11y(
        tester,
        const HomeScreen(),
        overrides: [
          brandsListProvider.overrideWith((ref) async => mockBrands),
          popularRepairsProvider.overrideWith((ref) async => mockRepairs),
          flagshipModelsProvider.overrideWith((ref) async => mockFlagships),
          modelSearchProvider('apple')
              .overrideWith((ref) async => mockFlagships),
        ],
      );

      expect(find.text('Current Location'), findsOneWidget);
      expect(find.text('Popular brands'), findsOneWidget);
      expect(find.text('All brands →'), findsOneWidget);
      expect(find.text('Or choose a problem'), findsOneWidget);
      expect(find.text('Cracked Screen'), findsOneWidget);

      await tester.tap(find.text('Current Location'));
      await tester.pumpAndSettle();
      expect(find.text('Your Current Location'), findsOneWidget);
      expect(find.text('Use My Current Location'), findsOneWidget);
      expect(find.text('Indiranagar, Bengaluru'), findsNothing);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Popular phones'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Popular phones'), findsOneWidget);
      expect(find.text('iPhone 16 Pro'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byType(TextField),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(
          find.byType(CustomScrollView).first, const Offset(0, -510));
      await tester.pumpAndSettle();
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(find.byType(TextField)).dy, lessThan(40));
      await tester.enterText(find.byType(TextField), 'apple');
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump();
      expect(find.text('Apple →'), findsOneWidget);
      expect(find.text('Matching Phones'), findsOneWidget);
    });

    testWidgets(
        'RepairSelectionScreen configurator passes WCAG guidelines in Light & Dark mode',
        (tester) async {
      const mockRepairs = [
        RepairServiceModel(
          id: 'r1',
          name: 'Original Display Glass',
          description: 'OEM display replacement with TrueTone calibration',
          estimatedPrice: 4999,
          mrp: 7999,
          estimatedTime: '45 mins',
          warrantyPeriod: '180 days',
          category: 'SCREEN',
        ),
      ];

      await pumpAndVerifyScreenA11y(
        tester,
        const RepairSelectionScreen(),
        overrides: [
          repairServicesListProvider('')
              .overrideWith((ref) async => mockRepairs),
        ],
      );

      expect(find.text('OEM SPEC'), findsOneWidget);
      expect(find.text('Original Display Glass'), findsOneWidget);
      expect(find.text('OEM Original'), findsOneWidget);
      expect(find.text('Grade-A Compatible'), findsOneWidget);
      expect(find.text('₹4999'), findsOneWidget);

      await tester.tap(find.text('Grade-A Compatible'));
      await tester.pump();
      expect(find.text('₹3899'), findsOneWidget);
    });

    testWidgets(
        'BookingSummaryScreen passes WCAG guidelines in mobile and 2-col desktop split',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const BookingSummaryScreen());
      expect(find.text('Confirm Booking'), findsWidgets);

      // Desktop >= 960px split verification
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const BookingSummaryScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Estimated Breakdown'), findsOneWidget);
      expect(find.text('Confirm Booking'), findsWidgets);
    });

    testWidgets('ProblemDescriptionScreen tags interactive hardware zone',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const ProblemDescriptionScreen());

      final zoneChip = find.text('Front Display');
      expect(zoneChip, findsOneWidget);
      await tester.tap(zoneChip);
      await tester.pump();

      expect(find.text('1 TAGGED'), findsOneWidget);
      expect(find.textContaining('Front Display'), findsWidgets);
    });

    testWidgets('SupportScreen passes WCAG guidelines in Light & Dark mode',
        (tester) async {
      await pumpAndVerifyScreenA11y(tester, const SupportScreen());
      expect(find.text('Direct Concierge Support'), findsOneWidget);
    });

    testWidgets(
        'WarrantyCertificateScreen passes WCAG guidelines in Light & Dark mode',
        (tester) async {
      await pumpAndVerifyScreenA11y(
        tester,
        const WarrantyCertificateScreen(orderId: 'QF-89421'),
        overrides: [
          warrantyProvider('QF-89421').overrideWith(
            (ref) async => {
              'serial': 'FXW-QF-89421-ABCD1234',
              'bookingNumber': 'QF-89421',
              'deviceName': 'iPhone 16 Pro',
              'issuedAt': '2026-12-20T10:00:00Z',
              'items': [
                {
                  'title': 'Water damage',
                  'durationDays': 60,
                  'expiresAt': '2027-02-18T10:00:00Z'
                },
                {
                  'title': 'Screen',
                  'durationDays': 180,
                  'expiresAt': '2027-06-18T10:00:00Z'
                },
              ],
            },
          ),
        ],
      );
      expect(find.text('Fixilex Warranty Certificate'), findsOneWidget);
      expect(find.text('Server verified'), findsOneWidget);
      expect(find.textContaining('60 days · Valid until'), findsOneWidget);
      expect(find.textContaining('180 days · Valid until'), findsOneWidget);
      expect(find.text('FXW-QF-89421-ABCD1234'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Copy Serial'), 200);
      expect(find.text('Copy Serial'), findsOneWidget);
    });

    testWidgets('Delivered order requests explicit customer acknowledgement',
        (tester) async {
      await pumpAndVerifyScreenA11y(
        tester,
        const RepairTrackingScreen(orderId: 'QF-89421'),
        overrides: [
          orderTrackingProvider('QF-89421').overrideWith((ref) async => {
                'status': 'DELIVERED_AND_VERIFIED',
                'currentStageIndex': 11,
                'amountDue': 123.45,
              }),
        ],
      );
      final confirm = find.text('Confirm payment and return');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('₹123.45'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(confirm, findsOneWidget);
    });

    testWidgets('RepairTrackingScreen 4-phase lifecycle passes WCAG guidelines',
        (tester) async {
      await pumpAndVerifyScreenA11y(
        tester,
        const RepairTrackingScreen(orderId: 'QF-89421'),
        overrides: [
          orderTrackingProvider('QF-89421').overrideWith(
            (ref) async => {
              'orderId': 'QF-89421',
              'deviceName': 'iPhone 16 Pro',
              'totalAmount': 4999,
              'currentStage': 3,
              'technicianName': 'Arjun K.',
            },
          ),
        ],
      );

      expect(find.text('Hardware Lifecycle (4 Phases)'), findsOneWidget);
      expect(find.text('Dispatch & Pickup'), findsOneWidget);
    });

    testWidgets('SplashScreen renders the brand and cancels timers on dispose',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            brandsListProvider.overrideWith((ref) async => const []),
            popularRepairsProvider.overrideWith((ref) async => const []),
            flagshipModelsProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const SplashScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Phone repair at your door'), findsOneWidget);
      expect(find.text('Fixilex'), findsOneWidget);
    });

    testWidgets(
        'HomeScreen Desktop Bento Grid & QFBentoTile meet WCAG guidelines in Light & Dark',
        (tester) async {
      const mockBrands = [
        BrandModel(id: 'apple', name: 'Apple', isPopular: true),
        BrandModel(id: 'samsung', name: 'Samsung', isPopular: true),
      ];
      const mockRepairs = [
        RepairServiceModel(
          id: 'r1',
          name: 'OLED Screen Replacement',
          description: 'Original calibrated display module',
          estimatedPrice: 6499,
          mrp: 8999,
          estimatedTime: '30 mins',
          warrantyPeriod: '180 days',
          category: 'SCREEN',
        ),
      ];

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              brandsListProvider.overrideWith((ref) async => mockBrands),
              popularRepairsProvider.overrideWith((ref) async => mockRepairs),
              flagshipModelsProvider.overrideWith((ref) async => const []),
            ],
            child: MaterialApp(
              theme: theme,
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Which phone needs repair?'), findsOneWidget);
        expect(find.text('Popular brands'), findsOneWidget);
        expect(find.text('Free pickup and return. Pay after repair.'),
            findsOneWidget);
        expect(find.text('Or choose a problem'), findsOneWidget);
        expect(find.text('Diagnostics'), findsOneWidget);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      }

      int taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: QFBentoTile(
              tag: 'TEST CELL',
              semanticLabel: 'Interactive Bento Tile',
              excludeChildSemantics: true,
              onTap: () => taps++,
              child: const Text('Tap Cell'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Tap Cell'));
      await tester.pump();
      expect(taps, 1);
    });
  });
}
