import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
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
  bool _isAdvancing = false;
  bool _reduceMotion = false;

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
      'sub': '180-day QuickFix guarantee certificate enclosed in box',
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
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAdvanceStage() async {
    setState(() => _isAdvancing = true);
    final success = await ref.read(trackingRepositoryProvider).advanceStage(widget.orderId);
    if (mounted) {
      ref.invalidate(orderTrackingProvider(widget.orderId));
      setState(() => _isAdvancing = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order advanced to the next milestone in real-time.'),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _showDoorstepPaymentModal(BuildContext context, Map<String, dynamic>? order) {
    final total = order?['totalAmount'] != null ? '₹${(order!['totalAmount'] as num).toInt()}' : '₹3,899';
    final device = order?['device'] ?? 'Smartphone';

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

    final currentStageIndex = (order['currentStageIndex'] as int?) ?? 1;
    final totalAmount = '₹${(order['totalAmount'] as num? ?? 0).toInt()}';
    final device = (order['device'] as String?) ?? 'Device';
    final tech = order['technician'];
    final techName = (tech?['name'] ?? 'Assigned Specialist').toString();
    final techVehicle = (tech?['vehicle'] ?? 'QuickFix Express Unit').toString();
    final techRating = (tech?['rating'] as num?)?.toDouble() ?? 4.9;
    final activeStage = _defaultStages[(currentStageIndex - 1).clamp(0, _defaultStages.length - 1)];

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
        onRefresh: () async => ref.invalidate(orderTrackingProvider(widget.orderId)),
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
                              color: AppColors.successTextDark.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.successTextDark),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ExcludeSemantics(
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: AppColors.successTextDark,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'STAGE $currentStageIndex OF 12 • LIVE',
                                  style: const TextStyle(
                                    fontFamily: 'SpaceMono',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.successTextDark,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ExcludeSemantics(child: Icon(Icons.shield_outlined, color: AppColors.accent, size: 15)),
                              SizedBox(width: 4),
                              Text(
                                '₹50K INSURED',
                                style: TextStyle(
                                  fontFamily: 'SpaceMono',
                                  fontSize: 10.5,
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
                        activeStage['title'] as String,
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
                        activeStage['sub'] as String,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.85),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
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
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const Text(
                              'ZERO ADVANCE • ',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.accent,
                              ),
                            ),
                            Text(
                              totalAmount,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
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
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Calling $techName...'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                      icon: const Icon(Icons.phone_rounded, size: 20),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Action Bar
              Row(
                children: [
                  Expanded(
                    child: QFButton(
                      label: 'Advance Stage',
                      variant: QFButtonVariant.outlined,
                      prefixIcon: Icons.fast_forward_rounded,
                      height: 48,
                      fontSize: 13,
                      isLoading: _isAdvancing,
                      onPressed: _isAdvancing ? null : _handleAdvanceStage,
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
                          'Complete 12-Stage Lifecycle',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: context.qfTextPrimary,
                          ),
                        ),
                      ),
                      Text(
                        'Live Updates',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.qfTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Timeline Card with IntrinsicHeight connectors
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: context.qfBorder),
                ),
                child: Column(
                  children: _defaultStages.asMap().entries.map((entry) {
                    final i = entry.key;
                    final stageIndex = i + 1;
                    final stage = entry.value;
                    final isLast = i == _defaultStages.length - 1;
                    final isDone = stageIndex < currentStageIndex;
                    final isActive = stageIndex == currentStageIndex;
                    final statusLabel = isDone ? 'Completed' : (isActive ? 'In progress' : 'Upcoming');

                    return MergeSemantics(
                      child: Semantics(
                        label: 'Stage $stageIndex: ${stage['title']}, $statusLabel. ${stage['sub']}',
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
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: AppColors.accent,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.accent.withValues(alpha: 0.3 + (_pulseCtrl.value * 0.35)),
                                              blurRadius: 8 + (4 * _pulseCtrl.value),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(Icons.sync_rounded, color: AppColors.primary, size: 18),
                                      ),
                                    )
                                  else
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: isActive
                                            ? AppColors.accent
                                            : (isDone ? AppColors.primary : context.qfSubtle),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isActive
                                              ? AppColors.accent
                                              : (isDone ? AppColors.primary : context.qfAccessibleBorder),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Center(
                                        child: isActive
                                            ? const Icon(Icons.sync_rounded, color: AppColors.primary, size: 17)
                                            : (isDone
                                                ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                                                : Text(
                                                    '$stageIndex',
                                                    style: TextStyle(
                                                      fontFamily: 'Inter',
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: context.qfTextSecondary,
                                                    ),
                                                  )),
                                      ),
                                    ),
                                  if (!isLast)
                                    Expanded(
                                      child: Container(
                                        width: 2,
                                        margin: const EdgeInsets.symmetric(vertical: 2),
                                        color: isDone ? AppColors.primary : context.qfBorder,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(bottom: isLast ? 0 : 18, top: 4),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '$stageIndex. ${stage['title']}',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 13.5,
                                                fontWeight: (isDone || isActive) ? FontWeight.w800 : FontWeight.w600,
                                                color: (isDone || isActive)
                                                    ? context.qfTextPrimary
                                                    : context.qfTextSecondary,
                                              ),
                                            ),
                                          ),
                                          if (isActive)
                                            Text(
                                              'Live Now',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: context.qfSuccessText,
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
                                          color: isActive ? context.qfTextPrimary : context.qfTextSecondary,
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
