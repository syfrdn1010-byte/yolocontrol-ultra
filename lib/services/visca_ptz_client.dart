import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'yunxi_ws_client.dart';

enum ViscaTransport {
  udpSonyHeader, // Standard VISCA over IP (UDP 52381 with 8-byte header)
  udpRaw, // Raw VISCA over UDP (e.g. PTZOptics UDP 1259)
  tcpRaw, // Raw VISCA over TCP (e.g. PTZOptics TCP 5678)
}

enum PtzDirection {
  up,
  down,
  left,
  right,
  upLeft,
  upRight,
  downLeft,
  downRight,
  stop,
}

enum PtzZoomAction {
  zoomIn,
  zoomOut,
  stop,
}

/// VISCA-over-IP PTZ camera controller (UDP with Sony header, Raw UDP, or TCP).
///
/// Works directly over the local Wi-Fi/LAN with Sony, PTZOptics, OBSBOT,
/// Feelworld, AVer, ZowiePTZ, and other standard VISCA-IP cameras.
class ViscaPtzClient {
  String host;
  int port;
  ViscaTransport transport;
  int cameraAddress; // 1..7 (default 1 -> 0x81)
  int _seq = 1;
  LogCallback? onLog;

  ViscaPtzClient({
    this.host = '',
    this.port = 52381,
    this.transport = ViscaTransport.udpSonyHeader,
    this.cameraAddress = 1,
    this.onLog,
  });

  bool get isConfigured => host.trim().isNotEmpty && port > 0;

  int get _headerByte => 0x80 | (cameraAddress.clamp(1, 7));

  Future<void> panTilt(
    PtzDirection direction, {
    int panSpeed = 10,
    int tiltSpeed = 10,
  }) async {
    final pSpd = panSpeed.clamp(1, 24);
    final tSpd = tiltSpeed.clamp(1, 20);

    late final int panDir;
    late final int tiltDir;
    switch (direction) {
      case PtzDirection.up:
        panDir = 0x03;
        tiltDir = 0x01;
      case PtzDirection.down:
        panDir = 0x03;
        tiltDir = 0x02;
      case PtzDirection.left:
        panDir = 0x01;
        tiltDir = 0x03;
      case PtzDirection.right:
        panDir = 0x02;
        tiltDir = 0x03;
      case PtzDirection.upLeft:
        panDir = 0x01;
        tiltDir = 0x01;
      case PtzDirection.upRight:
        panDir = 0x02;
        tiltDir = 0x01;
      case PtzDirection.downLeft:
        panDir = 0x01;
        tiltDir = 0x02;
      case PtzDirection.downRight:
        panDir = 0x02;
        tiltDir = 0x02;
      case PtzDirection.stop:
        panDir = 0x03;
        tiltDir = 0x03;
    }

    final cmd = <int>[
      _headerByte,
      0x01,
      0x06,
      0x01,
      pSpd,
      tSpd,
      panDir,
      tiltDir,
      0xFF,
    ];
    await _sendCommand(cmd, 'PTZ ${direction.name.toUpperCase()}');
  }

  Future<void> home() async {
    final cmd = <int>[_headerByte, 0x01, 0x06, 0x04, 0xFF];
    await _sendCommand(cmd, 'PTZ HOME');
  }

  Future<void> zoom(PtzZoomAction action, {int speed = 4}) async {
    final spd = speed.clamp(0, 7);
    late final int zoomByte;
    switch (action) {
      case PtzZoomAction.zoomIn:
        zoomByte = 0x20 | spd;
      case PtzZoomAction.zoomOut:
        zoomByte = 0x30 | spd;
      case PtzZoomAction.stop:
        zoomByte = 0x00;
    }
    final cmd = <int>[_headerByte, 0x01, 0x04, 0x07, zoomByte, 0xFF];
    await _sendCommand(cmd, 'PTZ ${action.name.toUpperCase()}');
  }

  Future<void> recallPreset(int presetSlot) async {
    final idx = (presetSlot - 1).clamp(0, 127);
    final cmd = <int>[_headerByte, 0x01, 0x04, 0x3F, 0x02, idx, 0xFF];
    await _sendCommand(cmd, 'PTZ Recall Preset $presetSlot');
  }

  Future<void> savePreset(int presetSlot) async {
    final idx = (presetSlot - 1).clamp(0, 127);
    final cmd = <int>[_headerByte, 0x01, 0x04, 0x3F, 0x01, idx, 0xFF];
    await _sendCommand(cmd, 'PTZ Save Preset $presetSlot');
  }

  Future<void> _sendCommand(List<int> viscaBytes, String label) async {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty) return;

    final Uint8List packet;
    if (transport == ViscaTransport.udpSonyHeader) {
      final seq = _seq++;
      final header = ByteData(8)
        ..setUint16(0, 0x0100, Endian.big) // VISCA command payload type
        ..setUint16(2, viscaBytes.length, Endian.big)
        ..setUint32(4, seq, Endian.big);
      packet = Uint8List(8 + viscaBytes.length)
        ..setRange(0, 8, header.buffer.asUint8List())
        ..setRange(8, 8 + viscaBytes.length, viscaBytes);
    } else {
      packet = Uint8List.fromList(viscaBytes);
    }

    try {
      if (transport == ViscaTransport.tcpRaw) {
        final socket = await Socket.connect(
          cleanHost,
          port,
          timeout: const Duration(seconds: 2),
        );
        socket.add(packet);
        await socket.flush();
        await socket.close();
      } else {
        final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        try {
          final dest = InternetAddress(cleanHost);
          udp.send(packet, dest, port);
        } finally {
          udp.close();
        }
      }
      onLog?.call('PTZ', '$label -> $cleanHost:$port');
    } catch (e) {
      onLog?.call('PTZ', '$label error: $e', isError: true);
    }
  }
}
