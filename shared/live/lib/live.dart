import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'native.dart' if (dart.library.js_interop) 'browser.dart';

class RepairAlerts extends StatefulWidget {
  final dynamic client;
  const RepairAlerts(this.client, {super.key});
  @override
  State<RepairAlerts> createState() => _AlertsState();
}

class _AlertsState extends State<RepairAlerts> {
  bool busy = false, enabled = false;
  @override
  void initState() {
    super.initState();
    if (kIsWeb) _load();
  }

  Future<void> _load() async {
    try {
      final existing = await push('check', '');
      if (mounted && existing.isNotEmpty) {
        final result = await widget.client.post('/ops/push-status',
            data: {'endpoint': jsonDecode(existing)['endpoint']});
        if (mounted && result.data['data'] == true)
          setState(() => enabled = true);
      }
    } catch (_) {}
  }

  Future<void> _toggle() async {
    setState(() => busy = true);
    String message;
    try {
      if (enabled) {
        final endpoint = await push('disable', '');
        if (endpoint.isNotEmpty) {
          await widget.client
              .post('/ops/unsubscribe', data: {'endpoint': endpoint});
        }
        enabled = false;
        message = 'Notifications off on this device.';
      } else {
        final res = await widget.client.get('/ops/push-key');
        final sub = await push('enable', res.data['data'] as String);
        try {
          await widget.client.post('/ops/push', data: jsonDecode(sub));
        } catch (_) {
          await push('disable', '');
          rethrow;
        }
        enabled = true;
        message = 'Repair notifications enabled on this device.';
      }
    } catch (_) {
      message =
          'Could not change alerts. Check notification permissions and try again.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => !kIsWeb
      ? const SizedBox.shrink()
      : TextButton.icon(
          onPressed: busy ? null : _toggle,
          icon: Icon(enabled
              ? Icons.notifications_active_outlined
              : Icons.notifications_none),
          label: Text(busy
              ? 'Updating…'
              : enabled
                  ? 'Turn off repair alerts'
                  : 'Enable repair alerts'));
}

class ShareTrip extends StatefulWidget {
  final dynamic client;
  final String number;
  const ShareTrip(this.client, this.number, {super.key});
  @override
  State<ShareTrip> createState() => _TripState();
}

class _TripState extends State<ShareTrip> with WidgetsBindingObserver {
  Timer? timer;
  bool sharing = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && sharing) {
      _stop();
      if (mounted) setState(() {});
    }
  }

  void _stop() {
    generation++;
    timer?.cancel();
    if (sharing) _clear(widget.client, widget.number);
    sharing = false;
  }

  Future<void> _clear(dynamic client, String number) async {
    try {
      await client
          .post('/ops/location', data: {'number': number, 'stop': true});
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  Future<void> _update(int version) async {
    final client = widget.client;
    final number = widget.number;
    try {
      final point = jsonDecode(await position()) as Map;
      if (!mounted || version != generation) return;
      await client.post('/ops/location', data: {'number': number, ...point});
      if (!mounted || version != generation) {
        await _clear(client, number);
        return;
      }
      timer = Timer(const Duration(seconds: 30), () => _update(version));
    } catch (_) {
      if (!mounted || version != generation) return;
      setState(_stop);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Location sharing stopped. Check GPS permission and connection.')));
    }
  }

  @override
  Widget build(BuildContext context) => !kIsWeb
      ? const SizedBox.shrink()
      : Column(children: [
          const Text(
              'Share GPS with this customer every 30 seconds while this trip is open. Locations expire after 90 seconds.'),
          OutlinedButton.icon(
              icon: const Icon(Icons.location_on_outlined),
              label: Text(sharing ? 'Stop sharing' : 'Share trip location'),
              onPressed: () {
                if (sharing) {
                  setState(_stop);
                  return;
                }
                setState(() => sharing = true);
                _update(++generation);
              }),
        ]);
}
