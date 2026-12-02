import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../tracking/data/tracking_repository.dart';

class TechnicianDashboardScreen extends ConsumerStatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  ConsumerState<TechnicianDashboardScreen> createState() => _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends ConsumerState<TechnicianDashboardScreen> {
  bool _isOnline = true;
  final String _selectedPouchCode = 'TP-9924-BLR';
  bool _isPouchScanned = true;
  bool _isAdvancing = false;

  final Map<String, bool> _diagnosticChecks = {
    'OLED Screen Digitizer & Multi-Touch (10-Point)': true,
    'TrueTone & Ambient Light Calibration': true,
    'FaceID / Biometric Fingerprint Sensor': true,
    'Battery Health Capacity & Thermal Probe': true,
    'Type-C Sub-Board Fast Charging IC (9V/2A)': true,
    'Rear Primary Camera OIS & 4K Video Focus': true,
    'Front TrueDepth Selfie Camera & Mic': true,
    'Stereo Dual Speakers & Earpiece Decibel': true,
    'Proximity Sensor & Accelerometer Gyro': true,
    'Acoustic Waterproofing Perimeter Seal': true,
  };

  @override
  Widget build(BuildContext context) {
    final checkedCount = _diagnosticChecks.values.where((v) => v).length;

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 64,
        leading: Center(
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => context.canPop() ? context.pop() : context.go('/profile'),
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Colors.white),
            ),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Technician Operations Hub',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              'Field Specialist: Rajesh Kannan • ID #QF-T881',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          Semantics(
            label: 'Technician dispatch availability',
            toggled: _isOnline,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isOnline ? 'ONLINE' : 'OFFLINE',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _isOnline ? AppColors.successTextDark : Colors.white70,
                  ),
                ),
                Switch(
                  value: _isOnline,
                  activeThumbColor: AppColors.successTextDark,
                  activeTrackColor: Colors.white24,
                  onChanged: (val) {
                    setState(() => _isOnline = val);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _isOnline
                              ? 'You are now ONLINE for doorstep dispatch.'
                              : 'You are now OFFLINE.',
                        ),
                        backgroundColor: AppColors.primary,
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: QFResponsiveContainer(
        maxWidth: 820,
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const BouncingScrollPhysics(),
          children: [
            // Fleet Status Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.darkBackground,
                border: Border.all(color: AppColors.darkBorder),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.electric_moped_rounded, color: AppColors.accent, size: 24),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assigned Vehicle: KA-03-QF-9081',
                          style: TextStyle(
                            fontFamily: 'SpaceMono',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'ESD Clean Kit & Thermal Diagnostics Onboard',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            color: AppColors.darkTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.successTextDark.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'READY',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.successTextDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Active Dispatch Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: context.qfCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.accent, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'ACTIVE DISPATCH • QF-89421',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        'Slot: 10:00 AM - 12:00 PM',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: context.qfTextSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Arjun Verma • +91 98765 43210',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.qfTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '#402, Green Glen Layout, Outer Ring Road, Bellandur, Bengaluru - 560103',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: context.qfTextSecondary),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.qfSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.phone_iphone_rounded, color: context.qfBrandHighlight, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Apple iPhone 15 Pro • OEM Screen & Digitizer',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: context.qfTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: QFButton(
                          label: 'Navigate to Doorstep',
                          prefixIcon: Icons.navigation_rounded,
                          height: 48,
                          fontSize: 13,
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Launching Google Maps Turn-by-Turn Navigation...')),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton(
                        tooltip: 'Call customer Arjun Verma',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        style: IconButton.styleFrom(
                          backgroundColor: context.qfSubtle,
                          foregroundColor: context.qfTextPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: context.qfBorder),
                          ),
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Calling customer Arjun Verma...')),
                          );
                        },
                        icon: const Icon(Icons.phone_rounded, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Tamper-Proof Pouch Scanner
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
                        child: Semantics(
                          header: true,
                          child: Text(
                            'Tamper-Proof Pouch Verification',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: context.qfTextPrimary,
                            ),
                          ),
                        ),
                      ),
                      Icon(Icons.qr_code_scanner_rounded, color: context.qfBrandHighlight),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Scan the security barcode on the ESD tamper bag in customer presence.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: context.qfTextSecondary),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: context.qfSubtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Seal ID: $_selectedPouchCode',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: context.qfTextPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      QFButton(
                        label: _isPouchScanned ? 'SEAL VERIFIED' : 'SCAN BARCODE',
                        variant: _isPouchScanned ? QFButtonVariant.primary : QFButtonVariant.accent,
                        prefixIcon: _isPouchScanned ? Icons.verified_rounded : Icons.qr_code_rounded,
                        width: 168,
                        height: 48,
                        fontSize: 11.5,
                        onPressed: () {
                          setState(() => _isPouchScanned = true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Barcode TP-9924-BLR validated and locked to order.'),
                              backgroundColor: AppColors.primary,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Diagnostic Checklist with Accessible SwitchListTiles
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
                        child: Semantics(
                          header: true,
                          child: Text(
                            '42-Point Diagnostic Checklist',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: context.qfTextPrimary,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '$checkedCount Core Checked',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: context.qfSuccessText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Record initial hardware inspection before transporting to cleanroom facility.',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: context.qfTextSecondary),
                  ),
                  const SizedBox(height: 8),
                  ..._diagnosticChecks.entries.map((entry) {
                    return SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        entry.key,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: context.qfTextInk,
                        ),
                      ),
                      value: entry.value,
                      activeThumbColor: context.qfSuccessText,
                      onChanged: (val) => setState(() => _diagnosticChecks[entry.key] = val),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 20),

            QFButton(
              label: 'Complete Stage & Seal in Tamper Pouch',
              variant: QFButtonVariant.accent,
              prefixIcon: Icons.check_circle_rounded,
              isLoading: _isAdvancing,
              onPressed: _isAdvancing
                  ? null
                  : () async {
                      setState(() => _isAdvancing = true);
                      final ok = await ref.read(trackingRepositoryProvider).advanceStage('QF-89421');
                      if (!context.mounted) return;
                      setState(() => _isAdvancing = false);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Stage completed. Transferred to Central Cleanroom Lab.'
                                : 'Unable to sync stage transition. Please verify network.',
                          ),
                          backgroundColor: ok ? AppColors.primary : context.qfErrorText,
                        ),
                      );
                    },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
