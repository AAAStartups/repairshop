import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_responsive.dart';

class WarrantyCertificateScreen extends StatelessWidget {
  final String orderId;
  final String? deviceName;
  final double? amount;

  const WarrantyCertificateScreen({
    super.key,
    required this.orderId,
    this.deviceName,
    this.amount,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final issueDate = DateFormat('dd MMM yyyy').format(now);
    final expiryDate = DateFormat('dd MMM yyyy').format(now.add(const Duration(days: 180)));
    final device = deviceName ?? 'Smartphone Device';
    final total = amount != null ? '₹${amount!.toInt()}' : '₹3,899';

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(
        title: 'Warranty & Tax Invoice',
        subtitle: 'Order #$orderId',
        actions: [
          IconButton(
            tooltip: 'Download tax invoice PDF',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Generating official tax invoice PDF with GST compliance...'),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
            icon: Icon(Icons.download_rounded, color: context.qfTextPrimary),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: QFResponsiveContainer(
          maxWidth: 720,
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const BouncingScrollPhysics(),
            children: [
              // Metallic Hardware Warranty Pass (Apple Wallet Studio Style)
              Container(
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: context.qfBorder, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Pass Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF1A1A20), AppColors.darkBackground],
                        ),
                        border: Border(bottom: BorderSide(color: AppColors.darkBorder)),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(21)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              ExcludeSemantics(
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: AppColors.accent),
                                  ),
                                  child: const Icon(Icons.verified_user_rounded, color: AppColors.accent, size: 20),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'quickfix. Hardware Pass',
                                      style: TextStyle(
                                        fontFamily: 'SpaceGrotesk',
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'CLASS-100 LAB CERTIFIED',
                                      style: TextStyle(
                                        fontFamily: 'SpaceMono',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accent,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.accent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '180 DAYS',
                                  style: TextStyle(
                                    fontFamily: 'SpaceMono',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Semantics(
                            header: true,
                            child: const Text(
                              'DIAMOND SERVICE WARRANTY CERTIFICATE',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accent,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'SERIAL: QF-WAR-${orderId.replaceAll("QF-", "")}',
                            style: const TextStyle(
                              fontFamily: 'SpaceMono',
                              fontSize: 11,
                              color: AppColors.darkTextSecondary,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Details
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoRow(context, 'SERVICED DEVICE', device),
                          const SizedBox(height: 14),
                          _buildInfoRow(context, 'SERVICE ORDER ID', orderId),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(child: _buildInfoRow(context, 'ISSUED DATE', issueDate)),
                              Expanded(child: _buildInfoRow(context, 'VALID UNTIL', expiryDate, isHighlight: true)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Divider(color: context.qfDivider),
                          const SizedBox(height: 12),
                          Semantics(
                            header: true,
                            child: Text(
                              'COVERED COMPONENTS & WORKMANSHIP',
                              style: AppTypography.mono(
                                dark: context.qfIsDark,
                                color: context.qfTextSecondary,
                                size: 10.5,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildCoverageItem(context, 'OEM Grade Display & Touch Digitizer Panel'),
                          _buildCoverageItem(context, 'Waterproofing Acoustic Gasket & Frame Adhesive'),
                          _buildCoverageItem(context, 'Zero Touch Sensitivity Loss Guarantee'),
                          _buildCoverageItem(context, 'Free Doorstep Re-Inspection if defects occur'),

                          const SizedBox(height: 16),
                          Divider(color: context.qfDivider),
                          const SizedBox(height: 12),

                          Semantics(
                            header: true,
                            child: Text(
                              'TAX INVOICE BREAKDOWN (ZERO-ADVANCE FULFILLED)',
                              style: AppTypography.mono(
                                dark: context.qfIsDark,
                                color: context.qfTextSecondary,
                                size: 10.5,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildInvoiceRow(context, 'OEM Component & Replacement Fee', total),
                          _buildInvoiceRow(context, 'Class-100 Cleanroom Diagnostics', '₹0 (Free)'),
                          _buildInvoiceRow(context, 'Doorstep Pickup & Return Dispatch', '₹0 (Free)'),
                          _buildInvoiceRow(context, 'GST (18% inclusive)', 'Included'),
                          const SizedBox(height: 10),

                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.qfSubtle,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Total Paid Post-Verification',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: context.qfTextPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  total,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: context.qfBrandHighlight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.success.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.verified_rounded, size: 12, color: context.qfSuccessText),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              'DIGITALLY SIGNED',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.mono(
                                                dark: context.qfIsDark,
                                                color: context.qfSuccessText,
                                                size: 10,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'QuickFix Lab QA Manager',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'SpaceGrotesk',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: context.qfTextPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              ExcludeSemantics(
                                child: Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: context.qfBrandHighlight, width: 1.5),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'QUICKFIX\nSEAL',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: context.qfBrandHighlight,
                                        height: 1.2,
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

              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: QFButton(
                      label: 'Copy Pass ID',
                      variant: QFButtonVariant.outlined,
                      prefixIcon: Icons.copy_rounded,
                      height: 50,
                      fontSize: 13.5,
                      onPressed: () {
                        final serial = 'QF-WAR-${orderId.replaceAll("QF-", "")}';
                        Clipboard.setData(ClipboardData(text: serial));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Warranty Pass $serial copied to clipboard.'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: QFButton(
                      label: 'Claim Guarantee',
                      variant: QFButtonVariant.accent,
                      prefixIcon: Icons.verified_rounded,
                      height: 50,
                      fontSize: 13.5,
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Warranty claim initiated. Technician will be assigned immediately.'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _buildInfoRow(BuildContext context, String label, String value, {bool isHighlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.mono(
            dark: context.qfIsDark,
            color: context.qfTextSecondary,
            size: 10,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isHighlight ? context.qfSuccessText : context.qfTextPrimary,
          ),
        ),
      ],
    );
  }

  static Widget _buildCoverageItem(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(Icons.check_circle_rounded, color: context.qfSuccessText, size: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: context.qfTextInk,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildInvoiceRow(BuildContext context, String item, String price) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              item,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: context.qfTextSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            price,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: context.qfTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
