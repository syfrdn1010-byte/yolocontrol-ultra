import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/yolobox_models.dart';
import '../protocol/yolobox_constants.dart';
import 'multi_phone_relay.dart';

class LanScanResult {
  final List<DiscoveredDevice> yoloboxDevices;
  final List<DiscoveredRelayHost> relayHosts;

  const LanScanResult({
    required this.yoloboxDevices,
    required this.relayHosts,
  });
}

/// Fast concurrent LAN subnet scanner for discovering BOTH:
/// 1. YoloBox Ultra devices (ports 8889 & 8887)
/// 2. Existing YoloControl Ultra Host phones (port 8990)
class LanScanner {
  /// Returns the device's local private IPv4 address (e.g. 192.168.2.105) if available.
  static Future<String?> getLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (name.contains('wlan') ||
            name.contains('eth') ||
            name.contains('en')) {
          for (final addr in iface.addresses) {
            if (_isPrivateIpv4(addr.address)) {
              return addr.address;
            }
          }
        }
      }
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (_isPrivateIpv4(addr.address)) {
            return addr.address;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static bool _isPrivateIpv4(String ip) {
    return ip.startsWith('192.168.') ||
        ip.startsWith('10.') ||
        RegExp(r'^172\.(1[6-9]|2[0-9]|3[0-1])\.').hasMatch(ip);
  }

  /// Scans `<subnet>.1` .. `<subnet>.254` concurrently for YoloBox Ultra devices
  /// and existing YoloControl Ultra Multi-HP Host phones (excluding self IP).
  static Future<LanScanResult> scanSubnet({
    String? subnetPrefix,
    int controlPort = YoloBoxPorts.controlWs,
    int webControlPort = YoloBoxPorts.webControlWs,
    int relayPort = MultiPhoneRelayServer.defaultPort,
    void Function(double progress)? onProgress,
    void Function(DiscoveredDevice device)? onFoundYolobox,
    void Function(DiscoveredRelayHost host)? onFoundRelayHost,
  }) async {
    final localIp = await getLocalIpv4();
    String? prefix = subnetPrefix;
    if (prefix == null || prefix.isEmpty) {
      if (localIp == null) {
        return const LanScanResult(yoloboxDevices: [], relayHosts: []);
      }
      final parts = localIp.split('.');
      if (parts.length != 4) {
        return const LanScanResult(yoloboxDevices: [], relayHosts: []);
      }
      prefix = '${parts[0]}.${parts[1]}.${parts[2]}';
    }

    final foundYolobox = <DiscoveredDevice>[];
    final foundHosts = <DiscoveredRelayHost>[];
    const totalHosts = 254;
    const batchSize = 32;
    int scanned = 0;

    for (int start = 1; start <= totalHosts; start += batchSize) {
      final end = (start + batchSize - 1).clamp(1, totalHosts);
      final futures = <Future<void>>[];

      for (int hostNum = start; hostNum <= end; hostNum++) {
        final ip = '$prefix.$hostNum';
        futures.add(
          _probeHost(
            ip,
            isSelf: ip == localIp,
            controlPort: controlPort,
            webControlPort: webControlPort,
            relayPort: relayPort,
          ).then((res) {
            scanned++;
            onProgress?.call(scanned / totalHosts);
            if (res.yolobox != null) {
              foundYolobox.add(res.yolobox!);
              onFoundYolobox?.call(res.yolobox!);
            }
            if (res.relayHost != null) {
              foundHosts.add(res.relayHost!);
              onFoundRelayHost?.call(res.relayHost!);
            }
          }),
        );
      }

      await Future.wait(futures);
    }

    return LanScanResult(
      yoloboxDevices: foundYolobox,
      relayHosts: foundHosts,
    );
  }

  static Future<({DiscoveredDevice? yolobox, DiscoveredRelayHost? relayHost})>
      _probeHost(
    String ip, {
    required bool isSelf,
    required int controlPort,
    required int webControlPort,
    required int relayPort,
  }) async {
    final checks = await Future.wait<bool>([
      _isPortOpen(ip, controlPort),
      _isPortOpen(ip, webControlPort),
      isSelf ? Future.value(false) : _isPortOpen(ip, relayPort),
    ]);

    final hasControl = checks[0];
    final hasWebControl = checks[1];
    final hasRelay = checks[2];

    DiscoveredDevice? yolobox;
    if (hasControl || hasWebControl) {
      yolobox = DiscoveredDevice(
        ip: ip,
        hasControlPort: hasControl,
        hasWebControlPort: hasWebControl,
        deviceName: 'YoloBox Ultra ($ip)',
      );
    }

    DiscoveredRelayHost? relayHost;
    if (hasRelay) {
      relayHost = await _verifyRelayHost(ip, relayPort);
    }

    return (yolobox: yolobox, relayHost: relayHost);
  }

  static Future<DiscoveredRelayHost?> _verifyRelayHost(String ip, int port) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 500);
    try {
      final req = await client
          .getUrl(Uri.parse('http://$ip:$port/'))
          .timeout(const Duration(milliseconds: 600));
      final res = await req.close().timeout(const Duration(milliseconds: 600));
      if (res.statusCode != HttpStatus.ok) return null;
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is Map &&
          decoded['service']?.toString().contains('YoloControl Ultra') == true) {
        return DiscoveredRelayHost(
          ip: ip,
          port: port,
          connectedClients: (decoded['clients'] is int)
              ? decoded['clients'] as int
              : 0,
          yoloboxIp: decoded['yoloboxIp']?.toString(),
        );
      }
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
    return null;
  }

  static Future<bool> _isPortOpen(String ip, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        ip,
        port,
        timeout: const Duration(milliseconds: 350),
      );
      socket.destroy();
      return true;
    } catch (_) {
      socket?.destroy();
      return false;
    }
  }
}
