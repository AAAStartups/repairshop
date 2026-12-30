import 'package:fixilex_live/live.dart';
import 'operations_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/kapton_logo.dart';
import '../../core/widgets/qf_animated_pulse.dart';
import '../../core/widgets/qf_badge.dart';
import '../../core/widgets/qf_bento_tile.dart';
import '../../core/widgets/qf_button.dart';
import '../../core/widgets/qf_error_view.dart';
import '../../core/widgets/qf_responsive.dart';
import '../../core/widgets/qf_shimmer.dart';
import '../auth/admin_auth_controller.dart';

final adminOverviewProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res = await ref.watch(adminApiClientProvider).get('/admin/overview');
  return Map<String, dynamic>.from(res.data['overview'] as Map);
});

final adminOrdersProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, ({String status, String query})>((ref, args) async {
  final res = await ref.watch(adminApiClientProvider).get(
    '/admin/orders',
    queryParameters: {
      if (args.status != 'ALL') 'status': args.status,
      if (args.query.trim().isNotEmpty) 'q': args.query.trim(),
    },
  );
  final List raw = res.data['orders'] ?? [];
  return raw.cast<Map<String, dynamic>>();
});

final adminTechniciansProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.watch(adminApiClientProvider).get('/admin/technicians');
  final List raw = res.data['technicians'] ?? [];
  return raw.cast<Map<String, dynamic>>();
});

final adminCustomersProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.watch(adminApiClientProvider).get('/admin/customers');
  final List raw = res.data['customers'] ?? [];
  return raw.cast<Map<String, dynamic>>();
});

final adminBrandsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.watch(adminApiClientProvider).get('/admin/catalog/summary');
  final List raw = res.data['brands'] ?? [];
  return raw.cast<Map<String, dynamic>>();
});

final adminModelsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, ({String brandId, String query})>((ref, args) async {
  final res = await ref.watch(adminApiClientProvider).get(
    '/admin/brands/${args.brandId}/models',
    queryParameters: args.query.trim().isNotEmpty ? {'q': args.query.trim()} : null,
  );
  final List raw = res.data['models'] ?? [];
  return raw.cast<Map<String, dynamic>>();
});

final adminRepairsProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, modelId) async {
  final res = await ref.watch(adminApiClientProvider).get('/admin/models/$modelId/repairs');
  final List raw = res.data['repairs'] ?? [];
  return raw.cast<Map<String, dynamic>>();
});

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _tabIndex = 0;
  String _orderFilter = 'ALL';
  String _orderQuery = '';
  final _orderSearchCtrl = TextEditingController();

  // Catalog drilldown state
  Map<String, dynamic>? _selectedBrand;
  Map<String, dynamic>? _selectedModel;
  String _modelQuery = '';
  final _modelSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _orderSearchCtrl.dispose();
    _modelSearchCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600)),
        backgroundColor: isError ? AppColors.error : AppColors.primary,
      ),
    );
  }

  void _refreshAll() {
    ref.invalidate(adminOverviewProvider);
    ref.invalidate(adminOrdersProvider((status: _orderFilter, query: _orderQuery)));
    ref.invalidate(adminTechniciansProvider);
    ref.invalidate(adminCustomersProvider);
    ref.invalidate(adminBrandsProvider);
    if (_selectedBrand != null) {
      ref.invalidate(adminModelsProvider((brandId: _selectedBrand!['id'].toString(), query: _modelQuery)));
    }
    if (_selectedModel != null) {
      ref.invalidate(adminRepairsProvider(_selectedModel!['id'].toString()));
    }
  }

  String _extractErrorMessage(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        return 'Unable to reach Fixilex server. Check your connection.';
      }
    }
    return fallback;
  }

  Future<bool> _runAdminRequest(
    Future<Response> Function() request, {
    required String successMessage,
    String errorPrefix = 'Action failed',
  }) async {
    try {
      final res = await request();
      final ok = res.data is Map ? res.data['success'] == true : (res.statusCode == 200 || res.statusCode == 201);
      if (ok) {
        _showSnack(successMessage);
        _refreshAll();
        return true;
      }
      final msg = res.data is Map ? res.data['message']?.toString() : null;
      _showSnack(msg ?? errorPrefix, isError: true);
      return false;
    } catch (e) {
      _showSnack(_extractErrorMessage(e, '$errorPrefix: $e'), isError: true);
      return false;
    }
  }

  Future<String?> _runDialogRequest(Future<Response> Function() request, String fallbackError) async {
    try {
      final res = await request();
      final ok = res.data is Map ? res.data['success'] == true : (res.statusCode == 200 || res.statusCode == 201);
      if (ok) {
        _refreshAll();
        return null;
      }
      return (res.data is Map ? res.data['message']?.toString() : null) ?? fallbackError;
    } catch (e) {
      return _extractErrorMessage(e, fallbackError);
    }
  }

  // -------------------------------------------------------------------------
  // Order Modals & Actions
  // -------------------------------------------------------------------------
  Future<void> _showAssignTechDialog(Map<String, dynamic> order) async {
    late final List<Map<String, dynamic>> techs;
    try {
      techs = await ref.read(adminTechniciansProvider.future);
    } catch (e) {
      _showSnack(_extractErrorMessage(e, 'Could not load technicians'), isError: true);
      return;
    }
    if (!mounted) return;
    final activeTechs = techs.where((t) => t['isActive'] == true).toList();

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final isDark = ctx.qfIsDark;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assign Technician • #${order['bookingNumber']}',
                  style: AppTypography.title(dark: isDark),
                ),
                const SizedBox(height: 12),
                if (activeTechs.isEmpty)
                  const Text('No active technicians available.')
                else
                  ...activeTechs.map(
                    (t) => ListTile(
                      leading: const Icon(Icons.engineering_rounded, color: AppColors.accent),
                      title: Text(t['fullName']?.toString() ?? ''),
                      subtitle: Text('${t['phoneNumber']} • ${t['vehicleType'] ?? ''}'),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await _runAdminRequest(
                          () => ref.read(adminApiClientProvider).patch(
                            '/admin/orders/${order['id']}/assign-tech',
                            data: {'technicianId': t['id']},
                          ),
                          successMessage: 'Assigned ${t['fullName']} to #${order['bookingNumber']}',
                          errorPrefix: 'Failed to assign technician',
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmCancelOrder(Map<String, dynamic> order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: Text(
          'Cancel repair #${order['bookingNumber']} for ${order['customerName']}? This cannot be undone from the console.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Order')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _updateOrderStatus(order, status: 'CANCELLED');
    }
  }

  Future<void> _updateOrderStatus(
    Map<String, dynamic> order, {
    String? status,
    String? paymentStatus,
    double? advancePaid,
  }) async {
    await _runAdminRequest(
      () => ref.read(adminApiClientProvider).patch(
        '/admin/orders/${order['id']}/status',
        data: {
          if (status != null) 'status': status,
          if (paymentStatus != null) 'paymentStatus': paymentStatus,
          if (advancePaid != null) 'advancePaid': advancePaid,
        },
      ),
      successMessage: 'Updated #${order['bookingNumber']}',
      errorPrefix: 'Failed to update order',
    );
  }

  Future<void> _advanceOrder(Map<String, dynamic> o) async {
    final stageIdx = (o['currentStageIndex'] as num?)?.toInt() ?? 1;
    Map<String, dynamic>? evidence;
    if (stageIdx == 3 || stageIdx == 4 || stageIdx == 10) {
      final seal = stageIdx == 4;
      var value = '';
      final input = await showDialog<String>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: Text(seal ? 'Record seal' : 'Record inspection'),
            content: TextField(
              maxLength: seal ? 40 : 500,
              decoration: InputDecoration(labelText: seal ? 'Pouch seal code' : 'Checklist summary'),
              onChanged: (text) => update(() => value = text.trim()),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
              FilledButton(
                onPressed: value.isEmpty ? null : () => Navigator.pop(dialog, value),
                child: const Text('Advance'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || input == null) return;
      evidence = {if (seal) 'sealCode': input else 'checklistSummary': input};
    }
    if (stageIdx >= 11) {
      final total = ((((o['totalAmount'] as num?) ?? 0) * 100).round() -
          (((o['advancePaid'] as num?) ?? 0) * 100).round()) / 100;
      var method = 'UPI';
      var confirmed = false;
      evidence = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) {
            final amount = total.toDouble();
            return AlertDialog(
              title: const Text('Confirm payment'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Amount due: ₹${total.toStringAsFixed(2)}'),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: method,
                    decoration: const InputDecoration(labelText: 'Payment method'),
                    items: const [
                      DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                      DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                      DropdownMenuItem(value: 'CARD', child: Text('Card')),
                    ],
                    onChanged: (v) => setLocal(() => method = v ?? 'UPI'),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: confirmed,
                    onChanged: (v) => setLocal(() => confirmed = v ?? false),
                    title: const Text('I received payment and returned the device. The customer must also confirm in the tracking app.'),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: (confirmed)
                      ? () => Navigator.pop(ctx, {
                            'paymentAmount': amount,
                            'paymentMethod': method,
                          })
                      : null,
                  child: const Text('Mark Paid & Complete'),
                ),
              ],
            );
          },
        ),
      );
      if (!mounted || evidence == null) return;
    }
    await _runAdminRequest(
      () => ref.read(adminApiClientProvider).post(
            '/orders/${o['bookingNumber']}/advance-stage',
            data: evidence,
          ),
      successMessage: 'Advanced #${o['bookingNumber']}',
      errorPrefix: 'Could not advance stage',
    );
  }

  // -------------------------------------------------------------------------
  // Technician Modals
  // -------------------------------------------------------------------------
  Future<void> _showCreateTechDialog() async {
    final createdName = await showDialog<String>(
      context: context,
      builder: (_) => _CreateTechDialog(
        onSubmit: (payload) => _runDialogRequest(
          () => ref.read(adminApiClientProvider).post('/admin/technicians', data: payload),
          'Unable to provision staff member',
        ),
      ),
    );
    if (createdName != null) {
      _showSnack('Provisioned $createdName');
    }
  }

  Future<void> _showEditTechDialog(Map<String, dynamic> tech) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditTechDialog(
        tech: tech,
        onSubmit: (payload) => _runDialogRequest(
          () => ref.read(adminApiClientProvider).patch('/admin/technicians/${tech['id']}', data: payload),
          'Unable to update technician',
        ),
      ),
    );
    if (saved == true) {
      _showSnack('Updated technician profile');
    }
  }

  // -------------------------------------------------------------------------
  // Catalog & Pricing Modals
  // -------------------------------------------------------------------------
  Future<void> _showAddBrandDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _AddBrandDialog(
        onSubmit: (payload) => _runDialogRequest(
          () => ref.read(adminApiClientProvider).post('/admin/brands', data: payload),
          'Unable to create brand',
        ),
      ),
    );
    if (saved == true) {
      _showSnack('Brand added');
    }
  }

  Future<void> _showAddModelDialog(String brandId, String brandName) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _AddModelDialog(
        brandName: brandName,
        onSubmit: (payload) => _runDialogRequest(
          () => ref.read(adminApiClientProvider).post('/admin/models', data: {
            'brandId': brandId,
            ...payload,
          }),
          'Unable to add model',
        ),
      ),
    );
    if (saved == true) {
      _showSnack('Model added');
    }
  }

  Future<void> _showAddOrEditRepairDialog(String modelId, {Map<String, dynamic>? repair}) async {
    final isEdit = repair != null;
    final savedMsg = await showDialog<String>(
      context: context,
      builder: (_) => _RepairServiceDialog(
        repair: repair,
        onSubmit: (payload) => _runDialogRequest(
          () => isEdit
              ? ref.read(adminApiClientProvider).patch('/admin/repairs/${repair['id']}', data: payload)
              : ref.read(adminApiClientProvider).post('/admin/repairs', data: {
                  'modelId': modelId,
                  ...payload,
                }),
          'Unable to save repair pricing',
        ),
      ),
    );
    if (savedMsg != null) {
      _showSnack(savedMsg);
    }
  }

  // -------------------------------------------------------------------------
  // Main Build
  // -------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final auth = ref.watch(adminAuthProvider);
    final isDesktop = MediaQuery.sizeOf(context).width >= 860;

    final bodyContent = IndexedStack(
      index: _tabIndex,
      children: [
        _buildOrdersTab(isDark),
        _buildCatalogTab(isDark),
        _buildTechniciansTab(isDark),
        _buildCustomersTab(isDark),
      ],
    );

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: AppBar(
        backgroundColor: context.qfSurface,
        elevation: 0,
        title: Row(
          children: [
            const KaptonLogoMark(size: 36, badge: 'OPS'),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KaptonWordmark(fontSize: 17, dark: isDark),
                Row(
                  children: [
                    const QFAnimatedPulse(size: 6, color: AppColors.success),
                    const SizedBox(width: 6),
                    Text(
                      '${auth.user?.fullName ?? 'Admin'} • LIVE DB',
                      style: AppTypography.mono(
                        dark: isDark,
                        color: context.qfTextSecondary,
                        size: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: context.qfTextPrimary,
            ),
          ),
          IconButton(
            tooltip: 'Refresh live data',
            onPressed: _refreshAll,
            icon: Icon(Icons.refresh_rounded, color: context.qfTextPrimary),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => ref.read(adminAuthProvider.notifier).logout(),
            icon: Icon(Icons.logout_rounded, color: context.qfErrorText),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: context.qfDivider),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Row(
          children: [
            if (isDesktop)
              NavigationRail(
                backgroundColor: context.qfSurface,
                selectedIndex: _tabIndex,
                onDestinationSelected: (i) => setState(() => _tabIndex = i),
                labelType: NavigationRailLabelType.all,
                indicatorColor: context.qfAccentSurface,
                indicatorShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: context.qfAccentBorder, width: 1.2),
                ),
                selectedIconTheme: const IconThemeData(color: AppColors.accent),
                selectedLabelTextStyle: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.qfTextPrimary,
                ),
                unselectedLabelTextStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: context.qfTextSecondary,
                ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard_rounded),
                    label: Text('Orders'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.price_change_outlined),
                    selectedIcon: Icon(Icons.price_change_rounded),
                    label: Text('Pricing'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.engineering_outlined),
                    selectedIcon: Icon(Icons.engineering_rounded),
                    label: Text('Techs'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.people_outline_rounded),
                    selectedIcon: Icon(Icons.people_rounded),
                    label: Text('Users'),
                  ),
                ],
              ),
            if (isDesktop) VerticalDivider(width: 1, color: context.qfDivider),
            Expanded(
              child: QFResponsiveContainer(
                maxWidth: 1220,
                child: bodyContent,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Orders',
                ),
                NavigationDestination(
                  icon: Icon(Icons.price_change_outlined),
                  selectedIcon: Icon(Icons.price_change_rounded),
                  label: 'Pricing',
                ),
                NavigationDestination(
                  icon: Icon(Icons.engineering_outlined),
                  selectedIcon: Icon(Icons.engineering_rounded),
                  label: 'Techs',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline_rounded),
                  selectedIcon: Icon(Icons.people_rounded),
                  label: 'Users',
                ),
              ],
            ),
    );
  }

  // -------------------------------------------------------------------------
  // Tab 0: Orders & KPIs
  // -------------------------------------------------------------------------
  Widget _buildOrdersTab(bool isDark) {
    final overviewAsync = ref.watch(adminOverviewProvider);
    final ordersAsync = ref.watch(adminOrdersProvider((status: _orderFilter, query: _orderQuery)));

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          ref.refresh(adminOverviewProvider.future),
          ref.refresh(adminOrdersProvider((status: _orderFilter, query: _orderQuery)).future),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(spacing:12,runSpacing:8,children:[
            FilledButton.icon(
              onPressed:()=>Navigator.push(context,MaterialPageRoute(
                builder:(_)=>OperationsScreen(ref.read(adminApiClientProvider)))),
              icon:const Icon(Icons.inventory_2_outlined),label:const Text('Revenue, parts & earnings')),
            RepairAlerts(ref.read(adminApiClientProvider)),
          ]),
          const SizedBox(height:12),
          overviewAsync.when(
            loading: () => const QFShimmerList(count: 1, itemHeight: 112),
            error: (e, _) => QFErrorView(
              title: 'Failed to load live KPIs',
              message: e.toString(),
              onRetry: _refreshAll,
            ),
            data: (ov) => _buildOverviewKpiBento(context, ov, isDark),
          ),
          const SizedBox(height: 16),
          QFBentoTile(
            tone: QFBentoTone.elevated,
            borderRadius: 18,
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final searchField = TextField(
                  controller: _orderSearchCtrl,
                  onSubmitted: (v) => setState(() => _orderQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Search by #QF-2026..., customer, phone, or device...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _orderQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _orderSearchCtrl.clear();
                              setState(() => _orderQuery = '');
                            },
                          )
                        : IconButton(
                            icon: const Icon(Icons.arrow_forward_rounded),
                            onPressed: () => setState(() => _orderQuery = _orderSearchCtrl.text),
                          ),
                  ),
                );
                final filterBar = SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['ALL', 'ACTIVE', 'COMPLETED', 'CANCELLED'].map((f) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: _orderFilter == f,
                          onSelected: (_) => setState(() => _orderFilter = f),
                        ),
                      );
                    }).toList(),
                  ),
                );
                if (constraints.maxWidth >= 820) {
                  return Row(
                    children: [
                      filterBar,
                      const SizedBox(width: 12),
                      Expanded(child: searchField),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    searchField,
                    const SizedBox(height: 10),
                    filterBar,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          ordersAsync.when(
            loading: () => const QFShimmerList(count: 4, itemHeight: 140),
            error: (e, _) => QFErrorView(
              title: 'Failed to load orders',
              message: e.toString(),
              onRetry: _refreshAll,
            ),
            data: (orders) {
              if (orders.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No orders found in database.')),
                );
              }
              return QFBentoGrid(
                desktopColumns: 2,
                tabletColumns: 2,
                mobileColumns: 1,
                spacing: 12,
                children: orders.map((o) {
                  final tech = o['technician'] as Map<String, dynamic>?;
                  final isCancelled = o['status'] == 'CANCELLED';
                  final isCompleted = o['status'] == 'PAYMENT_COMPLETED';
                  final stageIdx = (o['currentStageIndex'] as num?)?.toInt() ?? 1;
                  final services = (o['services'] as List?)?.join(' • ') ?? '';

                  return QFBentoTile(
                    tone: QFBentoTone.elevated,
                    borderRadius: 20,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '#${o['bookingNumber']} • Stage $stageIdx/12',
                                    style: AppTypography.mono(
                                      dark: isDark,
                                      color: context.qfAccentText,
                                      size: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    o['device']?.toString() ?? '',
                                    style: AppTypography.title(dark: isDark).copyWith(fontSize: 16),
                                  ),
                                ],
                              ),
                            ),
                            QFBadge(
                              label: o['status']?.toString() ?? '',
                              variant: isCancelled
                                  ? QFBadgeVariant.error
                                  : (isCompleted ? QFBadgeVariant.success : QFBadgeVariant.accent),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: List.generate(12, (idx) {
                            final step = idx + 1;
                            final done = step < stageIdx;
                            final current = step == stageIdx;
                            return Expanded(
                              child: Container(
                                height: current ? 4.5 : 3.5,
                                margin: EdgeInsets.only(right: idx < 11 ? 3 : 0),
                                decoration: BoxDecoration(
                                  color: isCancelled
                                      ? AppColors.error.withValues(alpha: 0.45)
                                      : current
                                          ? AppColors.accent
                                          : (done ? AppColors.success : context.qfBorder),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.qfSurfaceMuted,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.qfBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (services.isNotEmpty) ...[
                                Text(
                                  services,
                                  style: AppTypography.bodyMedium(dark: isDark).copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                '${o['customerName'] ?? 'Customer'}${o['customerPhone'] != null ? ' (${o['customerPhone']})' : ''} • ₹${((o['totalAmount'] as num?) ?? 0).toInt()} (${o['paymentStatus'] ?? 'PENDING'})',
                                style: AppTypography.bodyMedium(dark: isDark).copyWith(fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${o['address'] ?? 'Address not provided'} • ${o['timeSlot'] ?? ''}',
                                style: AppTypography.caption(dark: isDark),
                              ),
                              if (o['problemNotes'] != null && o['problemNotes'].toString().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Notes: ${o['problemNotes']}',
                                  style: AppTypography.caption(dark: isDark).copyWith(
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          tech != null
                              ? 'Assigned: ${tech['name']} (${tech['phone']})'
                              : 'Assigned: Unassigned',
                          style: AppTypography.mono(
                            dark: isDark,
                            color: context.qfTextSecondary,
                            size: 11,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _showAssignTechDialog(o),
                              icon: const Icon(Icons.engineering_rounded, size: 16),
                              label: const Text('Assign Tech'),
                            ),
                            if (!isCancelled && !isCompleted)
                              OutlinedButton.icon(
                                onPressed: () async {
                                  HapticFeedback.lightImpact();
                                  await _advanceOrder(o);
                                },
                                icon: const Icon(Icons.fast_forward_rounded, size: 16),
                                label: const Text('Advance Stage'),
                              ),
                            if (!isCancelled && !isCompleted)
                              TextButton.icon(
                                onPressed: () => _confirmCancelOrder(o),
                                icon: Icon(Icons.cancel_outlined, size: 16, color: context.qfErrorText),
                                label: Text('Cancel', style: TextStyle(color: context.qfErrorText)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewKpiBento(BuildContext context, Map<String, dynamic> ov, bool isDark) {
    final activeTile = QFBentoTile(
      tone: QFBentoTone.obsidian,
      borderRadius: 20,
      padding: const EdgeInsets.all(18),
      tag: 'Live operations',
      cornerWidget: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const QFAnimatedPulse(size: 7, color: AppColors.accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ov['activeOrders']}',
            style: const TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: AppColors.accent,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Active Repairs',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              color: AppColors.darkTextSecondary,
            ),
          ),
        ],
      ),
    );

    final revenueTile = QFBentoTile(
      tone: QFBentoTone.accent,
      borderRadius: 20,
      padding: const EdgeInsets.all(18),
      tag: 'Paid revenue',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '₹${(ov['totalRevenue'] as num).toStringAsFixed(2)}',
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 30,
              fontWeight: FontWeight.w700,
              color: context.qfAccentText,
              letterSpacing: -0.9,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Completed, paid repairs',
            style: AppTypography.caption(dark: isDark),
          ),
        ],
      ),
    );

    final subTiles = [
      _KpiTile(label: 'Total orders', value: '${ov['totalOrders']}'),
      _KpiTile(label: 'ACTIVE TECHS', value: '${ov['activeTechnicians']}'),
      _KpiTile(label: 'CUSTOMERS', value: '${ov['totalCustomers']}'),
      _KpiTile(label: 'REPAIR SKUS', value: '${ov['totalRepairs'] ?? ov['totalModels']}'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: activeTile),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: revenueTile),
                const SizedBox(width: 12),
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: subTiles[0]),
                            const SizedBox(width: 10),
                            Expanded(child: subTiles[1]),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: subTiles[2]),
                            const SizedBox(width: 10),
                            Expanded(child: subTiles[3]),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: activeTile),
                  const SizedBox(width: 10),
                  Expanded(child: revenueTile),
                ],
              ),
            ),
            const SizedBox(height: 10),
            QFBentoGrid(
              desktopColumns: 2,
              tabletColumns: 2,
              mobileColumns: 2,
              spacing: 10,
              children: subTiles,
            ),
          ],
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // Tab 1: Full Catalog & Pricing Drilldown
  // -------------------------------------------------------------------------
  Widget _buildCatalogTab(bool isDark) {
    // Level 3: Repair Services & Prices for selected Model
    if (_selectedModel != null) {
      final model = _selectedModel!;
      final repairsAsync = ref.watch(adminRepairsProvider(model['id'].toString()));
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _selectedModel = null),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_selectedBrand?['name']} • ${model['name']}', style: AppTypography.title(dark: isDark)),
                    Text('Tap any repair to edit live price, warranty & status', style: AppTypography.caption(dark: isDark)),
                  ],
                ),
              ),
              SizedBox(
                width: 150,
                child: QFButton(
                  label: 'Add Repair',
                  variant: QFButtonVariant.accent,
                  onPressed: () => _showAddOrEditRepairDialog(model['id'].toString()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          repairsAsync.when(
            loading: () => const QFShimmerList(count: 5, itemHeight: 82),
            error: (e, _) => QFErrorView(title: 'Failed to load repairs', message: e.toString(), onRetry: _refreshAll),
            data: (repairs) => QFBentoGrid(
              desktopColumns: 2,
              tabletColumns: 2,
              mobileColumns: 1,
              spacing: 10,
              children: repairs.map((r) {
                final active = r['isActive'] == true;
                return QFBentoTile(
                  tone: QFBentoTone.elevated,
                  borderRadius: 16,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r['title']?.toString() ?? '', style: AppTypography.title(dark: isDark).copyWith(fontSize: 15)),
                            const SizedBox(height: 2),
                            Text(
                              '₹${(r['price'] as num).toInt()} • ${r['warrantyDays']}d warranty • ${r['turnaroundMinutes']}m',
                              style: AppTypography.mono(dark: isDark, color: context.qfAccentText, size: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit price & details',
                        icon: const Icon(Icons.edit_rounded),
                        onPressed: () => _showAddOrEditRepairDialog(model['id'].toString(), repair: r),
                      ),
                      Switch(
                        value: active,
                        onChanged: (v) => _runAdminRequest(
                          () => ref.read(adminApiClientProvider).patch('/admin/repairs/${r['id']}', data: {'isActive': v}),
                          successMessage: v ? 'Repair activated' : 'Repair disabled',
                          errorPrefix: 'Failed to update repair status',
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    }

    // Level 2: Models for selected Brand
    if (_selectedBrand != null) {
      final brand = _selectedBrand!;
      final modelsAsync = ref.watch(adminModelsProvider((brandId: brand['id'].toString(), query: _modelQuery)));
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() {
                  _selectedBrand = null;
                  _modelQuery = '';
                  _modelSearchCtrl.clear();
                }),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(child: Text('${brand['name']} Models', style: AppTypography.title(dark: isDark))),
              SizedBox(
                width: 140,
                child: QFButton(
                  label: 'Add Model',
                  variant: QFButtonVariant.accent,
                  onPressed: () => _showAddModelDialog(brand['id'].toString(), brand['name'].toString()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _modelSearchCtrl,
            onSubmitted: (v) => setState(() => _modelQuery = v),
            decoration: InputDecoration(
              hintText: 'Search ${brand['name']} models...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: () => setState(() => _modelQuery = _modelSearchCtrl.text),
              ),
            ),
          ),
          const SizedBox(height: 14),
          modelsAsync.when(
            loading: () => const QFShimmerList(count: 6, itemHeight: 74),
            error: (e, _) => QFErrorView(title: 'Failed to load models', message: e.toString(), onRetry: _refreshAll),
            data: (models) => QFBentoGrid(
              desktopColumns: 2,
              tabletColumns: 2,
              mobileColumns: 1,
              spacing: 10,
              children: models.map((m) {
                final active = m['isActive'] == true;
                return QFBentoTile(
                  tone: QFBentoTone.elevated,
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => setState(() => _selectedModel = m),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m['name']?.toString() ?? '', style: AppTypography.title(dark: isDark).copyWith(fontSize: 15)),
                            Text(
                              '${m['series']} • ${m['releaseYear']} • ${m['repairCount']} repairs',
                              style: AppTypography.caption(dark: isDark),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _selectedModel = m),
                        child: const Text('Edit Prices →'),
                      ),
                      Switch(
                        value: active,
                        onChanged: (v) => _runAdminRequest(
                          () => ref.read(adminApiClientProvider).patch('/admin/models/${m['id']}', data: {'isActive': v}),
                          successMessage: v ? 'Model activated' : 'Model hidden',
                          errorPrefix: 'Failed to update model status',
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    }

    // Level 1: Brands List
    final brandsAsync = ref.watch(adminBrandsProvider);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Catalog & Pricing Control', style: AppTypography.title(dark: isDark)),
                  Text('Select a brand to manage models and live repair prices', style: AppTypography.caption(dark: isDark)),
                ],
              ),
            ),
            SizedBox(
              width: 140,
              child: QFButton(
                label: 'Add Brand',
                variant: QFButtonVariant.accent,
                onPressed: _showAddBrandDialog,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        brandsAsync.when(
          loading: () => const QFShimmerList(count: 6, itemHeight: 68),
          error: (e, _) => QFErrorView(title: 'Failed to load brands', message: e.toString(), onRetry: _refreshAll),
          data: (brands) => QFBentoGrid(
            desktopColumns: 3,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 10,
            children: brands.map((b) {
              final active = b['isActive'] == true;
              return QFBentoTile(
                tone: QFBentoTone.elevated,
                borderRadius: 16,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                onTap: () => setState(() => _selectedBrand = b),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b['name']?.toString() ?? '', style: AppTypography.title(dark: isDark).copyWith(fontSize: 15)),
                          Text('${b['modelCount']} models • Priority ${b['popularity']}', style: AppTypography.caption(dark: isDark)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _selectedBrand = b),
                      child: const Text('Models →'),
                    ),
                    Switch(
                      value: active,
                      onChanged: (v) => _runAdminRequest(
                        () => ref.read(adminApiClientProvider).patch('/admin/brands/${b['id']}', data: {'isActive': v}),
                        successMessage: v ? 'Brand activated' : 'Brand hidden',
                        errorPrefix: 'Failed to update brand status',
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Tab 2: Technicians & Staff
  // -------------------------------------------------------------------------
  Widget _buildTechniciansTab(bool isDark) {
    final techsAsync = ref.watch(adminTechniciansProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(child: Text('Technicians & Staff Access', style: AppTypography.title(dark: isDark))),
            SizedBox(
              width: 170,
              child: QFButton(
                label: 'Add Staff / Tech',
                variant: QFButtonVariant.accent,
                onPressed: _showCreateTechDialog,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        techsAsync.when(
          loading: () => const QFShimmerList(count: 3, itemHeight: 86),
          error: (e, _) => QFErrorView(title: 'Failed to load technicians', message: e.toString(), onRetry: _refreshAll),
          data: (techs) => QFBentoGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 12,
            children: techs.map((t) {
              final active = t['isActive'] == true;
              return QFBentoTile(
                tone: QFBentoTone.elevated,
                borderRadius: 16,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.qfAccentSurface,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: context.qfAccentBorder),
                      ),
                      child: const Icon(Icons.engineering_rounded, color: AppColors.accent, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t['fullName']?.toString() ?? '', style: AppTypography.title(dark: isDark).copyWith(fontSize: 15)),
                          Text(
                            '${t['phoneNumber']} • ★ ${t['rating']} • ${t['vehicleType'] ?? ''} • ${t['assignedCount']} jobs',
                            style: AppTypography.caption(dark: isDark),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit technician',
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: () => _showEditTechDialog(t),
                    ),
                    Switch(
                      value: active,
                      onChanged: (v) => _runAdminRequest(
                        () => ref.read(adminApiClientProvider).patch('/admin/technicians/${t['id']}', data: {'isActive': v}),
                        successMessage: v ? 'Technician activated' : 'Technician deactivated',
                        errorPrefix: 'Failed to update technician access',
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Tab 3: Customers Directory
  // -------------------------------------------------------------------------
  Widget _buildCustomersTab(bool isDark) {
    final customersAsync = ref.watch(adminCustomersProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Registered Users & Roles', style: AppTypography.title(dark: isDark)),
        const SizedBox(height: 14),
        customersAsync.when(
          loading: () => const QFShimmerList(count: 5, itemHeight: 74),
          error: (e, _) => QFErrorView(title: 'Failed to load users', message: e.toString(), onRetry: _refreshAll),
          data: (users) => QFBentoGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 10,
            children: users.map((u) {
              return QFBentoTile(
                tone: QFBentoTone.elevated,
                borderRadius: 16,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u['fullName']?.toString() ?? '', style: AppTypography.title(dark: isDark).copyWith(fontSize: 15)),
                          Text(
                            '${u['phoneNumber']}${u['email'] != null ? ' • ${u['email']}' : ''}',
                            style: AppTypography.caption(dark: isDark),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        QFBadge(label: u['role']?.toString() ?? 'CUSTOMER', variant: QFBadgeVariant.accent),
                        const SizedBox(height: 4),
                        Text('${u['bookingCount']} bookings', style: AppTypography.caption(dark: isDark)),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;

  const _KpiTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return QFBentoTile(
      tone: QFBentoTone.elevated,
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      tag: label,
      child: Text(
        value,
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: context.qfTextPrimary,
        ),
      ),
    );
  }
}

class _CreateTechDialog extends StatefulWidget {
  final Future<String?> Function(Map<String, dynamic> payload) onSubmit;

  const _CreateTechDialog({required this.onSubmit});

  @override
  State<_CreateTechDialog> createState() => _CreateTechDialogState();
}

class _CreateTechDialogState extends State<_CreateTechDialog> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController(text: 'Fixilex Express EV');
  String _role = 'TECHNICIAN';
  bool _confirmAdmin = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _vehicleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.length < 2 || phone.replaceAll(RegExp(r'\D'), '').length < 10) {
      setState(() => _error = 'Enter a valid name and 10-digit mobile number.');
      return;
    }
    if (_role == 'ADMIN' && !_confirmAdmin) {
      setState(() => _error = 'Tick the confirmation to grant full ADMIN access. This is audit-logged.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await widget.onSubmit({
      'fullName': name,
      'phoneNumber': phone,
      'vehicleType': _vehicleCtrl.text.trim(),
      'role': _role,
      if (_role == 'ADMIN') 'confirmAdminCreation': true,
    });
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, '$name ($_role)');
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Staff / Technician'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (+91...)'),
            ),
            const SizedBox(height: 10),
            TextField(controller: _vehicleCtrl, decoration: const InputDecoration(labelText: 'Vehicle / Unit ID')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Access Role'),
              items: const [
                DropdownMenuItem(value: 'TECHNICIAN', child: Text('TECHNICIAN (Field Dispatch)')),
                DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN (Full Console + Field)')),
              ],
              onChanged: (v) => setState(() => _role = v ?? 'TECHNICIAN'),
            ),
            if (_role == 'ADMIN')
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _confirmAdmin,
                onChanged: (v) => setState(() => _confirmAdmin = v ?? false),
                title: const Text('I confirm granting full ADMIN access (audit-logged)'),
              ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: context.qfErrorText, fontSize: 12.5)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Saving...' : 'Save Staff')),
      ],
    );
  }
}

class _EditTechDialog extends StatefulWidget {
  final Map<String, dynamic> tech;
  final Future<String?> Function(Map<String, dynamic> payload) onSubmit;

  const _EditTechDialog({required this.tech, required this.onSubmit});

  @override
  State<_EditTechDialog> createState() => _EditTechDialogState();
}

class _EditTechDialogState extends State<_EditTechDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _vehicleCtrl;
  late final TextEditingController _ratingCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.tech['fullName']?.toString() ?? '');
    _vehicleCtrl = TextEditingController(text: widget.tech['vehicleType']?.toString() ?? '');
    _ratingCtrl = TextEditingController(text: '${widget.tech['rating'] ?? 4.9}');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _vehicleCtrl.dispose();
    _ratingCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Name must be at least 2 characters.');
      return;
    }
    final rating = double.tryParse(_ratingCtrl.text.trim());
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await widget.onSubmit({
      'fullName': name,
      'vehicleType': _vehicleCtrl.text.trim(),
      if (rating != null) 'rating': rating.clamp(1.0, 5.0),
    });
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Technician'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
          const SizedBox(height: 10),
          TextField(controller: _vehicleCtrl, decoration: const InputDecoration(labelText: 'Vehicle / Unit')),
          const SizedBox(height: 10),
          TextField(
            controller: _ratingCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Rating (1.0 - 5.0)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: context.qfErrorText, fontSize: 12.5)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Saving...' : 'Save')),
      ],
    );
  }
}

class _AddBrandDialog extends StatefulWidget {
  final Future<String?> Function(Map<String, dynamic> payload) onSubmit;

  const _AddBrandDialog({required this.onSubmit});

  @override
  State<_AddBrandDialog> createState() => _AddBrandDialogState();
}

class _AddBrandDialogState extends State<_AddBrandDialog> {
  final _nameCtrl = TextEditingController();
  final _popCtrl = TextEditingController(text: '85');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _popCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Brand name is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await widget.onSubmit({
      'name': name,
      'popularity': int.tryParse(_popCtrl.text.trim()) ?? 50,
    });
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Brand'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Brand Name')),
          const SizedBox(height: 10),
          TextField(
            controller: _popCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Popularity Priority (0-100)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: context.qfErrorText, fontSize: 12.5)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Creating...' : 'Create')),
      ],
    );
  }
}

class _AddModelDialog extends StatefulWidget {
  final String brandName;
  final Future<String?> Function(Map<String, dynamic> payload) onSubmit;

  const _AddModelDialog({required this.brandName, required this.onSubmit});

  @override
  State<_AddModelDialog> createState() => _AddModelDialogState();
}

class _AddModelDialogState extends State<_AddModelDialog> {
  final _nameCtrl = TextEditingController();
  final _seriesCtrl = TextEditingController(text: 'Flagship Series');
  final _yearCtrl = TextEditingController(text: '2025');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _seriesCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Model name is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await widget.onSubmit({
      'name': name,
      'series': _seriesCtrl.text.trim().isEmpty ? 'Standard Series' : _seriesCtrl.text.trim(),
      'releaseYear': int.tryParse(_yearCtrl.text.trim()) ?? 2025,
    });
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add ${widget.brandName} Model'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Model Name')),
          const SizedBox(height: 10),
          TextField(controller: _seriesCtrl, decoration: const InputDecoration(labelText: 'Series')),
          const SizedBox(height: 10),
          TextField(
            controller: _yearCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Release Year'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: context.qfErrorText, fontSize: 12.5)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Creating...' : 'Create')),
      ],
    );
  }
}

class _RepairServiceDialog extends StatefulWidget {
  final Map<String, dynamic>? repair;
  final Future<String?> Function(Map<String, dynamic> payload) onSubmit;

  const _RepairServiceDialog({this.repair, required this.onSubmit});

  @override
  State<_RepairServiceDialog> createState() => _RepairServiceDialogState();
}

class _RepairServiceDialogState extends State<_RepairServiceDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _warrantyCtrl;
  late final TextEditingController _minsCtrl;
  late String _category;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.repair != null;

  @override
  void initState() {
    super.initState();
    final repair = widget.repair;
    _titleCtrl = TextEditingController(text: repair?['title']?.toString() ?? '');
    _priceCtrl = TextEditingController(
      text: repair != null ? '${((repair['price'] as num?) ?? 0).toInt()}' : '',
    );
    _warrantyCtrl = TextEditingController(text: '${repair?['warrantyDays'] ?? 180}');
    _minsCtrl = TextEditingController(text: '${repair?['turnaroundMinutes'] ?? 90}');
    _category = repair?['category']?.toString() ?? 'SCREEN';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    _warrantyCtrl.dispose();
    _minsCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim());
    if (title.length < 2 || price == null || price < 0) {
      setState(() => _error = 'Enter a valid title and INR price.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = _isEdit
        ? {
            'title': title,
            'price': price,
            'warrantyDays': int.tryParse(_warrantyCtrl.text.trim()) ?? 180,
            'turnaroundMinutes': int.tryParse(_minsCtrl.text.trim()) ?? 90,
          }
        : {
            'title': title,
            'category': _category,
            'price': price,
            'warrantyDays': int.tryParse(_warrantyCtrl.text.trim()) ?? 180,
            'turnaroundMinutes': int.tryParse(_minsCtrl.text.trim()) ?? 90,
          };
    final err = await widget.onSubmit(payload);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(
        context,
        _isEdit ? 'Updated live price to ₹${price.toInt()}' : 'Added repair service',
      );
    } else {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit Repair Price & Details' : 'Add Repair Service'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Service Title')),
            const SizedBox(height: 10),
            if (!_isEdit) ...[
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'SCREEN', child: Text('SCREEN')),
                  DropdownMenuItem(value: 'BATTERY', child: Text('BATTERY')),
                  DropdownMenuItem(value: 'CHARGING', child: Text('CHARGING')),
                  DropdownMenuItem(value: 'CAMERA', child: Text('CAMERA')),
                  DropdownMenuItem(value: 'BACK_GLASS', child: Text('BACK_GLASS')),
                  DropdownMenuItem(value: 'WATER_DAMAGE', child: Text('WATER_DAMAGE')),
                  DropdownMenuItem(value: 'MOTHERBOARD', child: Text('MOTHERBOARD')),
                  DropdownMenuItem(value: 'DIAGNOSTICS', child: Text('DIAGNOSTICS')),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'SCREEN'),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'OEM Price (₹ INR)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _warrantyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Warranty (Days)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _minsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Turnaround (Minutes)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: context.qfErrorText, fontSize: 12.5)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving...' : (_isEdit ? 'Save Price' : 'Add Service')),
        ),
      ],
    );
  }
}
