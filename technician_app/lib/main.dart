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

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final _techRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<StaffAuthState>(staffAuthProvider, (_, __) => refreshNotifier.refresh());
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(staffAuthProvider);
      if (auth.isInitializing) return null;
      final loggedIn = auth.isAuthenticated;
      final loc = state.matchedLocation;
      final onLogin = loc == '/login';
      if (!loggedIn && !onLogin) return '/login';
      if (loggedIn && (onLogin || loc == '/')) return '/dispatch';
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, __) => '/dispatch',
      ),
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
      title: 'Fixilex Technician',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
