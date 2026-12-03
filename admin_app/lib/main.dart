import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/admin_auth_controller.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/dashboard/admin_dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: QuickFixAdminApp()));
}

final _adminRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(adminAuthProvider);

  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      if (auth.isInitializing) return null;
      final loggedIn = auth.isAuthenticated;
      final onLogin = state.matchedLocation == '/login';
      if (!loggedIn && !onLogin) return '/login';
      if (loggedIn && onLogin) return '/console';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/console',
        builder: (_, __) => const AdminDashboardScreen(),
      ),
    ],
  );
});

class QuickFixAdminApp extends ConsumerWidget {
  const QuickFixAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final router = ref.watch(_adminRouterProvider);

    return MaterialApp.router(
      title: 'QuickFix Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
