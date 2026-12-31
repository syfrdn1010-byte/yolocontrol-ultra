import 'dart:async';
import 'dart:io';

import '../models/yolobox_models.dart';
import '../protocol/yolobox_constants.dart';

/// Fast concurrent LAN subnet scanner for discovering YoloBox Ultra devices
/// on the same Wi-Fi / Ethernet network (probing ports 8889 & 8887).
class LanScanner {
  /// Returns the device's local private IPv4 address (e.g. 192.168.1.42) if available.
  static Future<String?> getLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        // Prefer Wi-Fi / Ethernet interfaces first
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
      // Fallback to any private IPv4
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

  /// Scans `<subnet>.1` .. `<subnet>.254` concurrently in batches for YoloBox ports.
  static Future<List<DiscoveredDevice>> scanSubnet({
    String? subnetPrefix,
    int controlPort = YoloBoxPorts.controlWs,
    int webControlPort = YoloBoxPorts.webControlWs,
    void Function(double progress)? onProgress,
    void Function(DiscoveredDevice device)? onFound,
  }) async {
    String? prefix = subnetPrefix;
    if (prefix == null || prefix.isEmpty) {
      final localIp = await getLocalIpv4();
      if (localIp == null) return [];
      final parts = localIp.split('.');
      if (parts.length != 4) return [];
      prefix = '${parts[0]}.${parts[1]}.${parts[2]}';
    }

    final found = <DiscoveredDevice>[];
    const totalHosts = 254;
    const batchSize = 32;
    int scanned = 0;

    for (int start = 1; start <= totalHosts; start += batchSize) {
      final end = (start + batchSize - 1).clamp(1, totalHosts);
      final futures = <Future<void>>[];

      for (int host = start; host <= end; host++) {
        final ip = '$prefix.$host';
        futures.add(_probeHost(ip, controlPort, webControlPort).then((device) {
          scanned++;
          onProgress?.call(scanned / totalHosts);
          if (device != null) {
            found.add(device);
            onFound?.call(device);
          }
        }));
      }

      await Future.wait(futures);
    }

    return found;
  }

  static Future<DiscoveredDevice?> _probeHost(
    String ip,
    int controlPort,
    int webControlPort,
  ) async {
    final results = await Future.wait([
      _isPortOpen(ip, controlPort),
      _isPortOpen(ip, webControlPort),
    ]);
    final hasControl = results[0];
    final hasWebControl = results[1];

    if (!hasControl && !hasWebControl) return null;

    return DiscoveredDevice(
      ip: ip,
      hasControlPort: hasControl,
      hasWebControlPort: hasWebControl,
      deviceName: 'YoloBox Ultra ($ip)',
    );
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
