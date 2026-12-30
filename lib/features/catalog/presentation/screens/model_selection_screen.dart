import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_bento_tile.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../../../booking/presentation/controllers/booking_flow_controller.dart';
import '../../data/catalog_repository.dart';
import '../../domain/models/device_model.dart';

class ModelSelectionScreen extends ConsumerStatefulWidget {
  const ModelSelectionScreen({super.key});

  @override
  ConsumerState<ModelSelectionScreen> createState() =>
      _ModelSelectionScreenState();
}

class _ModelListItem {
  final String? seriesHeader;
  final int seriesCount;
  final List<DeviceModel>? rowModels;

  const _ModelListItem.header(this.seriesHeader, this.seriesCount)
      : rowModels = null;

  const _ModelListItem.row(this.rowModels)
      : seriesHeader = null,
        seriesCount = 0;

  bool get isHeader => seriesHeader != null;
}

class _ModelSelectionScreenState extends ConsumerState<ModelSelectionScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _search = '';
  String _selectedSeries = 'All';
  DateTime? _lastNavTap;

  bool _canNavigate() {
    final now = DateTime.now();
    if (_lastNavTap != null &&
        now.difference(_lastNavTap!).inMilliseconds < 380) {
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

  Future<void> _selectAndContinue(DeviceModel model) async {
    if (!_canNavigate()) return;
    HapticFeedback.lightImpact();
    ref.read(bookingFlowProvider.notifier).selectModel(model.id, model.name);
    if (!mounted) return;
    context.push('/select-repairs');
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(bookingFlowProvider);
    final brandId = draft.brandId ?? 'apple';
    final brandName = draft.brandName ?? 'Device';
    final modelsAsync = ref.watch(deviceModelsListProvider(brandId));
    final isDark = context.qfIsDark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final gridCols = screenWidth >= 820 ? 2 : 1;

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(
        title: '$brandName Models',
        subtitle: 'Select exact model for pricing',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            QFStepIndicator(
              currentStep: 2,
              totalSteps: 7,
              title: 'Select Model',
              subtitle: brandName,
            ),

            // Search Bar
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
                    hintText:
                        'Search $brandName model (e.g. Ultra, Pro, Note 13)...',
                    prefixIcon: Icon(Icons.search_rounded,
                        color: context.qfTextSecondary, size: 20),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            constraints: const BoxConstraints(
                                minWidth: 48, minHeight: 48),
                            icon: Icon(Icons.clear_rounded,
                                size: 18, color: context.qfTextSecondary),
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

            // Model Catalog
            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 1080,
                child: modelsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: QFShimmerList(count: 6, itemHeight: 78),
                  ),
                  error: (_, __) => QFErrorView(
                    title: 'Could not load $brandName models',
                    message:
                        'Please check your internet connection and tap retry.',
                    onRetry: () =>
                        ref.invalidate(deviceModelsListProvider(brandId)),
                  ),
                  data: (models) {
                    if (models.isEmpty) {
                      return QFEmptyView(
                        title: 'No models available for $brandName yet',
                        message:
                            'Pick another brand or let our technician inspect your model at doorstep.',
                        icon: Icons.smartphone_rounded,
                        buttonLabel: 'Change Brand',
                        onAction: () => context.pop(),
                      );
                    }

                    final List<String> allSeries = ['All'];
                    final seenSeries = <String>{};
                    for (final m in models) {
                      final s = m.series ?? 'Other Models';
                      if (seenSeries.add(s)) allSeries.add(s);
                    }

                    final activeSeries = allSeries.contains(_selectedSeries)
                        ? _selectedSeries
                        : 'All';

                    final filtered = models.where((m) {
                      final matchesSearch = _search.isEmpty ||
                          m.name.toLowerCase().contains(_search) ||
                          (m.series?.toLowerCase().contains(_search) ?? false);
                      final matchesSeries = activeSeries == 'All' ||
                          (m.series ?? 'Other Models') == activeSeries;
                      return matchesSearch && matchesSeries;
                    }).toList();

                    final Map<String, List<DeviceModel>> grouped = {};
                    for (final m in filtered) {
                      final key = m.series ?? 'Other Models';
                      grouped.putIfAbsent(key, () => []).add(m);
                    }

                    final List<_ModelListItem> items = [];
                    grouped.forEach((series, list) {
                      items.add(_ModelListItem.header(series, list.length));
                      for (int i = 0; i < list.length; i += gridCols) {
                        final end = (i + gridCols).clamp(0, list.length);
                        items.add(_ModelListItem.row(list.sublist(i, end)));
                      }
                    });

                    return CustomScrollView(
                      physics: qfScrollPhysics,
                      slivers: [
                        if (allSeries.length > 2)
                          SliverToBoxAdapter(
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: context.qfSurface,
                                border: Border(
                                    bottom:
                                        BorderSide(color: context.qfDivider)),
                              ),
                              padding:
                                  const EdgeInsets.only(bottom: 12, top: 8),
                              child: SizedBox(
                                height: 48,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  physics: qfScrollPhysics,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  itemCount: allSeries.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, index) {
                                    final s = allSeries[index];
                                    final isSelected = s == activeSeries;
                                    return QFPressable(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _selectedSeries = s);
                                      },
                                      selected: isSelected,
                                      semanticLabel: 'Filter by $s series',
                                      excludeChildSemantics: true,
                                      pressedScale: 0.96,
                                      focusBorderRadius: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? (isDark
                                                  ? AppColors.darkCard
                                                  : AppColors.primary)
                                              : context.qfSubtle,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.accent
                                                : context.qfBorder,
                                            width: isSelected ? 1.5 : 1,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            s,
                                            style: TextStyle(
                                              fontFamily: 'SpaceGrotesk',
                                              fontSize: 12.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isSelected
                                                  ? Colors.white
                                                  : context.qfTextPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        if (filtered.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: QFEmptyView(
                              title: 'No "$brandName $_search" found',
                              message:
                                  'Try a shorter search term (e.g. "16", "S24", "Nord") or reset filters.',
                              icon: Icons.search_off_rounded,
                              buttonLabel: 'Show All Models',
                              onAction: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _search = '';
                                  _selectedSeries = 'All';
                                });
                              },
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                            sliver: SliverList.builder(
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final item = items[index];
                                if (item.isHeader) {
                                  return Padding(
                                    padding: EdgeInsets.only(
                                        top: index == 0 ? 2 : 16, bottom: 10),
                                    child: Row(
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
                                        Expanded(
                                          child: Semantics(
                                            header: true,
                                            child: Text(
                                              '${item.seriesHeader!.toUpperCase()} (${item.seriesCount})',
                                              style: AppTypography.mono(
                                                dark: isDark,
                                                color: context.qfTextPrimary,
                                                size: 11,
                                                letterSpacing: 0.7,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }

                                final rowModels = item.rowModels!;
                                if (gridCols == 1) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _buildModelCard(
                                        context,
                                        rowModels.first,
                                        draft.modelId == rowModels.first.id),
                                  );
                                }

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _buildModelCard(
                                          context,
                                          rowModels[0],
                                          draft.modelId == rowModels[0].id,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: rowModels.length > 1
                                            ? _buildModelCard(
                                                context,
                                                rowModels[1],
                                                draft.modelId ==
                                                    rowModels[1].id,
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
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

  Widget _buildModelCard(BuildContext context, DeviceModel m, bool isSelected) {
    final isDark = context.qfIsDark;
    final semanticLabel =
        'Select ${m.name}${m.releaseYear != null ? ', ${m.releaseYear}' : ''}, Genuine parts in stock';

    return QFBentoTile(
      onTap: () => _selectAndContinue(m),
      selected: isSelected,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      borderRadius: 16,
      constraints: const BoxConstraints(minHeight: 94),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _DeviceModelThumbnail(
            imageUrl: m.imageUrl,
            modelName: m.name,
            isSelected: isSelected,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  m.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.qfTextPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (m.releaseYear != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: context.qfSubtle,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: context.qfBorder),
                        ),
                        child: Text(
                          '${m.releaseYear}',
                          style: AppTypography.mono(
                            dark: isDark,
                            color: context.qfTextPrimary,
                            size: 10,
                          ),
                        ),
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_outlined,
                            size: 13, color: context.qfSuccessText),
                        const SizedBox(width: 4),
                        Text(
                          'View repairs',
                          style: AppTypography.mono(
                            dark: isDark,
                            color: context.qfSuccessText,
                            size: 10,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            isSelected
                ? Icons.check_circle_rounded
                : Icons.arrow_forward_ios_rounded,
            color: isSelected ? AppColors.accent : context.qfTextSecondary,
            size: isSelected ? 22 : 15,
          ),
        ],
      ),
    );
  }
}

class _DeviceModelThumbnail extends StatelessWidget {
  final String? imageUrl;
  final String modelName;
  final bool isSelected;

  const _DeviceModelThumbnail({
    required this.imageUrl,
    required this.modelName,
    required this.isSelected,
  });

  Widget _buildIconPlaceholder(BuildContext context) {
    return Container(
      width: 68,
      height: 74,
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primary : context.qfSubtle,
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: isSelected ? AppColors.accent : context.qfBorder),
      ),
      child: Icon(
        Icons.smartphone_rounded,
        color: isSelected ? AppColors.accent : context.qfTextPrimary,
        size: 28,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    final hasRemotePhoto =
        url != null && url.isNotEmpty && url.startsWith('http');

    return Container(
      width: 68,
      height: 74,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: hasRemotePhoto
            ? Colors.white
            : (isSelected ? AppColors.primary : context.qfSubtle),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.accent : context.qfBorder,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: hasRemotePhoto
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.contain,
                memCacheWidth: 204,
                memCacheHeight: 222,
                fadeInDuration: const Duration(milliseconds: 120),
                placeholder: (ctx, _) => Icon(
                  Icons.smartphone_rounded,
                  color: AppColors.primary.withValues(alpha: 0.35),
                  size: 26,
                ),
                errorWidget: (ctx, _, __) => _buildIconPlaceholder(ctx),
              ),
            )
          : _buildIconPlaceholder(context),
    );
  }
}
