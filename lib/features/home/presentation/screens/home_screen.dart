import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quickfix/core/constants/app_colors.dart';
import 'package:quickfix/core/constants/app_spacing.dart';
import 'package:quickfix/core/widgets/qf_error_view.dart';
import 'package:quickfix/core/widgets/qf_pressable.dart';
import 'package:quickfix/core/widgets/qf_responsive.dart';
import 'package:quickfix/core/widgets/qf_shimmer.dart';
import 'package:quickfix/features/auth/presentation/controllers/auth_controller.dart';
import 'package:quickfix/features/booking/presentation/controllers/booking_flow_controller.dart';
import 'package:quickfix/features/catalog/data/catalog_repository.dart';
import 'package:quickfix/features/catalog/domain/models/repair_service_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const int _virtualPageBase = 300;
  late final PageController _heroController;
  int _currentHeroIndex = 0;

  String _selectedLocation = 'Indiranagar, Bangalore';
  String _techSummary = '14 Technicians active • 30-min doorstep';
  final Set<String> _favoriteServices = {};

  final List<Map<String, dynamic>> _heroSlides = const [
    {
      'headline': 'Instant Display\nReplacement.',
      'sub': 'Fast, reliable doorstep screen replacement.',
      'step2': 'Tested Glass',
      'cta': 'Claim Offer',
      'category': 'SCREEN',
      'type': 'display',
      'gradient': [Color(0xFF07271B), Color(0xFF033F27), Color(0xFF075739)],
    },
    {
      'headline': 'Battery Running\nLow?',
      'sub': 'Get your battery replaced by certified experts.',
      'step2': 'Genuine Cells',
      'cta': 'Swap Battery',
      'category': 'BATTERY',
      'type': 'battery',
      'gradient': [Color(0xFF092218), Color(0xFF063A25), Color(0xFF0B4E33)],
    },
    {
      'headline': 'Your Device Deserves\nExpert Care.',
      'sub': 'Professional repairs. Trusted technicians.',
      'step2': 'Data Safe',
      'cta': 'Book Repair',
      'category': 'DIAGNOSTICS',
      'type': 'expert',
      'gradient': [Color(0xFF052014), Color(0xFF043722), Color(0xFF0C5035)],
    },
  ];

  @override
  void initState() {
    super.initState();
    _heroController = PageController(initialPage: _virtualPageBase, viewportFraction: 1.0);
  }

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  void _startBooking({String? category}) {
    HapticFeedback.lightImpact();
    ref.read(bookingFlowProvider.notifier).startWithCategory(category);
    context.push('/select-brand');
  }

  void _showLocationModal() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        const locations = [
          {'area': 'Indiranagar, Bangalore', 'sub': '14 Technicians active • 30-min doorstep'},
          {'area': 'Koramangala, Bangalore', 'sub': '18 Technicians active • 25-min doorstep'},
          {'area': 'HSR Layout, Bangalore', 'sub': '12 Technicians active • 30-min doorstep'},
          {'area': 'Whitefield, Bangalore', 'sub': '9 Technicians active • 45-min doorstep'},
          {'area': 'Jayanagar, Bangalore', 'sub': '15 Technicians active • 35-min doorstep'},
          {'area': 'Marathahalli, Bangalore', 'sub': '11 Technicians active • 30-min doorstep'},
        ];

        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          decoration: BoxDecoration(
            color: ctx.qfSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ctx.qfBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: ctx.qfBrandHighlight.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.location_on_rounded, color: ctx.qfBrandHighlight, size: 22),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Select Service Location',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: ctx.qfTextPrimary,
                                ),
                              ),
                              Text(
                                'Fast doorstep technicians in Bengaluru',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: ctx.qfTextSecondary,
                                ),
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
                  const SizedBox(height: 16),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: locations.map((loc) {
                          final area = loc['area']!;
                          final sub = loc['sub']!;
                          final isCur = area == _selectedLocation;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: QFPressable(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                setState(() {
                                  _selectedLocation = area;
                                  _techSummary = sub;
                                });
                                Navigator.pop(ctx);
                              },
                              selected: isCur,
                              semanticLabel: '$area, $sub',
                              excludeChildSemantics: true,
                              pressedScale: 0.98,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isCur
                                      ? ctx.qfBrandHighlight.withValues(alpha: 0.08)
                                      : ctx.qfSubtle,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isCur ? ctx.qfBrandHighlight : ctx.qfBorder,
                                    width: isCur ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isCur ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                      color: isCur ? ctx.qfBrandHighlight : ctx.qfTextSecondary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            area,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 14,
                                              fontWeight: isCur ? FontWeight.w800 : FontWeight.w600,
                                              color: ctx.qfTextInk,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            sub,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 11.5,
                                              color: ctx.qfTextSecondary,
                                            ),
                                          ),
                                        ],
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.qfBg,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderSection(context),
            QFResponsiveContainer(
              maxWidth: 1080,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPopularServicesSection(context),
                  _buildTrustValueProposition(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final auth = ref.watch(authProvider);

    return Container(
      width: double.infinity,
      color: const Color(0xFF080C0A),
      child: QFResponsiveContainer(
        maxWidth: 1080,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: topPadding + 12),

            // Top Bar: Logo + Sign In / Account Pill
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Semantics(
                    header: true,
                    label: 'QuickFix Pro',
                    excludeSemantics: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        RichText(
                          text: const TextSpan(
                            children: [
                              TextSpan(
                                text: 'quick',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: -0.9,
                                ),
                              ),
                              TextSpan(
                                text: 'fix',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.accent,
                                  letterSpacing: -0.9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.16),
                            border: Border.all(color: AppColors.accent, width: 1.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'PRO',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.accent,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (auth.isAuthenticated)
                    QFPressable(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        context.go('/profile');
                      },
                      semanticLabel: 'Account profile: ${auth.user?.name ?? 'Signed in'}',
                      excludeChildSemantics: true,
                      focusBorderRadius: 24,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          border: Border.all(color: AppColors.accent.withValues(alpha: 0.8), width: 1.2),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.account_circle_rounded, color: AppColors.accent, size: 18),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                auth.user?.name ?? 'Account',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    QFPressable(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        context.push('/auth/login');
                      },
                      semanticLabel: 'Sign in with mobile number',
                      excludeChildSemantics: true,
                      focusBorderRadius: 24,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.login_rounded, color: Colors.white, size: 16),
                            SizedBox(width: 6),
                            Text(
                              'Sign in',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // Location Selector Row (Integrated cleanly in header — eliminates duplicate bottom banner)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: QFPressable(
                onTap: _showLocationModal,
                semanticLabel: 'Change service location. Current: $_selectedLocation, $_techSummary',
                excludeChildSemantics: true,
                pressedScale: 0.98,
                focusBorderRadius: 12,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_rounded, size: 16, color: AppColors.accent),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '$_selectedLocation • ${_techSummary.split('•').first.trim()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.92),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_drop_down_rounded, color: Colors.white, size: 20),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Search Bar Action
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: QFPressable(
                onTap: () => _startBooking(),
                semanticLabel: 'Search a device or repair, opens brand selection',
                excludeChildSemantics: true,
                pressedScale: 0.99,
                focusBorderRadius: 30,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search_rounded, color: AppColors.primary, size: 22),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Search a device or repair (iPhone, Samsung, Pixel...)',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            color: AppColors.textSecondaryAccessibleLight,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),
            _buildHeroCarousel(context),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCarousel(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final carouselHeight = (202.0 * textScale.clamp(1.0, 1.45)).clamp(202.0, 290.0);

    return Column(
      children: [
        Semantics(
          label: 'Promotional highlights, slide ${_currentHeroIndex + 1} of ${_heroSlides.length}',
          child: SizedBox(
            height: carouselHeight,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _heroController,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (virtualIndex) {
                    setState(() => _currentHeroIndex = virtualIndex % _heroSlides.length);
                  },
                  itemBuilder: (context, virtualIndex) {
                    final slideIndex = virtualIndex % _heroSlides.length;
                    final slide = _heroSlides[slideIndex];

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: slide['gradient'] as List<Color>,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                            width: 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      slide['headline'] as String,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        height: 1.15,
                                        letterSpacing: -0.35,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      slide['sub'] as String,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        color: Colors.white.withValues(alpha: 0.85),
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        const ExcludeSemantics(
                                          child: Icon(Icons.verified_rounded, size: 14, color: AppColors.accent),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            slide['step2'] as String,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 11.5,
                                              color: Colors.white.withValues(alpha: 0.9),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    QFPressable(
                                      onTap: () => _startBooking(category: slide['category'] as String?),
                                      semanticLabel: '${slide['cta']} for ${slide['headline']}',
                                      excludeChildSemantics: true,
                                      pressedScale: 0.95,
                                      focusBorderRadius: AppSpacing.radiusXl,
                                      child: Container(
                                        constraints: const BoxConstraints(minHeight: 48),
                                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: AppColors.accent,
                                          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              slide['cta'] as String,
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.primary),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: ExcludeSemantics(
                                  child: Center(child: _buildHeroArtwork(slide['type'] as String)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Accessible Prev / Next buttons for keyboard & desktop users
                Positioned(
                  left: 24,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _CarouselArrowButton(
                      tooltip: 'Previous slide',
                      icon: Icons.chevron_left_rounded,
                      onPressed: () => _heroController.previousPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 24,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _CarouselArrowButton(
                      tooltip: 'Next slide',
                      icon: Icons.chevron_right_rounded,
                      onPressed: () => _heroController.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_heroSlides.length, (index) {
            final isSelected = index == _currentHeroIndex;
            return Semantics(
              button: true,
              selected: isSelected,
              label: 'Slide ${index + 1} of ${_heroSlides.length}',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  final currentPage = _heroController.page?.round() ?? _virtualPageBase;
                  final delta = index - (currentPage % _heroSlides.length);
                  _heroController.animateToPage(
                    currentPage + delta,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    height: 4,
                    width: isSelected ? 24 : 8,
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildHeroArtwork(String type) {
    if (type == 'display') {
      return SizedBox(
        width: 100,
        height: 115,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 58,
              height: 98,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white70, width: 2),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0C4D34), Color(0xFF136A49)],
                ),
              ),
              child: const Center(
                child: Icon(Icons.bolt_rounded, color: AppColors.accent, size: 28),
              ),
            ),
            Positioned(
              right: 2,
              top: 6,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                child: const Icon(Icons.build_rounded, size: 15, color: AppColors.primary),
              ),
            ),
          ],
        ),
      );
    } else if (type == 'battery') {
      return SizedBox(
        width: 100,
        height: 115,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 54,
              height: 92,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accent, width: 1.8),
                color: const Color(0xFF0A2B1D),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.battery_charging_full_rounded, color: AppColors.accent, size: 36),
                  Text(
                    '100%',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: 100,
      height: 115,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 76,
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white60, width: 1.5),
              color: const Color(0xFF093120),
            ),
            child: const Center(child: Icon(Icons.laptop_mac_rounded, color: Colors.white70, size: 28)),
          ),
          Positioned(
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(10)),
              child: const Text(
                'CERTIFIED',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopularServicesSection(BuildContext context) {
    final popularRepairsAsync = ref.watch(popularRepairsProvider);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final listHeight = (276.0 * textScale.clamp(1.0, 1.45)).clamp(276.0, 380.0);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Popular Services',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: context.qfTextPrimary,
                            letterSpacing: -0.35,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap any repair to select your device model',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: context.qfTextSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _startBooking(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: context.qfBrandHighlight,
                  ),
                  child: const Text(
                    'See All',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          popularRepairsAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                height: 180,
                child: Row(
                  children: List.generate(
                    3,
                    (_) => const Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: QFShimmer(width: double.infinity, height: 170, borderRadius: 20),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            error: (_, __) => QFErrorView(
              title: 'Could not load services',
              message: 'Please check your connection and retry.',
              onRetry: () => ref.invalidate(popularRepairsProvider),
            ),
            data: (repairs) {
              if (repairs.isEmpty) {
                return QFEmptyView(
                  title: 'No services available right now',
                  message: 'Tap below to choose your device brand manually.',
                  buttonLabel: 'Browse Brands',
                  onAction: () => _startBooking(),
                );
              }
              return SizedBox(
                height: listHeight,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: repairs.length,
                  itemBuilder: (context, index) => _buildServiceCard(context, repairs[index]),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildServiceCard(BuildContext context, RepairServiceModel svc) {
    final svcId = svc.id;
    final isFavorite = _favoriteServices.contains(svcId);
    final mrpText = svc.mrpDisplay;

    return Container(
      width: 190,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: context.qfCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        border: Border.all(color: context.qfBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.qfIsDark ? 0.2 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top artwork + favorite button separated as sibling nodes so focus & semantics stay clean
          Stack(
            children: [
              QFPressable(
                onTap: () => _startBooking(category: svc.category),
                semanticLabel: '${svc.name}, starting from ${svc.priceDisplay}',
                excludeChildSemantics: true,
                focusBorderRadius: 0,
                child: Container(
                  height: 124,
                  width: double.infinity,
                  color: AppColors.primaryDark,
                  child: Stack(
                    children: [
                      Center(
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.accent.withValues(alpha: 0.16),
                            border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
                          ),
                          child: Icon(svc.iconData, color: AppColors.accent, size: 30),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            svc.badge ?? 'OEM Grade',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  tooltip: isFavorite
                      ? 'Remove ${svc.name} from favorites'
                      : 'Add ${svc.name} to favorites',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.35),
                    shape: const CircleBorder(),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      if (isFavorite) {
                        _favoriteServices.remove(svcId);
                      } else {
                        _favoriteServices.add(svcId);
                      }
                    });
                  },
                  icon: Icon(
                    isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: isFavorite ? AppColors.accent : Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),

          Expanded(
            child: QFPressable(
              onTap: () => _startBooking(category: svc.category),
              semanticLabel: 'Book ${svc.name}, ${svc.description}, Starting from ${svc.priceDisplay}',
              focusBorderRadius: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      svc.name,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: context.qfTextPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Expanded(
                      child: Text(
                        svc.description,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: context.qfTextSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Starting from',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.qfTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          svc.priceDisplay,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: context.qfBrandHighlight,
                          ),
                        ),
                        if (mrpText != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Semantics(
                              label: 'Original price $mrpText',
                              excludeSemantics: true,
                              child: Text(
                                mrpText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11.5,
                                  color: context.qfTextSecondary,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustValueProposition(BuildContext context) {
    const guarantees = [
      {'icon': Icons.bolt_rounded, 'title': '30-Min Arrival', 'sub': 'Rapid doorstep tech'},
      {'icon': Icons.verified_user_rounded, 'title': '6-Mo Warranty', 'sub': 'Genuine OEM parts'},
      {'icon': Icons.lock_outline_rounded, 'title': 'Safe & Tested', 'sub': 'Zero-wipe data policy'},
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.qfCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.qfBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: guarantees.map((g) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: MergeSemantics(
                child: Column(
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: context.qfBrandHighlight.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          g['icon'] as IconData,
                          color: context.qfBrandHighlight,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      g['title'] as String,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: context.qfTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      g['sub'] as String,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: context.qfTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _CarouselArrowButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _CarouselArrowButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.32),
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: 22),
    );
  }
}
