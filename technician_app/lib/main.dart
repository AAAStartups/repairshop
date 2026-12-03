import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/staff_auth_controller.dart';
import 'features/auth/staff_login_screen.dart';
import 'features/dispatch/technician_dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: QuickFixTechApp()));
}

final _techRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(staffAuthProvider);

  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      if (auth.isInitializing) return null;
      final loggedIn = auth.isAuthenticated;
      final onLogin = state.matchedLocation == '/login';
      if (!loggedIn && !onLogin) return '/login';
      if (loggedIn && onLogin) return '/dispatch';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const StaffLoginScreen(),
      ),
      GoRoute(
        path: '/dispatch',
        builder: (_, __) => const TechnicianDashboardScreen(),
      ),
    ],
  );
});

class QuickFixTechApp extends ConsumerWidget {
  const QuickFixTechApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final router = ref.watch(_techRouterProvider);

    return MaterialApp.router(
      title: 'QuickFix Technician',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
