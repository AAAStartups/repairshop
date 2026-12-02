import 'dart:async';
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
import '../../domain/models/device_model.dart';

class ModelSelectionScreen extends ConsumerStatefulWidget {
  const ModelSelectionScreen({super.key});

  @override
  ConsumerState<ModelSelectionScreen> createState() => _ModelSelectionScreenState();
}

class _ModelListItem {
  final String? headerSeries;
  final bool isFirstHeader;
  final DeviceModel? model;

  const _ModelListItem.header(this.headerSeries, {required this.isFirstHeader}) : model = null;
  const _ModelListItem.row(this.model)
      : headerSeries = null,
        isFirstHeader = false;
}

class _ModelSelectionScreenState extends ConsumerState<ModelSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _search = '';
  String? _selectedModelId;
  String _selectedSeries = 'All';
  bool _isNavigating = false;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.isEmpty) {
      if (_search.isNotEmpty) setState(() => _search = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 100), () {
      if (mounted && _search != value) {
        setState(() => _search = value);
      }
    });
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _search = '';
      _selectedSeries = 'All';
    });
  }

  Future<void> _handleSelectModel(DeviceModel model) async {
    if (_isNavigating) return;
    _isNavigating = true;
    setState(() => _selectedModelId = model.id);
    ref.read(bookingFlowProvider.notifier).selectModel(model.id, model.name);

    await context.push('/select-repairs');
    if (mounted) setState(() => _isNavigating = false);
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(bookingFlowProvider);
    final brandId = draft.brandId ?? 'apple';
    final brandName = draft.brandName ?? 'Apple';
    final modelsAsync = ref.watch(deviceModelsListProvider(brandId));
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final chipRailHeight = (50.0 * textScale.clamp(1.0, 1.4)).clamp(50.0, 72.0);

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(
        title: 'Select Device Model',
        subtitle: '$brandName supported devices',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            QFStepIndicator(
              currentStep: 2,
              totalSteps: 7,
              title: 'Choose Model',
              subtitle: '$brandName Hardware Profile',
            ),

            // Search Bar
            Container(
              width: double.infinity,
              color: context.qfSurface,
              child: QFResponsiveContainer(
                maxWidth: 960,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.qfTextPrimary,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Search $brandName Model',
                    hintText: 'e.g. Pro Max, Ultra, Plus...',
                    prefixIcon: Icon(Icons.search_rounded, color: context.qfBrandHighlight, size: 20),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            icon: Icon(Icons.clear_rounded, size: 18, color: context.qfTextSecondary),
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              setState(() => _search = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),

            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 960,
                child: modelsAsync.when(
                  loading: () => const SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: QFShimmerList(count: 6, itemHeight: 78),
                  ),
                  error: (_, __) => QFErrorView(
                    title: 'Unable to load $brandName models',
                    message: 'Please check your internet connection and retry.',
                    onRetry: () => ref.invalidate(deviceModelsListProvider(brandId)),
                  ),
                  data: (models) {
                    if (models.isEmpty) {
                      return QFEmptyView(
                        title: 'No models found for $brandName',
                        message: 'Try selecting another brand from the previous step.',
                        icon: Icons.devices_other_rounded,
                        buttonLabel: 'Change Brand',
                        onAction: () => context.pop(),
                      );
                    }

                    final seriesSet = <String>{'All'};
                    for (final m in models) {
                      if (m.series != null && m.series!.isNotEmpty) {
                        seriesSet.add(m.series!);
                      }
                    }
                    final seriesList = seriesSet.toList();

                    final query = _search.toLowerCase().trim();
                    final filtered = models.where((m) {
                      final matchesSearch = query.isEmpty || m.name.toLowerCase().contains(query);
                      final matchesSeries = _selectedSeries == 'All' || m.series == _selectedSeries;
                      return matchesSearch && matchesSeries;
                    }).toList();

                    // Group models by series then flatten for true row-by-row ListView virtualization.
                    final Map<String, List<DeviceModel>> grouped = {};
                    for (final m in filtered) {
                      final s = m.series ?? 'Other Models';
                      grouped.putIfAbsent(s, () => []).add(m);
                    }
                    final List<_ModelListItem> flatItems = [];
                    var isFirst = true;
                    for (final entry in grouped.entries) {
                      flatItems.add(_ModelListItem.header(entry.key, isFirstHeader: isFirst));
                      isFirst = false;
                      for (final m in entry.value) {
                        flatItems.add(_ModelListItem.row(m));
                      }
                    }

                    return Column(
                      children: [
                        if (seriesList.length > 2)
                          Container(
                            width: double.infinity,
                            color: context.qfSurface,
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: SizedBox(
                              height: chipRailHeight,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                physics: qfScrollPhysics,
                                itemCount: seriesList.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final s = seriesList[index];
                                  final isSelected = _selectedSeries == s;

                                  return QFPressable(
                                    onTap: () => setState(() => _selectedSeries = s),
                                    selected: isSelected,
                                    semanticLabel: 'Filter by $s series',
                                    excludeChildSemantics: true,
                                    focusBorderRadius: 24,
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: isSelected ? AppColors.primary : context.qfSubtle,
                                          borderRadius: BorderRadius.circular(24),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.accent
                                                : context.qfAccessibleBorder.withValues(alpha: 0.6),
                                          ),
                                        ),
                                        child: Text(
                                          s,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12,
                                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                            color: isSelected ? Colors.white : context.qfTextPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                        Expanded(
                          child: flatItems.isEmpty
                              ? QFEmptyView(
                                  title: 'No matching model',
                                  message: 'Try clearing your search or choosing "All" series.',
                                  icon: Icons.search_off_rounded,
                                  buttonLabel: 'Reset Filter',
                                  onAction: _resetFilters,
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  physics: qfScrollPhysics,
                                  itemCount: flatItems.length,
                                  itemBuilder: (context, index) {
                                    final item = flatItems[index];
                                    if (item.headerSeries != null) {
                                      return Padding(
                                        padding: EdgeInsets.only(bottom: 8, top: item.isFirstHeader ? 0 : 14),
                                        child: Semantics(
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
                                              Expanded(
                                                child: Text(
                                                  item.headerSeries!.toUpperCase(),
                                                  style: TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: context.qfTextPrimary,
                                                    letterSpacing: 0.6,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }

                                    final model = item.model!;
                                    final isSelected = _selectedModelId == model.id;
                                    return RepaintBoundary(
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: QFPressable(
                                          onTap: () => _handleSelectModel(model),
                                          selected: isSelected,
                                          semanticLabel:
                                              '${model.name}, OEM parts available, ${model.releaseYear ?? ''}',
                                          excludeChildSemantics: true,
                                          pressedScale: 0.985,
                                          focusBorderRadius: 18,
                                          child: Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: context.qfCard,
                                              borderRadius: BorderRadius.circular(18),
                                              border: Border.all(
                                                color: isSelected
                                                    ? context.qfBrandHighlight
                                                    : context.qfAccessibleBorder.withValues(alpha: 0.55),
                                                width: isSelected ? 2 : 1,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                _DeviceModelThumbnail(
                                                  imageUrl: model.imageUrl,
                                                  isSelected: isSelected,
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        model.name,
                                                        style: TextStyle(
                                                          fontFamily: 'Inter',
                                                          fontSize: 15,
                                                          fontWeight: FontWeight.w800,
                                                          color: context.qfTextPrimary,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Wrap(
                                                        spacing: 8,
                                                        runSpacing: 4,
                                                        crossAxisAlignment: WrapCrossAlignment.center,
                                                        children: [
                                                          if (model.releaseYear != null)
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                  horizontal: 6, vertical: 2),
                                                              decoration: BoxDecoration(
                                                                color: context.qfSubtle,
                                                                borderRadius: BorderRadius.circular(6),
                                                              ),
                                                              child: Text(
                                                                '${model.releaseYear}',
                                                                style: TextStyle(
                                                                  fontFamily: 'Inter',
                                                                  fontSize: 10.5,
                                                                  fontWeight: FontWeight.w700,
                                                                  color: context.qfTextSecondary,
                                                                ),
                                                              ),
                                                            ),
                                                          Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              Icon(Icons.check_circle_rounded,
                                                                  size: 13, color: context.qfSuccessText),
                                                              const SizedBox(width: 4),
                                                              Text(
                                                                'OEM Parts Available',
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
                                                    ],
                                                  ),
                                                ),
                                                Icon(
                                                  Icons.arrow_forward_ios_rounded,
                                                  size: 16,
                                                  color: context.qfTextSecondary,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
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
}

class _DeviceModelThumbnail extends StatelessWidget {
  final String? imageUrl;
  final bool isSelected;

  const _DeviceModelThumbnail({
    required this.imageUrl,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final fallbackIcon = Container(
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primary : context.qfSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Icon(
          Icons.smartphone_rounded,
          color: isSelected ? AppColors.accent : context.qfBrandHighlight,
          size: 24,
        ),
      ),
    );

    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    return Container(
      width: 56,
      height: 56,
      padding: EdgeInsets.all(hasImage ? 4 : 0),
      decoration: BoxDecoration(
        color: hasImage
            ? Colors.white
            : (isSelected ? AppColors.primary : context.qfSubtle),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? AppColors.accent
              : context.qfBorder.withValues(alpha: 0.7),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: hasImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(
                imageUrl: imageUrl!,
                memCacheWidth: 168,
                memCacheHeight: 168,
                fit: BoxFit.contain,
                placeholder: (_, __) => Center(
                  child: Icon(
                    Icons.smartphone_rounded,
                    color: AppColors.primary.withValues(alpha: 0.35),
                    size: 22,
                  ),
                ),
                errorWidget: (_, __, ___) => fallbackIcon,
              ),
            )
          : fallbackIcon,
    );
  }
}
