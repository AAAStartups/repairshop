import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_badge.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../booking/data/booking_repository.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  Future<void> _showQuickTrackSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        decoration: BoxDecoration(
          color: ctx.qfSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: QFResponsiveContainer(
            maxWidth: 520,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: _QuickOrderLookupCard(
              onSubmitted: () => Navigator.pop(ctx),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCancelDialog(
      BuildContext context, WidgetRef ref, String orderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Repair Booking?'),
        content: Text(
            'Are you sure you want to cancel order #$orderId? Doorstep technician dispatch will be released.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Booking'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                Text('Cancel Order', style: TextStyle(color: ctx.qfErrorText)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final res =
        await ref.read(bookingRepositoryProvider).cancelBooking(orderId);
    if (!context.mounted) return;
    if (res.success) {
      ref.invalidate(userBookingsProvider);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message ??
            (res.success ? 'Booking cancelled.' : 'Unable to cancel booking.')),
        backgroundColor: res.success ? AppColors.primary : context.qfErrorText,
      ),
    );
  }

  Future<void> _showRescheduleSheet(
      BuildContext context, WidgetRef ref, String orderId) async {
    int selectedDayOffset = 1;
    const slots = [
      '9:00 AM – 12:00 PM',
      '12:00 PM – 3:00 PM',
      '3:00 PM – 6:00 PM',
      '6:00 PM – 9:00 PM',
    ];
    String selectedSlot = slots.first;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = ctx.qfIsDark;
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: BoxDecoration(
              color: ctx.qfSurface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: QFResponsiveContainer(
                maxWidth: 520,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Reschedule #$orderId',
                            style: TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: ctx.qfTextPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded,
                              color: ctx.qfTextSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Pick Date',
                        style: AppTypography.caption(dark: isDark)),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: List.generate(4, (i) {
                          final day = DateTime.now().add(Duration(days: i));
                          final active = selectedDayOffset == i;
                          final label = i == 0
                              ? 'Today'
                              : i == 1
                                  ? 'Tomorrow'
                                  : DateFormat('EEE, d MMM').format(day);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: active,
                              onSelected: (_) =>
                                  setSheetState(() => selectedDayOffset = i),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Pick Time Window',
                        style: AppTypography.caption(dark: isDark)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: slots.map((s) {
                        final active = selectedSlot == s;
                        return ChoiceChip(
                          label: Text(s),
                          selected: active,
                          onSelected: (_) =>
                              setSheetState(() => selectedSlot = s),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    QFButton(
                      label: 'Confirm New Slot',
                      variant: QFButtonVariant.accent,
                      height: 50,
                      isLoading: saving,
                      onPressed: saving
                          ? null
                          : () async {
                              setSheetState(() => saving = true);
                              final newDate = DateTime.now()
                                  .add(Duration(days: selectedDayOffset));
                              final res = await ref
                                  .read(bookingRepositoryProvider)
                                  .rescheduleBooking(
                                    orderId,
                                    scheduledDate: newDate,
                                    timeSlot: selectedSlot,
                                  );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!context.mounted) return;
                              if (res.success) {
                                ref.invalidate(userBookingsProvider);
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    res.message ??
                                        (res.success
                                            ? 'Pickup rescheduled cleanly.'
                                            : 'Reschedule failed.'),
                                  ),
                                  backgroundColor: res.success
                                      ? AppColors.primary
                                      : context.qfErrorText,
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    if (!auth.isAuthenticated) {
      return Scaffold(
        backgroundColor: context.qfBg,
        appBar: AppBar(
          backgroundColor: context.qfSurface,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          title: Semantics(
            header: true,
            child: Text(
              'My Service Orders',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: context.qfTextPrimary,
              ),
            ),
          ),
        ),
        body: QFResponsiveContainer(
          maxWidth: 600,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            physics: qfScrollPhysics,
            child: Column(
              children: [
                const _QuickOrderLookupCard(),
                const SizedBox(height: 16),
                QFEmptyView(
                  icon: Icons.receipt_long_rounded,
                  title: 'Sign in to track your repairs',
                  message:
                      'View live diagnostic milestones, doorstep technician ETA, and digital warranty certificates.',
                  buttonLabel: 'Sign In to View Orders',
                  onAction: () => context.push('/auth/login'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bookingsAsync = ref.watch(userBookingsProvider);

    return bookingsAsync.when(
      loading: () => Scaffold(
        backgroundColor: context.qfBg,
        appBar: AppBar(
          backgroundColor: context.qfSurface,
          automaticallyImplyLeading: false,
          title: Text(
            'My Service Orders',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: context.qfTextPrimary,
            ),
          ),
        ),
        body: const QFResponsiveContainer(
          maxWidth: 820,
          padding: EdgeInsets.all(16),
          child: QFShimmerList(count: 4, itemHeight: 140),
        ),
      ),
      error: (_, __) => Scaffold(
        backgroundColor: context.qfBg,
        appBar: AppBar(
          backgroundColor: context.qfSurface,
          automaticallyImplyLeading: false,
          title: Text(
            'My Service Orders',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: context.qfTextPrimary,
            ),
          ),
        ),
        body: QFErrorView(
          title: 'Could not load your orders',
          message: 'Please check your internet connection and try again.',
          onRetry: () => ref.invalidate(userBookingsProvider),
        ),
      ),
      data: (bookings) {
        final active = bookings.where((b) {
          final st = (b['status'] ?? '').toString().toUpperCase();
          return st != 'DELIVERED' &&
              st != 'DELIVERED_AND_VERIFIED' &&
              st != 'PAYMENT_COMPLETED' &&
              st != 'COMPLETED' &&
              st != 'CANCELLED';
        }).toList();

        final completed = bookings.where((b) {
          final st = (b['status'] ?? '').toString().toUpperCase();
          return st == 'DELIVERED' ||
              st == 'DELIVERED_AND_VERIFIED' ||
              st == 'PAYMENT_COMPLETED' ||
              st == 'COMPLETED';
        }).toList();

        final cancelled = bookings.where((b) {
          final st = (b['status'] ?? '').toString().toUpperCase();
          return st == 'CANCELLED';
        }).toList();

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            backgroundColor: context.qfBg,
            appBar: AppBar(
              backgroundColor: context.qfSurface,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              automaticallyImplyLeading: false,
              title: Semantics(
                header: true,
                child: Text(
                  'My Service Orders',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: context.qfTextPrimary,
                  ),
                ),
              ),
              actions: [
                IconButton(
                  tooltip: 'Track order by ID',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => _showQuickTrackSheet(context),
                  icon:
                      Icon(Icons.search_rounded, color: context.qfTextPrimary),
                ),
                IconButton(
                  tooltip: 'Refresh orders',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => ref.invalidate(userBookingsProvider),
                  icon:
                      Icon(Icons.refresh_rounded, color: context.qfTextPrimary),
                ),
              ],
              bottom: TabBar(
                labelColor: context.qfTextPrimary,
                unselectedLabelColor: context.qfTextSecondary,
                indicatorColor: AppColors.accent,
                indicatorWeight: 3.5,
                labelStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800),
                unselectedLabelStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500),
                tabs: [
                  Tab(text: 'Active (${active.length})'),
                  Tab(text: 'Completed (${completed.length})'),
                  Tab(text: 'Cancelled (${cancelled.length})'),
                ],
              ),
            ),
            body: QFResponsiveContainer(
              maxWidth: 820,
              child: TabBarView(
                children: [
                  _OrdersListView(
                    orders: active,
                    isLiveTab: true,
                    emptyTitle: 'No active repairs',
                    emptySubtitle:
                        'Book a doorstep technician to get started in 30 seconds.',
                    showBookCta: true,
                    onRefresh: () async =>
                        ref.refresh(userBookingsProvider.future),
                    onReschedule: (orderId) =>
                        _showRescheduleSheet(context, ref, orderId),
                    onCancel: (orderId) =>
                        _showCancelDialog(context, ref, orderId),
                  ),
                  _OrdersListView(
                    orders: completed,
                    isLiveTab: false,
                    emptyTitle: 'No completed orders yet',
                    emptySubtitle:
                        'Open a completed repair for invoices, warranties and reviews.',
                    onRefresh: () async =>
                        ref.refresh(userBookingsProvider.future),
                  ),
                  _OrdersListView(
                    orders: cancelled,
                    isLiveTab: false,
                    isCancelledTab: true,
                    emptyTitle: 'No cancelled orders',
                    emptySubtitle:
                        'Any cancelled repair requests will show here.',
                    onRefresh: () async =>
                        ref.refresh(userBookingsProvider.future),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QuickOrderLookupCard extends StatefulWidget {
  final VoidCallback? onSubmitted;

  const _QuickOrderLookupCard({this.onSubmitted});

  @override
  State<_QuickOrderLookupCard> createState() => _QuickOrderLookupCardState();
}

class _QuickOrderLookupCardState extends State<_QuickOrderLookupCard> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _ctrl.text.trim().toUpperCase().replaceAll('#', '');
    if (code.length < 4) {
      setState(() => _error = 'Enter your Booking ID (e.g. QF-2026-8921)');
      return;
    }
    setState(() => _error = null);
    widget.onSubmitted?.call();
    context.push('/track-repair/$code');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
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
            children: [
              Icon(Icons.qr_code_scanner_rounded,
                  size: 18, color: context.qfAccentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Find a booking',
                  style: TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.qfTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Sign in to see updates for your booking',
            style: AppTypography.caption(dark: isDark),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'e.g. QF-2026-8921',
                    errorText: _error,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              QFButton(
                label: 'Track',
                variant: QFButtonVariant.accent,
                width: 96,
                height: 48,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrdersListView extends StatelessWidget {
  final List<Map<String, dynamic>> orders;
  final bool isLiveTab;
  final bool isCancelledTab;
  final String emptyTitle;
  final String emptySubtitle;
  final bool showBookCta;
  final Future<void> Function() onRefresh;
  final ValueChanged<String>? onReschedule;
  final ValueChanged<String>? onCancel;

  const _OrdersListView({
    required this.orders,
    required this.isLiveTab,
    this.isCancelledTab = false,
    required this.emptyTitle,
    required this.emptySubtitle,
    this.showBookCta = false,
    required this.onRefresh,
    this.onReschedule,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return QFEmptyView(
        icon: Icons.inbox_rounded,
        title: emptyTitle,
        message: emptySubtitle,
        buttonLabel: showBookCta ? 'Book a Repair' : null,
        onAction: showBookCta ? () => context.push('/select-brand') : null,
      );
    }

    return RefreshIndicator(
      color: context.qfBrandHighlight,
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final b = orders[index];
          final orderId =
              (b['bookingNumber'] ?? b['id'] ?? 'QF-ORDER').toString();
          final brand = (b['brand'] ?? '').toString();
          final model = (b['deviceModel'] ?? 'Device').toString();
          final device = '$brand $model'.trim();
          final servicesList = (b['services'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          final serviceText = servicesList.isNotEmpty
              ? servicesList.join(' + ')
              : 'Doorstep Diagnostic & Repair';
          final stageText =
              (b['currentStage'] ?? b['status'] ?? 'In Progress').toString();
          final amount = (b['totalAmount'] as num?)?.toInt() ?? 0;
          final priceText =
              amount > 0 ? '₹$amount (Pay post-repair)' : 'Price on Inspection';

          String dateLabel = (b['timeSlot'] ?? '').toString();
          final rawDate = b['scheduledDate']?.toString();
          if (rawDate != null && rawDate.isNotEmpty) {
            final parsed = DateTime.tryParse(rawDate);
            if (parsed != null) {
              dateLabel = DateFormat('dd MMM yyyy').format(parsed);
            }
          }

          return _OrderCard(
            orderId: orderId,
            device: device,
            service: serviceText,
            status: isLiveTab
                ? stageText
                : (isCancelledTab ? 'Cancelled' : 'Delivered & Verified'),
            isLive: isLiveTab,
            date: dateLabel,
            eta: b['timeSlot']?.toString(),
            price: priceText,
            onReschedule:
                onReschedule != null ? () => onReschedule!(orderId) : null,
            onCancel: onCancel != null ? () => onCancel!(orderId) : null,
            onTap: () {
              if (isLiveTab || isCancelledTab) {
                context.push('/track-repair/$orderId');
              } else {
                context.push('/warranty/$orderId');
              }
            },
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final String orderId;
  final String device;
  final String service;
  final String status;
  final bool isLive;
  final String date;
  final String price;
  final String? eta;
  final VoidCallback onTap;
  final VoidCallback? onReschedule;
  final VoidCallback? onCancel;

  const _OrderCard({
    required this.orderId,
    required this.device,
    required this.service,
    required this.status,
    required this.isLive,
    required this.date,
    required this.price,
    this.eta,
    required this.onTap,
    this.onReschedule,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final actionText = isLive ? 'Track Live' : 'View Details';

    return QFPressable(
      onTap: onTap,
      semanticLabel:
          '$device order #$orderId, $service, $status, $price. Action: $actionText',
      excludeChildSemantics: true,
      pressedScale: 0.985,
      focusBorderRadius: 20,
      child: Container(
        decoration: BoxDecoration(
          color: context.qfCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isLive ? context.qfBrandHighlight : context.qfBorder,
            width: isLive ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: context.qfSubtle,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '#$orderId',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: context.qfTextPrimary,
                          ),
                        ),
                      ),
                      if (date.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          date,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: context.qfTextSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  QFBadge(
                    label: status,
                    variant: isLive
                        ? QFBadgeVariant.success
                        : QFBadgeVariant.primary,
                    isPulsing: isLive,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: context.qfDivider),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.qfSubtle,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.devices_other_rounded,
                        color: context.qfBrandHighlight, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: context.qfTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          service,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: context.qfTextSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          price,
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
            ),
            if (isLive && (onReschedule != null || onCancel != null))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (onReschedule != null)
                      OutlinedButton.icon(
                        onPressed: onReschedule,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.schedule_rounded, size: 16),
                        label: const Text('Reschedule',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                    if (onCancel != null)
                      TextButton.icon(
                        onPressed: onCancel,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          foregroundColor: context.qfErrorText,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: const Text('Cancel',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: context.qfSubtle,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(19)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      eta ??
                          (isLive
                              ? 'Tracking active'
                              : 'Warranty & Invoice Ready'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.qfTextSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isLive ? AppColors.accent : context.qfCard,
                      borderRadius: BorderRadius.circular(10),
                      border:
                          isLive ? null : Border.all(color: context.qfBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          actionText,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isLive
                                ? AppColors.primary
                                : context.qfTextPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: isLive
                              ? AppColors.primary
                              : context.qfTextPrimary,
                        ),
                      ],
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
