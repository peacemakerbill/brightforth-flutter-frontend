import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../../core/network/api.dart';

/// One event from the messenger's live socket: which queue it came on, and its JSON body.
class LiveEvent {
  const LiveEvent(this.queue, this.body);
  final String queue;
  final dynamic body;
}

/// A small STOMP client for /ws-messenger. It reconnects by itself, with a fresh token each time.
class Live {
  Live(
      {required this.queues, required this.onEvent, required this.onConnected});
  final List<String> queues;
  final void Function(LiveEvent) onEvent;
  final void Function() onConnected;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retry;
  bool _closed = false;
  bool _ready = false;
  String _buffer = '';

  static String get _url =>
      '${messengerUrl.replaceFirst(RegExp('^http'), 'ws')}/ws-messenger';

  Future<void> start() async {
    if (_closed) return;
    String? token;
    try {
      token = await Api.freshToken();
    } catch (_) {
      _later();
      return;
    }
    if (_closed || token == null) return;
    final ch =
        WebSocketChannel.connect(Uri.parse(_url), protocols: ['v12.stomp']);
    _channel = ch;
    _buffer = '';
    _sub = ch.stream.listen(_data, onError: (_) => _later(), onDone: _later);
    try {
      await ch.ready;
    } catch (_) {
      _later();
      return;
    }
    _frame('CONNECT', {
      'accept-version': '1.2',
      'host': 'brightforth',
      'heart-beat': '0,0',
      'Authorization': 'Bearer $token',
    });
  }

  void _frame(String command, Map<String, String> headers, [String body = '']) {
    final head = headers.entries.map((e) => '${e.key}:${e.value}\n').join();
    _channel?.sink.add('$command\n$head\n$body\u0000');
  }

  void _data(dynamic raw) {
    _buffer += raw is String ? raw : utf8.decode(raw as List<int>);
    var end = _buffer.indexOf('\u0000');
    while (end >= 0) {
      final frame =
          _buffer.substring(0, end).replaceFirst(RegExp(r'^[\r\n]+'), '');
      _buffer = _buffer.substring(end + 1);
      _handle(frame);
      end = _buffer.indexOf('\u0000');
    }
  }

  void _handle(String frame) {
    final split = frame.indexOf('\n\n');
    final head = split < 0 ? frame : frame.substring(0, split);
    final body = split < 0 ? '' : frame.substring(split + 2);
    final lines = head.split('\n');
    switch (lines.first.trim()) {
      case 'CONNECTED':
        _ready = true;
        for (var i = 0; i < queues.length; i++) {
          _frame('SUBSCRIBE',
              {'id': 's$i', 'destination': '/user/queue/${queues[i]}'});
        }
        onConnected();
      case 'MESSAGE':
        var queue = '';
        for (final line in lines.skip(1)) {
          if (line.startsWith('subscription:s')) {
            final i = int.tryParse(line.substring(14).trim()) ?? -1;
            if (i >= 0 && i < queues.length) queue = queues[i];
          }
        }
        dynamic json;
        try {
          json = jsonDecode(body);
        } catch (_) {
          json = body;
        }
        if (!_closed) onEvent(LiveEvent(queue, json));
      case 'ERROR':
        _later();
    }
  }

  void typing(String chatId) {
    if (!_ready) return;
    _frame(
        'SEND',
        {'destination': '/app/chat.typing', 'content-type': 'application/json'},
        jsonEncode({'chatId': chatId}));
  }

  void _later() {
    _ready = false;
    if (_closed || (_retry?.isActive ?? false)) return;
    _sub?.cancel();
    _channel?.sink.close();
    _retry = Timer(const Duration(seconds: 3), start);
  }

  void close() {
    _closed = true;
    _retry?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
  }
}
