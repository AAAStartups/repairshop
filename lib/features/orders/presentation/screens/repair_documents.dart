import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/network/api_client.dart';
import '../../../tracking/data/tracking_repository.dart';

String _date(dynamic iso) => DateTime.parse(iso.toString())
    .toUtc()
    .add(const Duration(hours: 5, minutes: 30))
    .toString()
    .substring(0, 10);
String _amount(num n) => 'INR ${n.toStringAsFixed(2)}';

Future<Uint8List> buildDocument(Map data, {required bool invoice}) async {
  final doc = pw.Document();
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Bold.ttf'));
  final items = data['items'] as List;
  doc.addPage(pw.MultiPage(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
      build: (_) => [
            pw.Text('FIXILEX', style: pw.TextStyle(font: bold, fontSize: 24)),
            pw.SizedBox(height: 22),
            pw.Text(
                invoice
                    ? 'Paid service invoice'
                    : 'Repair warranty certificate',
                style: pw.TextStyle(font: bold, fontSize: 18)),
            pw.SizedBox(height: 10),
            pw.Text(invoice ? data['invoiceNumber'] : data['serial']),
            pw.Text(
                "Repair ${data['bookingNumber']}  /  ${_date(data['issuedAt'])} IST"),
            pw.Text(data['deviceLabel'] ?? ''),
            pw.SizedBox(height: 26),
            pw.TableHelper.fromTextArray(
              headers: invoice
                  ? ['Repair', 'Amount']
                  : ['Repair', 'Coverage', 'Valid until (IST)'],
              data: [
                for (final item in items)
                  invoice
                      ? [item['title'], _amount(item['price'])]
                      : [
                          item['title'],
                          "${item['durationDays']} days",
                          item['durationDays'] == 0
                              ? 'None'
                              : _date(item['expiresAt'])
                        ]
              ],
            ),
            pw.SizedBox(height: 20),
            if (invoice) ...[
              pw.Text("Paid in full   ${_amount(data['total'])}",
                  style: pw.TextStyle(font: bold, fontSize: 16)),
              if (data['method'] != null)
                pw.Text("Final payment method: ${data['method']}"),
              pw.SizedBox(height: 12),
              pw.Text('Payment record only. Not a GST tax invoice.'),
            ] else
              pw.Text(
                  'Coverage applies separately to each listed repair. Keep this certificate and your booking number for service.'),
          ]));
  return doc.save();
}

class RepairDocuments extends ConsumerStatefulWidget {
  final Map data;
  final String orderId;
  const RepairDocuments(this.data, this.orderId, {super.key});
  @override
  ConsumerState<RepairDocuments> createState() => _DocumentsState();
}

class _DocumentsState extends ConsumerState<RepairDocuments> {
  bool busy = false;
  int stars = 0;
  String feedback = '';
  Future<void> _save(bool invoice) async {
    setState(() => busy = true);
    try {
      final bytes = await buildDocument(widget.data, invoice: invoice);
      await Printing.sharePdf(
          bytes: bytes,
          filename:
              "${widget.data['bookingNumber']}-${invoice ? 'invoice' : 'warranty'}.pdf");
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Document could not be saved. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _rate() async {
    setState(() => busy = true);
    try {
      await ref.read(apiClientProvider).post('/ops/reviews', data: {
        'number': widget.data['bookingNumber'],
        'stars': stars,
        'feedback': feedback.trim()
      });
      if (mounted) ref.invalidate(warrantyProvider(widget.orderId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Unable to submit. Refresh the order before retrying.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.data['review'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 12, runSpacing: 6, children: [
        for (final invoice in [true, false])
          OutlinedButton.icon(
              icon: const Icon(Icons.download_outlined),
              label: Text(invoice ? 'Invoice PDF' : 'Warranty PDF'),
              onPressed: busy ? null : () => _save(invoice)),
      ]),
      const Divider(height: 32),
      if (review != null) ...[
        Text("Your rating · ${review['stars']}/5",
            style: Theme.of(context).textTheme.titleMedium),
        Text(review['feedback'] ?? ''),
      ] else ...[
        Text('Rate this repair',
            style: Theme.of(context).textTheme.titleMedium),
        Wrap(children: [
          for (int i = 1; i <= 5; i++)
            IconButton(
                tooltip: '$i out of 5',
                onPressed: busy ? null : () => setState(() => stars = i),
                icon: Icon(i <= stars ? Icons.star : Icons.star_border))
        ]),
        TextField(
            maxLength: 800,
            maxLines: 2,
            decoration: const InputDecoration(
                labelText: 'Feedback for Fixilex (optional)'),
            onChanged: (text) => feedback = text),
        FilledButton(
            onPressed: busy || stars == 0 ? null : _rate,
            child: const Text('Submit review')),
      ],
    ]);
  }
}
