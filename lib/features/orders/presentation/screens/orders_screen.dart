import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/qf_badge.dart';
import '../../../../core/widgets/qf_error_view.dart';
import '../../../../core/widgets/qf_pressable.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../../core/widgets/qf_shimmer.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../booking/data/booking_repository.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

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
          child: QFEmptyView(
            icon: Icons.receipt_long_rounded,
            title: 'Sign in to track your repairs',
            message: 'View live diagnostic milestones, doorstep technician ETA, and digital warranty certificates.',
            buttonLabel: 'Sign In to View Orders',
            onAction: () => context.push('/auth/login'),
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
          return st != 'DELIVERED' && st != 'COMPLETED' && st != 'CANCELLED';
        }).toList();

        final completed = bookings.where((b) {
          final st = (b['status'] ?? '').toString().toUpperCase();
          return st == 'DELIVERED' || st == 'COMPLETED';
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
                  tooltip: 'Refresh orders',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => ref.invalidate(userBookingsProvider),
                  icon: Icon(Icons.refresh_rounded, color: context.qfTextPrimary),
                ),
              ],
              bottom: TabBar(
                labelColor: context.qfTextPrimary,
                unselectedLabelColor: context.qfTextSecondary,
                indicatorColor: AppColors.accent,
                indicatorWeight: 3.5,
                labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w800),
                unselectedLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w500),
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
                    emptySubtitle: 'Book a doorstep technician to get started in 30 seconds.',
                    showBookCta: true,
                    onRefresh: () async => ref.invalidate(userBookingsProvider),
                  ),
                  _OrdersListView(
                    orders: completed,
                    isLiveTab: false,
                    emptyTitle: 'No completed orders yet',
                    emptySubtitle: 'Completed repairs and warranty certificates appear here.',
                    onRefresh: () async => ref.invalidate(userBookingsProvider),
                  ),
                  _OrdersListView(
                    orders: cancelled,
                    isLiveTab: false,
                    emptyTitle: 'No cancelled orders',
                    emptySubtitle: 'Any cancelled repair requests will show here.',
                    onRefresh: () async => ref.invalidate(userBookingsProvider),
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

class _OrdersListView extends StatelessWidget {
  final List<Map<String, dynamic>> orders;
  final bool isLiveTab;
  final String emptyTitle;
  final String emptySubtitle;
  final bool showBookCta;
  final Future<void> Function() onRefresh;

  const _OrdersListView({
    required this.orders,
    required this.isLiveTab,
    required this.emptyTitle,
    required this.emptySubtitle,
    this.showBookCta = false,
    required this.onRefresh,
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
          final orderId = (b['bookingNumber'] ?? b['id'] ?? 'QF-ORDER').toString();
          final brand = (b['brand'] ?? '').toString();
          final model = (b['deviceModel'] ?? 'Device').toString();
          final device = '$brand $model'.trim();
          final servicesList = (b['services'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
          final serviceText = servicesList.isNotEmpty ? servicesList.join(' + ') : 'Doorstep Diagnostic & Repair';
          final stageText = (b['currentStage'] ?? b['status'] ?? 'In Progress').toString();
          final amount = (b['totalAmount'] as num?)?.toInt() ?? 0;
          final priceText = amount > 0 ? '₹$amount (Pay post-repair)' : 'Price on Inspection';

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
            status: isLiveTab ? stageText : 'Delivered & Verified',
            isLive: isLiveTab,
            date: dateLabel,
            eta: b['timeSlot']?.toString(),
            price: priceText,
            onTap: () {
              if (isLiveTab) {
                context.push('/track-repair/$orderId');
              } else {
                context.push('/warranty/$orderId?device=${Uri.encodeComponent(device)}&amount=$amount');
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
  });

  @override
  Widget build(BuildContext context) {
    final actionText = isLive ? 'Track Live' : 'View Details';

    return QFPressable(
      onTap: onTap,
      semanticLabel: '$device order #$orderId, $service, $status, $price. Action: $actionText',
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
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                    variant: isLive ? QFBadgeVariant.success : QFBadgeVariant.primary,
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
                    child: Icon(Icons.devices_other_rounded, color: context.qfBrandHighlight, size: 24),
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

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: context.qfSubtle,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(19)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      eta ?? (isLive ? 'Live telemetry active' : 'Warranty & Invoice Ready'),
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
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isLive ? AppColors.accent : context.qfCard,
                      borderRadius: BorderRadius.circular(10),
                      border: isLive ? null : Border.all(color: context.qfBorder),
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
                            color: isLive ? AppColors.primary : context.qfTextPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: isLive ? AppColors.primary : context.qfTextPrimary,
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
