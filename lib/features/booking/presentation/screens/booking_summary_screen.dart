import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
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
  ConsumerState<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends ConsumerState<BookingSummaryScreen> {
  bool _isSubmitting = false;

  Future<void> _submitBooking(BookingDraft draft) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final result = await ref.read(bookingRepositoryProvider).submitBooking(draft);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.isSuccess && result.bookingNumber.isNotEmpty) {
      ref.invalidate(userBookingsProvider);
      ref.read(bookingFlowProvider.notifier).resetDraft();
      context.go('/booking-success/${result.bookingNumber}');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message ?? 'Could not confirm booking. Please try again.'),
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
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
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
              color: AppColors.primary,
              child: const QFResponsiveContainer(
                maxWidth: 760,
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(Icons.verified_user_rounded, color: AppColors.accent, size: 16),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '100% Genuine Parts • 180-Day QuickFix Guarantee',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 760,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // 1. Device & Services
                    Container(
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
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: context.qfBrandHighlight.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.smartphone_rounded, color: context.qfBrandHighlight, size: 20),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${draft.brandName ?? 'Device'} ${draft.modelName ?? ''}'.trim(),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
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
                            'SELECTED SERVICES',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: context.qfTextSecondary,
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
                                    Icon(Icons.check_circle_rounded, color: context.qfSuccessText, size: 16),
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
                          if (draft.problemDescription != null && draft.problemDescription!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: context.qfSubtle,
                                borderRadius: BorderRadius.circular(10),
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
                    ),

                    const SizedBox(height: 12),

                    // 2. Pickup & Address Card
                    Container(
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
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(Icons.schedule_rounded, color: context.qfTextPrimary, size: 20),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      draft.pickupDate != null
                                          ? DateFormat('EEE, dd MMM yyyy').format(draft.pickupDate!)
                                          : 'Tomorrow',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: context.qfTextPrimary,
                                      ),
                                    ),
                                    Text(
                                      draft.pickupTimeSlot ?? '9:00 AM – 12:00 PM',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: context.qfBrandHighlight,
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
                              Icon(Icons.location_on_rounded, color: context.qfTextSecondary, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  draft.fullAddress.isEmpty ? 'Address not specified' : draft.fullAddress,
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
                    ),

                    const SizedBox(height: 12),

                    // 3. Pricing Breakdown Card
                    Container(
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
                                  'Estimated Price Breakdown',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: context.qfTextPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                'Pay Post-Repair',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.qfSuccessText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _BillRow(
                            label: 'Estimated Hardware & Service',
                            value: draft.estimatedCost > 0 ? '₹${draft.estimatedCost.toInt()}' : 'On Inspection',
                          ),
                          const SizedBox(height: 8),
                          _BillRow(
                            label: 'Doorstep Pickup & Return',
                            value: 'FREE',
                            struckValue: '₹149',
                            valueColor: context.qfSuccessText,
                          ),
                          const SizedBox(height: 8),
                          _BillRow(
                            label: '6-Month Protection Warranty',
                            value: 'INCLUDED',
                            valueColor: context.qfBrandHighlight,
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
                                        fontFamily: 'Inter',
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: context.qfTextPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Final quote confirmed post-lab diagnosis',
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
                                draft.estimatedCost > 0 ? '₹${draft.estimatedCost.toInt()}' : 'On Inspection',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: context.qfBrandHighlight,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Assurance Box
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.shield_outlined, color: context.qfTextPrimary, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No advance payment required. Inspect your repaired device at doorstep before paying.',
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
                    ),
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
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: context.qfTextSecondary,
                          ),
                        ),
                        Text(
                          draft.estimatedCost > 0 ? '₹${draft.estimatedCost.toInt()}' : 'Free Diagnosis',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: context.qfTextPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: QFButton(
                      label: 'Confirm Booking',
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
                    ),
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

class _BillRow extends StatelessWidget {
  final String label;
  final String value;
  final String? struckValue;
  final Color? valueColor;

  const _BillRow({
    required this.label,
    required this.value,
    this.struckValue,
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
            if (struckValue != null) ...[
              Semantics(
                label: 'Original price $struckValue',
                excludeSemantics: true,
                child: Text(
                  struckValue!,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: context.qfTextSecondary,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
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
