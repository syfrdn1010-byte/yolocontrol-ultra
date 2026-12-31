import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../protocol/yolobox_constants.dart';
import 'yunxi_ws_client.dart';

/// Client for YoloBox Ultra Web Control WebSocket API (port 8887) + HTTP thumbnails (port 8080).
///
/// Uses a manual RFC-6455 upgrade via [HttpClient] so that `Origin` and `Cookie`
/// headers can be sent and `Set-Cookie` session headers from the upgrade response
/// are preserved across requests.
class WebControlClient {
  String _host;
  int _wsPort;
  int _httpPort;

  final Map<String, String> _cookies = {};
  bool _authenticated = false;
  DateTime _lastAuth = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? _authFuture;

  final Duration timeout;
  final Duration authTtl;
  LogCallback? onLog;

  WebControlClient({
    required String host,
    int wsPort = YoloBoxPorts.webControlWs,
    int httpPort = YoloBoxPorts.webControlHttp,
    this.timeout = const Duration(seconds: 4),
    this.authTtl = const Duration(seconds: 60),
    this.onLog,
  })  : _host = host.trim(),
        _wsPort = wsPort > 0 ? wsPort : YoloBoxPorts.webControlWs,
        _httpPort = httpPort > 0 ? httpPort : YoloBoxPorts.webControlHttp;

  String get host => _host;
  int get wsPort => _wsPort;
  int get httpPort => _httpPort;
  bool get isAuthenticated => _authenticated;

  void setEndpoint(
    String host, {
    int wsPort = YoloBoxPorts.webControlWs,
    int httpPort = YoloBoxPorts.webControlHttp,
  }) {
    if (_host != host || _wsPort != wsPort || _httpPort != httpPort) {
      _host = host;
      _wsPort = wsPort;
      _httpPort = httpPort;
      invalidateSession();
    }
  }

  void invalidateSession() {
    _authenticated = false;
    _lastAuth = DateTime.fromMillisecondsSinceEpoch(0);
    _cookies.clear();
  }

  Future<void> ensureAuthenticated({bool force = false}) async {
    if (force) invalidateSession();
    if (!force &&
        _authenticated &&
        DateTime.now().difference(_lastAuth) < authTtl) {
      return;
    }

    if (_authFuture != null) {
      return _authFuture!;
    }

    final future = _runAuth();
    _authFuture = future;
    try {
      await future;
    } finally {
      _authFuture = null;
    }
  }

  Future<void> _runAuth() async {
    try {
      await _rawRequest(
        WebControlEndpoints.authenticate,
        expectResponse: false,
      );
      _authenticated = true;
      _lastAuth = DateTime.now();
      _log('Authenticated Web Control session ($_host:$_wsPort)');
    } catch (e) {
      invalidateSession();
      _log('Web Control auth failed: $e', isError: true);
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> getDeviceStatus() =>
      _request(WebControlEndpoints.getDeviceStatus);

  Future<Map<String, dynamic>?> getLiveStatus() =>
      _request(WebControlEndpoints.getLiveStatus);

  Future<Map<String, dynamic>?> getDirectorList() =>
      _request(WebControlEndpoints.getDirectorList);

  Future<Map<String, dynamic>?> getMaterialList() =>
      _request(WebControlEndpoints.getMaterialList);

  Future<Map<String, dynamic>?> getMixerList() =>
      _request(WebControlEndpoints.getMixerList);

  Future<Map<String, dynamic>?> heartbeat() =>
      _request(WebControlEndpoints.heartbeat, expectResponse: false);

  Future<void> sendOrder(String orderId, Map<String, dynamic> data) async {
    _log('Order -> $orderId: ${jsonEncode(data)}');
    await _request(
      WebControlEndpoints.postOrder,
      payload: {
        'orderID': orderId,
        'data': data,
      },
      expectResponse: false,
    );
  }

  String buildSceneThumbnailUrl(Map<String, String> params) {
    final uri = Uri(
      scheme: (_httpPort == 443 || _httpPort == 8443) ? 'https' : 'http',
      host: _host,
      port: _httpPort,
      path: WebControlEndpoints.sceneImages,
      queryParameters: params,
    );
    return uri.toString();
  }

  Future<Map<String, dynamic>?> _request(
    String path, {
    Map<String, dynamic>? payload,
    bool expectResponse = true,
  }) async {
    await ensureAuthenticated();
    try {
      return await _rawRequest(
        path,
        payload: payload,
        expectResponse: expectResponse,
      );
    } catch (e) {
      _log('Retry $path after error: $e');
      await ensureAuthenticated(force: true);
      return _rawRequest(
        path,
        payload: payload,
        expectResponse: expectResponse,
      );
    }
  }

  Future<Map<String, dynamic>?> _rawRequest(
    String path, {
    Map<String, dynamic>? payload,
    bool expectResponse = true,
  }) async {
    final httpClient = HttpClient()..connectionTimeout = timeout;
    WebSocket? ws;

    try {
      final cleanPath = path.startsWith('/') ? path : '/$path';
      final uri = Uri(
        scheme: 'http',
        host: _host,
        port: _wsPort,
        path: cleanPath,
      );

      final request = await httpClient.getUrl(uri).timeout(timeout);

      // RFC 6455 WebSocket Upgrade headers
      final random = Random.secure();
      final keyBytes = List<int>.generate(16, (_) => random.nextInt(256));
      final wsKey = base64.encode(keyBytes);

      request.headers.set('Connection', 'Upgrade');
      request.headers.set('Upgrade', 'websocket');
      request.headers.set('Sec-WebSocket-Version', '13');
      request.headers.set('Sec-WebSocket-Key', wsKey);
      request.headers.set('Origin', WebControlEndpoints.origin);

      final cookieHeader = _buildCookieHeader();
      if (cookieHeader != null) {
        request.headers.set('Cookie', cookieHeader);
      }

      final response = await request.close().timeout(timeout);
      _captureCookies(response);

      if (response.statusCode != HttpStatus.switchingProtocols) {
        throw HttpException(
          'Unexpected WebSocket upgrade status ${response.statusCode} for $cleanPath',
          uri: uri,
        );
      }

      final socket = await response.detachSocket();
      ws = WebSocket.fromUpgradedSocket(socket, serverSide: false);

      if (payload != null) {
        final encoded = jsonEncode(payload);
        ws.add(encoded);
      }

      if (!expectResponse) {
        // Give YoloBox Ultra time to receive & process the frame (or send an ACK)
        // before closing the upgraded WebSocket gracefully.
        final ackCompleter = Completer<void>();
        final ackTimer = Timer(const Duration(milliseconds: 350), () {
          if (!ackCompleter.isCompleted) ackCompleter.complete();
        });
        ws.listen(
          (raw) {
            final text = raw.toString().trim();
            if (text.isNotEmpty) {
              _log('RX $cleanPath <- $text');
            }
            ackTimer.cancel();
            if (!ackCompleter.isCompleted) ackCompleter.complete();
          },
          onError: (_) {
            ackTimer.cancel();
            if (!ackCompleter.isCompleted) ackCompleter.complete();
          },
          onDone: () {
            ackTimer.cancel();
            if (!ackCompleter.isCompleted) ackCompleter.complete();
          },
        );
        await ackCompleter.future;
        await ws.close();
        return null;
      }

      final completer = Completer<Map<String, dynamic>?>();
      final timer = Timer(timeout, () {
        if (!completer.isCompleted) {
          completer.completeError(
            TimeoutException('Web Control request timed out: $cleanPath'),
          );
        }
      });

      ws.listen(
        (raw) {
          timer.cancel();
          if (completer.isCompleted) return;
          try {
            final text = raw.toString();
            if (text.isEmpty) {
              completer.complete(null);
            } else {
              final decoded = jsonDecode(text);
              completer.complete(
                decoded is Map<String, dynamic> ? decoded : {'data': decoded},
              );
            }
          } catch (e) {
            completer.completeError(e);
          }
        },
        onError: (Object err) {
          timer.cancel();
          if (!completer.isCompleted) completer.completeError(err);
        },
        onDone: () {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.completeError(
              const SocketException('Connection closed before response'),
            );
          }
        },
      );

      final result = await completer.future;
      await ws.close();
      return result;
    } finally {
      try {
        await ws?.close();
      } catch (_) {}
      httpClient.close();
    }
  }

  String? get cookieHeader => _buildCookieHeader();

  /// Fetches JPEG/PNG bytes using the authenticated Web Control session cookie & Origin.
  Future<List<int>?> fetchImageBytes(String url) async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 2);
    try {
      final sep = url.contains('?') ? '&' : '?';
      final uri = Uri.parse('$url${sep}_t=${DateTime.now().millisecondsSinceEpoch}');
      final req = await httpClient.getUrl(uri).timeout(const Duration(seconds: 2));
      req.headers.set('Accept', 'image/jpeg,image/png,*/*');
      req.headers.set('Origin', WebControlEndpoints.origin);
      final cookie = _buildCookieHeader();
      if (cookie != null) {
        req.headers.set('Cookie', cookie);
      }
      final res = await req.close().timeout(const Duration(seconds: 2));
      if (res.statusCode != HttpStatus.ok) return null;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    } finally {
      httpClient.close(force: true);
    }
  }

  String? _buildCookieHeader() {
    if (_cookies.isEmpty) return null;
    return _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  void _captureCookies(HttpClientResponse response) {
    final setCookies = response.headers[HttpHeaders.setCookieHeader];
    if (setCookies == null) return;
    for (final raw in setCookies) {
      final firstPart = raw.split(';').first.trim();
      final eq = firstPart.indexOf('=');
      if (eq > 0) {
        final name = firstPart.substring(0, eq).trim();
        final value = firstPart.substring(eq + 1).trim();
        if (name.isNotEmpty) {
          _cookies[name] = value;
        }
      }
    }
  }

  void _log(String message, {bool isError = false}) {
    onLog?.call('WEB-8887', message, isError: isError);
  }
}
