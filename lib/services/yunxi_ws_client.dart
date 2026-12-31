import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/yolobox_models.dart';
import '../protocol/yolobox_constants.dart';

typedef StateUpdateCallback = void Function(
  String property,
  dynamic value,
  String? group,
  String? description,
);

typedef ConnectionStatusCallback = void Function(ConnectionStatus status);
typedef LogCallback = void Function(String source, String message, {bool isError});

class ActionResult {
  final bool success;
  final Map<String, dynamic>? data;
  final String? error;

  const ActionResult({
    required this.success,
    this.data,
    this.error,
  });
}

class _PendingRequest {
  final Completer<ActionResult> completer;
  final Timer timeout;

  _PendingRequest(this.completer, this.timeout);
}

/// Real-time WebSocket client for YoloBox Ultra official Control API (port 8889).
class YunxiWsClient {
  String? _host;
  int _port = YoloBoxPorts.controlWs;

  WebSocket? _subscriberSocket;
  WebSocket? _actionSocket;
  WebSocket? _heartbeatSocket;

  StreamSubscription<dynamic>? _subscriberSub;
  StreamSubscription<dynamic>? _actionSub;
  StreamSubscription<dynamic>? _heartbeatSub;

  Timer? _probeTimer;
  Completer<void>? _actionConnectCompleter;

  bool _isConnected = false;
  bool _manualDisconnect = false;
  ConnectionStatus _status = ConnectionStatus.disconnected;

  int _orderIdCounter = 0;
  final Map<int, _PendingRequest> _pendingRequests = {};

  StateUpdateCallback? onStateUpdate;
  ConnectionStatusCallback? onConnectionChange;
  LogCallback? onLog;

  bool get isConnected => _isConnected;
  ConnectionStatus get status => _status;
  String? get host => _host;
  int get port => _port;

  static const Duration _connectionTimeout = Duration(seconds: 5);
  static const Duration _reconnectInterval = Duration(seconds: 15);
  static const Duration _actionTimeout = Duration(seconds: 3);

  Future<void> connect(String host, {int port = YoloBoxPorts.controlWs}) async {
    if (_isConnected && _host == host && _port == port) {
      return;
    }

    await disconnect(manual: false);
    _manualDisconnect = false;
    _host = host;
    _port = port;

    _setStatus(ConnectionStatus.connecting);
    _log('Connecting to ws://$host:$port/${ControlEndpoints.subscriber}');

    try {
      final url = 'ws://$host:$port/${ControlEndpoints.subscriber}';
      final socket = await WebSocket.connect(url).timeout(_connectionTimeout);
      if (_manualDisconnect) {
        await socket.close();
        return;
      }

      _subscriberSocket = socket;
      _isConnected = true;
      _stopProbing();
      _setStatus(ConnectionStatus.connected);
      _log('Connected to Control API ($host:$port)');

      _subscriberSub = socket.listen(
        _onSubscriberMessage,
        onError: (Object error) {
          _log('Subscriber error: $error', isError: true);
        },
        onDone: () {
          _log('Subscriber closed (code=${socket.closeCode})');
          _handleConnectionLost();
        },
        cancelOnError: false,
      );

      unawaited(_startHeartbeat());
      unawaited(_ensureActionSocket().catchError((_) {}));
    } catch (e) {
      _log('Connection failed: $e', isError: true);
      _isConnected = false;
      if (!_manualDisconnect) {
        _startProbing();
      } else {
        _setStatus(ConnectionStatus.error);
      }
    }
  }

  Future<void> disconnect({bool manual = true}) async {
    _manualDisconnect = manual;
    _stopProbing();
    await _stopHeartbeat();
    await _closeActionSocket();

    await _subscriberSub?.cancel();
    _subscriberSub = null;
    try {
      await _subscriberSocket?.close();
    } catch (_) {}
    _subscriberSocket = null;

    _isConnected = false;
    _clearPendingRequests('Disconnected');
    if (manual) {
      _setStatus(ConnectionStatus.disconnected);
    }
  }

  Future<ActionResult> sendAction({
    required String property,
    required dynamic value,
    String group = '',
    String description = '',
  }) async {
    if (_host == null || _host!.isEmpty) {
      return const ActionResult(success: false, error: 'No host configured');
    }

    final payload = <String, dynamic>{
      'description': description.isNotEmpty ? description : property,
      'group': group,
      'property': property,
      'value': value,
    };

    try {
      await _ensureActionSocket();
    } catch (e) {
      _log('Action socket connect error: $e', isError: true);
      return ActionResult(success: false, error: 'Connection failed: $e');
    }

    final orderId = ++_orderIdCounter;
    final completer = Completer<ActionResult>();
    final timeout = Timer(_actionTimeout, () {
      _pendingRequests.remove(orderId);
      if (!completer.isCompleted) {
        _log('Action timeout: $property=$value', isError: true);
        completer.complete(
          const ActionResult(success: false, error: 'Response timeout'),
        );
      }
    });

    _pendingRequests[orderId] = _PendingRequest(completer, timeout);

    try {
      final encoded = jsonEncode(payload);
      _log('TX -> $property = $value ($group)');
      _actionSocket!.add(encoded);
    } catch (e) {
      timeout.cancel();
      _pendingRequests.remove(orderId);
      _log('Send error: $e', isError: true);
      return ActionResult(success: false, error: 'Send failed: $e');
    }

    return completer.future;
  }

  Future<Set<String>?> fetchSpecification() async {
    if (_host == null || _host!.isEmpty) return null;

    WebSocket? ws;
    try {
      final url = 'ws://$_host:$_port/${ControlEndpoints.specification}';
      ws = await WebSocket.connect(url).timeout(_connectionTimeout);
      final completer = Completer<Set<String>?>();

      final timer = Timer(_connectionTimeout, () {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      });

      ws.listen(
        (raw) {
          timer.cancel();
          if (completer.isCompleted) return;
          try {
            final decoded = jsonDecode(raw.toString());
            if (decoded is Map<String, dynamic> && decoded['actions'] is List) {
              final props = <String>{};
              for (final item in decoded['actions'] as List) {
                if (item is Map && item['property'] != null) {
                  props.add(item['property'].toString());
                }
              }
              _log('Specification loaded: ${props.length} properties');
              completer.complete(props);
              return;
            }
          } catch (e) {
            _log('Specification parse error: $e', isError: true);
          }
          completer.complete(null);
        },
        onError: (_) {
          timer.cancel();
          if (!completer.isCompleted) completer.complete(null);
        },
        onDone: () {
          timer.cancel();
          if (!completer.isCompleted) completer.complete(null);
        },
      );

      final result = await completer.future;
      await ws.close();
      return result;
    } catch (e) {
      _log('Specification query skipped: $e');
      try {
        await ws?.close();
      } catch (_) {}
      return null;
    }
  }

  Future<void> _ensureActionSocket() async {
    if (_actionSocket != null && _actionSocket!.readyState == WebSocket.open) {
      return;
    }
    if (_actionConnectCompleter != null) {
      return _actionConnectCompleter!.future;
    }

    final completer = Completer<void>();
    _actionConnectCompleter = completer;

    try {
      final url = 'ws://$_host:$_port';
      final socket = await WebSocket.connect(url).timeout(_connectionTimeout);
      _actionSocket = socket;

      _actionSub = socket.listen(
        _onActionMessage,
        onError: (Object err) {
          _log('Action socket error: $err', isError: true);
        },
        onDone: () {
          _actionSocket = null;
          _actionSub = null;
          _clearPendingRequests('Action connection closed');
          if (_isConnected && !_manualDisconnect) {
            unawaited(_ensureActionSocket().catchError((_) {}));
          }
        },
        cancelOnError: false,
      );

      if (!completer.isCompleted) completer.complete();
    } catch (e) {
      if (!completer.isCompleted) completer.completeError(e);
      rethrow;
    } finally {
      _actionConnectCompleter = null;
    }
  }

  Future<void> _closeActionSocket() async {
    await _actionSub?.cancel();
    _actionSub = null;
    try {
      await _actionSocket?.close();
    } catch (_) {}
    _actionSocket = null;
    _actionConnectCompleter = null;
  }

  void _onSubscriberMessage(dynamic raw) {
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is Map<String, dynamic> &&
          decoded.containsKey('property') &&
          decoded.containsKey('value')) {
        onStateUpdate?.call(
          decoded['property'].toString(),
          decoded['value'],
          decoded['group']?.toString(),
          decoded['description']?.toString(),
        );
      }
    } catch (e) {
      _log('Subscriber parse error: $e', isError: true);
    }
  }

  void _onActionMessage(dynamic raw) {
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map<String, dynamic>) return;

      if (decoded.containsKey('response')) {
        if (_pendingRequests.isNotEmpty) {
          final firstKey = _pendingRequests.keys.first;
          final req = _pendingRequests.remove(firstKey)!;
          req.timeout.cancel();

          final ok = decoded['response'] == 1 && decoded['message'] == 'OK';
          if (!req.completer.isCompleted) {
            req.completer.complete(
              ActionResult(
                success: ok,
                data: decoded,
                error: ok ? null : (decoded['message']?.toString() ?? 'Command failed'),
              ),
            );
          }
        }
      } else if (decoded.containsKey('property')) {
        onStateUpdate?.call(
          decoded['property'].toString(),
          decoded['value'],
          decoded['group']?.toString(),
          decoded['description']?.toString(),
        );
      }
    } catch (e) {
      _log('Action parse error: $e', isError: true);
    }
  }

  Future<void> _startHeartbeat() async {
    await _stopHeartbeat();
    if (_host == null) return;

    try {
      final url = 'ws://$_host:$_port/${ControlEndpoints.heartbeat}';
      final socket = await WebSocket.connect(url).timeout(_connectionTimeout);
      if (!_isConnected || _manualDisconnect) {
        await socket.close();
        return;
      }
      _heartbeatSocket = socket;
      _heartbeatSub = socket.listen(
        (_) {},
        onError: (_) {
          _log('Heartbeat socket error', isError: true);
        },
        onDone: () {
          if (_isConnected && !_manualDisconnect) {
            _log('Heartbeat lost — reconnecting...', isError: true);
            _handleConnectionLost();
          }
        },
      );
    } catch (e) {
      _log('Heartbeat unavailable: $e');
    }
  }

  Future<void> _stopHeartbeat() async {
    await _heartbeatSub?.cancel();
    _heartbeatSub = null;
    try {
      await _heartbeatSocket?.close();
    } catch (_) {}
    _heartbeatSocket = null;
  }

  void _handleConnectionLost() {
    if (_manualDisconnect) return;
    _isConnected = false;
    unawaited(_stopHeartbeat());
    unawaited(_closeActionSocket());
    _subscriberSub?.cancel();
    _subscriberSub = null;
    _subscriberSocket = null;
    _startProbing();
  }

  void _startProbing() {
    if (_probeTimer != null || _manualDisconnect || _host == null) return;

    _setStatus(ConnectionStatus.reconnecting);
    _probeTimer = Timer.periodic(_reconnectInterval, (_) async {
      if (_host == null || _manualDisconnect) {
        _stopProbing();
        return;
      }
      WebSocket? probe;
      try {
        final url = 'ws://$_host:$_port/${ControlEndpoints.test}';
        probe = await WebSocket.connect(url).timeout(const Duration(seconds: 3));
        await probe.close();
        _log('Device back online, reconnecting...');
        _stopProbing();
        await connect(_host!, port: _port);
      } catch (_) {
        try {
          await probe?.close();
        } catch (_) {}
      }
    });
  }

  void _stopProbing() {
    _probeTimer?.cancel();
    _probeTimer = null;
  }

  void _clearPendingRequests(String reason) {
    for (final req in _pendingRequests.values) {
      req.timeout.cancel();
      if (!req.completer.isCompleted) {
        req.completer.complete(ActionResult(success: false, error: reason));
      }
    }
    _pendingRequests.clear();
  }

  void _setStatus(ConnectionStatus next) {
    if (_status == next) return;
    _status = next;
    onConnectionChange?.call(next);
  }

  void _log(String msg, {bool isError = false}) {
    onLog?.call('WS-8889', msg, isError: isError);
  }

  Future<void> dispose() async {
    await disconnect(manual: true);
  }
}
