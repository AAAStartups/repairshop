import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../../../booking/presentation/controllers/booking_flow_controller.dart';
import '../../data/catalog_repository.dart';
import '../../domain/models/brand_model.dart';

class BrandSelectionScreen extends ConsumerStatefulWidget {
  const BrandSelectionScreen({super.key});

  @override
  ConsumerState<BrandSelectionScreen> createState() => _BrandSelectionScreenState();
}

class _BrandSelectionScreenState extends ConsumerState<BrandSelectionScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _search = '';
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
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    final q = val.trim().toLowerCase();
    if (q.isEmpty) {
      if (_search.isNotEmpty) setState(() => _search = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 110), () {
      if (mounted && _search != q) {
        setState(() => _search = q);
      }
    });
  }

  int _gridColumnsForWidth(double width) {
    if (width >= 1020) return 5;
    if (width >= 760) return 4;
    if (width >= 520) return 3;
    return 2;
  }

  double _gridAspectRatioForWidth(double width, int cols) {
    if (cols == 2) return 1.02;
    if (cols == 3) return 0.96;
    return 1.0;
  }

  Future<void> _selectAndContinue(BrandModel brand) async {
    if (!_canNavigate()) return;
    HapticFeedback.lightImpact();
    ref.read(bookingFlowProvider.notifier).selectBrand(brand.id, brand.name);
    if (!mounted) return;
    context.push('/select-model');
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(bookingFlowProvider);
    final brandsAsync = ref.watch(brandsListProvider);
    final isDark = context.qfIsDark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final popularHeight = (138.0 * textScale.clamp(1.0, 1.45)).clamp(138.0, 196.0);

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Select Device Brand',
        subtitle: '21 OEM manufacturers • 1,619 phones',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 1,
              totalSteps: 7,
              title: 'Choose Brand',
              subtitle: 'Hardware Maker',
            ),

            // Search bar
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: context.qfSurface,
                border: Border(bottom: BorderSide(color: context.qfDivider)),
              ),
              child: QFResponsiveContainer(
                maxWidth: 1080,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.qfTextPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search Apple, Samsung, OnePlus, POCO, Nothing...',
                    prefixIcon: Icon(Icons.search_rounded, color: context.qfTextSecondary, size: 20),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            icon: Icon(Icons.clear_rounded, size: 18, color: context.qfTextSecondary),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _search = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),

            // Brand directory
            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 1080,
                child: brandsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: QFShimmerList(count: 6, itemHeight: 74),
                  ),
                  error: (_, __) => QFErrorView(
                    title: 'Could not load supported brands',
                    message: 'Please check your connection and try again.',
                    onRetry: () => ref.invalidate(brandsListProvider),
                  ),
                  data: (allBrands) {
                    final popularBrands = allBrands.where((b) => b.isPopular).toList();
                    final filtered = _search.isEmpty
                        ? allBrands
                        : allBrands.where((b) {
                            return b.name.toLowerCase().contains(_search) ||
                                (b.subtitle?.toLowerCase().contains(_search) ?? false);
                          }).toList();

                    return CustomScrollView(
                      physics: qfScrollPhysics,
                      slivers: [
                        if (_search.isEmpty && popularBrands.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: const BoxDecoration(
                                          color: AppColors.accent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Semantics(
                                        header: true,
                                        child: Text(
                                          'TOP MANUFACTURERS',
                                          style: AppTypography.mono(
                                            dark: isDark,
                                            color: context.qfTextSecondary,
                                            size: 11,
                                            letterSpacing: 0.9,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: popularHeight,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      physics: qfScrollPhysics,
                                      itemCount: popularBrands.length,
                                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                                      itemBuilder: (context, index) {
                                        final brand = popularBrands[index];
                                        final isSelected = draft.brandId == brand.id;
                                        return QFPressable(
                                          onTap: () => _selectAndContinue(brand),
                                          selected: isSelected,
                                          semanticLabel: 'Select ${brand.name}',
                                          excludeChildSemantics: true,
                                          pressedScale: 0.95,
                                          focusBorderRadius: 14,
                                          child: Container(
                                            width: 126,
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? (isDark ? AppColors.darkCard : AppColors.primary)
                                                  : context.qfCard,
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppColors.accent
                                                    : context.qfBorder,
                                                width: isSelected ? 1.8 : 1,
                                              ),
                                            ),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                _BrandLogoContainer(
                                                  brand: brand,
                                                  width: double.infinity,
                                                  height: 68,
                                                  isSelected: isSelected,
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  brand.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontFamily: 'SpaceGrotesk',
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isSelected
                                                        ? Colors.white
                                                        : context.qfTextPrimary,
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
                              ),
                            ),
                          ),

                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              (_search.isEmpty && popularBrands.isNotEmpty) ? 14 : 16,
                              16,
                              12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Semantics(
                                    header: true,
                                    child: Text(
                                      _search.isEmpty
                                          ? 'ALL SUPPORTED BRANDS (${filtered.length})'
                                          : 'SEARCH RESULTS (${filtered.length})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.mono(
                                        dark: isDark,
                                        color: context.qfTextSecondary,
                                        size: 10.5,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.verified_user_outlined, size: 13, color: context.qfSuccessText),
                                const SizedBox(width: 4),
                                Text(
                                  'OEM Certified',
                                  style: AppTypography.mono(
                                    dark: isDark,
                                    color: context.qfSuccessText,
                                    size: 10.5,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        if (filtered.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: QFEmptyView(
                                title: 'No matching brand found',
                                message:
                                    'Try searching Apple, Samsung, OnePlus, Redmi, Xiaomi, Vivo, Realme, POCO, or Nothing.',
                                icon: Icons.search_off_rounded,
                                buttonLabel: 'Reset Search',
                                onAction: () {
                                  _searchCtrl.clear();
                                  setState(() => _search = '');
                                },
                              ),
                            ),
                          )
                        else
                          SliverLayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.crossAxisExtent;
                              final cols = _gridColumnsForWidth(width);
                              final ratio = _gridAspectRatioForWidth(width, cols);

                              return SliverPadding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                                sliver: SliverGrid.builder(
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                    childAspectRatio: ratio,
                                  ),
                                  itemCount: filtered.length,
                                  itemBuilder: (context, index) {
                                    final brand = filtered[index];
                                    final isSelected = draft.brandId == brand.id;
                                    final semanticLabel =
                                        'Select ${brand.name}${brand.subtitle != null ? ', ${brand.subtitle}' : ''}';

                                    return QFPressable(
                                      onTap: () => _selectAndContinue(brand),
                                      selected: isSelected,
                                      semanticLabel: semanticLabel,
                                      excludeChildSemantics: true,
                                      pressedScale: 0.96,
                                      focusBorderRadius: 16,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? (isDark ? AppColors.darkCard : AppColors.primary)
                                              : context.qfCard,
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.accent
                                                : context.qfBorder,
                                            width: isSelected ? 1.8 : 1,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            _BrandLogoContainer(
                                              brand: brand,
                                              width: double.infinity,
                                              height: 76,
                                              isSelected: isSelected,
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              brand.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontFamily: 'SpaceGrotesk',
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: isSelected
                                                    ? Colors.white
                                                    : context.qfTextPrimary,
                                              ),
                                            ),
                                            if (brand.subtitle != null) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                brand.subtitle!,
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Inter',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                  color: isSelected
                                                      ? Colors.white.withValues(alpha: 0.78)
                                                      : context.qfTextSecondary,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandLogoContainer extends StatelessWidget {
  final BrandModel brand;
  final double width;
  final double height;
  final bool isSelected;

  const _BrandLogoContainer({
    required this.brand,
    required this.width,
    required this.height,
    required this.isSelected,
  });

  Widget _buildInitialFallback() {
    final letter = brand.name.isNotEmpty ? brand.name[0].toUpperCase() : '?';
    return Center(
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: height * 0.42,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildNetworkFallback() {
    final url = brand.logoUrl;
    if (url != null && url.isNotEmpty && url.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.contain,
        memCacheWidth: 320,
        memCacheHeight: 200,
        placeholder: (_, __) => _buildInitialFallback(),
        errorWidget: (_, __, ___) => _buildInitialFallback(),
      );
    }
    return _buildInitialFallback();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.symmetric(
        horizontal: height * 0.14,
        vertical: height * 0.11,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.accent : context.qfBorder,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Image.asset(
        brand.assetPath,
        fit: BoxFit.contain,
        cacheWidth: 320,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => _buildNetworkFallback(),
      ),
    );
  }
}
