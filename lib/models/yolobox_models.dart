import 'dart:convert';

enum ConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  demo,
  error,
}

enum SourceTallyState {
  unselected, // 0
  program, // 1 (Red - On Air)
  preview, // 2 (Blue - Preview)
  multiSelected, // 3 (Green - Multi-view / PIP)
}

SourceTallyState tallyFromInt(int value) {
  switch (value) {
    case 1:
      return SourceTallyState.program;
    case 2:
      return SourceTallyState.preview;
    case 3:
      return SourceTallyState.multiSelected;
    default:
      return SourceTallyState.unselected;
  }
}

class VideoSource {
  final int slotIndex; // 1..10
  final String? directorId; // stringified display/key
  final dynamic rawDirectorId; // exact JSON type (int or String) from YoloBox
  final String name;
  final SourceTallyState tally;
  final String? thumbnailUrl;

  const VideoSource({
    required this.slotIndex,
    this.directorId,
    this.rawDirectorId,
    required this.name,
    this.tally = SourceTallyState.unselected,
    this.thumbnailUrl,
  });

  VideoSource copyWith({
    String? directorId,
    dynamic rawDirectorId,
    String? name,
    SourceTallyState? tally,
    String? thumbnailUrl,
  }) {
    return VideoSource(
      slotIndex: slotIndex,
      directorId: directorId ?? this.directorId,
      rawDirectorId: rawDirectorId ?? this.rawDirectorId,
      name: name ?? this.name,
      tally: tally ?? this.tally,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
    );
  }
}

class OverlayItem {
  final int slotIndex; // 1..10
  final String? materialId;
  final dynamic rawMaterialId;
  final String name;
  final bool isActive;

  const OverlayItem({
    required this.slotIndex,
    this.materialId,
    this.rawMaterialId,
    required this.name,
    this.isActive = false,
  });

  OverlayItem copyWith({
    String? materialId,
    dynamic rawMaterialId,
    String? name,
    bool? isActive,
  }) {
    return OverlayItem(
      slotIndex: slotIndex,
      materialId: materialId ?? this.materialId,
      rawMaterialId: rawMaterialId ?? this.rawMaterialId,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
    );
  }
}

class MixerChannel {
  final String id;
  final dynamic rawId;
  final String name;
  final double volume; // 0.0 .. 1.0
  final bool isSelected; // channel ON/OFF
  final bool afv; // Audio Follows Video

  const MixerChannel({
    required this.id,
    this.rawId,
    required this.name,
    required this.volume,
    required this.isSelected,
    required this.afv,
  });

  MixerChannel copyWith({
    dynamic rawId,
    String? name,
    double? volume,
    bool? isSelected,
    bool? afv,
  }) {
    return MixerChannel(
      id: id,
      rawId: rawId ?? this.rawId,
      name: name ?? this.name,
      volume: volume ?? this.volume,
      isSelected: isSelected ?? this.isSelected,
      afv: afv ?? this.afv,
    );
  }
}

class DeviceTelemetry {
  final String deviceName;
  final String serialNumber;
  final String firmwareVersion;
  final String softwareVersion;
  final String battery;
  final String bitrate;
  final String fps;
  final String cpu;
  final String memory;
  final String temperature;
  final String uptime;
  final String wifiSsid;
  final String wifiIpv4;

  const DeviceTelemetry({
    this.deviceName = 'YoloBox Ultra',
    this.serialNumber = '--',
    this.firmwareVersion = '--',
    this.softwareVersion = '--',
    this.battery = '--',
    this.bitrate = '--',
    this.fps = '--',
    this.cpu = '--',
    this.memory = '--',
    this.temperature = '--',
    this.uptime = '--',
    this.wifiSsid = '--',
    this.wifiIpv4 = '--',
  });

  factory DeviceTelemetry.fromJson(Map<String, dynamic> json) {
    final wifi = json['wifi'] is Map<String, dynamic>
        ? json['wifi'] as Map<String, dynamic>
        : <String, dynamic>{};

    return DeviceTelemetry(
      deviceName: '${json['deviceName'] ?? 'YoloBox Ultra'}',
      serialNumber: '${json['serialNumber'] ?? '--'}',
      firmwareVersion: '${json['firmwareVersion'] ?? '--'}',
      softwareVersion: '${json['softwareVersion'] ?? '--'}',
      battery: json['battery'] != null ? '${json['battery']}' : '--',
      bitrate: '${json['bitrate'] ?? '--'}',
      fps: '${json['fps'] ?? '--'}',
      cpu: '${json['cpu'] ?? '--'}',
      memory: '${json['memory'] ?? '--'}',
      temperature: '${json['temperature'] ?? '--'}',
      uptime: '${json['upTime'] ?? '--'}',
      wifiSsid: '${wifi['ssid'] ?? '--'}',
      wifiIpv4: '${wifi['ipv4Address'] ?? '--'}',
    );
  }
}

class SavedDevice {
  final String name;
  final String host;
  final int controlPort;
  final int webControlPort;
  final int httpPort;

  const SavedDevice({
    required this.name,
    required this.host,
    this.controlPort = 8889,
    this.webControlPort = 8887,
    this.httpPort = 8080,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'host': host,
        'controlPort': controlPort,
        'webControlPort': webControlPort,
        'httpPort': httpPort,
      };

  factory SavedDevice.fromJson(Map<String, dynamic> json) {
    return SavedDevice(
      name: json['name'] as String? ?? 'YoloBox Ultra',
      host: json['host'] as String? ?? '',
      controlPort: json['controlPort'] as int? ?? 8889,
      webControlPort: json['webControlPort'] as int? ?? 8887,
      httpPort: json['httpPort'] as int? ?? 8080,
    );
  }

  static String encodeList(List<SavedDevice> devices) =>
      jsonEncode(devices.map((d) => d.toJson()).toList());

  static List<SavedDevice> decodeList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(SavedDevice.fromJson)
        .toList();
  }
}

class DiscoveredDevice {
  final String ip;
  final bool hasControlPort; // 8889
  final bool hasWebControlPort; // 8887
  final String? deviceName;

  const DiscoveredDevice({
    required this.ip,
    required this.hasControlPort,
    required this.hasWebControlPort,
    this.deviceName,
  });
}

class DiscoveredRelayHost {
  final String ip;
  final int port;
  final int connectedClients;
  final String? yoloboxIp;

  const DiscoveredRelayHost({
    required this.ip,
    this.port = 8990,
    this.connectedClients = 0,
    this.yoloboxIp,
  });
}

class ProtocolLogEntry {
  final DateTime timestamp;
  final String source; // 'WS-8889', 'WEB-8887', 'SCAN', 'DEMO'
  final String message;
  final bool isError;

  const ProtocolLogEntry({
    required this.timestamp,
    required this.source,
    required this.message,
    this.isError = false,
  });
}
