import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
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
  String _search = '';
  String? _selectedId;
  bool _isNavigating = false;

  List<BrandModel> _getFiltered(List<BrandModel> allBrands) {
    if (_search.trim().isEmpty) return allBrands;
    final query = _search.toLowerCase().trim();
    return allBrands.where((b) {
      final nameMatches = b.name.toLowerCase().contains(query);
      final subtitleMatches = b.subtitle?.toLowerCase().contains(query) ?? false;
      final idMatches = b.id.toLowerCase().contains(query);
      final isXiaomiQuery = (query.contains('redmi') || query.contains('mi')) && b.id == 'xiaomi';
      return nameMatches || subtitleMatches || idMatches || isXiaomiQuery;
    }).toList();
  }

  Future<void> _handleSelectBrand(BrandModel brand) async {
    if (_isNavigating) return;
    setState(() {
      _selectedId = brand.id;
      _isNavigating = true;
    });
    ref.read(bookingFlowProvider.notifier).selectBrand(brand.id, brand.name);

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!reduceMotion) {
      await Future.delayed(const Duration(milliseconds: 140));
    }
    if (mounted) {
      await context.push('/select-model');
      if (mounted) {
        setState(() => _isNavigating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brandsAsync = ref.watch(brandsListProvider);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final popularHeight = (108.0 * textScale.clamp(1.0, 1.45)).clamp(108.0, 160.0);

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Select Device Brand',
        subtitle: 'Genuine OEM parts for all major manufacturers',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 1,
              totalSteps: 7,
              title: 'Choose Brand',
              subtitle: 'Device Manufacturer',
            ),

            // Search Bar
            Container(
              width: double.infinity,
              color: context.qfSurface,
              child: QFResponsiveContainer(
                maxWidth: 1040,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.qfTextPrimary,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Search Brand',
                    hintText: 'Apple, Samsung, OnePlus, Xiaomi, Pixel...',
                    prefixIcon: Icon(Icons.search_rounded, color: context.qfBrandHighlight, size: 20),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            icon: Icon(Icons.clear_rounded, size: 18, color: context.qfTextSecondary),
                            onPressed: () => setState(() => _search = ''),
                          )
                        : null,
                  ),
                ),
              ),
            ),

            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 1040,
                child: brandsAsync.when(
                  loading: () => const SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: QFShimmerList(count: 6, itemHeight: 74),
                  ),
                  error: (_, __) => QFErrorView(
                    title: 'Unable to load brands',
                    message: 'Please check your connection and retry.',
                    onRetry: () => ref.invalidate(brandsListProvider),
                  ),
                  data: (allBrands) {
                    final popularBrands = allBrands.where((b) => b.isPopular).toList();
                    final filtered = _getFiltered(allBrands);

                    return ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        if (_search.isEmpty && popularBrands.isNotEmpty) ...[
                          Semantics(
                            header: true,
                            child: Row(
                              children: [
                                ExcludeSemantics(
                                  child: Container(
                                    width: 4,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'MOST POPULAR BRANDS',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: context.qfTextSecondary,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: popularHeight,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: popularBrands.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final brand = popularBrands[index];
                                final isSelected = _selectedId == brand.id;
                                return QFPressable(
                                  onTap: () => _handleSelectBrand(brand),
                                  selected: isSelected,
                                  semanticLabel: 'Select ${brand.name}',
                                  excludeChildSemantics: true,
                                  pressedScale: 0.95,
                                  focusBorderRadius: 18,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: 102,
                                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected ? AppColors.primary : context.qfCard,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: isSelected ? AppColors.accent : context.qfAccessibleBorder.withValues(alpha: 0.55),
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        _BrandLogoContainer(brand: brand, width: 74, height: 40, isSelected: isSelected),
                                        const SizedBox(height: 6),
                                        Text(
                                          brand.name,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected ? Colors.white : context.qfTextPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        Semantics(
                          header: true,
                          liveRegion: _search.isNotEmpty,
                          child: SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ExcludeSemantics(
                                      child: Container(
                                        width: 4,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: context.qfBrandHighlight,
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        _search.isEmpty ? 'ALL SUPPORTED BRANDS' : 'SEARCH RESULTS (${filtered.length})',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: context.qfTextSecondary,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ExcludeSemantics(
                                      child: Icon(Icons.shield_outlined, size: 13, color: context.qfSuccessText),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '100% Genuine Tech',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: context.qfSuccessText,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        if (filtered.isEmpty)
                          QFEmptyView(
                            title: 'No matching brand found',
                            message: 'No supported brand matched "$_search".',
                            buttonLabel: 'Clear Search',
                            icon: Icons.search_off_rounded,
                            onAction: () => setState(() => _search = ''),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              final int crossAxisCount = width > 850 ? 6 : (width > 550 ? 4 : (width > 380 ? 3 : 2));
                              final double cardHeight = (132.0 * textScale.clamp(1.0, 1.5)).clamp(132.0, 198.0);

                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  mainAxisExtent: cardHeight,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final brand = filtered[index];
                                  final isSelected = _selectedId == brand.id;
                                  final label = 'Select ${brand.name}${brand.subtitle != null ? ', ${brand.subtitle}' : ''}${brand.isPopular ? ', popular' : ''}';

                                  return QFPressable(
                                    onTap: () => _handleSelectBrand(brand),
                                    selected: isSelected,
                                    semanticLabel: label,
                                    excludeChildSemantics: true,
                                    pressedScale: 0.96,
                                    focusBorderRadius: 20,
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppColors.primary : context.qfCard,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: isSelected ? AppColors.accent : context.qfAccessibleBorder.withValues(alpha: 0.55),
                                          width: isSelected ? 2 : 1,
                                        ),
                                      ),
                                      child: Stack(
                                        children: [
                                          if (brand.isPopular)
                                            Positioned(
                                              top: 0,
                                              right: 0,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: isSelected ? AppColors.accent : AppColors.accent.withValues(alpha: 0.18),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  'POPULAR',
                                                  style: TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 8.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: isSelected ? AppColors.primary : context.qfAccentText,
                                                    letterSpacing: 0.4,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          Center(
                                            child: Padding(
                                              padding: EdgeInsets.only(top: brand.isPopular ? 10 : 0),
                                              child: Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  _BrandLogoContainer(
                                                    brand: brand,
                                                    width: 92,
                                                    height: 46,
                                                    isSelected: isSelected,
                                                  ),
                                                  const SizedBox(height: 8),
                                                Text(
                                                  brand.name,
                                                  style: TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: isSelected ? Colors.white : context.qfTextPrimary,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                if (brand.subtitle != null) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    brand.subtitle!,
                                                    style: TextStyle(
                                                      fontFamily: 'Inter',
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w600,
                                                      color: isSelected ? Colors.white70 : context.qfTextSecondary,
                                                    ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        const SizedBox(height: 24),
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
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final imageWidth = width - 16;
    final imageHeight = height - 10;

    final fallbackLetter = Center(
      child: Text(
        brand.name.isNotEmpty ? brand.name[0].toUpperCase() : 'D',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: height * 0.44,
          fontWeight: FontWeight.w900,
          color: AppColors.primary,
        ),
      ),
    );

    final networkFallback = (brand.logoUrl != null && brand.logoUrl!.isNotEmpty)
        ? CachedNetworkImage(
            imageUrl: brand.logoUrl!,
            width: imageWidth,
            height: imageHeight,
            fit: BoxFit.contain,
            placeholder: (_, __) => fallbackLetter,
            errorWidget: (_, __, ___) => fallbackLetter,
          )
        : fallbackLetter;

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        // Crisp white pill ensures both monochrome dark marks and colored wordmarks remain sharp in Light & Dark mode.
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.accent.withValues(alpha: 0.95) : context.qfBorder,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Center(
        child: Image.asset(
          brand.assetPath,
          width: imageWidth,
          height: imageHeight,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => networkFallback,
        ),
      ),
    );
  }
}
