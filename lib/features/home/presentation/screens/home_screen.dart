import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quickfix/core/constants/app_colors.dart';
import 'package:quickfix/core/constants/app_typography.dart';
import 'package:quickfix/core/theme/theme_provider.dart';
import 'package:quickfix/core/widgets/qf_animated_pulse.dart';
import 'package:quickfix/core/widgets/qf_error_view.dart';
import 'package:quickfix/core/widgets/qf_pressable.dart';
import 'package:quickfix/core/widgets/qf_responsive.dart';
import 'package:quickfix/core/widgets/qf_shimmer.dart';
import 'package:quickfix/features/auth/presentation/controllers/auth_controller.dart';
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
  String _selectedLocation = 'Indiranagar, Bengaluru';
  String _shortArea = 'Indiranagar';
  String _etaMins = '30m';
  String _techSummary = '14 Techs live • 30-min arrival';

  static const _featuredModules = [
    {
      'code': 'MOD 01',
      'title': 'Display & OLED',
      'subtitle': '120Hz TrueTone Calibrated Glass',
      'price': 'From ₹1,499',
      'category': 'SCREEN',
      'icon': Icons.smartphone_outlined,
    },
    {
      'code': 'MOD 02',
      'title': 'OEM Battery',
      'subtitle': 'Zero-Cycle 100% Cell Health',
      'price': 'From ₹799',
      'category': 'BATTERY',
      'icon': Icons.battery_charging_full_rounded,
    },
  ];

  static const _compactModules = [
    {
      'code': 'MOD 03',
      'title': 'Charging Port',
      'subtitle': 'USB-C & Fast Charge',
      'price': 'From ₹699',
      'category': 'CHARGING',
      'icon': Icons.usb_rounded,
    },
    {
      'code': 'MOD 04',
      'title': 'Back Glass',
      'subtitle': 'Factory Laser Seal',
      'price': 'From ₹1,199',
      'category': 'BODY',
      'icon': Icons.flip_to_back_rounded,
    },
    {
      'code': 'MOD 05',
      'title': 'Camera & Lens',
      'subtitle': 'OIS & Sapphire Glass',
      'price': 'From ₹1,499',
      'category': 'CAMERA',
      'icon': Icons.camera_alt_outlined,
    },
    {
      'code': 'MOD 06',
      'title': 'Speaker & Mic',
      'subtitle': 'Acoustic Mesh Clean',
      'price': 'From ₹599',
      'category': 'AUDIO',
      'icon': Icons.graphic_eq_rounded,
    },
  ];

  void _startCategoryFlow(String? category) {
    HapticFeedback.lightImpact();
    ref.read(bookingFlowProvider.notifier).startWithCategory(category);
    context.push('/select-brand');
  }

  void _startBrandFlow(BrandModel brand) {
    HapticFeedback.lightImpact();
    final controller = ref.read(bookingFlowProvider.notifier);
    controller.resetDraft();
    controller.selectBrand(brand.id, brand.name);
    context.push('/select-model');
  }

  void _startModelFlow(DeviceModel model) {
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

  void _showLocationSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        const locations = [
          {
            'area': 'Indiranagar, Bengaluru',
            'short': 'Indiranagar',
            'eta': '30m',
            'sub': '14 Techs live • 30-min arrival',
          },
          {
            'area': 'Koramangala, Bengaluru',
            'short': 'Koramangala',
            'eta': '25m',
            'sub': '18 Techs live • 25-min arrival',
          },
          {
            'area': 'HSR Layout, Bengaluru',
            'short': 'HSR Layout',
            'eta': '30m',
            'sub': '12 Techs live • 30-min arrival',
          },
          {
            'area': 'Whitefield, Bengaluru',
            'short': 'Whitefield',
            'eta': '45m',
            'sub': '9 Techs live • 45-min arrival',
          },
          {
            'area': 'Jayanagar, Bengaluru',
            'short': 'Jayanagar',
            'eta': '35m',
            'sub': '15 Techs live • 35-min arrival',
          },
          {
            'area': 'Marathahalli, Bengaluru',
            'short': 'Marathahalli',
            'eta': '30m',
            'sub': '11 Techs live • 30-min arrival',
          },
        ];

        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: BoxDecoration(
            color: ctx.qfSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: ctx.qfBorder)),
          ),
          child: SafeArea(
            top: false,
            child: QFResponsiveContainer(
              maxWidth: 640,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.qfBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DISPATCH HUB',
                                style: AppTypography.mono(
                                  dark: ctx.qfIsDark,
                                  color: ctx.qfAccentText,
                                  size: 10.5,
                                  letterSpacing: 0.9,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Select Service Location',
                                style: AppTypography.title(dark: ctx.qfIsDark),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close_rounded, color: ctx.qfTextSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: qfScrollPhysics,
                      child: Column(
                        children: locations.map((loc) {
                          final area = loc['area']!;
                          final sub = loc['sub']!;
                          final isCur = area == _selectedLocation;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: QFPressable(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                setState(() {
                                  _selectedLocation = area;
                                  _shortArea = loc['short']!;
                                  _etaMins = loc['eta']!;
                                  _techSummary = sub;
                                });
                                Navigator.pop(ctx);
                              },
                              selected: isCur,
                              semanticLabel: '$area, $sub',
                              excludeChildSemantics: true,
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 58),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isCur ? ctx.qfSubtle : ctx.qfCard,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isCur ? AppColors.accent : ctx.qfBorder,
                                    width: isCur ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isCur
                                          ? Icons.radio_button_checked_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      color: isCur ? ctx.qfAccentText : ctx.qfTextSecondary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            area,
                                            style: AppTypography.bodyMedium(dark: ctx.qfIsDark),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            sub,
                                            style: AppTypography.caption(dark: ctx.qfIsDark),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: ctx.qfSubtle,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: ctx.qfBorder),
                                      ),
                                      child: Text(
                                        loc['eta']!,
                                        style: AppTypography.mono(
                                          dark: ctx.qfIsDark,
                                          color: ctx.qfTextPrimary,
                                          size: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSpotlightBrandSearch(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _SpotlightSearchModal(
        onPickBrand: (brand) {
          Navigator.pop(ctx);
          _startBrandFlow(brand);
        },
        onPickModel: (model) {
          Navigator.pop(ctx);
          _startModelFlow(model);
        },
        onBrowseAll: () {
          Navigator.pop(ctx);
          _startCategoryFlow(null);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final brandsAsync = ref.watch(brandsListProvider);
    final popularRepairsAsync = ref.watch(popularRepairsProvider);
    final flagshipsAsync = ref.watch(flagshipModelsProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    return Scaffold(
      backgroundColor: context.qfBg,
      body: SafeArea(
        child: CustomScrollView(
          physics: qfScrollPhysics,
          slivers: [
            // 1. Slim Studio Header
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1120,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: _buildStudioHeader(context, auth),
              ),
            ),

            // 2. Hero Editorial Title & Command Search Bar
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1120,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QFPressable(
                      onTap: () => _showLocationSheet(context),
                      semanticLabel:
                          'Current location $_selectedLocation, arrival $_etaMins. Tap to change.',
                      excludeChildSemantics: true,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: context.qfSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.qfBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const ExcludeSemantics(
                              child: QFAnimatedPulse(
                                size: 7,
                                glowRadius: 12,
                                color: AppColors.accent,
                                showCoreGlow: false,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '$_etaMins • $_shortArea • $_techSummary'.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.mono(
                                  dark: context.qfIsDark,
                                  color: context.qfTextPrimary,
                                  size: 10.5,
                                  letterSpacing: 0.3,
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
                    const SizedBox(height: 12),
                    Semantics(
                      header: true,
                      child: Text(
                        'Precision hardware care.\nAt your door in 30 mins.',
                        style: AppTypography.display(dark: context.qfIsDark).copyWith(
                          fontSize: isWide ? 34 : 27,
                          height: 1.08,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildCommandSearchBar(context),
                  ],
                ),
              ),
            ),

            // 3. Supported Brands Fast-Launch Rail
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1120,
                padding: const EdgeInsets.only(bottom: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'SELECT HARDWARE BRAND',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                dark: context.qfIsDark,
                                color: context.qfTextSecondary,
                                size: 10.5,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          QFPressable(
                            onTap: () => _startCategoryFlow(null),
                            semanticLabel: 'View all 21 brands and 1,619 phone models',
                            excludeChildSemantics: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'ALL 21 BRANDS',
                                    style: AppTypography.mono(
                                      dark: context.qfIsDark,
                                      color: context.qfAccentText,
                                      size: 10.5,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 14,
                                    color: context.qfAccentText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildBrandQuickRail(context, brandsAsync),
                  ],
                ),
              ),
            ),

            // 3B. Flagship Device Cutout Strip (Real Cloudinary Phone Photos)
            if ((flagshipsAsync.valueOrNull ?? const []).isNotEmpty)
              SliverToBoxAdapter(
                child: QFResponsiveContainer(
                  maxWidth: 1120,
                  padding: const EdgeInsets.only(bottom: 22),
                  child: _FlagshipHardwareStrip(
                    models: flagshipsAsync.value!,
                    onSelectModel: _startModelFlow,
                  ),
                ),
              ),

            // 4. Asymmetric Hardware Bento Grid (2 Featured + 4 Compact + 1 Strip)
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1120,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'REPAIR MODULES',
                      style: AppTypography.mono(
                        dark: context.qfIsDark,
                        color: context.qfTextSecondary,
                        size: 10.5,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildBentoGrid(context, isWide),
                  ],
                ),
              ),
            ),

            // 5. Express Doorstep Services (Live Catalog / Pricing)
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1120,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                child: _buildExpressServicesSection(context, popularRepairsAsync, isWide),
              ),
            ),

            // 6. Hardware Lab Telemetry Trust Strip
            SliverToBoxAdapter(
              child: QFResponsiveContainer(
                maxWidth: 1120,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: _buildTelemetryTrustBar(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudioHeader(BuildContext context, dynamic auth) {
    final isDark = context.qfIsDark;
    final showTopActionsInline = MediaQuery.sizeOf(context).width < 840;
    final String initials = auth.isAuthenticated && auth.user?.name != null
        ? auth.user!.name!.trim().isNotEmpty
            ? auth.user!.name!.trim()[0].toUpperCase()
            : 'Q'
        : '';

    return Row(
      children: [
        Expanded(
          child: showTopActionsInline
              ? Text.rich(
                  TextSpan(
                    style: AppTypography.headline(dark: isDark).copyWith(fontSize: 22),
                    children: const [
                      TextSpan(text: 'quickfix'),
                      TextSpan(
                        text: '.',
                        style: TextStyle(color: AppColors.accent),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : Text(
                  'HARDWARE STUDIO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    dark: isDark,
                    color: context.qfTextSecondary,
                    size: 11,
                    letterSpacing: 0.9,
                  ),
                ),
        ),
        const SizedBox(width: 8),
        if (showTopActionsInline) ...[
          IconButton(
            tooltip: isDark ? 'Light Studio Mode' : 'Obsidian Dark Mode',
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
          semanticLabel: auth.isAuthenticated ? 'Account profile' : 'Sign in to account',
          excludeChildSemantics: true,
          child: Container(
            height: 48,
            padding: EdgeInsets.symmetric(horizontal: auth.isAuthenticated ? 14 : 14),
            decoration: BoxDecoration(
              color: context.qfPrimaryCtaBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                auth.isAuthenticated && initials.isNotEmpty ? initials : 'Sign In',
                style: AppTypography.button(
                  color: context.qfPrimaryCtaFg,
                  size: 12.5,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCommandSearchBar(BuildContext context) {
    final isDark = context.qfIsDark;
    return QFPressable(
      onTap: () => _showSpotlightBrandSearch(context),
      semanticLabel: 'Search 1,619 phone models and repair services',
      excludeChildSemantics: true,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: context.qfSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.qfBorder, width: 1),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 20, color: context.qfTextSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Search iPhone 16 Pro, S24 Ultra, OnePlus...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(dark: isDark).copyWith(fontSize: 13.5),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: context.qfSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.qfBorder),
              ),
              child: Text(
                '1,619 MODELS',
                style: AppTypography.mono(
                  dark: isDark,
                  color: context.qfTextPrimary,
                  size: 10,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandQuickRail(BuildContext context, AsyncValue<List<BrandModel>> brandsAsync) {
    return brandsAsync.when(
      loading: () => SizedBox(
        height: 76,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          physics: qfScrollPhysics,
          itemCount: 6,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, __) => const QFShimmer(width: 132, height: 76, borderRadius: 14),
        ),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: QFPressable(
          onTap: () => ref.invalidate(brandsListProvider),
          semanticLabel: 'Tap to retry loading supported phone brands',
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: context.qfSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.qfBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, size: 18, color: context.qfAccentText),
                const SizedBox(width: 10),
                Text('Tap to load supported brands', style: AppTypography.bodyMedium(dark: context.qfIsDark)),
              ],
            ),
          ),
        ),
      ),
      data: (brands) {
        final topBrands = brands.take(12).toList();
        return SizedBox(
          height: 76,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            physics: qfScrollPhysics,
            itemCount: topBrands.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final brand = topBrands[index];
              return QFPressable(
                onTap: () => _startBrandFlow(brand),
                semanticLabel: 'Repair ${brand.name} device',
                excludeChildSemantics: true,
                child: Container(
                  height: 76,
                  constraints: const BoxConstraints(minWidth: 132),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.qfCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.qfBorder, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.qfBorder, width: 1),
                        ),
                        child: Image.asset(
                          brand.assetPath,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) {
                            if (brand.logoUrl != null && brand.logoUrl!.isNotEmpty) {
                              return Image.network(
                                brand.logoUrl!,
                                fit: BoxFit.contain,
                                cacheWidth: 120,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Text(
                                    brand.name.substring(0, 1).toUpperCase(),
                                    style: AppTypography.title(color: AppColors.primary),
                                  ),
                                ),
                              );
                            }
                            return Center(
                              child: Text(
                                brand.name.substring(0, 1).toUpperCase(),
                                style: AppTypography.title(color: AppColors.primary),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            brand.name,
                            style: AppTypography.subtitle(dark: context.qfIsDark).copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            'REPAIR →',
                            style: AppTypography.mono(
                              dark: context.qfIsDark,
                              color: context.qfTextSecondary,
                              size: 9.5,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildBentoGrid(BuildContext context, bool isWide) {
    final isDark = context.qfIsDark;
    return Column(
      children: [
        // Row 1: Two Primary Hardware Modules (50/50 split)
        Row(
          children: [
            Expanded(
              child: _FeaturedBentoModuleCard(
                module: _featuredModules[0],
                highlightCorner: true,
                onTap: () => _startCategoryFlow(_featuredModules[0]['category'] as String),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FeaturedBentoModuleCard(
                module: _featuredModules[1],
                highlightCorner: false,
                onTap: () => _startCategoryFlow(_featuredModules[1]['category'] as String),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Row 2: 4 Compact Modules (4-across desktop / 2x2 mobile)
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 680 ? 4 : 2;
            const spacing = 10.0;
            final cardWidth = (constraints.maxWidth - (spacing * (cols - 1))) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: _compactModules.map((mod) {
                return SizedBox(
                  width: cardWidth,
                  child: _CompactBentoModuleCard(
                    module: mod,
                    onTap: () => _startCategoryFlow(mod['category'] as String),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 10),

        // Row 3: Logic Board & 32-Point Hardware Diagnostic Strip
        QFPressable(
          onTap: () => _startCategoryFlow('WATER'),
          semanticLabel: 'Logic Board and 32-Point Hardware Diagnostic, starting at 999 rupees',
          excludeChildSemantics: true,
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: context.qfCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.qfBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.qfSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.qfBorder),
                  ),
                  child: Icon(
                    Icons.memory_rounded,
                    size: 20,
                    color: context.qfTextPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MOD 07 • DIAGNOSTIC & LIQUID CARE',
                        style: AppTypography.mono(
                          dark: isDark,
                          color: context.qfAccentText,
                          size: 10,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Logic Board, Face ID & 32-Point Lab Checkup',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle(dark: isDark).copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: context.qfSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: context.qfBorder),
                  ),
                  child: Text(
                    'BOOK →',
                    style: AppTypography.mono(
                      dark: isDark,
                      color: context.qfTextPrimary,
                      size: 10.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpressServicesSection(
    BuildContext context,
    AsyncValue<List<RepairServiceModel>> popularAsync,
    bool isWide,
  ) {
    final isDark = context.qfIsDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TRANSPARENT PRICING',
                    style: AppTypography.mono(
                      dark: isDark,
                      color: context.qfTextSecondary,
                      size: 10.5,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    header: true,
                    child: Text(
                      'Express Doorstep Repairs',
                      style: AppTypography.title(dark: isDark),
                    ),
                  ),
                ],
              ),
            ),
            QFPressable(
              onTap: () => _startCategoryFlow(null),
              semanticLabel: 'Compare all repair prices',
              excludeChildSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                child: Text(
                  'CONFIGURE DEVICE →',
                  style: AppTypography.mono(
                    dark: isDark,
                    color: context.qfAccentText,
                    size: 10.5,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        popularAsync.when(
          loading: () => const Column(
            children: [
              QFShimmer(width: double.infinity, height: 76, borderRadius: 14),
              SizedBox(height: 8),
              QFShimmer(width: double.infinity, height: 76, borderRadius: 14),
            ],
          ),
          error: (e, _) => QFErrorView(
            title: 'Could not load repair rates',
            message: 'Tap below to refresh live parts pricing.',
            onRetry: () => ref.invalidate(popularRepairsProvider),
          ),
          data: (services) {
            final top = services.take(isWide ? 4 : 4).toList();
            return LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 680 ? 2 : 1;
                const spacing = 10.0;
                final width = (constraints.maxWidth - (spacing * (cols - 1))) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: top.map((s) {
                    return SizedBox(
                      width: width,
                      child: QFPressable(
                        onTap: () => _startCategoryFlow(s.category),
                        semanticLabel: '${s.name}, ${s.priceDisplay}, tap to book',
                        excludeChildSemantics: true,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 74),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: context.qfCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.qfBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: context.qfSubtle,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: context.qfBorder),
                                ),
                                child: Icon(s.iconData, size: 20, color: context.qfTextPrimary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.subtitle(dark: isDark).copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${s.estimatedTime ?? '30 min'} • ${s.warrantyPeriod ?? '180-day warranty'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption(dark: isDark),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    s.priceDisplay,
                                    style: AppTypography.price(dark: isDark, size: 15.5),
                                  ),
                                  if (s.mrpDisplay != null && !s.isPriceOnInspection)
                                    Text(
                                      s.mrpDisplay!,
                                      style: AppTypography.mono(
                                        dark: isDark,
                                        color: context.qfTextSecondary,
                                        size: 10.5,
                                        weight: FontWeight.w400,
                                      ).copyWith(decoration: TextDecoration.lineThrough),
                                    ),
                                ],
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
          },
        ),
      ],
    );
  }

  Widget _buildTelemetryTrustBar(BuildContext context) {
    final isDark = context.qfIsDark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: context.qfSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.qfBorder),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _TelemetryStatCell(
              metric: '30 MIN',
              label: 'Doorstep Arrival',
              isDark: isDark,
              highlightAccent: true,
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.qfDivider),
            _TelemetryStatCell(
              metric: '180 DAYS',
              label: 'Parts Warranty',
              isDark: isDark,
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.qfDivider),
            _TelemetryStatCell(
              metric: '₹0',
              label: 'Upfront Advance',
              isDark: isDark,
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedBentoModuleCard extends StatelessWidget {
  final Map<String, dynamic> module;
  final bool highlightCorner;
  final VoidCallback onTap;

  const _FeaturedBentoModuleCard({
    required this.module,
    required this.highlightCorner,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final code = module['code'] as String;
    final title = module['title'] as String;
    final subtitle = module['subtitle'] as String;
    final price = module['price'] as String;
    final icon = module['icon'] as IconData;

    return QFPressable(
      onTap: onTap,
      semanticLabel: '$title, $subtitle, $price',
      excludeChildSemantics: true,
      child: _HoverBentoShell(
        borderRadius: 18,
        constraints: const BoxConstraints(minHeight: 158),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  code,
                  style: AppTypography.mono(
                    dark: isDark,
                    color: highlightCorner ? context.qfAccentText : context.qfTextSecondary,
                    size: 10,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.qfSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.qfBorder),
                  ),
                  child: Icon(icon, size: 18, color: context.qfTextPrimary),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.title(dark: isDark).copyWith(fontSize: 17),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption(dark: isDark),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    price,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      dark: isDark,
                      color: context.qfTextPrimary,
                      size: 11.5,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_outward_rounded,
                  size: 16,
                  color: highlightCorner ? context.qfAccentText : context.qfTextSecondary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactBentoModuleCard extends StatelessWidget {
  final Map<String, dynamic> module;
  final VoidCallback onTap;

  const _CompactBentoModuleCard({required this.module, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final title = module['title'] as String;
    final subtitle = module['subtitle'] as String;
    final price = module['price'] as String;
    final icon = module['icon'] as IconData;

    return QFPressable(
      onTap: onTap,
      semanticLabel: '$title, $subtitle, $price',
      excludeChildSemantics: true,
      child: _HoverBentoShell(
        borderRadius: 16,
        constraints: const BoxConstraints(minHeight: 112),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: context.qfSubtle,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: context.qfBorder),
                  ),
                  child: Icon(icon, size: 17, color: context.qfTextPrimary),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    price,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTypography.mono(
                      dark: isDark,
                      color: context.qfTextPrimary,
                      size: 10.5,
                      letterSpacing: -0.3,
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
              style: AppTypography.subtitle(dark: isDark).copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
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
    );
  }
}

class _TelemetryStatCell extends StatelessWidget {
  final String metric;
  final String label;
  final bool isDark;
  final bool highlightAccent;

  const _TelemetryStatCell({
    required this.metric,
    required this.label,
    required this.isDark,
    this.highlightAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: MergeSemantics(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              metric,
              style: AppTypography.mono(
                dark: isDark,
                color: highlightAccent
                    ? (isDark ? AppColors.accent : AppColors.accentAccessibleLight)
                    : context.qfTextPrimary,
                size: 14.5,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption(dark: isDark).copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoverBentoShell extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final BoxConstraints? constraints;

  const _HoverBentoShell({
    required this.child,
    this.borderRadius = 16,
    this.padding = const EdgeInsets.all(14),
    this.constraints,
  });

  @override
  State<_HoverBentoShell> createState() => _HoverBentoShellState();
}

class _HoverBentoShellState extends State<_HoverBentoShell> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        if (mounted && !_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (mounted && _hovered) setState(() => _hovered = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        constraints: widget.constraints,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: context.qfCard,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: _hovered ? AppColors.accent : context.qfBorder,
            width: 1,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

class _FlagshipHardwareStrip extends StatelessWidget {
  final List<DeviceModel> models;
  final ValueChanged<DeviceModel> onSelectModel;

  const _FlagshipHardwareStrip({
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
          child: Text(
            'POPULAR HARDWARE • 1-TAP CONFIGURE',
            style: AppTypography.mono(
              dark: isDark,
              color: context.qfTextSecondary,
              size: 10.5,
              letterSpacing: 0.85,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 92,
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
                semanticLabel: '${m.name}, $priceStr, configure repair',
                excludeChildSemantics: true,
                child: _HoverBentoShell(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(10),
                  constraints: const BoxConstraints(minWidth: 196, minHeight: 92),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 52,
                        height: 68,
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
                                memCacheWidth: 140,
                                memCacheHeight: 160,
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
                        constraints: const BoxConstraints(maxWidth: 126),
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
                                fontSize: 13.5,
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

class _SpotlightSearchModal extends ConsumerStatefulWidget {
  final ValueChanged<BrandModel> onPickBrand;
  final ValueChanged<DeviceModel> onPickModel;
  final VoidCallback onBrowseAll;

  const _SpotlightSearchModal({
    required this.onPickBrand,
    required this.onPickModel,
    required this.onBrowseAll,
  });

  @override
  ConsumerState<_SpotlightSearchModal> createState() => _SpotlightSearchModalState();
}

class _SpotlightSearchModalState extends ConsumerState<_SpotlightSearchModal> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _debouncedQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _handleQueryChange(String val) {
    final trimmed = val.trim();
    setState(() => _query = trimmed.toLowerCase());
    _debounce?.cancel();
    if (trimmed.isEmpty) {
      setState(() => _debouncedQuery = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _debouncedQuery != trimmed) {
        setState(() => _debouncedQuery = trimmed);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final brandsAsync = ref.watch(brandsListProvider);
    final modelsAsync = _debouncedQuery.isNotEmpty
        ? ref.watch(modelSearchProvider(_debouncedQuery))
        : const AsyncValue<List<DeviceModel>>.data([]);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      decoration: BoxDecoration(
        color: context.qfSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: context.qfBorder)),
      ),
      child: SafeArea(
        top: false,
        child: QFResponsiveContainer(
          maxWidth: 720,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                    child: TextField(
                      controller: _ctrl,
                      autofocus: true,
                      onChanged: _handleQueryChange,
                      style: AppTypography.bodyMedium(dark: isDark),
                      decoration: InputDecoration(
                        hintText: 'Search iPhone 16 Pro, S24 Ultra, Nord, POCO...',
                        prefixIcon: Icon(Icons.search_rounded, color: context.qfTextSecondary),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear search',
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                onPressed: () {
                                  _ctrl.clear();
                                  _handleQueryChange('');
                                },
                                icon: Icon(Icons.clear_rounded, size: 18, color: context.qfTextSecondary),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Close search',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: context.qfTextSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: _debouncedQuery.isNotEmpty
                    ? _buildModelResults(context, isDark, modelsAsync, brandsAsync)
                    : _buildBrandDirectory(context, isDark, brandsAsync),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModelResults(
    BuildContext context,
    bool isDark,
    AsyncValue<List<DeviceModel>> modelsAsync,
    AsyncValue<List<BrandModel>> brandsAsync,
  ) {
    return modelsAsync.when(
      loading: () => const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          QFShimmer(width: double.infinity, height: 64, borderRadius: 12),
          SizedBox(height: 8),
          QFShimmer(width: double.infinity, height: 64, borderRadius: 12),
          SizedBox(height: 8),
          QFShimmer(width: double.infinity, height: 64, borderRadius: 12),
        ],
      ),
      error: (_, __) => _buildBrandDirectory(context, isDark, brandsAsync),
      data: (models) {
        final matchingBrands = (brandsAsync.valueOrNull ?? [])
            .where((b) =>
                b.name.toLowerCase().contains(_query) ||
                (b.subtitle?.toLowerCase().contains(_query) ?? false))
            .toList();

        if (models.isEmpty && matchingBrands.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'No exact match for "$_debouncedQuery".',
                    style: AppTypography.bodyMedium(dark: isDark),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: widget.onBrowseAll,
                    child: const Text('Browse All 21 Manufacturers →'),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView(
          shrinkWrap: true,
          physics: qfScrollPhysics,
          children: [
            if (models.isNotEmpty) ...[
              Text(
                'MATCHING PHONES (${models.length})',
                style: AppTypography.mono(
                  dark: isDark,
                  color: context.qfAccentText,
                  size: 10,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              ...models.map((m) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: QFPressable(
                      onTap: () => widget.onPickModel(m),
                      semanticLabel: 'Repair ${m.brandName ?? ''} ${m.name}',
                      excludeChildSemantics: true,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 62),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: context.qfCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.qfBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: context.qfBorder),
                              ),
                              child: m.imageUrl != null && m.imageUrl!.startsWith('http')
                                  ? CachedNetworkImage(
                                      imageUrl: m.imageUrl!,
                                      fit: BoxFit.contain,
                                      memCacheWidth: 120,
                                      memCacheHeight: 120,
                                      errorWidget: (_, __, ___) => const Icon(
                                        Icons.smartphone_rounded,
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.smartphone_rounded,
                                      color: AppColors.primary,
                                      size: 20,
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
                                    style: AppTypography.subtitle(dark: isDark).copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      if (m.brandName != null) m.brandName!,
                                      if (m.series != null) m.series!,
                                      if (m.releaseYear != null) '${m.releaseYear}',
                                    ].join(' • '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.caption(dark: isDark),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (m.startingPrice != null && m.startingPrice! > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: context.qfSubtle,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: context.qfBorder),
                                ),
                                child: Text(
                                  'From ₹${m.startingPrice!.toInt()}',
                                  style: AppTypography.mono(
                                    dark: isDark,
                                    color: context.qfTextPrimary,
                                    size: 10.5,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 4),
                            Icon(Icons.chevron_right_rounded, color: context.qfTextSecondary),
                          ],
                        ),
                      ),
                    ),
                  )),
            ],
            if (matchingBrands.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'MANUFACTURERS (${matchingBrands.length})',
                style: AppTypography.mono(
                  dark: isDark,
                  color: context.qfTextSecondary,
                  size: 10,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              ...matchingBrands.map((b) => _buildBrandTile(context, isDark, b)),
            ],
          ],
        );
      },
    );
  }

  Widget _buildBrandDirectory(
    BuildContext context,
    bool isDark,
    AsyncValue<List<BrandModel>> brandsAsync,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SUPPORTED MANUFACTURERS (21)',
          style: AppTypography.mono(
            dark: isDark,
            color: context.qfTextSecondary,
            size: 10,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: brandsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
              child: TextButton(
                onPressed: widget.onBrowseAll,
                child: const Text('Browse All Catalog Brands'),
              ),
            ),
            data: (brands) {
              final filtered = _query.isEmpty
                  ? brands
                  : brands
                      .where((b) =>
                          b.name.toLowerCase().contains(_query) ||
                          (b.subtitle?.toLowerCase().contains(_query) ?? false))
                      .toList();

              return ListView.builder(
                shrinkWrap: true,
                physics: qfScrollPhysics,
                itemCount: filtered.length,
                itemBuilder: (ctx, i) => _buildBrandTile(context, isDark, filtered[i]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBrandTile(BuildContext context, bool isDark, BrandModel b) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: QFPressable(
        onTap: () => widget.onPickBrand(b),
        semanticLabel: 'Select ${b.name} devices',
        excludeChildSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: context.qfCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.qfBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.qfBorder),
                ),
                child: Image.asset(
                  b.assetPath,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Center(
                    child: Text(
                      b.name.substring(0, 1),
                      style: AppTypography.subtitle(color: AppColors.primary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name, style: AppTypography.subtitle(dark: isDark)),
                    if (b.subtitle != null)
                      Text(
                        b.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption(dark: isDark),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.qfTextSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
