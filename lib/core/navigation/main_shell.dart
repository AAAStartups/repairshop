import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/booking/data/booking_repository.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';
import '../theme/theme_provider.dart';
import '../widgets/qf_pressable.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(userBookingsProvider);
    final activeCount = bookingsAsync.whenOrNull(
          data: (list) => list.where((b) {
            final s = (b['status'] ?? '').toString().toUpperCase();
            return s != 'DELIVERED' &&
                s != 'DELIVERED_AND_VERIFIED' &&
                s != 'PAYMENT_COMPLETED' &&
                s != 'COMPLETED' &&
                s != 'CANCELLED';
          }).length,
        ) ??
        0;

    final badgeText = activeCount > 0 ? '$activeCount' : null;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 840;
    final isDark = context.qfIsDark;

    if (isDesktop) {
      return Scaffold(
        backgroundColor: context.qfBg,
        body: Row(
          children: [
            NavigationRail(
              backgroundColor: context.qfSurface,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (i) => navigationShell.goBranch(i),
              extended: width >= 1120,
              minWidth: 80,
              minExtendedWidth: 232,
              indicatorColor: context.qfAccentSurface,
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: context.qfAccentBorder, width: 1.2),
              ),
              leading: Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkCard : AppColors.primary,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.primary,
                            ),
                          ),
                          child: const Center(
                            child: Text(
                              'KL',
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.white,
                                letterSpacing: -0.6,
                              ),
                            ),
                          ),
                        ),
                        if (width >= 1120) ...[
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    fontFamily: 'SpaceGrotesk',
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.6,
                                    color: context.qfTextPrimary,
                                  ),
                                  children: const [
                                    TextSpan(text: 'kaptonlab'),
                                    TextSpan(
                                      text: '.',
                                      style: TextStyle(color: AppColors.accent),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'HARDWARE STUDIO',
                                style: AppTypography.mono(
                                  dark: isDark,
                                  color: context.qfTextSecondary,
                                  size: 9,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    IconButton(
                      tooltip: isDark ? 'Switch to Matte Ceramic Mode' : 'Switch to Obsidian Mode',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
                      style: IconButton.styleFrom(
                        backgroundColor: context.qfSubtle,
                        side: BorderSide(color: context.qfBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(
                        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                        color: context.qfTextPrimary,
                        size: 19,
                      ),
                    ),
                  ],
                ),
              ),
              selectedLabelTextStyle: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.qfTextPrimary,
              ),
              unselectedLabelTextStyle: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: context.qfTextSecondary,
              ),
              selectedIconTheme: const IconThemeData(color: AppColors.accent, size: 22),
              unselectedIconTheme: IconThemeData(color: context.qfTextSecondary, size: 22),
              destinations: [
                const NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: badgeText != null
                      ? Badge(
                          label: Text(
                            badgeText,
                            style: const TextStyle(
                              fontFamily: 'SpaceMono',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                          backgroundColor: AppColors.accent,
                          child: const Icon(Icons.receipt_long_outlined),
                        )
                      : const Icon(Icons.receipt_long_outlined),
                  selectedIcon: badgeText != null
                      ? Badge(
                          label: Text(
                            badgeText,
                            style: const TextStyle(
                              fontFamily: 'SpaceMono',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black,
                            ),
                          ),
                          backgroundColor: AppColors.accent,
                          child: const Icon(Icons.receipt_long_rounded),
                        )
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
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  isActive: navigationShell.currentIndex == 0,
                  onTap: () => navigationShell.goBranch(0),
                ),
                _NavItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: 'Orders',
                  badge: badgeText,
                  isActive: navigationShell.currentIndex == 1,
                  onTap: () => navigationShell.goBranch(1),
                ),
                _NavItem(
                  icon: Icons.headset_mic_outlined,
                  activeIcon: Icons.headset_mic_rounded,
                  label: 'Support',
                  isActive: navigationShell.currentIndex == 2,
                  onTap: () => navigationShell.goBranch(2),
                ),
                _NavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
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
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final String? badge;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = context.qfTextPrimary;
    final inactiveColor = context.qfTextSecondary;
    final semanticLabel = badge != null ? '$label, $badge active' : label;

    return QFPressable(
      onTap: onTap,
      pressedScale: 0.94,
      selected: isActive,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: isActive ? context.qfAccentSurface : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: isActive ? Border.all(color: context.qfAccentBorder, width: 1.1) : null,
                  ),
                  child: Icon(
                    isActive ? activeIcon : icon,
                    color: isActive ? context.qfAccentText : inactiveColor,
                    size: 21,
                  ),
                ),
                if (isActive && badge == null)
                  Positioned(
                    top: 5,
                    right: 11,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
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
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge!,
                        style: AppTypography.mono(
                          color: AppColors.black,
                          size: 10,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontFamily: isActive ? 'SpaceGrotesk' : 'Inter',
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? activeColor : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
