import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/catalog/presentation/screens/brand_selection_screen.dart';
import '../../features/catalog/presentation/screens/model_selection_screen.dart';
import '../../features/catalog/presentation/screens/repair_selection_screen.dart';
import '../../features/booking/presentation/screens/problem_description_screen.dart';
import '../../features/booking/presentation/screens/pickup_address_screen.dart';
import '../../features/booking/presentation/screens/pickup_scheduling_screen.dart';
import '../../features/booking/presentation/screens/booking_summary_screen.dart';
import '../../features/booking/presentation/screens/booking_success_screen.dart';
import '../../features/tracking/presentation/screens/repair_tracking_screen.dart';
import '../../features/orders/presentation/screens/warranty_certificate_screen.dart';
import '../../features/technician/presentation/screens/technician_dashboard_screen.dart';
import '../../features/orders/presentation/screens/orders_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/support/presentation/screens/support_screen.dart';
import '../navigation/main_shell.dart';

Page<void> _qfPage(
  GoRouterState state,
  Widget child, {
  bool fadeOnly = false,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 210),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      if (fadeOnly) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.045, 0.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      pageBuilder: (context, state) => _qfPage(state, const SplashScreen(), fadeOnly: true),
    ),
    GoRoute(
      path: '/auth/login',
      pageBuilder: (context, state) => _qfPage(state, const LoginScreen()),
    ),
    GoRoute(
      path: '/select-brand',
      pageBuilder: (context, state) => _qfPage(state, const BrandSelectionScreen()),
    ),
    GoRoute(
      path: '/select-model',
      pageBuilder: (context, state) => _qfPage(state, const ModelSelectionScreen()),
    ),
    GoRoute(
      path: '/select-repairs',
      pageBuilder: (context, state) => _qfPage(state, const RepairSelectionScreen()),
    ),
    GoRoute(
      path: '/describe-problem',
      pageBuilder: (context, state) => _qfPage(state, const ProblemDescriptionScreen()),
    ),
    GoRoute(
      path: '/pickup-address',
      pageBuilder: (context, state) => _qfPage(state, const PickupAddressScreen()),
    ),
    GoRoute(
      path: '/pickup-slot',
      pageBuilder: (context, state) => _qfPage(state, const PickupSchedulingScreen()),
    ),
    GoRoute(
      path: '/booking-summary',
      pageBuilder: (context, state) => _qfPage(state, const BookingSummaryScreen()),
    ),
    GoRoute(
      path: '/booking-success/:orderId',
      pageBuilder: (context, state) => _qfPage(
        state,
        BookingSuccessScreen(
          orderId: state.pathParameters['orderId'] ?? 'QF-00000',
        ),
      ),
    ),
    GoRoute(
      path: '/track-repair/:orderId',
      pageBuilder: (context, state) => _qfPage(
        state,
        RepairTrackingScreen(
          orderId: state.pathParameters['orderId'] ?? 'QF-00000',
        ),
      ),
    ),
    GoRoute(
      path: '/warranty/:orderId',
      pageBuilder: (context, state) => _qfPage(
        state,
        WarrantyCertificateScreen(
          orderId: state.pathParameters['orderId'] ?? 'QF-00000',
          deviceName: state.uri.queryParameters['device'],
          amount: double.tryParse(state.uri.queryParameters['amount'] ?? ''),
        ),
      ),
    ),
    GoRoute(
      path: '/technician',
      pageBuilder: (context, state) => _qfPage(state, const TechnicianDashboardScreen()),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              pageBuilder: (context, state) => _qfPage(state, const HomeScreen(), fadeOnly: true),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/orders',
              pageBuilder: (context, state) => _qfPage(state, const OrdersScreen(), fadeOnly: true),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/support',
              pageBuilder: (context, state) => _qfPage(state, const SupportScreen(), fadeOnly: true),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) => _qfPage(state, const ProfileScreen(), fadeOnly: true),
            ),
          ],
        ),
      ],
    ),
  ],
);
