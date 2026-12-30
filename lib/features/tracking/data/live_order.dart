import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Broadcasts carry no order data. Re-read the authenticated API on each change.
class LiveOrder {
  WebSocketChannel? _channel;
  Timer? _beat;
  Timer? _retry;
  String? _topic;
  bool connected = false;
  DateTime _last = DateTime.now();
  final void Function() refresh;
  LiveOrder(this.refresh);

  void watch(Map? config) {
    if (config == null) {
      dispose();
      return;
    }
    if (config['topic'] == _topic) return;
    dispose();
    _topic = config['topic'];
    _connect(config);
  }

  Future<void> _connect(Map config) async {
    if (_topic != config['topic']) return;
    final topic = 'realtime:$_topic';
    final uri = Uri.parse(config['url']).replace(
        scheme: 'wss',
        path: '/realtime/v1/websocket',
        queryParameters: {'apikey': config['key'], 'vsn': '1.0.0'});
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    void reset() {
      if (channel != _channel) return;
      connected = false;
      _channel = null;
      _beat?.cancel();
      channel.sink.close();
      _retry = Timer(const Duration(seconds: 30), () => _connect(config));
    }

    try {
      await channel.ready.timeout(const Duration(seconds: 12));
      if (channel != _channel) return;
      int id = 0;
      void send(String name, String event, Map payload) {
        channel.sink.add(jsonEncode({
          'topic': name,
          'event': event,
          'payload': payload,
          'ref': (++id).toString()
        }));
      }

      channel.stream.listen((raw) {
        if (channel != _channel) return;
        final data = jsonDecode(raw);
        _last = DateTime.now();
        if (data['event'] == 'phx_reply' && data['ref'] == '1') {
          if (data['payload']['status'] != 'ok') {
            reset();
            return;
          }
          connected = true;
          refresh();
        }
        if (data['event'] == 'broadcast' &&
            data['topic'] == topic &&
            data['payload']['event'] == 'refresh') {
          refresh();
        }
        if (data['event'] == 'phx_error' || data['event'] == 'phx_close') {
          reset();
        }
      }, onError: (_) => reset(), onDone: reset);
      send(topic, 'phx_join', {
        'config': {
          'broadcast': {'self': false, 'ack': false},
          'presence': {'key': ''},
          'postgres_changes': [],
          'private': false
        }
      });
      _last = DateTime.now();
      _beat = Timer.periodic(const Duration(seconds: 24), (_) {
        if (!connected || DateTime.now().difference(_last).inSeconds > 55) {
          reset();
          return;
        }
        send('phoenix', 'heartbeat', {});
      });
    } catch (_) {
      reset();
    }
  }

  void dispose() {
    connected = false;
    _topic = null;
    _retry?.cancel();
    _beat?.cancel();
    final channel = _channel;
    _channel = null;
    channel?.sink.close();
  }
}
