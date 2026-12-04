import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../data/tracking_repository.dart';

class RepairTrackingScreen extends ConsumerStatefulWidget {
  final String orderId;
  const RepairTrackingScreen({super.key, required this.orderId});

  @override
  ConsumerState<RepairTrackingScreen> createState() => _RepairTrackingScreenState();
}

class _RepairTrackingScreenState extends ConsumerState<RepairTrackingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  Timer? _autoSyncTimer;
  DateTime _lastSynced = DateTime.now();
  bool _reduceMotion = false;
  final Map<int, bool> _phaseExpandedOverride = {};

  static const List<Map<String, dynamic>> _phases = [
    {'id': 0, 'code': 'PHASE 01', 'title': 'Dispatch & Pickup', 'start': 0, 'end': 3},
    {'id': 1, 'code': 'PHASE 02', 'title': 'Cleanroom Diagnostic', 'start': 3, 'end': 7},
    {'id': 2, 'code': 'PHASE 03', 'title': 'Precision Bench Lab', 'start': 7, 'end': 10},
    {'id': 3, 'code': 'PHASE 04', 'title': 'QA & Handover', 'start': 10, 'end': 12},
  ];

  static final List<Map<String, dynamic>> _defaultStages = [
    {
      'title': 'Booking Confirmed',
      'sub': 'Your doorstep repair ticket has been registered',
      'icon': Icons.check_circle_rounded,
      'time': 'Stage 1',
    },
    {
      'title': 'Technician Assigned',
      'sub': 'Certified Technician assigned with ESD mobile toolkit',
      'icon': Icons.badge_rounded,
      'time': 'Stage 2',
    },
    {
      'title': 'Device Picked Up & Sealed',
      'sub': 'En route to authorized repair lab in tamper-proof pouch',
      'icon': Icons.local_shipping_rounded,
      'time': 'Live Now',
    },
    {
      'title': 'Received at Central Cleanroom Lab',
      'sub': 'Device unboxed under HD camera monitoring',
      'icon': Icons.storefront_rounded,
    },
    {
      'title': '42-Point Diagnostic Scan',
      'sub': 'Display, battery health, thermal & logic board test',
      'icon': Icons.biotech_rounded,
    },
    {
      'title': 'Transparent Quote Shared',
      'sub': 'Exact OEM parts and zero-advance quotation verified',
      'icon': Icons.receipt_long_rounded,
    },
    {
      'title': 'Awaiting Customer Approval',
      'sub': '1-tap approval before technician proceeds',
      'icon': Icons.thumb_up_alt_rounded,
    },
    {
      'title': 'Precision Repair in Cleanroom',
      'sub': 'Original components installed with ESD protection',
      'icon': Icons.build_circle_rounded,
    },
    {
      'title': 'Post-Repair Quality Check',
      'sub': 'Touch calibration, water-seal replacement & stress test',
      'icon': Icons.verified_rounded,
    },
    {
      'title': 'Packed with Warranty Certificate',
      'sub': 'Up to 180-day KaptonLab guarantee certificate enclosed in box',
      'icon': Icons.inventory_2_rounded,
    },
    {
      'title': 'Out for Return Delivery',
      'sub': 'Executive arriving at your doorstep with repaired device',
      'icon': Icons.two_wheeler_rounded,
    },
    {
      'title': 'Doorstep Verification & Handover',
      'sub': 'Inspect phone functionality with executive, pay post-check',
      'icon': Icons.task_alt_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!mounted) return;
      final current = ref.read(orderTrackingProvider(widget.orderId)).valueOrNull;
      final stage = (current?['currentStageIndex'] as int?) ?? 1;
      final status = (current?['status'] ?? '').toString().toUpperCase();
      if (stage < 12 &&
          status != 'CANCELLED' &&
          status != 'PAYMENT_COMPLETED' &&
          status != 'DELIVERED_AND_VERIFIED') {
        ref.invalidate(orderTrackingProvider(widget.orderId));
        if (mounted) setState(() => _lastSynced = DateTime.now());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _pulseCtrl.stop();
    } else if (!_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _callTechnician(String techName, String? phone) async {
    final cleaned = (phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isNotEmpty) {
      try {
        final ok = await launchUrl(Uri(scheme: 'tel', path: cleaned));
        if (ok || !mounted) return;
      } catch (_) {}
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cleaned.isNotEmpty ? 'Call $techName: $cleaned' : 'Calling $techName...',
        ),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _showDoorstepPaymentModal(BuildContext context, Map<String, dynamic>? order) {
    final amountVal = (order?['totalAmount'] as num?)?.toInt() ?? 0;
    final total = amountVal > 0 ? '₹$amountVal' : 'Price on Inspection';
    final device = (order?['device'] ?? order?['deviceName'] ?? 'Smartphone').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        decoration: BoxDecoration(
          color: ctx.qfSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: QFResponsiveContainer(
            maxWidth: 520,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: ctx.qfBorder,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Doorstep Post-Service Payment',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: ctx.qfTextPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Zero Advance • Verify phone first before paying',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                color: ctx.qfTextSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'VERIFIED',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: ctx.qfSuccessText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ctx.qfSubtle,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: ctx.qfBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total Payable Amount',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: ctx.qfTextSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                device,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  color: ctx.qfTextPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          total,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: ctx.qfBrandHighlight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.accent, width: 1.5),
                      ),
                      child: Column(
                        children: [
                          Semantics(
                            image: true,
                            label: 'UPI Payment QR code for doorstep checkout',
                            child: const Icon(Icons.qr_code_2_rounded, size: 140, color: AppColors.primary),
                          ),
                          const SizedBox(height: 8),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.qr_code_scanner_rounded, size: 15, color: AppColors.primary),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Scan with GPay, PhonePe, or Paytm',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondaryAccessibleLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  QFButton(
                    label: 'Complete Payment & View Warranty',
                    variant: QFButtonVariant.accent,
                    prefixIcon: Icons.check_circle_rounded,
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push(
                        '/warranty/${widget.orderId}?device=${Uri.encodeComponent(device)}&amount=${total.replaceAll("₹", "")}',
                      );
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
    final orderAsync = ref.watch(orderTrackingProvider(widget.orderId));
    final order = orderAsync.valueOrNull;

    if (orderAsync.isLoading && order == null) {
      return Scaffold(
        backgroundColor: context.qfBg,
        appBar: QFAppBar(
          title: 'Order #${widget.orderId}',
          onBack: () => context.go('/home'),
        ),
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: context.qfBrandHighlight),
                const SizedBox(height: 16),
                Text(
                  'Retrieving live lab telemetry...',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: context.qfTextSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (order == null) {
      return Scaffold(
        backgroundColor: context.qfBg,
        appBar: QFAppBar(
          title: 'Order #${widget.orderId}',
          onBack: () => context.go('/home'),
        ),
        body: QFEmptyView(
          icon: Icons.search_off_rounded,
          title: 'Order #${widget.orderId} Not Found',
          message: 'No active booking found with this tracking ID. Please verify the reference number.',
          buttonLabel: 'Back to Home',
          onAction: () => context.go('/home'),
        ),
      );
    }

    final currentStageIndex =
        (order['currentStageIndex'] as int?) ?? (order['currentStage'] as int?) ?? 1;
    final statusUpper = (order['status'] ?? '').toString().toUpperCase();
    final isCancelled = statusUpper == 'CANCELLED';
    final isCompleted = statusUpper == 'PAYMENT_COMPLETED' ||
        statusUpper == 'DELIVERED_AND_VERIFIED' ||
        statusUpper == 'DELIVERED' ||
        statusUpper == 'COMPLETED';
    final paymentStatus = (order['paymentStatus'] ?? 'PENDING').toString().toUpperCase();
    final amountNum = (order['totalAmount'] as num?)?.toInt() ?? 0;
    final totalAmount = amountNum > 0 ? '₹$amountNum' : 'Quote Pending';
    final device = (order['device'] ?? order['deviceName'] ?? 'Device').toString();
    final tech = order['technician'];
    final techName = (tech?['name'] ?? order['technicianName'] ?? 'Assigned Specialist').toString();
    final techVehicle = (tech?['vehicle'] ?? 'KaptonLab Express Unit').toString();
    final techRating = (tech?['rating'] as num?)?.toDouble() ?? 4.9;

    final rawTimeline = (order['timeline'] as List<dynamic>?) ?? const [];
    final List<Map<String, dynamic>> resolvedStages = List.generate(_defaultStages.length, (i) {
      final fallback = _defaultStages[i];
      if (i < rawTimeline.length && rawTimeline[i] is Map) {
        final item = rawTimeline[i] as Map;
        return {
          'title': (item['title'] ?? fallback['title']).toString(),
          'sub': (item['description'] ?? fallback['sub']).toString(),
          'icon': fallback['icon'],
          'isCompleted': item['isCompleted'] == true,
          'isCurrent': item['isCurrent'] == true,
        };
      }
      return {
        ...fallback,
        'isCompleted': !isCancelled && ((i + 1) < currentStageIndex || isCompleted),
        'isCurrent': !isCancelled && !isCompleted && (i + 1) == currentStageIndex,
      };
    });

    final activeStage = resolvedStages[(currentStageIndex - 1).clamp(0, resolvedStages.length - 1)];

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(
        title: 'Live Repair Tracker',
        subtitle: 'Tracking #${widget.orderId}',
        onBack: () => context.canPop() ? context.pop() : context.go('/home'),
        actions: [
          IconButton(
            tooltip: 'Refresh status telemetry',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () {
              ref.invalidate(orderTrackingProvider(widget.orderId));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Refreshing live lab telemetry...'),
                  backgroundColor: AppColors.primary,
                  duration: Duration(seconds: 1),
                ),
              );
            },
            icon: Icon(Icons.refresh_rounded, color: context.qfTextPrimary),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: context.qfBrandHighlight,
        onRefresh: () async => ref.refresh(orderTrackingProvider(widget.orderId).future),
        child: QFResponsiveContainer(
          maxWidth: 820,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hero Status Card
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.darkCard, AppColors.darkBackground],
                    ),
                    border: Border.all(color: AppColors.darkBorder),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: (isCancelled
                                      ? AppColors.error
                                      : AppColors.successTextDark)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isCancelled ? AppColors.error : AppColors.successTextDark,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ExcludeSemantics(
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: isCancelled ? AppColors.error : AppColors.successTextDark,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isCancelled
                                      ? 'ORDER CANCELLED'
                                      : (isCompleted
                                          ? 'REPAIR COMPLETED • VERIFIED'
                                          : 'STAGE $currentStageIndex OF 12 • LIVE'),
                                  style: TextStyle(
                                    fontFamily: 'SpaceMono',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: isCancelled ? AppColors.error : AppColors.successTextDark,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const ExcludeSemantics(child: Icon(Icons.sync_rounded, color: AppColors.accent, size: 14)),
                              const SizedBox(width: 4),
                              Text(
                                'AUTO-SYNC ${_lastSynced.hour.toString().padLeft(2, '0')}:${_lastSynced.minute.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  fontFamily: 'SpaceMono',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isCancelled ? 'Repair Order Cancelled' : (activeStage['title'] as String),
                        style: const TextStyle(
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isCancelled
                            ? 'This booking was cancelled. No charges apply and you can schedule a new pickup anytime.'
                            : (activeStage['sub'] as String),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.85),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: isCancelled
                              ? 0.0
                              : (isCompleted ? 1.0 : (currentStageIndex / 12).clamp(0.05, 1.0)),
                          minHeight: 5,
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            isCancelled ? AppColors.error : AppColors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        child: Row(
                          children: [
                            const ExcludeSemantics(
                              child: Icon(Icons.phone_iphone_rounded, color: AppColors.accent, size: 18),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                device,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'SpaceGrotesk',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
                              ),
                              child: Text(
                                paymentStatus == 'PAID' ? 'PAID' : 'PAY POST-CHECK',
                                style: const TextStyle(
                                  fontFamily: 'SpaceMono',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                            Text(
                              totalAmount,
                              style: const TextStyle(
                                fontFamily: 'SpaceMono',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Technician Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.qfBorder),
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.engineering_rounded, color: AppColors.accent, size: 24),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                techName,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: context.qfTextPrimary,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'CERTIFIED',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: context.qfSuccessText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$techVehicle • Rating $techRating / 5.0',
                            style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: context.qfTextSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Call technician $techName',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _callTechnician(techName, tech?['phone']?.toString()),
                      icon: const Icon(Icons.phone_rounded, size: 20),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Customer Action Bar
              if (isCancelled)
                Row(
                  children: [
                    Expanded(
                      child: QFButton(
                        label: 'Back to Orders',
                        variant: QFButtonVariant.outlined,
                        prefixIcon: Icons.receipt_long_rounded,
                        height: 48,
                        fontSize: 13,
                        onPressed: () => context.go('/orders'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: QFButton(
                        label: 'Book New Repair',
                        variant: QFButtonVariant.accent,
                        prefixIcon: Icons.add_circle_outline_rounded,
                        height: 48,
                        fontSize: 13,
                        onPressed: () => context.push('/select-brand'),
                      ),
                    ),
                  ],
                )
              else if (isCompleted)
                QFButton(
                  label: 'View Digital Warranty & Invoice',
                  variant: QFButtonVariant.accent,
                  prefixIcon: Icons.verified_user_rounded,
                  height: 48,
                  fontSize: 13.5,
                  onPressed: () => context.push(
                    '/warranty/${widget.orderId}?device=${Uri.encodeComponent(device)}&amount=$amountNum',
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: QFButton(
                        label: 'Refresh Telemetry',
                        variant: QFButtonVariant.outlined,
                        prefixIcon: Icons.sync_rounded,
                        height: 48,
                        fontSize: 13,
                        onPressed: () {
                          ref.invalidate(orderTrackingProvider(widget.orderId));
                          setState(() => _lastSynced = DateTime.now());
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: QFButton(
                        label: 'Pay & Warranty',
                        variant: QFButtonVariant.accent,
                        prefixIcon: Icons.payments_rounded,
                        height: 48,
                        fontSize: 13,
                        onPressed: () => _showDoorstepPaymentModal(context, order),
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 18),

              Semantics(
                header: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Hardware Lifecycle (4 Phases)',
                          style: AppTypography.title(dark: context.qfIsDark),
                        ),
                      ),
                      Text(
                        'TAP TO EXPAND',
                        style: AppTypography.mono(
                          dark: context.qfIsDark,
                          color: context.qfTextSecondary,
                          size: 10,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 4 Collapsible Hardware Phase Accordions
              ..._phases.map((phase) {
                final phaseId = phase['id'] as int;
                final start = phase['start'] as int;
                final end = phase['end'] as int;
                final phaseStages = resolvedStages.sublist(start, end);
                final activeOneBased = currentStageIndex;
                final isPhaseDone = !isCancelled && (isCompleted || activeOneBased > end);
                final isPhaseActive = !isCancelled && !isCompleted && activeOneBased >= (start + 1) && activeOneBased <= end;
                final isExpanded = _phaseExpandedOverride[phaseId] ?? isPhaseActive;
                final completedCount = isCancelled
                    ? 0
                    : (isCompleted ? phaseStages.length : (activeOneBased - 1 - start).clamp(0, phaseStages.length));

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.qfCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isPhaseActive ? AppColors.accent : context.qfBorder,
                        width: isPhaseActive ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        QFPressable(
                          onTap: () => setState(() => _phaseExpandedOverride[phaseId] = !isExpanded),
                          semanticLabel:
                              '${phase['code']}: ${phase['title']}, ${isPhaseDone ? 'Completed' : (isPhaseActive ? 'Active' : 'Upcoming')}',
                          excludeChildSemantics: true,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 58),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: isPhaseDone
                                        ? context.qfSuccessText.withValues(alpha: 0.14)
                                        : (isPhaseActive
                                            ? AppColors.accent.withValues(alpha: 0.16)
                                            : context.qfSubtle),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isPhaseDone
                                          ? context.qfSuccessText
                                          : (isPhaseActive ? AppColors.accent : context.qfBorder),
                                    ),
                                  ),
                                  child: Icon(
                                    isPhaseDone
                                        ? Icons.check_rounded
                                        : (isPhaseActive ? Icons.sync_rounded : Icons.schedule_rounded),
                                    size: 16,
                                    color: isPhaseDone
                                        ? context.qfSuccessText
                                        : (isPhaseActive ? context.qfAccentText : context.qfTextSecondary),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        phase['code'] as String,
                                        style: AppTypography.mono(
                                          dark: context.qfIsDark,
                                          color: isPhaseActive
                                              ? context.qfAccentText
                                              : context.qfTextSecondary,
                                          size: 9.5,
                                        ),
                                      ),
                                      Text(
                                        phase['title'] as String,
                                        style: AppTypography.subtitle(dark: context.qfIsDark).copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: context.qfSubtle,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: context.qfBorder),
                                  ),
                                  child: Text(
                                    isPhaseDone
                                        ? 'DONE'
                                        : (isPhaseActive ? '$completedCount/${phaseStages.length}' : 'NEXT'),
                                    style: AppTypography.mono(
                                      dark: context.qfIsDark,
                                      color: isPhaseDone
                                          ? context.qfSuccessText
                                          : context.qfTextPrimary,
                                      size: 10,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  isExpanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: context.qfTextSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (isExpanded) ...[
                          Divider(height: 1, color: context.qfDivider),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                            child: Column(
                              children: phaseStages.asMap().entries.map((entry) {
                                final localIdx = entry.key;
                                final globalIdx = start + localIdx;
                                final stageIndex = globalIdx + 1;
                                final stage = entry.value;
                                final isLast = localIdx == phaseStages.length - 1;
                                final isDone = !isCancelled &&
                                    (stage['isCompleted'] == true || stageIndex < currentStageIndex || isCompleted);
                                final isActive = !isCancelled &&
                                    !isCompleted &&
                                    (stage['isCurrent'] == true || stageIndex == currentStageIndex);
                                final statusLabel =
                                    isDone ? 'Completed' : (isActive ? 'In progress' : 'Upcoming');

                                return MergeSemantics(
                                  child: Semantics(
                                    label:
                                        'Stage $stageIndex: ${stage['title']}, $statusLabel. ${stage['sub']}',
                                    excludeSemantics: true,
                                    child: IntrinsicHeight(
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Column(
                                            children: [
                                              if (isActive && !_reduceMotion)
                                                AnimatedBuilder(
                                                  animation: _pulseCtrl,
                                                  builder: (_, __) => Container(
                                                    width: 30,
                                                    height: 30,
                                                    decoration: BoxDecoration(
                                                      color: AppColors.accent,
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                        color: AppColors.accent.withValues(
                                                          alpha: 0.35 + (_pulseCtrl.value * 0.45),
                                                        ),
                                                        width: 2,
                                                      ),
                                                    ),
                                                    child: const Icon(
                                                      Icons.sync_rounded,
                                                      color: AppColors.black,
                                                      size: 16,
                                                    ),
                                                  ),
                                                )
                                              else
                                                Container(
                                                  width: 28,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                    color: isActive
                                                        ? AppColors.accent
                                                        : (isDone
                                                            ? context.qfPrimaryCtaBg
                                                            : context.qfSubtle),
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: isActive
                                                          ? AppColors.accent
                                                          : (isDone
                                                              ? context.qfPrimaryCtaBg
                                                              : context.qfAccessibleBorder),
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                  child: Center(
                                                    child: isActive
                                                        ? const Icon(
                                                            Icons.sync_rounded,
                                                            color: AppColors.black,
                                                            size: 15,
                                                          )
                                                        : (isDone
                                                            ? Icon(
                                                                Icons.check_rounded,
                                                                color: context.qfPrimaryCtaFg,
                                                                size: 14,
                                                              )
                                                            : Text(
                                                                '$stageIndex',
                                                                style: AppTypography.mono(
                                                                  dark: context.qfIsDark,
                                                                  color: context.qfTextSecondary,
                                                                  size: 10,
                                                                ),
                                                              )),
                                                  ),
                                                ),
                                              if (!isLast)
                                                Expanded(
                                                  child: Container(
                                                    width: 1.5,
                                                    margin: const EdgeInsets.symmetric(vertical: 2),
                                                    color: isDone
                                                        ? context.qfTextPrimary
                                                        : context.qfBorder,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Padding(
                                              padding: EdgeInsets.only(bottom: isLast ? 0 : 14, top: 2),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          '$stageIndex. ${stage['title']}',
                                                          style: TextStyle(
                                                            fontFamily: 'SpaceGrotesk',
                                                            fontSize: 13.5,
                                                            fontWeight: (isDone || isActive)
                                                                ? FontWeight.w700
                                                                : FontWeight.w500,
                                                            color: (isDone || isActive)
                                                                ? context.qfTextPrimary
                                                                : context.qfTextSecondary,
                                                          ),
                                                        ),
                                                      ),
                                                      if (isActive)
                                                        Text(
                                                          'LIVE',
                                                          style: AppTypography.mono(
                                                            dark: context.qfIsDark,
                                                            color: context.qfAccentText,
                                                            size: 10,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    stage['sub'] as String,
                                                    style: TextStyle(
                                                      fontFamily: 'Inter',
                                                      fontSize: 12,
                                                      color: isActive
                                                          ? context.qfTextPrimary
                                                          : context.qfTextSecondary,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 16),

              QFPressable(
                onTap: () => context.push(
                  '/warranty/${widget.orderId}?device=${Uri.encodeComponent(device)}&amount=${totalAmount.replaceAll("₹", "")}',
                ),
                semanticLabel: '180-Day QuickFix Diamond Warranty, view certificate and seal',
                excludeChildSemantics: true,
                focusBorderRadius: 16,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.qfCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.accent, width: 1.4),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.verified_user_rounded, color: context.qfAccentText, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '180-Day QuickFix Diamond Warranty',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: context.qfTextPrimary,
                              ),
                            ),
                            Text(
                              'Tap to view your active warranty certificate & seal',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                color: context.qfTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded, size: 14, color: context.qfTextPrimary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
