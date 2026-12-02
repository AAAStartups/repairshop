import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../../../booking/presentation/controllers/booking_flow_controller.dart';
import '../../data/catalog_repository.dart';

class RepairSelectionScreen extends ConsumerWidget {
  const RepairSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(bookingFlowProvider);
    final selectedIds = draft.selectedServiceIds;
    final brandName = draft.brandName ?? 'Apple';
    final modelName = draft.modelName ?? 'Device';
    final modelId = draft.modelId ?? 'default';
    final repairsAsync = ref.watch(repairServicesListProvider(modelId));

    // Apply preselected category from HomeScreen once repairs resolve
    ref.listen(repairServicesListProvider(modelId), (_, next) {
      final list = next.valueOrNull;
      final targetCat = ref.read(bookingFlowProvider).preselectedCategory?.toUpperCase();
      if (list != null && list.isNotEmpty && targetCat != null) {
        final match = list.where(
          (s) => (s.category ?? '').toUpperCase().contains(targetCat),
        );
        if (match.isNotEmpty) {
          final svc = match.first;
          ref.read(bookingFlowProvider.notifier).preselectServiceOnce(
                svc.id,
                svc.name,
                svc.estimatedPrice ?? 0,
              );
        }
      }
    });

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(
        title: 'Select Required Service(s)',
        subtitle: '$brandName $modelName',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 3,
              totalSteps: 7,
              title: 'Select Issues',
              subtitle: 'Pick one or more repairs',
            ),

            Container(
              width: double.infinity,
              color: context.qfBrandHighlight.withValues(alpha: 0.08),
              child: QFResponsiveContainer(
                maxWidth: 840,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(Icons.touch_app_rounded, size: 15, color: context.qfBrandHighlight),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Multi-select supported. Free doorstep diagnosis is included with every repair.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: context.qfTextPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 840,
                child: repairsAsync.when(
                  loading: () => const SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: QFShimmerList(count: 6, itemHeight: 110),
                  ),
                  error: (_, __) => QFErrorView(
                    title: 'Unable to load repair prices',
                    message: 'Please check your connection and retry.',
                    onRetry: () => ref.invalidate(repairServicesListProvider(modelId)),
                  ),
                  data: (services) {
                    if (services.isEmpty) {
                      return QFEmptyView(
                        title: 'No repair services listed',
                        message: 'Try selecting another model or proceed with custom symptoms.',
                        buttonLabel: 'Change Model',
                        onAction: () => context.pop(),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      physics: qfScrollPhysics,
                      itemCount: services.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final service = services[index];
                        final isSelected = selectedIds.contains(service.id);

                        return RepaintBoundary(
                          child: QFPressable(
                            onTap: () {
                              ref.read(bookingFlowProvider.notifier).toggleService(
                                    service.id,
                                    service.name,
                                    service.estimatedPrice ?? 0,
                                  );
                            },
                            checked: isSelected,
                            semanticLabel:
                                '${service.name}, ${service.priceDisplay}, ${service.estimatedTime ?? ''}, ${service.warrantyPeriod ?? ''} warranty',
                            excludeChildSemantics: true,
                            pressedScale: 0.985,
                            focusBorderRadius: 20,
                            child: Container(
                              padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: context.qfCard,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? context.qfBrandHighlight
                                    : context.qfAccessibleBorder.withValues(alpha: 0.55),
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppColors.primary : context.qfSubtle,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      service.iconData,
                                      size: 24,
                                      color: isSelected ? AppColors.accent : context.qfBrandHighlight,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              service.name,
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: context.qfTextPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          AnimatedContainer(
                                            duration: const Duration(milliseconds: 200),
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              color: isSelected ? AppColors.accent : Colors.transparent,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSelected ? AppColors.accent : context.qfAccessibleBorder,
                                                width: 1.8,
                                              ),
                                            ),
                                            child: isSelected
                                                ? const Icon(Icons.check_rounded, size: 16, color: AppColors.primary)
                                                : null,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        service.description,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12.5,
                                          color: context.qfTextSecondary,
                                          height: 1.35,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: context.qfSubtle,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              service.priceDisplay,
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w900,
                                                color: context.qfTextPrimary,
                                              ),
                                            ),
                                          ),
                                          if (service.estimatedTime != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: context.qfSubtle,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.schedule_rounded, size: 12, color: context.qfTextSecondary),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    service.estimatedTime!,
                                                    style: TextStyle(
                                                      fontFamily: 'Inter',
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: context.qfTextSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (service.warrantyPeriod != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: AppColors.success.withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.verified_user_rounded, size: 12, color: context.qfSuccessText),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    service.warrantyPeriod!,
                                                    style: TextStyle(
                                                      fontFamily: 'Inter',
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: context.qfSuccessText,
                                                    ),
                                                  ),
                                                ],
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
                        ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),

            if (selectedIds.isNotEmpty)
              QFFlowBottomBar(
                maxWidth: 840,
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
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${selectedIds.length} SELECTED',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              draft.estimatedCost > 0
                                  ? '₹${draft.estimatedCost.toInt()} est.'
                                  : 'Price on diagnosis',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: context.qfTextPrimary,
                              ),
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
