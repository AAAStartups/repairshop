import 'package:fixilex_live/live.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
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
import '../auth/staff_auth_controller.dart';

final orderQueueProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, filter) async {
  final client = ref.watch(techApiClientProvider);
  final res = await client.get('/orders/queue', queryParameters: {'filter': filter});
  if (res.statusCode == 200 && res.data['success'] == true) {
    return Map<String, dynamic>.from(res.data as Map);
  }
  throw Exception(res.data?['message'] ?? 'Unable to load dispatch queue');
});

class TechnicianDashboardScreen extends ConsumerStatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  ConsumerState<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends ConsumerState<TechnicianDashboardScreen> {
  final Set<String> _advancingIds = {};
  final _searchCtrl = TextEditingController();
  String _filter = 'active';
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _claimJob(String bookingNumber) async {
    if (_advancingIds.contains(bookingNumber)) return;
    setState(() => _advancingIds.add(bookingNumber));
    try {
      final client = ref.read(techApiClientProvider);
      final res = await client.post('/orders/$bookingNumber/claim');
      if (mounted) {
        if (res.statusCode == 200 && res.data['success'] == true) {
          ref.invalidate(orderQueueProvider(_filter));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Job #$bookingNumber claimed. Full details unlocked.'),
              backgroundColor: AppColors.primary,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.data?['message']?.toString() ?? 'Could not claim job. It may already be taken.'),
              backgroundColor: AppColors.error,
            ),
          );
          ref.invalidate(orderQueueProvider(_filter));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not claim job. Check connection.'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _advancingIds.remove(bookingNumber));
    }
  }

  Future<void> _advanceStage(
    String bookingNumber, {
    String? sealCode,
    String? checklistSummary,
    double? paymentAmount,
    String? paymentMethod,
  }) async {
    if (_advancingIds.contains(bookingNumber)) return;
    setState(() => _advancingIds.add(bookingNumber));
    try {
      final client = ref.read(techApiClientProvider);
      final res = await client.post(
        '/orders/$bookingNumber/advance-stage',
        data: {
          if (sealCode != null && sealCode.trim().isNotEmpty) 'sealCode': sealCode.trim(),
          if (checklistSummary != null && checklistSummary.trim().isNotEmpty)
            'checklistSummary': checklistSummary.trim(),
          if (paymentAmount != null) 'paymentAmount': paymentAmount,
          if (paymentMethod != null) 'paymentMethod': paymentMethod,
        },
      );
      if (mounted) {
        if (res.statusCode == 200 && res.data['success'] == true) {
          ref.invalidate(orderQueueProvider(_filter));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Order #$bookingNumber → ${res.data['stageTitle'] ?? 'Next Stage'}',
                style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.primary,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.data?['message']?.toString() ?? 'Failed to advance stage'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(paymentAmount == null
              ? 'Could not advance stage. Check connection.'
              : 'Payment was not recorded. Check customer confirmation and refresh.'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _advancingIds.remove(bookingNumber));
    }
  }

  void _showEarnings(BuildContext context) {
    final earnings=ref.read(techApiClientProvider).get('/ops/earnings');
    String amount(num? paise)=>'₹${((paise??0)/100).toStringAsFixed(2)}';
    showModalBottomSheet<void>(context:context,showDragHandle:true,builder:(_)=>SafeArea(
      child:FutureBuilder(future:earnings,builder:(context,snap){
        if(snap.hasError)return const Center(child:Text('Unable to load earnings. Please retry.'));
        if(!snap.hasData)return const Center(child:CircularProgressIndicator());
        final rows=snap.data!.data['data'] as List;
        if(rows.isEmpty)return const Center(child:Text('No earnings recorded yet.'));
        return ListView(padding:const EdgeInsets.all(20),children:[
          Text("This month · ${amount(rows.first['month'])}",style:Theme.of(context).textTheme.titleLarge),
          Text("All time · ${amount(rows.first['total'])}"),
          const Text('Recorded credits for paid jobs, before payouts. Latest 100 shown.'),
          for(final row in rows)ListTile(title:Text(row['bookingNumber']),
            subtitle:Text(DateTime.parse(row['created']).toLocal().toString().split(' ').first),
            trailing:Text(amount(row['paise']))),
        ]);
      })));
  }

  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(orderQueueProvider(_filter));
    final auth = ref.watch(staffAuthProvider);
    final isDark = context.qfIsDark;

    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: AppBar(
        backgroundColor: context.qfSurface,
        elevation: 0,
        title: Row(
          children: [
            const KaptonLogoMark(size: 36, badge: 'PRO'),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KaptonWordmark(fontSize: 17, dark: isDark),
                Text(
                  'LIVE FIELD TELEMETRY',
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
            tooltip: 'Refresh queue',
            onPressed: () => ref.invalidate(orderQueueProvider(_filter)),
            icon: Icon(Icons.refresh_rounded, color: context.qfTextPrimary),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => ref.read(staffAuthProvider.notifier).logout(),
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
          child: queueAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: QFShimmerList(count: 4, itemHeight: 150),
            ),
            error: (e, _) => QFErrorView(
              title: 'Could not load dispatch queue',
              message: e.toString(),
              onRetry: () => ref.invalidate(orderQueueProvider(_filter)),
            ),
            data: (data) {
              final tech = data['technicianSummary'] as Map<String, dynamic>?;
              final List<dynamic> rawJobs = data['jobs'] ?? [];
              final allJobs = rawJobs.cast<Map<String, dynamic>>();
              final q = _query.trim().toLowerCase();
              final jobs = q.isEmpty
                  ? allJobs
                  : allJobs.where((j) {
                      return (j['bookingNumber']?.toString().toLowerCase().contains(q) ?? false) ||
                          (j['device']?.toString().toLowerCase().contains(q) ?? false) ||
                          (j['customerName']?.toString().toLowerCase().contains(q) ?? false) ||
                          (j['address']?.toString().toLowerCase().contains(q) ?? false);
                    }).toList();

              return RefreshIndicator(
                onRefresh: () => ref.refresh(orderQueueProvider(_filter).future),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildHeaderBentoCluster(context, auth, tech, allJobs.length, isDark),
                    const SizedBox(height: 14),
                    Wrap(spacing:10,children:[
                      OutlinedButton.icon(icon:const Icon(Icons.account_balance_wallet_outlined),
                        label:const Text('My earnings'),onPressed:()=>_showEarnings(context)),
                      RepairAlerts(ref.read(techApiClientProvider)),
                    ]),
                    const SizedBox(height:12),
                    _buildQueueToolbarBento(context, isDark),
                    const SizedBox(height: 16),
                    if (jobs.isEmpty)
                      QFEmptyView(
                        title: _filter == 'active' ? 'Dispatch queue clear' : 'No completed jobs yet',
                        message: _filter == 'active'
                            ? 'All scheduled repairs have been completed.'
                            : 'Completed repairs will appear here.',
                        icon: Icons.check_circle_outline_rounded,
                        buttonLabel: 'Refresh Queue',
                        onAction: () => ref.invalidate(orderQueueProvider(_filter)),
                      )
                    else
                      QFBentoGrid(
                        desktopColumns: 2,
                        tabletColumns: 2,
                        mobileColumns: 1,
                        spacing: 14,
                        children: jobs.map((job) {
                          final bn = job['bookingNumber']?.toString() ?? 'QF-ORDER';
                          return _DispatchJobCard(
                            key: ValueKey('card_$bn'),
                            job: job,
                            isAdvancing: _advancingIds.contains(bn),
                            onClaim: () => _claimJob(bn),
                            onAdvance: ({sealCode, checklistSummary, paymentAmount, paymentMethod}) =>
                                _advanceStage(
                              bn,
                              sealCode: sealCode,
                              checklistSummary: checklistSummary,
                              paymentAmount: paymentAmount,
                              paymentMethod: paymentMethod,
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBentoCluster(
    BuildContext context,
    dynamic auth,
    Map<String, dynamic>? tech,
    int jobCount,
    bool isDark,
  ) {
    final operatorTile = QFBentoTile(
      tone: QFBentoTone.obsidian,
      borderRadius: 20,
      padding: const EdgeInsets.all(18),
      tag: 'FIELD OPERATOR',
      cornerWidget: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const QFAnimatedPulse(size: 6, color: AppColors.successTextDark),
            const SizedBox(width: 6),
            Text(
              'ONLINE',
              style: AppTypography.mono(
                dark: true,
                color: AppColors.successTextDark,
                size: 10,
              ),
            ),
          ],
        ),
      ),
      child: Row(
        children: [
          const KaptonLogoMark(size: 46, badge: 'PRO'),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  auth.user?.fullName ?? tech?['name'] ?? 'Field Technician',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkTextPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '★ ${tech?['rating'] ?? '5.0'} • ${tech?['vehicle'] ?? 'Fixilex Express Unit'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    dark: true,
                    color: AppColors.darkTextSecondary,
                    size: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final queueCountTile = QFBentoTile(
      tone: QFBentoTone.accent,
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      tag: _filter == 'active' ? 'ACTIVE QUEUE' : 'COMPLETED',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            '$jobCount',
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: context.qfAccentText,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              jobCount == 1 ? 'dispatch job' : 'dispatch jobs',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption(dark: isDark),
            ),
          ),
        ],
      ),
    );

    final protocolTile = QFBentoTile(
      tone: QFBentoTone.subtle,
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      tag: 'PROTOCOL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('12-Stage', style: AppTypography.title(dark: isDark).copyWith(fontSize: 20)),
          const SizedBox(height: 2),
          Text('Seal & 42-pt QC verified', style: AppTypography.caption(dark: isDark)),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 6, child: operatorTile),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: queueCountTile),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: protocolTile),
              ],
            ),
          );
        }
        return Column(
          children: [
            operatorTile,
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: queueCountTile),
                  const SizedBox(width: 10),
                  Expanded(child: protocolTile),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildQueueToolbarBento(BuildContext context, bool isDark) {
    final filterChips = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChoiceChip(
          label: const Text('Active Queue'),
          selected: _filter == 'active',
          onSelected: (_) => setState(() => _filter = 'active'),
        ),
        const SizedBox(width: 8),
        ChoiceChip(
          label: const Text('Completed'),
          selected: _filter == 'completed',
          onSelected: (_) => setState(() => _filter = 'completed'),
        ),
      ],
    );

    final searchBox = TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _query = v),
      decoration: InputDecoration(
        hintText: 'Filter by #QF-..., customer, device, or area...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _query = '');
                },
              )
            : null,
      ),
    );

    return QFBentoTile(
      tone: QFBentoTone.elevated,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 760) {
            return Row(
              children: [
                filterChips,
                const SizedBox(width: 14),
                Expanded(child: searchBox),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              filterChips,
              const SizedBox(height: 10),
              searchBox,
            ],
          );
        },
      ),
    );
  }
}

class _DispatchJobCard extends StatefulWidget {
  final Map<String, dynamic> job;
  final bool isAdvancing;
  final Future<void> Function({
    String? sealCode,
    String? checklistSummary,
    double? paymentAmount,
    String? paymentMethod,
  }) onAdvance;
  final Future<void> Function() onClaim;

  const _DispatchJobCard({
    super.key,
    required this.job,
    required this.isAdvancing,
    required this.onAdvance,
    required this.onClaim,
  });

  @override
  State<_DispatchJobCard> createState() => _DispatchJobCardState();
}

class _DispatchJobCardState extends State<_DispatchJobCard> {
  final _sealCtrl = TextEditingController();
  final List<bool> _checks = [false, false, false];
  bool _showTimeline = false;

  @override
  void didUpdateWidget(covariant _DispatchJobCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.job['currentStageIndex'] != widget.job['currentStageIndex'] ||
        oldWidget.job['bookingNumber'] != widget.job['bookingNumber']) {
      _sealCtrl.clear();
      for (var i = 0; i < _checks.length; i++) {
        _checks[i] = false;
      }
    }
  }

  @override
  void dispose() {
    _sealCtrl.dispose();
    super.dispose();
  }

  Future<({double amount, String method})?> _confirmFinalPayment(num total) async {
    var method = 'UPI';
    var confirmed = false;
    final result = await showDialog<({double amount, String method})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final amount = total.toDouble();
          final canSubmit = confirmed;
          return AlertDialog(
            title: const Text('Confirm payment'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Collect payment from the customer, then confirm.'),
                const SizedBox(height: 12),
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
                onPressed: canSubmit
                    ? () => Navigator.pop(ctx, (amount: amount, method: method))
                    : null,
                child: const Text('Mark Paid & Complete'),
              ),
            ],
          );
        },
      ),
    );
    return result;
  }

  Future<void> _launchMaps(String address, dynamic lat, dynamic lng) async {
    final query = (lat != null && lng != null) ? '$lat,$lng' : Uri.encodeComponent(address);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _callCustomer(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: clean), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final isDark = context.qfIsDark;
    final bn = job['bookingNumber']?.toString() ?? 'QF-ORDER';
    final device = job['device']?.toString() ?? 'Smartphone';
    final rawName = job['customerName']?.toString();
    final customerPhone = job['customerPhone']?.toString() ?? '';
    final address = job['address']?.toString() ?? '';
    // Unassigned queue items are masked by the server until claimed.
    final isUnassigned = job['isUnassigned'] == true ||
        job['assigned'] == false ||
        (job.containsKey('technicianId') && job['technicianId'] == null) ||
        (customerPhone.isEmpty && address.isEmpty && job['problemNotes'] == null);
    final customerName = (rawName == null || rawName.isEmpty)
        ? (isUnassigned ? 'Customer details hidden until claimed' : 'Customer')
        : rawName;
    final slot = job['timeSlot']?.toString() ?? '';
    final stageIdx = (job['currentStageIndex'] as num?)?.toInt() ?? 1;
    final stageTitle = job['currentStageTitle']?.toString() ?? 'Confirmed';
    final nextStageTitle = job['nextStageTitle']?.toString();
    final amount = (job['totalAmount'] as num?)?.toInt() ?? 0;
    final services = (job['services'] as List?)?.join(' + ') ?? 'Repair';
    final notes = job['problemNotes']?.toString();
    final timeline = (job['timeline'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    // Evidence is submitted when entering the next stage.
    final needsSeal = stageIdx == 4;
    final needsChecklist = stageIdx == 3 || stageIdx == 10;

    return QFBentoTile(
      tone: QFBentoTone.elevated,
      borderRadius: 20,
      padding: const EdgeInsets.all(18),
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
                      'DISPATCH #$bn',
                      style: AppTypography.mono(
                        dark: isDark,
                        color: context.qfAccentText,
                        size: 11,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(device, style: AppTypography.title(dark: isDark)),
                  ],
                ),
              ),
              QFBadge(
                label: 'Stage $stageIdx/12',
                variant: stageIdx >= 12 ? QFBadgeVariant.success : QFBadgeVariant.accent,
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
                  height: current ? 5 : 4,
                  margin: EdgeInsets.only(right: idx < 11 ? 3 : 0),
                  decoration: BoxDecoration(
                    color: current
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        services,
                        style: AppTypography.bodyMedium(dark: isDark).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: context.qfAccentSurface,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: context.qfAccentBorder),
                      ),
                      child: Text(
                        '₹$amount',
                        style: AppTypography.mono(
                          dark: isDark,
                          color: context.qfAccentText,
                          size: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '$customerName • $slot',
                  style: AppTypography.caption(dark: isDark),
                ),
                const SizedBox(height: 2),
                Text(address.isEmpty ? 'Address hidden until claimed' : address, style: AppTypography.caption(dark: isDark)),
                if (notes != null && notes.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Customer Note: $notes',
                    style: AppTypography.caption(dark: isDark).copyWith(fontStyle: FontStyle.italic),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: customerPhone.isEmpty ? null : () => _callCustomer(customerPhone),
                  icon: const Icon(Icons.call_rounded, size: 16),
                  label: const Text('Call Customer'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (address.isEmpty && job['latitude'] == null) ? null : () => _launchMaps(address, job['latitude'], job['longitude']),
                  icon: const Icon(Icons.navigation_rounded, size: 16),
                  label: const Text('Navigate'),
                ),
              ),
            ],
          ),
          if (timeline.isNotEmpty) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => setState(() => _showTimeline = !_showTimeline),
              icon: Icon(_showTimeline ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
              label: Text(_showTimeline ? 'Hide 12-Stage Log' : 'View 12-Stage Log'),
            ),
            if (_showTimeline)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.qfSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: timeline.map((t) {
                    final done = t['isCompleted'] == true;
                    final cur = t['isCurrent'] == true;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            done
                                ? Icons.check_circle_rounded
                                : (cur ? Icons.radio_button_checked_rounded : Icons.circle_outlined),
                            size: 14,
                            color: done
                                ? AppColors.success
                                : (cur ? AppColors.accent : context.qfTextSecondary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${t['stageIndex']}. ${t['title']}',
                              style: AppTypography.caption(dark: isDark).copyWith(
                                fontWeight: cur ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
          if (!isUnassigned && (stageIdx==3 || stageIdx==10))
            Consumer(builder:(context,ref,_)=>ShareTrip(ref.read(techApiClientProvider),bn,key:ValueKey('$bn-$stageIdx'))),
          if (!isUnassigned && needsSeal) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _sealCtrl,
              maxLength: 40,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Tamper-Proof Pouch Seal Code',
                hintText: 'e.g. SEAL-BLR-8821',
              ),
            ),
          ],
          if (!isUnassigned && needsChecklist) ...[
            const SizedBox(height: 10),
            ...['Display / Touch Check', 'Battery & Charging Check', 'Biometrics / Audio Check']
                .asMap()
                .entries
                .map(
                  (e) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _checks[e.key],
                    onChanged: (v) => setState(() => _checks[e.key] = v ?? false),
                    title: Text(e.value, style: AppTypography.caption(dark: isDark)),
                  ),
                ),
          ],
          const SizedBox(height: 10),
          Text(
            'Current: $stageTitle',
            style: AppTypography.mono(
              dark: isDark,
              color: context.qfTextSecondary,
              size: 11,
            ),
          ),
          if (isUnassigned) ...[
            const SizedBox(height: 10),
            QFButton(
              label: 'Claim job',
              variant: QFButtonVariant.accent,
              isLoading: widget.isAdvancing,
              onPressed: widget.isAdvancing
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      widget.onClaim();
                    },
            ),
          ] else if (nextStageTitle != null) ...[
            const SizedBox(height: 10),
            QFButton(
              label: 'Advance → $nextStageTitle',
              variant: QFButtonVariant.accent,
              isLoading: widget.isAdvancing,
              onPressed: widget.isAdvancing ||
                      (needsSeal && _sealCtrl.text.trim().isEmpty) ||
                      (needsChecklist && !_checks.every((checked) => checked))
                  ? null
                  : () async {
                      HapticFeedback.mediumImpact();
                      final count = _checks.where((c) => c).length;
                      final isFinalStage = stageIdx >= 11;
                      double? paymentAmount;
                      String? paymentMethod;
                      if (isFinalStage) {
                        final payment = await _confirmFinalPayment((job['amountDue'] as num?) ?? amount);
                        if (payment == null) return;
                        paymentAmount = payment.amount;
                        paymentMethod = payment.method;
                      }
                      await widget.onAdvance(
                        sealCode: needsSeal ? _sealCtrl.text.trim() : null,
                        checklistSummary: needsChecklist ? '$count/3 QC verified' : null,
                        paymentAmount: paymentAmount,
                        paymentMethod: paymentMethod,
                      );
                    },
            ),
          ],
        ],
      ),
    );
  }
}
