import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/qf_animated_pulse.dart';
import '../../core/widgets/qf_badge.dart';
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

  // -------------------------------------------------------------------------
  // Order Modals & Actions
  // -------------------------------------------------------------------------
  Future<void> _showAssignTechDialog(Map<String, dynamic> order) async {
    final techs = await ref.read(adminTechniciansProvider.future);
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
                        await ref.read(adminApiClientProvider).patch(
                          '/admin/orders/${order['id']}/assign-tech',
                          data: {'technicianId': t['id']},
                        );
                        _showSnack('Assigned ${t['fullName']} to #${order['bookingNumber']}');
                        _refreshAll();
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

  Future<void> _updateOrderStatus(
    Map<String, dynamic> order, {
    String? status,
    String? paymentStatus,
    double? advancePaid,
  }) async {
    try {
      await ref.read(adminApiClientProvider).patch(
        '/admin/orders/${order['id']}/status',
        data: {
          if (status != null) 'status': status,
          if (paymentStatus != null) 'paymentStatus': paymentStatus,
          if (advancePaid != null) 'advancePaid': advancePaid,
        },
      );
      _showSnack('Updated #${order['bookingNumber']}');
      _refreshAll();
    } catch (e) {
      _showSnack('Failed to update order: $e', isError: true);
    }
  }

  // -------------------------------------------------------------------------
  // Technician Modals
  // -------------------------------------------------------------------------
  Future<void> _showCreateTechDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final vehicleCtrl = TextEditingController(text: 'QuickFix Express EV');
    String role = 'TECHNICIAN';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Staff / Technician'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone (+91...)'),
              ),
              const SizedBox(height: 10),
              TextField(controller: vehicleCtrl, decoration: const InputDecoration(labelText: 'Vehicle / Unit ID')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'Access Role'),
                items: const [
                  DropdownMenuItem(value: 'TECHNICIAN', child: Text('TECHNICIAN (Field Dispatch)')),
                  DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN (Full Console + Field)')),
                ],
                onChanged: (v) => setDialogState(() => role = v ?? 'TECHNICIAN'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().length < 10) return;
                await ref.read(adminApiClientProvider).post('/admin/technicians', data: {
                  'fullName': nameCtrl.text.trim(),
                  'phoneNumber': phoneCtrl.text.trim(),
                  'vehicleType': vehicleCtrl.text.trim(),
                  'role': role,
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _showSnack('Provisioned ${nameCtrl.text.trim()} ($role)');
                _refreshAll();
              },
              child: const Text('Save Staff'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditTechDialog(Map<String, dynamic> tech) async {
    final nameCtrl = TextEditingController(text: tech['fullName']?.toString() ?? '');
    final vehicleCtrl = TextEditingController(text: tech['vehicleType']?.toString() ?? '');
    final ratingCtrl = TextEditingController(text: '${tech['rating'] ?? 4.9}');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Technician'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
            const SizedBox(height: 10),
            TextField(controller: vehicleCtrl, decoration: const InputDecoration(labelText: 'Vehicle / Unit')),
            const SizedBox(height: 10),
            TextField(
              controller: ratingCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Rating (1.0 - 5.0)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final rating = double.tryParse(ratingCtrl.text.trim());
              await ref.read(adminApiClientProvider).patch('/admin/technicians/${tech['id']}', data: {
                'fullName': nameCtrl.text.trim(),
                'vehicleType': vehicleCtrl.text.trim(),
                if (rating != null) 'rating': rating.clamp(1.0, 5.0),
              });
              if (ctx.mounted) Navigator.pop(ctx);
              _showSnack('Updated technician profile');
              _refreshAll();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Catalog & Pricing Modals
  // -------------------------------------------------------------------------
  Future<void> _showAddBrandDialog() async {
    final nameCtrl = TextEditingController();
    final popCtrl = TextEditingController(text: '85');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Brand'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Brand Name')),
            const SizedBox(height: 10),
            TextField(
              controller: popCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Popularity Priority (0-100)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(adminApiClientProvider).post('/admin/brands', data: {
                'name': nameCtrl.text.trim(),
                'popularity': int.tryParse(popCtrl.text.trim()) ?? 50,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              _showSnack('Brand added');
              _refreshAll();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddModelDialog(String brandId, String brandName) async {
    final nameCtrl = TextEditingController();
    final seriesCtrl = TextEditingController(text: 'Flagship Series');
    final yearCtrl = TextEditingController(text: '2025');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add $brandName Model'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Model Name')),
            const SizedBox(height: 10),
            TextField(controller: seriesCtrl, decoration: const InputDecoration(labelText: 'Series')),
            const SizedBox(height: 10),
            TextField(
              controller: yearCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Release Year'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(adminApiClientProvider).post('/admin/models', data: {
                'brandId': brandId,
                'name': nameCtrl.text.trim(),
                'series': seriesCtrl.text.trim(),
                'releaseYear': int.tryParse(yearCtrl.text.trim()) ?? 2025,
              });
              if (ctx.mounted) Navigator.pop(ctx);
              _showSnack('Model added');
              _refreshAll();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddOrEditRepairDialog(String modelId, {Map<String, dynamic>? repair}) async {
    final isEdit = repair != null;
    final titleCtrl = TextEditingController(text: repair?['title']?.toString() ?? '');
    final priceCtrl = TextEditingController(
      text: repair != null ? '${(repair['price'] as num).toInt()}' : '',
    );
    final warrantyCtrl = TextEditingController(text: '${repair?['warrantyDays'] ?? 180}');
    final minsCtrl = TextEditingController(text: '${repair?['turnaroundMinutes'] ?? 90}');
    String category = repair?['category']?.toString() ?? 'SCREEN';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Repair Price & Details' : 'Add Repair Service'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Service Title')),
                const SizedBox(height: 10),
                if (!isEdit) ...[
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(value: 'SCREEN', child: Text('SCREEN')),
                      DropdownMenuItem(value: 'BATTERY', child: Text('BATTERY')),
                      DropdownMenuItem(value: 'CHARGING', child: Text('CHARGING')),
                      DropdownMenuItem(value: 'CAMERA', child: Text('CAMERA')),
                      DropdownMenuItem(value: 'BACK_GLASS', child: Text('BACK_GLASS')),
                      DropdownMenuItem(value: 'MOTHERBOARD', child: Text('MOTHERBOARD')),
                      DropdownMenuItem(value: 'DIAGNOSTICS', child: Text('DIAGNOSTICS')),
                    ],
                    onChanged: (v) => setDialogState(() => category = v ?? 'SCREEN'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'OEM Price (₹ INR)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: warrantyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Warranty (Days)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: minsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Turnaround (Minutes)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final price = double.tryParse(priceCtrl.text.trim());
                if (titleCtrl.text.trim().isEmpty || price == null) return;
                if (isEdit) {
                  await ref.read(adminApiClientProvider).patch('/admin/repairs/${repair['id']}', data: {
                    'title': titleCtrl.text.trim(),
                    'price': price,
                    'warrantyDays': int.tryParse(warrantyCtrl.text.trim()) ?? 180,
                    'turnaroundMinutes': int.tryParse(minsCtrl.text.trim()) ?? 90,
                  });
                } else {
                  await ref.read(adminApiClientProvider).post('/admin/repairs', data: {
                    'modelId': modelId,
                    'title': titleCtrl.text.trim(),
                    'category': category,
                    'price': price,
                    'warrantyDays': int.tryParse(warrantyCtrl.text.trim()) ?? 180,
                    'turnaroundMinutes': int.tryParse(minsCtrl.text.trim()) ?? 90,
                  });
                }
                if (ctx.mounted) Navigator.pop(ctx);
                _showSnack(isEdit ? 'Updated live price to ₹${price.toInt()}' : 'Added repair service');
                _refreshAll();
              },
              child: Text(isEdit ? 'Save Price' : 'Add Service'),
            ),
          ],
        ),
      ),
    );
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
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accent),
              ),
              child: const Icon(Icons.admin_panel_settings_rounded, color: AppColors.accent, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('QuickFix Command', style: AppTypography.title(dark: isDark).copyWith(fontSize: 17)),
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
                selectedIconTheme: const IconThemeData(color: AppColors.accent),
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
                maxWidth: 1180,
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
      onRefresh: () async => _refreshAll(),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          overviewAsync.when(
            loading: () => const QFShimmerList(count: 1, itemHeight: 96),
            error: (e, _) => QFErrorView(
              title: 'Failed to load live KPIs',
              message: e.toString(),
              onRetry: _refreshAll,
            ),
            data: (ov) => Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _KpiTile(label: 'ACTIVE ORDERS', value: '${ov['activeOrders']}', accent: true),
                _KpiTile(label: 'TOTAL ORDERS', value: '${ov['totalOrders']}'),
                _KpiTile(label: 'REVENUE', value: '₹${(ov['totalRevenue'] as num).toInt()}'),
                _KpiTile(label: 'ACTIVE TECHS', value: '${ov['activeTechnicians']}'),
                _KpiTile(label: 'CUSTOMERS', value: '${ov['totalCustomers']}'),
                _KpiTile(label: 'REPAIR SKUS', value: '${ov['totalRepairs'] ?? ov['totalModels']}'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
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
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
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
          ),
          const SizedBox(height: 14),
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
              return Column(
                children: orders.map((o) {
                  final tech = o['technician'] as Map<String, dynamic>?;
                  final isPaid = o['paymentStatus'] == 'PAID';
                  final isCancelled = o['status'] == 'CANCELLED';
                  final isCompleted = o['status'] == 'PAYMENT_COMPLETED';
                  final services = (o['services'] as List?)?.join(' • ') ?? '';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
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
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '#${o['bookingNumber']} • Stage ${o['currentStageIndex']}/12',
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
                        const SizedBox(height: 8),
                        if (services.isNotEmpty)
                          Text(
                            services,
                            style: AppTypography.bodyMedium(dark: isDark).copyWith(fontWeight: FontWeight.w600),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '${o['customerName']} (${o['customerPhone']}) • ₹${(o['totalAmount'] as num).toInt()} (${o['paymentStatus']})',
                          style: AppTypography.bodyMedium(dark: isDark),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${o['address']} • ${o['timeSlot']}',
                          style: AppTypography.caption(dark: isDark),
                        ),
                        if (o['problemNotes'] != null && o['problemNotes'].toString().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Notes: ${o['problemNotes']}',
                            style: AppTypography.caption(dark: isDark).copyWith(fontStyle: FontStyle.italic),
                          ),
                        ],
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
                                  await ref
                                      .read(adminApiClientProvider)
                                      .post('/orders/${o['bookingNumber']}/advance-stage');
                                  _showSnack('Advanced #${o['bookingNumber']}');
                                  _refreshAll();
                                },
                                icon: const Icon(Icons.fast_forward_rounded, size: 16),
                                label: const Text('Advance Stage'),
                              ),
                            if (!isPaid && !isCancelled)
                              OutlinedButton.icon(
                                onPressed: () => _updateOrderStatus(
                                  o,
                                  paymentStatus: 'PAID',
                                  advancePaid: (o['totalAmount'] as num).toDouble(),
                                ),
                                icon: const Icon(Icons.payments_rounded, size: 16),
                                label: const Text('Mark Paid'),
                              ),
                            if (!isCancelled && !isCompleted)
                              TextButton.icon(
                                onPressed: () => _updateOrderStatus(o, status: 'CANCELLED'),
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
            data: (repairs) => Column(
              children: repairs.map((r) {
                final active = r['isActive'] == true;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.qfCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.qfBorder),
                  ),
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
                        onChanged: (v) async {
                          await ref.read(adminApiClientProvider).patch('/admin/repairs/${r['id']}', data: {'isActive': v});
                          _refreshAll();
                        },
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
            data: (models) => Column(
              children: models.map((m) {
                final active = m['isActive'] == true;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.qfCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.qfBorder),
                  ),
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
                        onChanged: (v) async {
                          await ref.read(adminApiClientProvider).patch('/admin/models/${m['id']}', data: {'isActive': v});
                          _refreshAll();
                        },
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
          data: (brands) => Column(
            children: brands.map((b) {
              final active = b['isActive'] == true;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.qfBorder),
                ),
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
                      child: const Text('Manage Models →'),
                    ),
                    Switch(
                      value: active,
                      onChanged: (v) async {
                        await ref.read(adminApiClientProvider).patch('/admin/brands/${b['id']}', data: {'isActive': v});
                        _refreshAll();
                      },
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
          data: (techs) => Column(
            children: techs.map((t) {
              final active = t['isActive'] == true;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.qfBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.engineering_rounded, color: AppColors.accent),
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
                      onChanged: (v) async {
                        await ref.read(adminApiClientProvider).patch('/admin/technicians/${t['id']}', data: {'isActive': v});
                        _refreshAll();
                      },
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
          data: (users) => Column(
            children: users.map((u) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.qfCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.qfBorder),
                ),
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
  final bool accent;

  const _KpiTile({required this.label, required this.value, this.accent = false});

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    return Container(
      width: 175,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent ? AppColors.darkCard : context.qfCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent ? AppColors.accent : context.qfBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.mono(
              dark: accent ? true : isDark,
              color: accent ? AppColors.darkTextSecondary : context.qfTextSecondary,
              size: 10,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: accent ? AppColors.accent : context.qfTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
