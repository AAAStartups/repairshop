import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_step_indicator.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/widgets/qf_phone_auth_card.dart';
import '../../data/booking_repository.dart';
import '../../domain/models/booking_draft.dart';
import '../controllers/booking_flow_controller.dart';

class BookingSummaryScreen extends ConsumerStatefulWidget {
  const BookingSummaryScreen({super.key});

  @override
  ConsumerState<BookingSummaryScreen> createState() =>
      _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends ConsumerState<BookingSummaryScreen> {
  bool _isSubmitting = false;

  Future<void> _submitBooking(BookingDraft draft) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final result =
        await ref.read(bookingRepositoryProvider).submitBooking(draft);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.isSuccess && result.bookingNumber.isNotEmpty) {
      ref.invalidate(userBookingsProvider);
      ref.read(bookingFlowProvider.notifier).resetDraft();
      context.go('/booking-success/${result.bookingNumber}');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              result.message ?? 'Could not confirm booking. Please try again.'),
          backgroundColor: context.qfErrorText,
        ),
      );
    }
  }

  void _showAuthSheet(BookingDraft draft) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        decoration: BoxDecoration(
          color: ctx.qfSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: QFResponsiveContainer(
            maxWidth: 520,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: ctx.qfBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  QFPhoneAuthCard(
                    title: '1-Step Verification',
                    subtitle: 'Your draft and chosen slot are saved',
                    verifyButtonLabel: 'Verify & Confirm Booking',
                    onClose: () => Navigator.pop(ctx),
                    onSuccess: () {
                      Navigator.pop(ctx);
                      _submitBooking(draft);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(bookingFlowProvider);
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: const QFAppBar(
        title: 'Review & Confirm',
        subtitle: 'Zero Advance Payment',
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const QFStepIndicator(
              currentStep: 7,
              totalSteps: 7,
              title: 'Final Review',
              subtitle: 'Confirm Booking',
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color:
                    context.qfIsDark ? AppColors.darkCard : AppColors.primary,
                border: Border(bottom: BorderSide(color: context.qfBorder)),
              ),
              child: const QFResponsiveContainer(
                maxWidth: 1080,
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(Icons.verified_user_rounded,
                          color: AppColors.accent, size: 16),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'COVERAGE VARIES BY REPAIR',
                        style: TextStyle(
                          fontFamily: 'SpaceMono',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktopSplit = constraints.maxWidth >= 960;
                  final isDark = context.qfIsDark;

                  final deviceCard = Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.qfCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.qfBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ExcludeSemantics(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: context.qfSubtle,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: context.qfBorder),
                                ),
                                child: Icon(Icons.smartphone_rounded,
                                    color: context.qfTextPrimary, size: 20),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${draft.brandName ?? 'Device'} ${draft.modelName ?? ''}'
                                        .trim(),
                                    style: TextStyle(
                                      fontFamily: 'SpaceGrotesk',
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      color: context.qfTextPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Selected for doorstep diagnosis & repair',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      color: context.qfTextSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: context.qfSubtle,
                                      borderRadius: BorderRadius.circular(6),
                                      border:
                                          Border.all(color: context.qfBorder),
                                    ),
                                    child: Text(
                                      draft.partTier == 'COMPATIBLE'
                                          ? 'GRADE-A COMPATIBLE'
                                          : 'OEM ORIGINAL',
                                      style: AppTypography.mono(
                                        dark: isDark,
                                        color: context.qfAccentText,
                                        size: 10,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(color: context.qfDivider),
                        ),
                        Text(
                          'SELECTED MODULES',
                          style: AppTypography.mono(
                            dark: isDark,
                            color: context.qfTextSecondary,
                            size: 10.5,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (draft.selectedServiceNames.isEmpty)
                          Text(
                            'Diagnostic Inspection Request',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: context.qfTextPrimary,
                            ),
                          )
                        else
                          ...draft.selectedServiceNames.map(
                            (s) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      color: context.qfSuccessText, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      s,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.qfTextPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (draft.problemDescription != null &&
                            draft.problemDescription!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: context.qfSubtle,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: context.qfBorder),
                            ),
                            child: Text(
                              'Notes: ${draft.problemDescription}',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                color: context.qfTextSecondary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );

                  final pickupCard = Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.qfCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.qfBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ExcludeSemantics(
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: context.qfSubtle,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: context.qfBorder),
                                ),
                                child: Icon(Icons.schedule_rounded,
                                    color: context.qfAccentText, size: 20),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    draft.pickupDate != null
                                        ? DateFormat('EEE, dd MMM yyyy')
                                            .format(draft.pickupDate!)
                                        : 'Tomorrow',
                                    style: TextStyle(
                                      fontFamily: 'SpaceGrotesk',
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: context.qfTextPrimary,
                                    ),
                                  ),
                                  Text(
                                    draft.pickupTimeSlot ??
                                        '9:00 AM – 12:00 PM',
                                    style: AppTypography.mono(
                                      dark: isDark,
                                      color: context.qfAccentText,
                                      size: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(color: context.qfDivider),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_on_rounded,
                                color: context.qfTextSecondary, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                draft.fullAddress.isEmpty
                                    ? 'Address not specified'
                                    : draft.fullAddress,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: context.qfTextPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );

                  final pricingCard = Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.qfCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.qfBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Estimated Breakdown',
                                style: TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfTextPrimary,
                                ),
                              ),
                            ),
                            Text(
                              'PAY POST-REPAIR',
                              style: AppTypography.mono(
                                dark: isDark,
                                color: context.qfSuccessText,
                                size: 10.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _BillRow(
                          label: 'Estimated Hardware & Service',
                          value: draft.estimatedCost > 0
                              ? '₹${draft.estimatedCost.toInt()}'
                              : 'On Inspection',
                        ),
                        const SizedBox(height: 8),
                        _BillRow(
                          label: 'Doorstep Pickup & Return',
                          value: 'FREE',
                          valueColor: context.qfSuccessText,
                        ),
                        const SizedBox(height: 8),
                        _BillRow(
                          label: 'Repair-specific coverage',
                          value: 'INCLUDED',
                          valueColor: context.qfAccentText,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(color: context.qfDivider),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Estimated Cost',
                                    style: TextStyle(
                                      fontFamily: 'SpaceGrotesk',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: context.qfTextPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Confirmed post-lab diagnosis',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11.5,
                                      color: context.qfTextSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              draft.estimatedCost > 0
                                  ? '₹${draft.estimatedCost.toInt()}'
                                  : 'On Inspection',
                              style:
                                  AppTypography.price(dark: isDark, size: 20),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );

                  final assuranceCard = Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.accent
                          .withValues(alpha: isDark ? 0.14 : 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined,
                            color: context.qfAccentText, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '₹0 advance payment required. Test your repaired phone at doorstep before paying.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: context.qfTextPrimary,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  final confirmBtn = QFButton(
                    label: auth.isAuthenticated
                        ? 'Confirm Booking'
                        : 'Verify phone to book',
                    variant: QFButtonVariant.accent,
                    suffixIcon: Icons.arrow_forward_rounded,
                    isLoading: _isSubmitting,
                    height: 52,
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            if (auth.isAuthenticated) {
                              _submitBooking(draft);
                            } else {
                              _showAuthSheet(draft);
                            }
                          },
                  );

                  if (isDesktopSplit) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: QFResponsiveContainer(
                        maxWidth: 1080,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 7,
                              child: Column(
                                children: [
                                  deviceCard,
                                  const SizedBox(height: 14),
                                  pickupCard,
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  pricingCard,
                                  const SizedBox(height: 14),
                                  assuranceCard,
                                  const SizedBox(height: 16),
                                  confirmBtn,
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: [
                      Expanded(
                        child: QFResponsiveContainer(
                          maxWidth: 760,
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              deviceCard,
                              const SizedBox(height: 12),
                              pickupCard,
                              const SizedBox(height: 12),
                              pricingCard,
                              const SizedBox(height: 12),
                              assuranceCard,
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      QFFlowBottomBar(
                        maxWidth: 760,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'TOTAL ESTIMATE',
                                    style: AppTypography.mono(
                                      dark: isDark,
                                      color: context.qfTextSecondary,
                                      size: 10,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    draft.estimatedCost > 0
                                        ? '₹${draft.estimatedCost.toInt()}'
                                        : 'Free Diagnosis',
                                    style: AppTypography.price(
                                        dark: isDark, size: 18),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(flex: 3, child: confirmBtn),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  final String label;
  final String value;

  final Color? valueColor;

  const _BillRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: context.qfTextSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: valueColor ?? context.qfTextPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
