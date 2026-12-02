import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/booking/data/booking_repository.dart';
import '../constants/app_colors.dart';
import '../theme/theme_provider.dart';
import '../widgets/qf_pressable.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(userBookingsProvider);
    final activeCount = (bookingsAsync.valueOrNull ?? [])
        .where((b) {
          final st = (b['status'] ?? '').toString().toUpperCase();
          return st != 'DELIVERED' && st != 'COMPLETED' && st != 'CANCELLED';
        })
        .length;
    final badgeText = activeCount > 0 ? '$activeCount' : null;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;
    final isExpanded = width >= 1100;

    if (isWide) {
      return Scaffold(
        backgroundColor: context.qfBg,
        body: Row(
          children: [
            NavigationRail(
              extended: isExpanded,
              backgroundColor: context.qfSurface,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (i) => navigationShell.goBranch(i),
              indicatorColor: context.qfIsDark
                  ? AppColors.accent.withValues(alpha: 0.2)
                  : AppColors.primary.withValues(alpha: 0.1),
              leading: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isExpanded ? 16 : 8,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: isExpanded
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Center(
                            child: Text(
                              'QF',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ),
                        if (isExpanded) ...[
                          const SizedBox(width: 10),
                          Text(
                            'QuickFix',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: context.qfTextPrimary,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: IconButton(
                      tooltip: context.qfIsDark ? 'Switch to light mode' : 'Switch to dark mode',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
                      icon: Icon(
                        context.qfIsDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                        color: context.qfTextSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              destinations: [
                const NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: badgeText != null
                      ? Badge(label: Text(badgeText), child: const Icon(Icons.receipt_long_outlined))
                      : const Icon(Icons.receipt_long_outlined),
                  selectedIcon: badgeText != null
                      ? Badge(label: Text(badgeText), child: const Icon(Icons.receipt_long_rounded))
                      : const Icon(Icons.receipt_long_rounded),
                  label: const Text('Orders'),
                ),
                const NavigationRailDestination(
                  icon: Icon(Icons.headset_mic_outlined),
                  selectedIcon: Icon(Icons.headset_mic_rounded),
                  label: Text('Support'),
                ),
                const NavigationRailDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: Text('Profile'),
                ),
              ],
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.qfDivider),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.qfSurface,
          border: Border(
            top: BorderSide(color: context.qfDivider, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.qfIsDark ? 0.25 : 0.05),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  isActive: navigationShell.currentIndex == 0,
                  onTap: () => navigationShell.goBranch(0),
                ),
                _NavItem(
                  icon: Icons.receipt_long_rounded,
                  label: 'Orders',
                  badge: badgeText,
                  isActive: navigationShell.currentIndex == 1,
                  onTap: () => navigationShell.goBranch(1),
                ),
                _NavItem(
                  icon: Icons.headset_mic_rounded,
                  label: 'Support',
                  isActive: navigationShell.currentIndex == 2,
                  onTap: () => navigationShell.goBranch(2),
                ),
                _NavItem(
                  icon: Icons.person_rounded,
                  label: 'Profile',
                  isActive: navigationShell.currentIndex == 3,
                  onTap: () => navigationShell.goBranch(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final String? badge;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = context.qfBrandHighlight;
    final inactiveColor = context.qfTextSecondary;
    final semanticLabel = badge != null ? '$label, $badge active' : label;

    return QFPressable(
      onTap: onTap,
      pressedScale: 0.92,
      selected: isActive,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: isActive ? activeColor.withValues(alpha: 0.12) : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    icon,
                    color: isActive ? activeColor : inactiveColor,
                    size: 22,
                  ),
                ),
                if (badge != null)
                  Positioned(
                    top: -2,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                color: isActive ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
