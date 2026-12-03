import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/theme_provider.dart';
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

final adminOrdersProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, status) async {
  final res = await ref.watch(adminApiClientProvider).get(
    '/admin/orders',
    queryParameters: status == 'ALL' ? null : {'status': status},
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

final adminCatalogSummaryProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.watch(adminApiClientProvider).get('/admin/catalog/summary');
  final List raw = res.data['brands'] ?? [];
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

  void _refreshAll() {
    ref.invalidate(adminOverviewProvider);
    ref.invalidate(adminOrdersProvider(_orderFilter));
    ref.invalidate(adminTechniciansProvider);
    ref.invalidate(adminCatalogSummaryProvider);
  }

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

  Future<void> _showCreateTechDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final vehicleCtrl = TextEditingController(text: 'QuickFix Express EV');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Field Technician'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (+91...)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: vehicleCtrl,
              decoration: const InputDecoration(labelText: 'Vehicle / Unit ID'),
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
              });
              if (ctx.mounted) Navigator.pop(ctx);
              _refreshAll();
            },
            child: const Text('Provision Tech'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.qfIsDark;
    final auth = ref.watch(adminAuthProvider);

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: AppBar(
        backgroundColor: context.qfSurface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('QuickFix Admin', style: AppTypography.title(dark: isDark)),
            Text(
              auth.user?.fullName ?? 'Operations Console',
              style: AppTypography.mono(
                dark: isDark,
                color: context.qfTextSecondary,
                size: 10.5,
              ),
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
            tooltip: 'Refresh data',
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
        child: QFResponsiveContainer(
          maxWidth: 1120,
          child: IndexedStack(
            index: _tabIndex,
            children: [
              _buildOrdersTab(isDark),
              _buildTechniciansTab(isDark),
              _buildCatalogTab(isDark),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.engineering_outlined),
            selectedIcon: Icon(Icons.engineering_rounded),
            label: 'Technicians',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2_rounded),
            label: 'Catalog',
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab(bool isDark) {
    final overviewAsync = ref.watch(adminOverviewProvider);
    final ordersAsync = ref.watch(adminOrdersProvider(_orderFilter));

    return RefreshIndicator(
      onRefresh: () async => _refreshAll(),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          overviewAsync.when(
            loading: () => const QFShimmerList(count: 1, itemHeight: 96),
            error: (e, _) => QFErrorView(
              title: 'Failed to load KPIs',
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
                _KpiTile(label: 'MODELS', value: '${ov['totalModels']}'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['ALL', 'ACTIVE', 'COMPLETED', 'CANCELLED'].map((f) {
                final selected = _orderFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: selected,
                    onSelected: (_) => setState(() => _orderFilter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          ordersAsync.when(
            loading: () => const QFShimmerList(count: 4, itemHeight: 120),
            error: (e, _) => QFErrorView(
              title: 'Failed to load orders',
              message: e.toString(),
              onRetry: () => ref.invalidate(adminOrdersProvider(_orderFilter)),
            ),
            data: (orders) {
              if (orders.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No orders matching filter.')),
                );
              }
              return Column(
                children: orders.map((o) {
                  final tech = o['technician'] as Map<String, dynamic>?;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.qfCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.qfBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '#${o['bookingNumber']} • ${o['device']}',
                                style: AppTypography.title(dark: isDark).copyWith(fontSize: 15.5),
                              ),
                            ),
                            QFBadge(
                              label: o['status']?.toString() ?? '',
                              variant: QFBadgeVariant.accent,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${o['customerName']} (${o['customerPhone']}) • ₹${(o['totalAmount'] as num).toInt()}',
                          style: AppTypography.bodyMedium(dark: isDark),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${o['address']} • ${o['timeSlot']}',
                          style: AppTypography.caption(dark: isDark),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tech != null
                                    ? 'Tech: ${tech['name']} (${tech['phone']})'
                                    : 'Tech: Unassigned',
                                style: AppTypography.mono(
                                  dark: isDark,
                                  color: context.qfTextSecondary,
                                  size: 11,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _showAssignTechDialog(o),
                              child: const Text('Assign Tech'),
                            ),
                            if (o['status'] != 'CANCELLED' && o['status'] != 'PAYMENT_COMPLETED')
                              TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(adminApiClientProvider)
                                      .post('/orders/${o['bookingNumber']}/advance-stage');
                                  _refreshAll();
                                },
                                child: const Text('Advance Stage'),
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

  Widget _buildTechniciansTab(bool isDark) {
    final techsAsync = ref.watch(adminTechniciansProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(child: Text('Field Technicians', style: AppTypography.title(dark: isDark))),
            SizedBox(
              width: 170,
              child: QFButton(
                label: 'Add Technician',
                variant: QFButtonVariant.accent,
                onPressed: _showCreateTechDialog,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        techsAsync.when(
          loading: () => const QFShimmerList(count: 3, itemHeight: 86),
          error: (e, _) => QFErrorView(
            title: 'Failed to load technicians',
            message: e.toString(),
            onRetry: () => ref.invalidate(adminTechniciansProvider),
          ),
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
                            '${t['phoneNumber']} • ${t['vehicleType'] ?? ''} • ${t['assignedCount']} jobs',
                            style: AppTypography.caption(dark: isDark),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: active,
                      onChanged: (v) async {
                        await ref
                            .read(adminApiClientProvider)
                            .patch('/admin/technicians/${t['id']}', data: {'isActive': v});
                        ref.invalidate(adminTechniciansProvider);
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

  Widget _buildCatalogTab(bool isDark) {
    final catalogAsync = ref.watch(adminCatalogSummaryProvider);

    return catalogAsync.when(
      loading: () => const Padding(padding: EdgeInsets.all(20), child: QFShimmerList(count: 6, itemHeight: 68)),
      error: (e, _) => QFErrorView(
        title: 'Failed to load catalog summary',
        message: e.toString(),
        onRetry: () => ref.invalidate(adminCatalogSummaryProvider),
      ),
      data: (brands) => ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: brands.length,
        itemBuilder: (_, i) {
          final b = brands[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.qfCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.qfBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(b['name']?.toString() ?? '', style: AppTypography.title(dark: isDark).copyWith(fontSize: 15)),
                ),
                Text(
                  '${b['modelCount']} models',
                  style: AppTypography.mono(dark: isDark, color: context.qfTextSecondary, size: 12),
                ),
              ],
            ),
          );
        },
      ),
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
      width: 165,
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
