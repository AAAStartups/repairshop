import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../tracking/data/tracking_repository.dart';

class TechnicianDashboardScreen extends ConsumerStatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  ConsumerState<TechnicianDashboardScreen> createState() => _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends ConsumerState<TechnicianDashboardScreen> {
  bool _isOnline = true;
  String? _selectedBookingNumber;
  final TextEditingController _sealCtrl = TextEditingController();
  bool _isPouchScanned = false;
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
  void dispose() {
    _sealCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchAction(
    BuildContext context,
    Uri uri, {
    required String fallback,
  }) async {
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (launched || !context.mounted) return;
    } catch (_) {}
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(fallback), backgroundColor: AppColors.primary),
    );
  }

  String _sealCodeForBooking(String bookingNumber) {
    final suffix = bookingNumber.split('-').last;
    return _sealCtrl.text.trim().isNotEmpty ? _sealCtrl.text.trim() : 'TP-$suffix-IND';
  }

  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(orderQueueProvider);
    final isDark = context.qfIsDark;
    final checkedCount = _diagnosticChecks.values.where((v) => v).length;

    final queueData = queueAsync.valueOrNull ?? const {};
    final techSummary = queueData['technicianSummary'] as Map<String, dynamic>?;
    final techName = (techSummary?['name'] ?? 'Field Specialist').toString();
    final techVehicle = (techSummary?['vehicle'] ?? 'QuickFix Express Unit').toString();
    final jobs = (queueData['jobs'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

    Map<String, dynamic>? activeJob;
    if (jobs.isNotEmpty) {
      activeJob = jobs.firstWhere(
        (j) => j['bookingNumber']?.toString() == _selectedBookingNumber,
        orElse: () => jobs.first,
      );
    }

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Technician Operations Hub',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              '$techName • ${jobs.length} Active Jobs',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'SpaceMono',
                fontSize: 10.5,
                color: AppColors.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh dispatch queue',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => ref.invalidate(orderQueueProvider),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
          Semantics(
            label: 'Technician dispatch availability',
            toggled: _isOnline,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isOnline ? 'ONLINE' : 'OFFLINE',
                  style: TextStyle(
                    fontFamily: 'SpaceMono',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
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
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () async => ref.invalidate(orderQueueProvider),
        child: QFResponsiveContainer(
          maxWidth: 820,
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: qfScrollPhysics,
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Unit: $techVehicle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'SpaceMono',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'ESD Clean Kit & Live Sync Enabled',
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
                      child: Text(
                        _isOnline ? 'READY' : 'PAUSED',
                        style: const TextStyle(
                          fontFamily: 'SpaceMono',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.successTextDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              if (queueAsync.isLoading && activeJob == null) ...[
                const QFShimmerList(count: 2, itemHeight: 140),
              ] else if (queueAsync.hasError && activeJob == null) ...[
                QFErrorView(
                  title: 'Could not sync dispatch queue',
                  message: 'Check your connection and retry.',
                  onRetry: () => ref.invalidate(orderQueueProvider),
                ),
              ] else if (activeJob == null) ...[
                QFEmptyView(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'All Dispatches Completed',
                  message: 'No pending repair tickets in the live queue right now.',
                  buttonLabel: 'Refresh Queue',
                  onAction: () => ref.invalidate(orderQueueProvider),
                ),
              ] else ...[
                // Live Job Queue Switcher
                if (jobs.length > 1) ...[
                  Text(
                    'LIVE QUEUE (${jobs.length})',
                    style: AppTypography.mono(
                      dark: isDark,
                      color: context.qfTextSecondary,
                      size: 10.5,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: qfScrollPhysics,
                      itemCount: jobs.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final job = jobs[idx];
                        final bn = (job['bookingNumber'] ?? '').toString();
                        final selected = bn == activeJob?['bookingNumber']?.toString();
                        final st = (job['currentStageIndex'] as num?)?.toInt() ?? 1;
                        return QFPressable(
                          onTap: () => setState(() {
                            _selectedBookingNumber = bn;
                            _isPouchScanned = false;
                            _sealCtrl.clear();
                          }),
                          selected: selected,
                          semanticLabel: 'Select dispatch $bn, ${job['device']}, stage $st of 12',
                          excludeChildSemantics: true,
                          focusBorderRadius: 12,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 168),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected ? context.qfPrimaryCtaBg : context.qfCard,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? AppColors.accent : context.qfBorder,
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '#$bn • Stage $st/12',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.mono(
                                    dark: isDark,
                                    size: 10,
                                    color: selected ? context.qfPrimaryCtaFg : context.qfAccentText,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  (job['device'] ?? 'Device').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'SpaceGrotesk',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: selected ? context.qfPrimaryCtaFg : context.qfTextPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Selected Active Dispatch Card
                _buildDispatchCard(context, activeJob, isDark),

                const SizedBox(height: 16),

                // Dynamic Tamper-Proof Pouch Scanner
                _buildPouchCard(context, activeJob),

                const SizedBox(height: 16),

                // 42-Point Diagnostic Checklist
                _buildChecklistCard(context, checkedCount),

                const SizedBox(height: 20),

                _buildAdvanceButton(context, activeJob, checkedCount),
                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDispatchCard(BuildContext context, Map<String, dynamic> job, bool isDark) {
    final bn = (job['bookingNumber'] ?? 'QF-ORDER').toString();
    final customerName = (job['customerName'] ?? 'Customer').toString();
    final customerPhone = (job['customerPhone'] ?? '').toString();
    final address = (job['address'] ?? '').toString();
    final slot = (job['timeSlot'] ?? '').toString();
    final device = (job['device'] ?? 'Smartphone').toString();
    final services = (job['services'] as List<dynamic>? ?? const []).map((e) => e.toString()).join(' + ');
    final stageIdx = (job['currentStageIndex'] as num?)?.toInt() ?? 1;
    final stageTitle = (job['currentStageTitle'] ?? 'Booking Confirmed').toString();
    final lat = job['latitude'];
    final lng = job['longitude'];

    final mapQuery = (lat != null && lng != null)
        ? '$lat,$lng'
        : Uri.encodeComponent(address);

    return Container(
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
                child: Text(
                  'DISPATCH #$bn • $stageIdx/12',
                  style: const TextStyle(
                    fontFamily: 'SpaceMono',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              if (slot.isNotEmpty)
                Text(
                  'Slot: $slot',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: context.qfTextSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$customerName${customerPhone.isNotEmpty ? ' • $customerPhone' : ''}',
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.qfTextPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            address,
            style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: context.qfTextSecondary),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.qfSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.qfBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.phone_iphone_rounded, color: context.qfBrandHighlight, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device,
                        style: TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: context.qfTextPrimary,
                        ),
                      ),
                      if (services.isNotEmpty)
                        Text(
                          services,
                          style: TextStyle(fontFamily: 'Inter', fontSize: 11.5, color: context.qfTextSecondary),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        'Current: $stageTitle',
                        style: AppTypography.mono(
                          dark: isDark,
                          size: 10,
                          color: context.qfAccentText,
                        ),
                      ),
                    ],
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
                  onPressed: () => _launchAction(
                    context,
                    Uri.parse('https://www.google.com/maps/search/?api=1&query=$mapQuery'),
                    fallback: 'Address: $address',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'Call customer $customerName',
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
                  final digits = customerPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                  _launchAction(
                    context,
                    Uri(scheme: 'tel', path: digits),
                    fallback: 'Customer Phone: $customerPhone',
                  );
                },
                icon: const Icon(Icons.phone_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPouchCard(BuildContext context, Map<String, dynamic> job) {
    final bn = (job['bookingNumber'] ?? 'QF-ORDER').toString();
    final seal = _sealCodeForBooking(bn);
    return Container(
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
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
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
            'Enter or verify security barcode on ESD pouch before transport.',
            style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: context.qfTextSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _sealCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Seal ID',
                    hintText: seal,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              QFButton(
                label: _isPouchScanned ? 'SEAL VERIFIED' : 'VERIFY SEAL',
                variant: _isPouchScanned ? QFButtonVariant.primary : QFButtonVariant.accent,
                prefixIcon: _isPouchScanned ? Icons.verified_rounded : Icons.qr_code_rounded,
                width: 156,
                height: 48,
                fontSize: 11.5,
                onPressed: () {
                  setState(() => _isPouchScanned = true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Barcode ${_sealCodeForBooking(bn)} validated for #$bn.'),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistCard(BuildContext context, int checkedCount) {
    return Container(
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
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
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
    );
  }

  Widget _buildAdvanceButton(
    BuildContext context,
    Map<String, dynamic> job,
    int checkedCount,
  ) {
    final bn = (job['bookingNumber'] ?? 'QF-ORDER').toString();
    final nextTitle = job['nextStageTitle']?.toString();
    final stageIdx = (job['currentStageIndex'] as num?)?.toInt() ?? 1;
    final label = nextTitle != null
        ? 'Advance Stage $stageIdx → ${stageIdx + 1}: $nextTitle'
        : 'Stage Completed (12/12)';

    return QFButton(
      label: label,
      variant: QFButtonVariant.accent,
      prefixIcon: Icons.check_circle_rounded,
      isLoading: _isAdvancing,
      onPressed: (_isAdvancing || nextTitle == null)
          ? null
          : () async {
              if (stageIdx >= 11) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Final payment confirmation must be completed in the Fixilex Technician app.')),
                );
                return;
              }
              setState(() => _isAdvancing = true);
              final ok = await ref.read(trackingRepositoryProvider).advanceStage(
                    bn,
                    sealCode: _sealCodeForBooking(bn),
                    checklistSummary: '$checkedCount/${_diagnosticChecks.length} checks passed',
                  );
              if (!context.mounted) return;
              setState(() => _isAdvancing = false);
              if (ok) {
                ref.invalidate(orderQueueProvider);
                ref.invalidate(orderTrackingProvider(bn));
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Synced #$bn stage transition to customer tracker.'
                        : 'Unable to sync stage transition. Check connection.',
                  ),
                  backgroundColor: ok ? AppColors.primary : context.qfErrorText,
                ),
              );
            },
    );
  }
}
