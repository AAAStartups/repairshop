import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../../../booking/presentation/controllers/booking_flow_controller.dart';
import '../../data/catalog_repository.dart';

class RepairSelectionScreen extends ConsumerStatefulWidget {
  const RepairSelectionScreen({super.key});

  @override
  ConsumerState<RepairSelectionScreen> createState() => _RepairSelectionScreenState();
}

class _RepairSelectionScreenState extends ConsumerState<RepairSelectionScreen> {
  bool _specsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(bookingFlowProvider);
    final modelId = draft.modelId ?? '';
    final modelName = draft.modelName ?? 'Smartphone';
    final brandName = draft.brandName ?? '';
    final selectedIds = draft.selectedServiceIds;
    final isDark = context.qfIsDark;

    final repairsAsync = ref.watch(repairServicesListProvider(modelId));

    ref.listen(repairServicesListProvider(modelId), (_, next) {
      next.whenData((list) {
        final targetCat = ref.read(bookingFlowProvider).preselectedCategory?.toUpperCase();
        final currentTier = ref.read(bookingFlowProvider).partTier;
        if (targetCat != null && list.isNotEmpty) {
          final match = list.firstWhere(
            (s) => (s.category ?? '').toUpperCase().contains(targetCat),
            orElse: () => list.first,
          );
          if ((match.category ?? '').toUpperCase().contains(targetCat)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              ref.read(bookingFlowProvider.notifier).preselectServiceOnce(
                    match.id,
                    match.name,
                    match.priceForTier(currentTier) ?? 0,
                  );
            });
          }
        }
      });
    });

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(
        title: '$brandName $modelName'.trim(),
        subtitle: 'Configure repairs & view OEM spec rates',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            QFStepIndicator(
              currentStep: 3,
              totalSteps: 7,
              title: 'Configure Repairs',
              subtitle: modelName,
            ),

            // Expandable Hardware Lab Spec Sheet Drawer
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: context.qfSurface,
                border: Border(bottom: BorderSide(color: context.qfDivider)),
              ),
              child: QFResponsiveContainer(
                maxWidth: 1080,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QFPressable(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _specsExpanded = !_specsExpanded);
                      },
                      semanticLabel: 'Lab Spec Sheet, tap to toggle warranty and process details',
                      excludeChildSemantics: true,
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: context.qfSubtle,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: context.qfBorder),
                              ),
                              child: Text(
                                'OEM SPEC',
                                style: AppTypography.mono(
                                  dark: isDark,
                                  color: context.qfAccentText,
                                  size: 10,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Multi-select issues supported • Pay after doorstep test',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption(dark: isDark).copyWith(
                                  color: context.qfTextPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              _specsExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: context.qfTextSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_specsExpanded)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.qfSubtle,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.qfBorder),
                          ),
                          child: Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            children: [
                              _SpecBadgeRow(
                                icon: Icons.verified_user_outlined,
                                text: '180-Day Part & Labor Warranty',
                                isDark: isDark,
                              ),
                              _SpecBadgeRow(
                                icon: Icons.lock_outline_rounded,
                                text: 'Zero Data Wipe (On-Device Repair)',
                                isDark: isDark,
                              ),
                              _SpecBadgeRow(
                                icon: Icons.bolt_rounded,
                                text: '30-Min ESD-Safe Doorstep Van',
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Service configurator grid/list
            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 1080,
                child: repairsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: QFShimmerList(count: 6, itemHeight: 112),
                  ),
                  error: (_, __) => QFErrorView(
                    title: 'Could not load repair catalog',
                    message: 'Please check your connection and try again.',
                    onRetry: () => ref.invalidate(repairServicesListProvider(modelId)),
                  ),
                  data: (services) {
                    if (services.isEmpty) {
                      return QFEmptyView(
                        title: 'Custom diagnosis required',
                        message: 'No standard preset listed for $modelName yet.',
                        buttonLabel: 'Go Back',
                        onAction: () => context.pop(),
                      );
                    }

                    final activeTier = draft.partTier;
                    final hasTierOptions = services.any((s) => s.supportsQualityTier);

                    return Column(
                      children: [
                        if (hasTierOptions)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                            child: _PartTierSelector(
                              selectedTier: activeTier,
                              isDark: isDark,
                              onSelect: (tier) {
                                HapticFeedback.selectionClick();
                                ref.read(bookingFlowProvider.notifier).setPartTier(tier, services);
                              },
                            ),
                          ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final cols = constraints.maxWidth >= 780 ? 2 : 1;
                              return GridView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                                physics: qfScrollPhysics,
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  mainAxisExtent: cols == 1 ? 140 : 148,
                                ),
                                itemCount: services.length,
                                itemBuilder: (context, index) {
                                  final service = services[index];
                                  final isSelected = selectedIds.contains(service.id);
                                  final tierPrice = service.priceForTier(activeTier) ?? 0;

                                  return QFPressable(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      ref.read(bookingFlowProvider.notifier).toggleService(
                                            service.id,
                                            service.name,
                                            tierPrice,
                                          );
                                    },
                                    selected: isSelected,
                                    semanticLabel:
                                        '${service.name}, ${service.priceDisplayForTier(activeTier)}, ${service.warrantyForTier(activeTier)}, ${service.estimatedTime ?? '30 mins'}, ${isSelected ? 'selected' : 'not selected'}',
                                    excludeChildSemantics: true,
                                    pressedScale: 0.985,
                                    focusBorderRadius: 16,
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: context.qfCard,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isSelected ? AppColors.accent : context.qfBorder,
                                          width: isSelected ? 1.8 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? (isDark ? AppColors.darkSubtle : AppColors.primary)
                                                  : context.qfSubtle,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: isSelected ? AppColors.accent : context.qfBorder,
                                              ),
                                            ),
                                            child: Icon(
                                              service.iconData,
                                              color: isSelected ? AppColors.accent : context.qfTextPrimary,
                                              size: 21,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        service.name,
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
                                                    const SizedBox(width: 8),
                                                    AnimatedContainer(
                                                      duration: const Duration(milliseconds: 180),
                                                      width: 24,
                                                      height: 24,
                                                      decoration: BoxDecoration(
                                                        color: isSelected ? AppColors.accent : Colors.transparent,
                                                        borderRadius: BorderRadius.circular(7),
                                                        border: Border.all(
                                                          color: isSelected
                                                              ? AppColors.accent
                                                              : context.qfAccessibleBorder,
                                                          width: 1.6,
                                                        ),
                                                      ),
                                                      child: isSelected
                                                          ? const Icon(Icons.check_rounded, size: 16, color: AppColors.black)
                                                          : null,
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  service.description,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 12,
                                                    color: context.qfTextSecondary,
                                                    height: 1.35,
                                                  ),
                                                ),
                                                const Spacer(),
                                                Row(
                                                  children: [
                                                    Text(
                                                      service.priceDisplayForTier(activeTier),
                                                      style: AppTypography.price(dark: isDark, size: 15.5),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    if (service.mrpDisplay != null && !service.isPriceOnInspection)
                                                      Flexible(
                                                        child: Text(
                                                          service.mrpDisplay!,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: AppTypography.mono(
                                                            dark: isDark,
                                                            color: context.qfTextSecondary,
                                                            size: 10,
                                                            weight: FontWeight.w400,
                                                          ).copyWith(decoration: TextDecoration.lineThrough),
                                                        ),
                                                      ),
                                                    const SizedBox(width: 6),
                                                    Expanded(
                                                      child: Align(
                                                        alignment: Alignment.centerRight,
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                          decoration: BoxDecoration(
                                                            color: context.qfSubtle,
                                                            borderRadius: BorderRadius.circular(6),
                                                            border: Border.all(color: context.qfBorder),
                                                          ),
                                                          child: Text(
                                                            '${service.warrantyForTier(activeTier)} • ${service.estimatedTime ?? '30m'}',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: AppTypography.mono(
                                                              dark: isDark,
                                                              color: context.qfTextSecondary,
                                                              size: 9.5,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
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
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),

            // Sticky Hardware Checkout Summary Bar
            if (selectedIds.isNotEmpty)
              QFFlowBottomBar(
                maxWidth: 1080,
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: context.qfPrimaryCtaBg,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '${selectedIds.length} MODULE${selectedIds.length > 1 ? 'S' : ''} SELECTED',
                                style: AppTypography.mono(
                                  color: context.qfPrimaryCtaFg,
                                  size: 9.5,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              draft.estimatedCost > 0
                                  ? '₹${draft.estimatedCost.toInt()} est.'
                                  : 'Price on diagnosis',
                              style: AppTypography.price(dark: isDark, size: 19),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    QFButton(
                      label: 'Next: Details',
                      variant: QFButtonVariant.accent,
                      suffixIcon: Icons.arrow_forward_rounded,
                      width: 175,
                      height: 50,
                      onPressed: () => context.push('/describe-problem'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PartTierSelector extends StatelessWidget {
  final String selectedTier;
  final bool isDark;
  final ValueChanged<String> onSelect;

  const _PartTierSelector({
    required this.selectedTier,
    required this.isDark,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isOem = selectedTier != 'COMPATIBLE';
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.qfSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.qfBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TierOptionTile(
              title: 'OEM Original',
              subtitle: '180d Warranty',
              selected: isOem,
              isDark: isDark,
              onTap: () => onSelect('OEM'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _TierOptionTile(
              title: 'Grade-A Compatible',
              subtitle: 'Save 22% • 90d',
              selected: !isOem,
              isDark: isDark,
              onTap: () => onSelect('COMPATIBLE'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TierOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _TierOptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return QFPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: '$title, $subtitle',
      excludeChildSemantics: true,
      pressedScale: 0.98,
      focusBorderRadius: 11,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? context.qfPrimaryCtaBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.accent : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? context.qfPrimaryCtaFg : context.qfTextPrimary,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.mono(
                dark: isDark,
                size: 9.5,
                color: selected
                    ? context.qfPrimaryCtaFg.withValues(alpha: 0.85)
                    : context.qfTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecBadgeRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isDark;

  const _SpecBadgeRow({
    required this.icon,
    required this.text,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: context.qfSuccessText),
        const SizedBox(width: 6),
        Text(
          text,
          style: AppTypography.caption(dark: isDark).copyWith(
            color: context.qfTextPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
