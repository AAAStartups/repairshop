import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quickfix/core/constants/app_colors.dart';
import 'package:quickfix/core/constants/app_typography.dart';
import 'package:quickfix/core/services/location_service.dart';
import 'package:quickfix/core/theme/theme_provider.dart';
import 'package:quickfix/core/widgets/kapton_logo.dart';
import 'package:quickfix/core/widgets/qf_animated_pulse.dart';
import 'package:quickfix/core/widgets/qf_bento_tile.dart';
import 'package:quickfix/core/widgets/qf_button.dart';
import 'package:quickfix/core/widgets/qf_pressable.dart';
import 'package:quickfix/core/widgets/qf_responsive.dart';
import 'package:quickfix/core/widgets/qf_shimmer.dart';
import 'package:quickfix/features/auth/presentation/controllers/auth_controller.dart';
import 'package:quickfix/features/booking/data/booking_repository.dart';
import 'package:quickfix/features/booking/presentation/controllers/booking_flow_controller.dart';
import 'package:quickfix/features/catalog/data/catalog_repository.dart';
import 'package:quickfix/features/catalog/domain/models/brand_model.dart';
import 'package:quickfix/features/catalog/domain/models/device_model.dart';
import 'package:quickfix/features/catalog/domain/models/repair_service_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

  String _rawQuery = '';
  String _debouncedQuery = '';
  DateTime? _lastNavTap;

  bool _canNavigate() {
    final now = DateTime.now();
    if (_lastNavTap != null && now.difference(_lastNavTap!).inMilliseconds < 380) {
      return false;
    }
    _lastNavTap = now;
    return true;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(userLocationProvider.notifier).initIfNeeded();
    });
  }

  static const _topBrandOrder = [
    'apple',
    'samsung',
    'oneplus',
    'xiaomi',
    'redmi',
    'vivo',
    'realme',
    'oppo',
  ];

  static const _fallbackBrands = [
    BrandModel(id: 'apple', name: 'Apple', isPopular: true),
    BrandModel(id: 'samsung', name: 'Samsung', isPopular: true),
    BrandModel(id: 'oneplus', name: 'OnePlus', isPopular: true),
    BrandModel(id: 'xiaomi', name: 'Xiaomi', isPopular: true),
    BrandModel(id: 'redmi', name: 'Redmi', isPopular: true),
    BrandModel(id: 'vivo', name: 'Vivo', isPopular: true),
    BrandModel(id: 'realme', name: 'Realme', isPopular: true),
    BrandModel(id: 'oppo', name: 'Oppo', isPopular: true),
  ];

  static const List<Map<String, dynamic>> _repairIssues = [
    {
      'title': 'Cracked Screen',
      'subtitle': 'Display, glass & touch',
      'fallbackPrice': 'From ₹1,499',
      'category': 'SCREEN',
      'icon': Icons.smartphone_outlined,
    },
    {
      'title': 'Battery Issue',
      'subtitle': 'Fast drain or low backup',
      'fallbackPrice': 'From ₹799',
      'category': 'BATTERY',
      'icon': Icons.battery_charging_full_rounded,
    },
    {
      'title': 'Charging Port',
      'subtitle': 'Loose cable or slow charge',
      'fallbackPrice': 'From ₹699',
      'category': 'CHARGING',
      'icon': Icons.usb_rounded,
    },
    {
      'title': 'Water Damage',
      'subtitle': 'Liquid spill & dry clean',
      'fallbackPrice': 'From ₹799',
      'category': 'WATER',
      'icon': Icons.water_drop_outlined,
    },
    {
      'title': 'Back Glass',
      'subtitle': 'Broken rear panel & frame',
      'fallbackPrice': 'From ₹899',
      'category': 'BACK',
      'icon': Icons.flip_to_back_rounded,
    },
    {
      'title': 'Camera & Sound',
      'subtitle': 'Lens, speaker & mic fix',
      'fallbackPrice': 'From ₹599',
      'category': 'CAMERA',
      'icon': Icons.camera_alt_outlined,
    },
  ];

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    final trimmed = val.trim();
    setState(() => _rawQuery = trimmed.toLowerCase());
    _searchDebounce?.cancel();
    if (trimmed.isEmpty) {
      setState(() => _debouncedQuery = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _debouncedQuery != trimmed) {
        setState(() => _debouncedQuery = trimmed);
      }
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _rawQuery = '';
      _debouncedQuery = '';
    });
  }

  void _startCategoryFlow(String? category) {
    if (!_canNavigate()) return;
    HapticFeedback.lightImpact();
    ref.read(bookingFlowProvider.notifier).startWithCategory(category);
    context.push('/select-brand');
  }

  void _startBrandFlow(BrandModel brand) {
    if (!_canNavigate()) return;
    HapticFeedback.lightImpact();
    final controller = ref.read(bookingFlowProvider.notifier);
    controller.resetDraft();
    controller.selectBrand(brand.id, brand.name);
    context.push('/select-model');
  }

  void _startModelFlow(DeviceModel model) {
    if (!_canNavigate()) return;
    HapticFeedback.lightImpact();
    final controller = ref.read(bookingFlowProvider.notifier);
    controller.resetDraft();
    controller.selectBrand(
      model.brandId,
      model.brandName ?? model.brandId.toUpperCase(),
    );
    controller.selectModel(model.id, model.name);
    context.push('/select-repairs');
  }

  List<BrandModel> _pickVisibleTopBrands(List<BrandModel> loaded) {
    if (loaded.isEmpty) return _fallbackBrands;
    final byId = {for (final b in loaded) b.id.toLowerCase(): b};
    final ordered = <BrandModel>[];
    for (final slug in _topBrandOrder) {
      final match = byId[slug];
      if (match != null) ordered.add(match);
    }
    for (final b in loaded) {
      if (ordered.length >= 8) break;
      if (!ordered.any((e) => e.id == b.id)) ordered.add(b);
    }
    return ordered.take(8).toList();
  }

  String _priceForIssue(String category, String fallback, List<RepairServiceModel> popular) {
    if (popular.isEmpty) return fallback;
    final catUpper = category.toUpperCase();
    for (final s in popular) {
      final sc = (s.category ?? '').toUpperCase();
      if (sc.contains(catUpper) && s.estimatedPrice != null && s.estimatedPrice! > 0) {
        return 'From ₹${s.estimatedPrice!.toInt()}';
      }
    }
    return fallback;
  }

  void _showLocationSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _RealLocationSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final auth = ref.watch(authProvider);
    final locState = ref.watch(userLocationProvider);
    final brandsAsync = ref.watch(brandsListProvider);
    final popularRepairsAsync = ref.watch(popularRepairsProvider);
    final flagshipsAsync = ref.watch(flagshipModelsProvider);
    final bookingsAsync = auth.isAuthenticated
        ? ref.watch(userBookingsProvider)
        : const AsyncValue<List<dynamic>>.data([]);

    final visibleBrands = _pickVisibleTopBrands(brandsAsync.valueOrNull ?? const []);
    final popularServices = popularRepairsAsync.valueOrNull ?? const <RepairServiceModel>[];
    final flagships = flagshipsAsync.valueOrNull ?? const <DeviceModel>[];
    final activeBooking = (bookingsAsync.valueOrNull ?? const []).cast<dynamic>().where((b) {
      final st = (b['status'] ?? '').toString().toUpperCase();
      return st != 'DELIVERED' &&
          st != 'DELIVERED_AND_VERIFIED' &&
          st != 'PAYMENT_COMPLETED' &&
          st != 'COMPLETED' &&
          st != 'CANCELLED';
    }).firstOrNull;

    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Scaffold(
      backgroundColor: context.qfBg,
      body: SafeArea(
        child: CustomScrollView(
          physics: qfScrollPhysics,
          slivers: [
            // 1. Clean Top Navigation Bar (Area Selector + Theme + Sign In)
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1080,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                child: _buildTopHeaderBar(context, auth, locState, isDark),
              ),
            ),

            // 2. Hardware-Studio Bento Hero Cluster + Live Search
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1080,
                padding: EdgeInsets.fromLTRB(20, 8, 20, isWide ? 18 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (activeBooking != null) ...[
                      _buildActiveOrderBanner(context, activeBooking, isDark),
                      const SizedBox(height: 14),
                    ],
                    _buildHeroBentoCluster(
                      context,
                      isDark: isDark,
                      isWide: isWide,
                      locState: locState,
                      brands: brandsAsync.valueOrNull ?? _fallbackBrands,
                    ),
                  ],
                ),
              ),
            ),

            // 3. When user isn't mid-search: Clear 2-Step Guided Bento Sections
            if (_rawQuery.isEmpty) ...[
              // STEP 1: Pick Your Brand (Responsive Bento Grid — zero sideways hunt)
              SliverToBoxAdapter(
                child: QFResponsiveContainer(
                  maxWidth: 1080,
                  padding: EdgeInsets.fromLTRB(20, 0, 20, isWide ? 22 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'OEM HARDWARE DIRECTORY',
                                    style: AppTypography.mono(
                                      dark: isDark,
                                      color: context.qfAccentText,
                                      size: 10,
                                      letterSpacing: 0.9,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '1. Pick Your Brand',
                                    style: AppTypography.title(dark: isDark),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          QFPressable(
                            onTap: () => _startCategoryFlow(null),
                            semanticLabel: 'See all 21 supported brands',
                            excludeChildSemantics: true,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: context.qfAccentSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: context.qfAccentBorder),
                              ),
                              child: Text(
                                'All 21 →',
                                style: TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfAccentText,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildVisibleBrandGrid(context, visibleBrands, isDark),
                    ],
                  ),
                ),
              ),

              // STEP 2: What Needs Fixing? (Bento diagnostic service grid)
              SliverToBoxAdapter(
                child: QFResponsiveContainer(
                  maxWidth: 1080,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PRECISION REPAIR MODULES',
                              style: AppTypography.mono(
                                dark: isDark,
                                color: context.qfAccentText,
                                size: 10,
                                letterSpacing: 0.9,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '2. What Needs Fixing?',
                              style: AppTypography.title(dark: isDark),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap an issue for instant doorstep pricing',
                        style: AppTypography.caption(dark: isDark),
                      ),
                      const SizedBox(height: 12),
                      _buildUnifiedRepairGrid(context, popularServices, isDark),
                      const SizedBox(height: 12),
                      QFBentoTile(
                        tone: QFBentoTone.accent,
                        borderRadius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        constraints: const BoxConstraints(minHeight: 58),
                        onTap: () => _startCategoryFlow('DIAGNOSTICS'),
                        semanticLabel: 'Not sure what is wrong? Book a free doorstep checkup',
                        excludeChildSemantics: true,
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: isDark ? 0.24 : 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.biotech_outlined, size: 19, color: context.qfAccentText),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'FREE 42-POINT DIAGNOSTIC',
                                    style: AppTypography.mono(
                                      dark: isDark,
                                      color: context.qfAccentText,
                                      size: 9.5,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Not sure what’s wrong? Book a free checkup',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.bodyMedium(dark: isDark).copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.arrow_forward_rounded, size: 18, color: context.qfAccentText),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Trending Phones Fixed Today (Hardware Bento Showcase)
              if (flagships.isNotEmpty)
                SliverToBoxAdapter(
                  child: QFResponsiveContainer(
                    maxWidth: 1080,
                    padding: const EdgeInsets.only(bottom: 24),
                    child: _TrendingPhonesStrip(
                      models: flagships,
                      onSelectModel: _startModelFlow,
                    ),
                  ),
                ),

              // 5. Hardware-Studio Promise Bento Trio
              SliverToBoxAdapter(
                child: QFResponsiveContainer(
                  maxWidth: 1080,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  child: _buildPromiseFooter(context, isDark),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeaderBar(
    BuildContext context,
    dynamic auth,
    UserLocationState locState,
    bool isDark,
  ) {
    final showThemeInline = MediaQuery.sizeOf(context).width < 840;
    final String initials = auth.isAuthenticated && auth.user?.name != null
        ? auth.user!.name!.trim().isNotEmpty
            ? auth.user!.name!.trim()[0].toUpperCase()
            : 'K'
        : '';

    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: QFPressable(
              onTap: () => _showLocationSheet(context),
              semanticLabel: locState.hasLocation
                  ? 'Current location ${locState.displayLabel}. Tap to update.'
                  : 'Set your current location',
              excludeChildSemantics: true,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: context.qfSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.qfBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (locState.isLoading)
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.qfAccentText,
                        ),
                      )
                    else
                      Icon(
                        locState.hasLocation
                            ? Icons.location_on_rounded
                            : Icons.my_location_rounded,
                        size: 16,
                        color: context.qfAccentText,
                      ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        locState.isLoading ? 'Detecting...' : locState.displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.qfTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: context.qfTextSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (showThemeInline) ...[
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(themeProvider.notifier).toggleTheme();
            },
            style: IconButton.styleFrom(
              backgroundColor: context.qfSurface,
              side: BorderSide(color: context.qfBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 19,
              color: context.qfTextPrimary,
            ),
          ),
          const SizedBox(width: 8),
        ],
        QFPressable(
          onTap: () => auth.isAuthenticated ? context.go('/profile') : context.push('/auth/login'),
          semanticLabel: auth.isAuthenticated ? 'View profile and orders' : 'Sign in',
          excludeChildSemantics: true,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: context.qfPrimaryCtaBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                auth.isAuthenticated && initials.isNotEmpty ? initials : 'Sign In',
                style: AppTypography.button(color: context.qfPrimaryCtaFg, size: 12.5),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroBentoCluster(
    BuildContext context, {
    required bool isDark,
    required bool isWide,
    required UserLocationState locState,
    required List<BrandModel> brands,
  }) {
    final heroMainCard = QFBentoTile(
      tone: QFBentoTone.elevated,
      borderRadius: 24,
      padding: EdgeInsets.all(isWide ? 24 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const KaptonLogoMark(size: 36),
                  const SizedBox(width: 9),
                  KaptonWordmark(fontSize: 22, dark: isDark),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: context.qfSurfaceMuted,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: context.qfBorder),
                ),
                child: Text(
                  '₹0 Advance • 180-Day Warranty',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.qfSuccessText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              'Phone broken?\nFixed at your door in 30 mins.',
              style: AppTypography.display(dark: isDark).copyWith(
                fontSize: isWide ? 32 : 25,
                height: 1.12,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildInlineSearchInput(context, isDark),
          if (_rawQuery.isNotEmpty) ...[
            const SizedBox(height: 10),
            _InlineSearchResults(
              rawQuery: _rawQuery,
              debouncedQuery: _debouncedQuery,
              brands: brands,
              onPickModel: _startModelFlow,
              onPickBrand: _startBrandFlow,
              onBrowseAll: () => _startCategoryFlow(null),
            ),
          ] else if (isWide) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _HeroQuickChip(
                  icon: Icons.smartphone_outlined,
                  label: 'Screen Glass',
                  isDark: isDark,
                  onTap: () => _startCategoryFlow('SCREEN'),
                ),
                _HeroQuickChip(
                  icon: Icons.battery_charging_full_rounded,
                  label: 'Battery Swap',
                  isDark: isDark,
                  onTap: () => _startCategoryFlow('BATTERY'),
                ),
                _HeroQuickChip(
                  icon: Icons.build_circle_outlined,
                  label: 'Browse All OEMs',
                  isDark: isDark,
                  accent: true,
                  onTap: () => _startCategoryFlow(null),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    final expressBentoCard = QFBentoTile(
      tone: QFBentoTone.obsidian,
      borderRadius: 20,
      padding: const EdgeInsets.all(18),
      tag: 'DOORSTEP LAB VAN',
      cornerWidget: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const QFAnimatedPulse(size: 6, glowRadius: 8, color: AppColors.successTextDark),
            const SizedBox(width: 6),
            Text(
              'LIVE',
              style: AppTypography.mono(
                dark: true,
                color: AppColors.successTextDark,
                size: 9.5,
              ),
            ),
          ],
        ),
      ),
      onTap: () => _showLocationSheet(context),
      semanticLabel: 'Doorstep Express Dispatch in 30 minutes. Tap to update area.',
      excludeChildSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '30m',
                style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                  letterSpacing: -1.0,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ESD Van Dispatch',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.my_location_rounded, size: 13, color: AppColors.darkTextSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  locState.hasLocation
                      ? 'Zone: ${locState.displayLabel}'
                      : 'Tap to auto-detect service zone',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.darkTextSecondary,
                  ),
                ),
              ),
              const Icon(Icons.arrow_outward_rounded, size: 15, color: AppColors.accent),
            ],
          ),
        ],
      ),
    );

    final statsPairRow = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: QFBentoTile(
              tone: QFBentoTone.subtle,
              borderRadius: 18,
              padding: const EdgeInsets.all(14),
              tag: 'QC PROTOCOL',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '42-Point',
                    style: AppTypography.title(dark: isDark).copyWith(fontSize: 19),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pre & post scan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption(dark: isDark),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: QFBentoTile(
              tone: QFBentoTone.accent,
              borderRadius: 18,
              padding: const EdgeInsets.all(14),
              tag: 'ZERO ADVANCE',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '₹0 Upfront',
                    style: AppTypography.title(
                      dark: isDark,
                      color: context.qfAccentText,
                    ).copyWith(fontSize: 19),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pay post-check',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption(dark: isDark),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 780) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: heroMainCard),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    expressBentoCard,
                    const SizedBox(height: 12),
                    statsPairRow,
                  ],
                ),
              ),
            ],
          );
        }
        return heroMainCard;
      },
    );
  }

  Widget _buildActiveOrderBanner(BuildContext context, dynamic booking, bool isDark) {
    final orderId = (booking['bookingNumber'] ?? booking['id'] ?? '').toString();
    final device = '${booking['brand'] ?? ''} ${booking['deviceModel'] ?? 'Device'}'.trim();
    return QFPressable(
      onTap: () {
        if (orderId.isNotEmpty) {
          context.push('/track-repair/$orderId');
        } else {
          context.go('/orders');
        }
      },
      semanticLabel: 'Active repair for $device, tap to track live progress',
      excludeChildSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.accent, width: 1.2),
        ),
        child: Row(
          children: [
            const QFAnimatedPulse(size: 8, glowRadius: 12, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active Repair: $device',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Tap to track technician & status',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.accent),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineSearchInput(BuildContext context, bool isDark) {
    return TextField(
      controller: _searchCtrl,
      focusNode: _searchFocusNode,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: AppTypography.bodyMedium(dark: isDark),
      decoration: InputDecoration(
        hintText: 'Type your phone (e.g. iPhone 15, S24, OnePlus)',
        prefixIcon: Icon(Icons.search_rounded, color: context.qfTextSecondary, size: 22),
        suffixIcon: _rawQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: _clearSearch,
                icon: Icon(Icons.close_rounded, color: context.qfTextSecondary, size: 20),
              )
            : null,
      ),
    );
  }

  Widget _buildVisibleBrandGrid(BuildContext context, List<BrandModel> brands, bool isDark) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final cols = (constraints.maxWidth < 290 || textScale >= 1.55) ? 2 : 3;
        final isWideCard = constraints.maxWidth >= 680;
        const spacing = 10.0;
        final itemWidth = (constraints.maxWidth - (spacing * (cols - 1))) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            ...brands.map(
              (brand) => SizedBox(
                width: itemWidth,
                child: QFPressable(
                  onTap: () => _startBrandFlow(brand),
                  semanticLabel: 'Repair ${brand.name} phone',
                  excludeChildSemantics: true,
                  child: _HoverTileSurface(
                    borderRadius: 16,
                    padding: EdgeInsets.symmetric(
                      horizontal: isWideCard ? 14 : 8,
                      vertical: isWideCard ? 12 : 9,
                    ),
                    constraints: BoxConstraints(minHeight: isWideCard ? 86 : 112),
                    child: isWideCard
                        ? Row(
                            children: [
                              Container(
                                width: 112,
                                height: 62,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: context.qfBorder),
                                ),
                                child: _buildBrandAssetOrNetwork(brand, cacheWidth: 320),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  brand.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'SpaceGrotesk',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: context.qfTextPrimary,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, color: context.qfTextSecondary, size: 20),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: double.infinity,
                                height: 62,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: context.qfBorder),
                                ),
                                child: _buildBrandAssetOrNetwork(brand, cacheWidth: 320),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                brand.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfTextPrimary,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
            // 9th Tile: All 21 Brands
            SizedBox(
              width: itemWidth,
              child: QFPressable(
                onTap: () => _startCategoryFlow(null),
                semanticLabel: 'Browse all 21 supported brands',
                excludeChildSemantics: true,
                child: _HoverTileSurface(
                  borderRadius: 16,
                  padding: EdgeInsets.symmetric(
                    horizontal: isWideCard ? 14 : 8,
                    vertical: isWideCard ? 12 : 9,
                  ),
                  constraints: BoxConstraints(minHeight: isWideCard ? 86 : 112),
                  backgroundColor: context.qfSubtle,
                  child: isWideCard
                      ? Row(
                          children: [
                            Container(
                              width: 112,
                              height: 62,
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: isDark ? 0.18 : 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
                              ),
                              child: Icon(Icons.apps_rounded, color: context.qfAccentText, size: 28),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                'All 21 Brands',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfAccentText,
                                ),
                              ),
                            ),
                            Icon(Icons.arrow_forward_rounded, color: context.qfAccentText, size: 20),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: double.infinity,
                              height: 62,
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: isDark ? 0.18 : 0.12),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
                              ),
                              child: Icon(Icons.apps_rounded, color: context.qfAccentText, size: 28),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'All 21',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: context.qfAccentText,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBrandAssetOrNetwork(BrandModel brand, {int cacheWidth = 320}) {
    return Image.asset(
      brand.assetPath,
      fit: BoxFit.contain,
      cacheWidth: cacheWidth,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) {
        if (brand.logoUrl != null && brand.logoUrl!.startsWith('http')) {
          return CachedNetworkImage(
            imageUrl: brand.logoUrl!,
            fit: BoxFit.contain,
            memCacheWidth: cacheWidth,
            errorWidget: (_, __, ___) => Center(
              child: Text(
                brand.name[0],
                style: AppTypography.subtitle(color: AppColors.primary),
              ),
            ),
          );
        }
        return Center(
          child: Text(
            brand.name[0],
            style: AppTypography.subtitle(color: AppColors.primary),
          ),
        );
      },
    );
  }

  Widget _buildUnifiedRepairGrid(
    BuildContext context,
    List<RepairServiceModel> popularServices,
    bool isDark,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 720 ? 3 : 2;
        const spacing = 10.0;
        final width = (constraints.maxWidth - (spacing * (cols - 1))) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: _repairIssues.map((issue) {
            final category = issue['category'] as String;
            final title = issue['title'] as String;
            final subtitle = issue['subtitle'] as String;
            final price = _priceForIssue(category, issue['fallbackPrice'] as String, popularServices);
            final icon = issue['icon'] as IconData;

            return SizedBox(
              width: width,
              child: QFPressable(
                onTap: () => _startCategoryFlow(category),
                semanticLabel: '$title, $subtitle, $price',
                excludeChildSemantics: true,
                child: _HoverTileSurface(
                  borderRadius: 16,
                  constraints: const BoxConstraints(minHeight: 118),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: context.qfSurfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: context.qfBorder),
                            ),
                            child: Icon(icon, size: 18, color: context.qfTextPrimary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: context.qfAccentSurface,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: context.qfAccentBorder),
                                ),
                                child: Text(
                                  price,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.mono(
                                    dark: isDark,
                                    color: context.qfAccentText,
                                    size: 10,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: context.qfTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption(dark: isDark),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildPromiseFooter(BuildContext context, bool isDark) {
    return Row(
      children: [
        const Expanded(
          child: QFBentoTile(
            tone: QFBentoTone.obsidian,
            borderRadius: 16,
            padding: EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            child: _GuaranteeColumn(title: '30 Mins', subtitle: 'Doorstep arrival', isDark: true, accent: true),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: QFBentoTile(
            tone: QFBentoTone.elevated,
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            child: _GuaranteeColumn(title: '180 Days', subtitle: 'Parts warranty', isDark: isDark),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: QFBentoTile(
            tone: QFBentoTone.subtle,
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            child: _GuaranteeColumn(title: 'Pay Late', subtitle: 'Only after test', isDark: isDark),
          ),
        ),
      ],
    );
  }
}

class _HeroQuickChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final bool accent;
  final VoidCallback onTap;

  const _HeroQuickChip({
    required this.icon,
    required this.label,
    required this.isDark,
    this.accent = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return QFPressable(
      onTap: onTap,
      semanticLabel: label,
      excludeChildSemantics: true,
      enforceMinTapTarget: true,
      focusBorderRadius: 11,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: accent ? context.qfAccentSurface : context.qfSurfaceMuted,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: accent ? context.qfAccentBorder : context.qfBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: accent ? context.qfAccentText : context.qfTextPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: accent ? context.qfAccentText : context.qfTextPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuaranteeColumn extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isDark;
  final bool accent;

  const _GuaranteeColumn({
    required this.title,
    required this.subtitle,
    required this.isDark,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: accent
                  ? AppColors.accent
                  : (isDark ? AppColors.darkTextPrimary : context.qfTextPrimary),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption(dark: isDark).copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _HoverTileSurface extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final BoxConstraints? constraints;
  final Color? backgroundColor;

  const _HoverTileSurface({
    required this.child,
    this.borderRadius = 16,
    this.padding = const EdgeInsets.all(14),
    this.constraints,
    this.backgroundColor,
  });

  @override
  State<_HoverTileSurface> createState() => _HoverTileSurfaceState();
}

class _HoverTileSurfaceState extends State<_HoverTileSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (event) {
        if (event.kind != PointerDeviceKind.mouse) return;
        if (mounted && !_hovered) setState(() => _hovered = true);
      },
      onExit: (event) {
        if (event.kind != PointerDeviceKind.mouse) return;
        if (mounted && _hovered) setState(() => _hovered = false);
      },
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        constraints: widget.constraints,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? context.qfCard,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: _hovered ? AppColors.accent.withValues(alpha: 0.78) : context.qfBorder,
            width: 1,
          ),
          boxShadow: (_hovered && !isDark)
              ? [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}

class _InlineSearchResults extends ConsumerWidget {
  final String rawQuery;
  final String debouncedQuery;
  final List<BrandModel> brands;
  final ValueChanged<DeviceModel> onPickModel;
  final ValueChanged<BrandModel> onPickBrand;
  final VoidCallback onBrowseAll;

  const _InlineSearchResults({
    required this.rawQuery,
    required this.debouncedQuery,
    required this.brands,
    required this.onPickModel,
    required this.onPickBrand,
    required this.onBrowseAll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.qfIsDark;
    final matchingBrands = brands
        .where((b) =>
            b.name.toLowerCase().contains(rawQuery) ||
            (b.subtitle?.toLowerCase().contains(rawQuery) ?? false))
        .take(4)
        .toList();

    final modelsAsync = debouncedQuery.isNotEmpty
        ? ref.watch(modelSearchProvider(debouncedQuery))
        : const AsyncValue<List<DeviceModel>>.data([]);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.qfSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.qfBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (matchingBrands.isNotEmpty) ...[
            Text(
              'Brands',
              style: AppTypography.caption(dark: isDark).copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: matchingBrands
                  .map(
                    (b) => QFPressable(
                      onTap: () => onPickBrand(b),
                      semanticLabel: 'Browse all ${b.name} phones',
                      excludeChildSemantics: true,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: context.qfCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.qfBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 44,
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: context.qfBorder),
                              ),
                              child: Image.asset(
                                b.assetPath,
                                fit: BoxFit.contain,
                                cacheWidth: 140,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Text(
                                    b.name[0],
                                    style: AppTypography.caption(color: AppColors.primary),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${b.name} →',
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: context.qfTextPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          modelsAsync.when(
            loading: () => const Column(
              children: [
                QFShimmer(width: double.infinity, height: 58, borderRadius: 12),
                SizedBox(height: 8),
                QFShimmer(width: double.infinity, height: 58, borderRadius: 12),
              ],
            ),
            error: (_, __) => TextButton(
              onPressed: onBrowseAll,
              child: const Text('Browse all 21 brands →'),
            ),
            data: (models) {
              if (models.isEmpty && matchingBrands.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'No phone found for "$rawQuery".',
                          style: AppTypography.body(dark: isDark),
                        ),
                      ),
                      TextButton(
                        onPressed: onBrowseAll,
                        child: const Text('See All Brands →'),
                      ),
                    ],
                  ),
                );
              }
              if (models.isEmpty) return const SizedBox.shrink();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Matching Phones',
                    style: AppTypography.caption(dark: isDark).copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  ...models.take(6).map(
                        (m) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: QFPressable(
                            onTap: () => onPickModel(m),
                            semanticLabel: 'Repair ${m.brandName ?? ''} ${m.name}',
                            excludeChildSemantics: true,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 68),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: context.qfCard,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: context.qfBorder),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 50,
                                    height: 56,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: context.qfBorder),
                                    ),
                                    child: m.imageUrl != null && m.imageUrl!.startsWith('http')
                                        ? CachedNetworkImage(
                                            imageUrl: m.imageUrl!,
                                            fit: BoxFit.contain,
                                            memCacheWidth: 160,
                                            errorWidget: (_, __, ___) => const Icon(
                                              Icons.smartphone_rounded,
                                              color: AppColors.primary,
                                              size: 22,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.smartphone_rounded,
                                            color: AppColors.primary,
                                            size: 22,
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'SpaceGrotesk',
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: context.qfTextPrimary,
                                          ),
                                        ),
                                        Text(
                                          m.brandName ?? m.series ?? 'Genuine Parts Ready',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.caption(dark: isDark),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (m.startingPrice != null && m.startingPrice! > 0)
                                    Text(
                                      '₹${m.startingPrice!.toInt()}+',
                                      style: AppTypography.mono(
                                        dark: isDark,
                                        color: context.qfAccentText,
                                        size: 11,
                                      ),
                                    ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.chevron_right_rounded, color: context.qfTextSecondary),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TrendingPhonesStrip extends StatelessWidget {
  final List<DeviceModel> models;
  final ValueChanged<DeviceModel> onSelectModel;

  const _TrendingPhonesStrip({
    required this.models,
    required this.onSelectModel,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Semantics(
            header: true,
            child: Text(
              'Trending Phones Fixed Today',
              style: AppTypography.title(dark: isDark).copyWith(fontSize: 16.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 106,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            physics: qfScrollPhysics,
            itemCount: models.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final m = models[index];
              final priceStr = m.startingPrice != null && m.startingPrice! > 0
                  ? 'From ₹${m.startingPrice!.toInt()}'
                  : (m.brandName ?? 'OEM Lab');
              return QFPressable(
                onTap: () => onSelectModel(m),
                semanticLabel: '${m.name}, $priceStr, tap to book',
                excludeChildSemantics: true,
                child: _HoverTileSurface(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(10),
                  constraints: const BoxConstraints(minWidth: 212, minHeight: 104),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 60,
                        height: 78,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.qfBorder),
                        ),
                        child: m.imageUrl != null && m.imageUrl!.startsWith('http')
                            ? CachedNetworkImage(
                                imageUrl: m.imageUrl!,
                                fit: BoxFit.contain,
                                memCacheWidth: 180,
                                memCacheHeight: 220,
                                errorWidget: (_, __, ___) => const Icon(
                                  Icons.smartphone_rounded,
                                  color: AppColors.primary,
                                  size: 24,
                                ),
                              )
                            : const Icon(
                                Icons.smartphone_rounded,
                                color: AppColors.primary,
                                size: 24,
                              ),
                      ),
                      const SizedBox(width: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 124),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                                color: context.qfTextPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              priceStr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                dark: isDark,
                                color: context.qfAccentText,
                                size: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RealLocationSheet extends ConsumerStatefulWidget {
  const _RealLocationSheet();

  @override
  ConsumerState<_RealLocationSheet> createState() => _RealLocationSheetState();
}

class _RealLocationSheetState extends ConsumerState<_RealLocationSheet> {
  final _manualCtrl = TextEditingController();

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _detectNow() async {
    HapticFeedback.lightImpact();
    final ok = await ref.read(userLocationProvider.notifier).detectCurrentLocation();
    if (!mounted) return;
    if (ok) {
      final loc = ref.read(userLocationProvider);
      ref.read(bookingFlowProvider.notifier).updateAddress(
            city: loc.city,
            pincode: loc.postalCode,
            streetAddress: loc.street,
          );
      Navigator.pop(context);
    }
  }

  Future<void> _saveManual() async {
    final text = _manualCtrl.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    await ref.read(userLocationProvider.notifier).setManualLocation(text);
    if (!mounted) return;
    final loc = ref.read(userLocationProvider);
    ref.read(bookingFlowProvider.notifier).updateAddress(
          city: loc.city,
          pincode: loc.postalCode,
          streetAddress: loc.street,
        );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final locState = ref.watch(userLocationProvider);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      decoration: BoxDecoration(
        color: context.qfSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: context.qfBorder)),
      ),
      child: SafeArea(
        top: false,
        child: QFResponsiveContainer(
          maxWidth: 640,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.qfBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your Current Location',
                              style: AppTypography.title(dark: isDark),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              locState.hasLocation
                                  ? 'Saved: ${locState.displayLabel}'
                                  : 'Allow location access or type your city & pincode',
                              style: AppTypography.caption(dark: isDark),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: context.qfTextSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                QFButton(
                  label: locState.isLoading
                      ? 'Detecting Current Location...'
                      : 'Use My Current Location',
                  prefixIcon: Icons.my_location_rounded,
                  isLoading: locState.isLoading,
                  variant: QFButtonVariant.primary,
                  onPressed: locState.isLoading ? null : _detectNow,
                ),
                if (locState.errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.qfErrorText.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.qfErrorText.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        locState.errorMessage!,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.qfErrorText,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(child: Divider(color: context.qfDivider)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'OR ENTER MANUALLY',
                        style: AppTypography.mono(
                          dark: isDark,
                          color: context.qfTextSecondary,
                          size: 10,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: context.qfDivider)),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _manualCtrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _saveManual(),
                  style: AppTypography.bodyMedium(dark: isDark),
                  decoration: InputDecoration(
                    labelText: 'Area, City or Pincode',
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    hintText: 'e.g. Bandra West, Mumbai 400050',
                    prefixIcon: Icon(Icons.location_on_outlined, color: context.qfTextSecondary),
                  ),
                ),
                const SizedBox(height: 12),
                QFButton(
                  label: 'Save Location',
                  variant: QFButtonVariant.secondary,
                  onPressed: _saveManual,
                ),
                if (locState.hasLocation) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () async {
                      await ref.read(userLocationProvider.notifier).clearLocation();
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Clear Saved Location'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
