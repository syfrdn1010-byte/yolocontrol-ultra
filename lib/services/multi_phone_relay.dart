import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'yunxi_ws_client.dart';

typedef RelayCommandHandler = Future<void> Function(
  String command,
  Map<String, dynamic> args,
);

/// Embedded WebSocket Relay Server running on HP 1 (Host Mode) so 2+ Android
/// phones/tablets can control 1 YoloBox Ultra simultaneously without kicking
/// YoloBox Ultra's single-session Web Control (port 8887) cookie.
class MultiPhoneRelayServer {
  static const int defaultPort = 8990;

  HttpServer? _server;
  final Set<WebSocket> _clients = {};
  int _port = defaultPort;

  RelayCommandHandler? onCommand;
  void Function(int clientCount)? onClientCountChanged;
  Map<String, dynamic> Function()? buildStateSnapshot;
  String Function()? getYoloboxIp;
  Future<List<int>?> Function(int slot, String? customUrl)? fetchPreviewBytes;
  LogCallback? onLog;

  bool get isRunning => _server != null;
  int get port => _port;
  int get clientCount => _clients.length;

  Future<bool> start({int port = defaultPort}) async {
    if (_server != null) return true;
    _port = port;
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      onLog?.call('RELAY', 'Multi-HP Host Server aktif di port $port');

      _server!.listen((HttpRequest request) async {
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          try {
            final socket = await WebSocketTransformer.upgrade(request);
            _handleClient(socket);
          } catch (e) {
            onLog?.call('RELAY', 'Client upgrade error: $e', isError: true);
          }
        } else if (request.uri.path == '/preview') {
          try {
            final slot = int.tryParse(request.uri.queryParameters['slot'] ?? '0') ?? 0;
            final customUrl = request.uri.queryParameters['url'];
            final bytes = await fetchPreviewBytes?.call(slot, customUrl);
            if (bytes != null && bytes.isNotEmpty) {
              request.response
                ..statusCode = HttpStatus.ok
                ..headers.contentType = ContentType('image', 'jpeg')
                ..headers.set('Cache-Control', 'no-store')
                ..add(bytes);
              await request.response.close();
            } else {
              request.response
                ..statusCode = HttpStatus.noContent
                ..close();
            }
          } catch (_) {
            request.response
              ..statusCode = HttpStatus.badGateway
              ..close();
          }
        } else {
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'service': 'YoloControl Ultra Multi-HP Relay',
              'clients': _clients.length,
              'yoloboxIp': getYoloboxIp?.call() ?? '',
            }))
            ..close();
        }
      });
      return true;
    } catch (e) {
      onLog?.call('RELAY', 'Gagal start Host Server: $e', isError: true);
      _server = null;
      return false;
    }
  }

  void _handleClient(WebSocket socket) {
    _clients.add(socket);
    onLog?.call('RELAY', 'HP Client terhubung (total: ${_clients.length})');
    onClientCountChanged?.call(_clients.length);

    // Send immediate full state snapshot to newly joined phone
    final snapshot = buildStateSnapshot?.call();
    if (snapshot != null) {
      try {
        socket.add(jsonEncode({'type': 'state', 'data': snapshot}));
      } catch (_) {}
    }

    socket.listen(
      (raw) async {
        try {
          final decoded = jsonDecode(raw.toString());
          if (decoded is Map<String, dynamic> && decoded['type'] == 'cmd') {
            final cmd = decoded['command']?.toString() ?? '';
            final args = decoded['args'] is Map<String, dynamic>
                ? decoded['args'] as Map<String, dynamic>
                : <String, dynamic>{};
            if (cmd.isNotEmpty && onCommand != null) {
              await onCommand!(cmd, args);
            }
          }
        } catch (e) {
          onLog?.call('RELAY', 'Invalid client cmd: $e', isError: true);
        }
      },
      onDone: () {
        _clients.remove(socket);
        onLog?.call('RELAY', 'HP Client terputus (sisa: ${_clients.length})');
        onClientCountChanged?.call(_clients.length);
      },
      onError: (_) {
        _clients.remove(socket);
        onClientCountChanged?.call(_clients.length);
      },
    );
  }

  void broadcastState(Map<String, dynamic> snapshot) {
    if (_clients.isEmpty) return;
    final payload = jsonEncode({'type': 'state', 'data': snapshot});
    final dead = <WebSocket>[];
    for (final client in _clients) {
      try {
        if (client.readyState == WebSocket.open) {
          client.add(payload);
        } else {
          dead.add(client);
        }
      } catch (_) {
        dead.add(client);
      }
    }
    if (dead.isNotEmpty) {
      _clients.removeAll(dead);
      onClientCountChanged?.call(_clients.length);
    }
  }

  Future<void> stop() async {
    for (final c in _clients.toList()) {
      try {
        await c.close();
      } catch (_) {}
    }
    _clients.clear();
    onClientCountChanged?.call(0);
    await _server?.close(force: true);
    _server = null;
    onLog?.call('RELAY', 'Multi-HP Host Server dihentikan');
  }
}

/// WebSocket client for HP 2 / HP 3 / Tablet (Client Mode) connecting to HP 1's
/// MultiPhoneRelayServer so multiple phones control 1 YoloBox Ultra seamlessly.
class MultiPhoneRelayClient {
  WebSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  String? _hostIp;
  int _port = MultiPhoneRelayServer.defaultPort;

  void Function(Map<String, dynamic> state)? onStateReceived;
  void Function(bool connected)? onConnectionChanged;
  LogCallback? onLog;

  bool get isConnected =>
      _socket != null && _socket!.readyState == WebSocket.open;
  String? get hostIp => _hostIp;
  int get port => _port;

  Future<bool> connect(String hostIp, {int port = MultiPhoneRelayServer.defaultPort}) async {
    await disconnect();
    _hostIp = hostIp.trim();
    _port = port;
    if (_hostIp == null || _hostIp!.isEmpty) return false;

    try {
      final url = 'ws://$_hostIp:$_port';
      onLog?.call('RELAY', 'Menghubungkan ke HP Host $url...');
      final socket = await WebSocket.connect(url).timeout(const Duration(seconds: 5));
      _socket = socket;
      onConnectionChanged?.call(true);
      onLog?.call('RELAY', 'Terhubung ke HP Host $_hostIp:$_port');

      _sub = socket.listen(
        (raw) {
          try {
            final decoded = jsonDecode(raw.toString());
            if (decoded is Map<String, dynamic> &&
                decoded['type'] == 'state' &&
                decoded['data'] is Map<String, dynamic>) {
              onStateReceived?.call(decoded['data'] as Map<String, dynamic>);
            }
          } catch (_) {}
        },
        onDone: () {
          _socket = null;
          onConnectionChanged?.call(false);
          onLog?.call('RELAY', 'Terputus dari HP Host');
        },
        onError: (Object err) {
          onLog?.call('RELAY', 'Relay client error: $err', isError: true);
        },
      );
      return true;
    } catch (e) {
      onLog?.call('RELAY', 'Gagal connect ke HP Host: $e', isError: true);
      onConnectionChanged?.call(false);
      return false;
    }
  }

  void sendCommand(String command, [Map<String, dynamic>? args]) {
    if (!isConnected) return;
    try {
      _socket!.add(jsonEncode({
        'type': 'cmd',
        'command': command,
        'args': args ?? <String, dynamic>{},
      }));
    } catch (e) {
      onLog?.call('RELAY', 'Send cmd error: $e', isError: true);
    }
  }

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
    onConnectionChanged?.call(false);
  }
}
