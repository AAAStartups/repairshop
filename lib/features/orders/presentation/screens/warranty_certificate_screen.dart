import 'repair_documents.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/qf_app_bar.dart';
import '../../../../core/widgets/qf_button.dart';
import '../../../../core/widgets/qf_responsive.dart';
import '../../../tracking/data/tracking_repository.dart';

/// Server-verified warranty only. Nothing is fabricated from route params:
/// the certificate is fetched from GET /orders/:id/warranty and is only
/// available after repair completion and payment.
class WarrantyCertificateScreen extends ConsumerWidget {
  final String orderId;

  const WarrantyCertificateScreen({super.key, required this.orderId});

  String _fmtDate(dynamic v) {
    if (v == null) return '';
    final d = DateTime.tryParse(v.toString());
    if (d == null) return v.toString();
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warrantyAsync = ref.watch(warrantyProvider(orderId));
    return Scaffold(
      backgroundColor: context.qfBg,
      appBar: QFAppBar(title: 'Warranty Certificate', subtitle: 'Order #$orderId'),
      body: SafeArea(
        top: false,
        child: QFResponsiveContainer(
          maxWidth: 720,
          child: warrantyAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => _unavailable(context, ref),
            data: (w) => w == null ? _unavailable(context, ref) : _certificate(context, w),
          ),
        ),
      ),
    );
  }

  Widget _unavailable(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.qfCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.qfBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_user_outlined, color: context.qfAccentText, size: 32),
              const SizedBox(height: 12),
              Text('Warranty certificate not available yet',
                  style: AppTypography.title(dark: context.qfIsDark)),
              const SizedBox(height: 8),
              Text(
                'Warranty certificate available after repair completion and payment — server verified. '
                'Pay after repair (cash/UPI to the technician); once payment is recorded, your '
                'certificate will appear here.',
                style: AppTypography.bodyMedium(dark: context.qfIsDark)
                    .copyWith(color: context.qfTextSecondary),
              ),
              const SizedBox(height: 16),
              QFButton(
                label: 'Check Again',
                variant: QFButtonVariant.accent,
                onPressed: () => ref.invalidate(warrantyProvider(orderId)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _certificate(BuildContext context, Map<String, dynamic> w) {
    final serial = w['serial']?.toString() ?? '';
    final booking = w['bookingNumber']?.toString() ?? orderId;
    final device = (w['deviceLabel'] ?? w['deviceName'] ?? w['device'])?.toString();
    final issued = _fmtDate(w['issuedAt']);
    final items = (w['items'] as List? ?? const []).whereType<Map>();
    final expires = _fmtDate(w['expiresAt']);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.qfCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.qfBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Fixilex Warranty Certificate',
                  style: AppTypography.title(dark: context.qfIsDark)),
              const SizedBox(height: 4),
              Text('Server verified',
                  style: AppTypography.caption(dark: context.qfIsDark)
                      .copyWith(color: context.qfSuccessText)),
              const SizedBox(height: 16),
              if (serial.isNotEmpty) _row(context, 'SERIAL', serial),
              _row(context, 'BOOKING NUMBER', booking),
              if (device != null && device.isNotEmpty) _row(context, 'DEVICE', device),
              if (issued.isNotEmpty) _row(context, 'ISSUED', issued),
              for (final item in items)
                _row(context, item['title'].toString(),
                    item['durationDays'] == 0 ? 'No warranty' :
                    "${item['durationDays']} days · Valid until ${_fmtDate(item['expiresAt'])}"),
              if (items.isEmpty && expires.isNotEmpty) _row(context, 'VALID UNTIL', expires),
            ],
          ),
        ),
        if (serial.isNotEmpty) ...[
          const SizedBox(height: 16),
          QFButton(
            label: 'Copy Serial',
            variant: QFButtonVariant.outlined,
            prefixIcon: Icons.copy_rounded,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: serial));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Warranty serial copied.'),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
          ),
        ],
        if(w['invoiceNumber']!=null && items.isNotEmpty)...[
          const SizedBox(height:18),
          RepairDocuments(w,orderId),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTypography.mono(
                  dark: context.qfIsDark, color: context.qfTextSecondary, size: 10)),
          const SizedBox(height: 3),
          Text(value,
              style: TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: context.qfTextPrimary)),
        ],
      ),
    );
  }
}
