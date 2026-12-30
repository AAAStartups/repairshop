import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';

String _money(num amount) => '₹${amount.toStringAsFixed(2)}';
String _day(dynamic raw) => DateTime.parse(raw.toString())
    .toUtc()
    .add(const Duration(hours: 5, minutes: 30))
    .toString()
    .split(' ')
    .first;
String _id() {
  final random = Random.secure();
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replaceAllMapped(
      RegExp('[xy]'),
      (m) => (m[0] == 'x' ? random.nextInt(16) : 8 + random.nextInt(4))
          .toRadixString(16));
}

class OperationsScreen extends StatefulWidget {
  final AdminApiClient client;
  const OperationsScreen(this.client, {super.key});
  @override
  State<OperationsScreen> createState() => _OperationsState();
}

class _OperationsState extends State<OperationsScreen> {
  late Future<Map> report = _fetch();
  Future<Map> _fetch() async =>
      (await widget.client.get('/ops/overview')).data['data'] as Map;
  void refresh() => setState(() => report = _fetch());
  Future<void> _edit(String path, {String? sku}) async {
    final credit = path == 'earnings', part = path == 'parts';
    final labels = credit
        ? ['Paid booking number', 'Technician earnings (₹)']
        : part
            ? ['SKU', 'Part name', 'Low stock threshold']
            : ['Quantity (+ receive, − issue)', 'Reason or booking number'];
    final key = GlobalKey<FormState>();
    final values = List.filled(labels.length, '');
    final requestId = _id();
    var busy = false;
    String? error;
    final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  scrollable: true,
                  title: Text(credit
                      ? 'Record earnings'
                      : part
                          ? 'Create part'
                          : 'Adjust $sku'),
                  content: Form(
                      key: key,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        if (credit)
                          const Text(
                              'One credit per paid repair, assigned to its technician. This records earnings only. No money is transferred.'),
                        for (int i = 0; i < labels.length; i++)
                          TextFormField(
                              enabled: !busy,
                              decoration: InputDecoration(labelText: labels[i]),
                              onChanged: (v) => values[i] = v.trim(),
                              validator: (_) {
                                final v = values[i];
                                if (v.isEmpty) return 'Required';
                                if (credit &&
                                    i == 1 &&
                                    (!RegExp(r'^\d{1,7}(\.\d{1,2})?$')
                                            .hasMatch(v) ||
                                        double.parse(v) <= 0)) {
                                  return 'Enter a positive amount';
                                }
                                if (part &&
                                    i == 2 &&
                                    (int.tryParse(v) ?? -1) < 0) {
                                  return 'Enter zero or more';
                                }
                                if (sku != null &&
                                    i == 0 &&
                                    (int.tryParse(v) ?? 0) == 0) {
                                  return 'Enter a non-zero whole number';
                                }
                                return null;
                              }),
                        if (error != null)
                          Text(error!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error)),
                      ])),
                  actions: [
                    TextButton(
                        onPressed: busy ? null : () => Navigator.pop(dialog),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                if (!key.currentState!.validate()) return;
                                final body = credit
                                    ? {
                                        'number': values[0],
                                        'paise': (double.parse(values[1]) * 100)
                                            .round()
                                      }
                                    : part
                                        ? {
                                            'sku': values[0],
                                            'name': values[1],
                                            'minimum': int.parse(values[2])
                                          }
                                        : {
                                            'id': requestId,
                                            'sku': sku,
                                            'delta': int.parse(values[0]),
                                            'reason': values[1]
                                          };
                                update(() => busy = true);
                                try {
                                  await widget.client
                                      .post('/ops/$path', data: body);
                                  if (dialog.mounted) {
                                    Navigator.pop(dialog, true);
                                  }
                                } catch (e) {
                                  final data = e is DioException
                                      ? e.response?.data
                                      : null;
                                  if (context.mounted) {
                                    update(() {
                                      busy = false;
                                      error = data is Map
                                          ? data['message']?.toString()
                                          : 'Could not save. Refresh before retrying.';
                                    });
                                  }
                                }
                              },
                        child: Text(busy ? 'Saving…' : 'Save')),
                  ],
                )));
    if (ok == true && mounted) refresh();
  }

  Widget _section(String title, List items, Widget Function(dynamic) tile,
          {Widget? action}) =>
      ListView(padding: const EdgeInsets.all(18), children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        if (action != null)
          Align(alignment: Alignment.centerLeft, child: action),
        if (items.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('No records yet.')),
        ...items.map(tile),
      ]);
  @override
  Widget build(BuildContext context) => DefaultTabController(
      length: 5,
      child: Scaffold(
          appBar: AppBar(
              title: const Text('Operations'),
              actions: [
                IconButton(
                    onPressed: refresh,
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh))
              ],
              bottom: const TabBar(isScrollable: true, tabs: [
                Tab(text: 'Revenue'),
                Tab(text: 'Parts'),
                Tab(text: 'Stock history'),
                Tab(text: 'Earnings'),
                Tab(text: 'Reviews')
              ])),
          body: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: FutureBuilder<Map>(
                      future: report,
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return Center(
                              child: OutlinedButton(
                                  onPressed: refresh,
                                  child: const Text('Could not load. Retry')));
                        }
                        if (!snap.hasData) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        final data = snap.data!;
                        return TabBarView(children: [
                          _section(
                              'Paid repairs by completion month · IST',
                              data['receipts'],
                              (r) => ListTile(
                                  title: Text(r['month']),
                                  subtitle: Text("${r['jobs']} completed"),
                                  trailing: Text(_money(r['revenue'])))),
                          _section(
                              'Parts on hand',
                              data['parts'],
                              (r) => ListTile(
                                  title: Text("${r['sku']} · ${r['name']}"),
                                  subtitle: Text(
                                      "${r['quantity']} available · minimum ${r['minimum']}${r['quantity'] <= r['minimum'] ? ' · Low stock' : ''}"),
                                  trailing: OutlinedButton(
                                      onPressed: () =>
                                          _edit('movements', sku: r['sku']),
                                      child: const Text('Adjust'))),
                              action: TextButton(
                                  onPressed: () => _edit('parts'),
                                  child: const Text('Add part'))),
                          _section(
                              'Latest 50 stock movements',
                              data['movements'],
                              (r) => ListTile(
                                  title: Text("${r['sku']} · ${r['delta']}"),
                                  subtitle: Text(
                                      "${_day(r['created'])} · ${r['reason']}"))),
                          _section(
                              'Latest 100 technician credits',
                              data['earnings'],
                              (r) => ListTile(
                                  title: Text(r['fullName']),
                                  subtitle: SelectableText(
                                      "${_day(r['created'])} · ${r['bookingNumber']}"),
                                  trailing: Text(_money(r['paise'] / 100))),
                              action: TextButton(
                                  onPressed: () => _edit('earnings'),
                                  child: const Text('Record earnings'))),
                          _section(
                              'Latest 100 verified repair reviews',
                              data['reviews'],
                              (r) => ListTile(
                                  title: Text(
                                      "${r['stars']}/5 · ${r['bookingNumber']}"),
                                  subtitle: Text(
                                      "${_day(r['created'])} · ${r['feedback']}"))),
                        ]);
                      })))));
}
