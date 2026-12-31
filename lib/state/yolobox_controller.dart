import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/yolobox_models.dart';
import '../protocol/yolobox_constants.dart';
import '../services/lan_scanner.dart';
import '../services/multi_phone_relay.dart';
import '../services/visca_ptz_client.dart';
import '../services/web_control_client.dart';
import '../services/yunxi_ws_client.dart';

/// Unified state controller bridging YoloBox Ultra Control API (port 8889),
/// Web Control API (port 8887 / 8080), Multi-HP Relay, VISCA PTZ, LAN discovery,
/// persistence, and Demo Mode.
class YoloBoxController extends ChangeNotifier {
  static const String _prefsSavedDevicesKey = 'yolobox_saved_devices_v1';
  static const String _prefsLastHostKey = 'yolobox_last_host_v1';
  static const String _prefsPtzHostKey = 'yolobox_ptz_host_v1';
  static const String _prefsPtzPortKey = 'yolobox_ptz_port_v1';
  static const String _prefsPtzTransportKey = 'yolobox_ptz_transport_v1';
  static const String _prefsPtzPreviewUrlKey = 'yolobox_ptz_preview_url_v1';

  final YunxiWsClient _wsClient = YunxiWsClient();
  WebControlClient? _webClient;

  // Multi-HP Relay (Host & Client)
  final MultiPhoneRelayServer _relayServer = MultiPhoneRelayServer();
  final MultiPhoneRelayClient _relayClient = MultiPhoneRelayClient();
  bool _isRelayClientMode = false;
  bool _relayClientConnected = false;
  int _relayConnectedClients = 0;

  // VISCA-over-IP PTZ Camera Controller & Live Preview
  final ViscaPtzClient _ptzClient = ViscaPtzClient();
  int _ptzPanTiltSpeed = 10;
  int _ptzZoomSpeed = 4;
  PtzDirection _ptzActiveDirection = PtzDirection.stop;
  PtzDirection _ptzLockedDirection = PtzDirection.stop;
  Timer? _ptzLockTimer;
  bool _suppressNextPtzRelease = false;
  String _ptzPreviewUrl = '';
  // 0 = Follow Active Program, 1..10 = Specific YoloBox Source, -1 = Direct PTZ Camera Snapshot URL
  int _ptzPreviewSourceSlot = 0;

  ConnectionStatus _connectionStatus = ConnectionStatus.disconnected;
  ConnectionStatus _ws8889Status = ConnectionStatus.disconnected;
  bool _webControlConnected = false;
  bool _isDemoMode = false;

  String _host = '';
  int _controlPort = YoloBoxPorts.controlWs;
  int _webControlPort = YoloBoxPorts.webControlWs;
  int _httpPort = YoloBoxPorts.webControlHttp;

  Timer? _webPollTimer;
  Timer? _webHeartbeatTimer;
  Timer? _clockTimer;
  bool _pollInFlight = false;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
      if (_relayServer.isRunning && _relayServer.clientCount > 0) {
        _relayServer.broadcastState(_buildRelaySnapshot());
      }
    }
  }

  // Raw port 8889 property states
  final Map<String, int> _deviceStates = {};
  Set<String>? _supportedProperties;

  // Rich domain state
  late List<VideoSource> _sources;
  late List<OverlayItem> _overlays;
  List<MixerChannel> _mixerChannels = [];
  DeviceTelemetry _telemetry = const DeviceTelemetry();

  // Timers & local UI state
  DateTime? _liveStartTime;
  DateTime? _recordStartTime;
  int _homeScore = 0;
  int _awayScore = 0;
  int _activePtzPreset = 1;
  int _activeDeviceTab = 2;

  // Network discovery & saved devices
  List<SavedDevice> _savedDevices = [];
  List<DiscoveredDevice> _discoveredDevices = [];
  List<DiscoveredRelayHost> _discoveredRelayHosts = [];
  bool _isScanning = false;
  double _scanProgress = 0;
  String? _localWifiIp;

  // Activity logs
  final List<ProtocolLogEntry> _logs = [];

  YoloBoxController({bool autoDiscoverOnStart = true}) {
    _sources = List.generate(
      10,
      (i) => VideoSource(slotIndex: i + 1, name: _defaultSourceLabel(i + 1)),
    );
    _overlays = List.generate(
      10,
      (i) => OverlayItem(slotIndex: i + 1, name: 'Overlay ${i + 1}'),
    );

    _wsClient.onStateUpdate = _handleWsStateUpdate;
    _wsClient.onConnectionChange = _handleWsConnectionChange;
    _wsClient.onLog = _appendLog;

    _ptzClient.onLog = _appendLog;

    _relayServer.onLog = _appendLog;
    _relayServer.buildStateSnapshot = _buildRelaySnapshot;
    _relayServer.getYoloboxIp = () => _host;
    _relayServer.fetchPreviewBytes = _fetchPreviewBytesForSlot;
    _relayServer.onCommand = _handleRelayCommand;
    _relayServer.onClientCountChanged = (count) {
      _relayConnectedClients = count;
      notifyListeners();
    };

    _relayClient.onLog = _appendLog;
    _relayClient.onStateReceived = _applyRelaySnapshot;
    _relayClient.onConnectionChanged = (connected) {
      _relayClientConnected = connected;
      _recomputeConnectionStatus();
      notifyListeners();
    };

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isLive || isRecording || _isDemoMode) {
        notifyListeners();
      }
    });

    unawaited(_initPrefs(autoDiscoverOnStart: autoDiscoverOnStart));
  }

  static String _defaultSourceLabel(int index) {
    const names = [
      'HDMI 1',
      'HDMI 2',
      'HDMI 3',
      'HDMI 4',
      'USB-C',
      'USB-A',
      'NDI / RTMP',
      'SD Video 1',
      'SD Video 2',
      'Multi-View',
    ];
    return index >= 1 && index <= names.length ? names[index - 1] : 'Source $index';
  }

  // --- Public Getters ---

  ConnectionStatus get connectionStatus => _connectionStatus;
  bool get isConnected =>
      _connectionStatus == ConnectionStatus.connected || _isDemoMode;
  bool get controlApiConnected => _wsClient.isConnected || _isDemoMode;
  bool get webControlConnected => _webControlConnected || _isDemoMode;
  bool get isDemoMode => _isDemoMode;

  bool get isRelayHostRunning => _relayServer.isRunning;
  int get relayHostPort => _relayServer.port;
  int get relayConnectedClients => _relayConnectedClients;
  bool get isRelayClientMode => _isRelayClientMode;
  bool get isRelayClientConnected => _relayClientConnected;
  String get relayClientHost => _relayClient.hostIp ?? '';

  String get ptzHost => _ptzClient.host;
  int get ptzPort => _ptzClient.port;
  ViscaTransport get ptzTransport => _ptzClient.transport;
  bool get isPtzConfigured => _ptzClient.isConfigured;
  int get ptzPanTiltSpeed => _ptzPanTiltSpeed;
  int get ptzZoomSpeed => _ptzZoomSpeed;
  PtzDirection get ptzActiveDirection => _ptzActiveDirection;
  PtzDirection get ptzLockedDirection => _ptzLockedDirection;
  bool get isPtzDirectionLocked => _ptzLockedDirection != PtzDirection.stop;
  String get ptzPreviewUrl => _ptzPreviewUrl;
  int get ptzPreviewSourceSlot => _ptzPreviewSourceSlot;

  /// Resolves the active live preview image URL for the PTZ monitor:
  /// - slot == -1: Direct PTZ camera snapshot URL (or auto-derived from ptzHost)
  /// - slot == 0: Active Program source thumbnail from YoloBox Ultra (port 8080)
  /// - slot 1..10: Selected YoloBox Ultra source thumbnail
  String? get activePtzPreviewImageUrl {
    if (_isDemoMode) return null;
    if (_ptzPreviewSourceSlot == -1) {
      if (_ptzPreviewUrl.trim().isNotEmpty) return _ptzPreviewUrl.trim();
      if (_ptzClient.host.trim().isNotEmpty) {
        return 'http://${_ptzClient.host.trim()}/snapshot.jpg';
      }
      return null;
    }
    if (_ptzPreviewSourceSlot == 0) {
      return activeProgramSource?.thumbnailUrl ??
          (_sources.isNotEmpty ? _sources.first.thumbnailUrl : null);
    }
    final idx = _ptzPreviewSourceSlot - 1;
    if (idx >= 0 && idx < _sources.length) {
      return _sources[idx].thumbnailUrl;
    }
    return null;
  }

  List<DiscoveredRelayHost> get discoveredRelayHosts =>
      List.unmodifiable(_discoveredRelayHosts);

  String get activeEngineSummary {
    if (_isDemoMode) return 'Simulator Mode';
    if (_isRelayClientMode && _relayClientConnected) {
      return 'Relay Client';
    }
    final hostTag = _relayServer.isRunning
        ? ' · Host (${_relayConnectedClients}HP)'
        : '';
    if (_wsClient.isConnected && _webControlConnected) {
      return 'Dual 8887+8889$hostTag';
    }
    if (_webControlConnected) return 'Web 8887$hostTag';
    if (_wsClient.isConnected) return 'Control 8889$hostTag';
    return 'Offline';
  }

  String get host => _host;
  int get controlPort => _controlPort;
  int get webControlPort => _webControlPort;
  int get httpPort => _httpPort;

  List<VideoSource> get sources => List.unmodifiable(_sources);
  List<OverlayItem> get overlays => List.unmodifiable(_overlays);
  List<MixerChannel> get mixerChannels => List.unmodifiable(_mixerChannels);
  DeviceTelemetry get telemetry => _telemetry;
  Set<String>? get supportedProperties => _supportedProperties;

  List<SavedDevice> get savedDevices => List.unmodifiable(_savedDevices);
  List<DiscoveredDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);
  bool get isScanning => _isScanning;
  double get scanProgress => _scanProgress;
  String? get localWifiIp => _localWifiIp;
  List<ProtocolLogEntry> get logs => List.unmodifiable(_logs);

  // Switcher states
  bool get isLive => (_deviceStates[YoloProps.liveState] ?? 0) == 1;
  bool get isRecording => (_deviceStates[YoloProps.recordState] ?? 0) == 1;
  bool get isProgramMax => (_deviceStates[YoloProps.previewMode] ?? 0) == 1;
  int get hdmiOut1Mode => (_deviceStates[YoloProps.pgmOut1] ?? 0).clamp(0, 3);
  int get hdmiOut2Mode => (_deviceStates[YoloProps.pgmOut2] ?? 0).clamp(0, 3);

  bool get canTakePreviewToProgram =>
      (_deviceStates[YoloProps.previewToProgram] ?? 0) == 0;
  int get directorTransitionMethod =>
      (_deviceStates[YoloProps.directorTransitionMethod] ?? 0).clamp(0, 2);
  int get switchMethod =>
      (_deviceStates[YoloProps.switchMethod] ?? 0).clamp(0, 1);

  bool get isFtbActive => (_deviceStates[YoloProps.ftb] ?? 0) == 1;
  int get transitionDurationIndex =>
      (_deviceStates[YoloProps.transitionDuration] ?? 1).clamp(0, 5);
  int get transitionEffectIndex =>
      (_deviceStates[YoloProps.transitionMethod] ?? 0).clamp(0, 10);

  bool get isReplayActive => (_deviceStates[YoloProps.replayState] ?? 0) == 1;
  bool get isMarkInActive => (_deviceStates[YoloProps.markReplay] ?? 0) == 1;

  bool get isAutoSwitchOn => (_deviceStates[YoloProps.autoSwitch] ?? 0) == 1;
  bool get isVfaOn => (_deviceStates[YoloProps.vfa] ?? 0) == 1;

  bool get isAudioFadeOn => (_deviceStates[YoloProps.audioFade] ?? 0) == 1;
  bool get isProgramAudioOn =>
      (_deviceStates[YoloProps.programAudio] ?? 1) == 1;

  bool get isBgmPlaying => (_deviceStates[YoloProps.bgmPlayStatus] ?? 0) == 1;
  int get bgmPlayModeIndex =>
      (_deviceStates[YoloProps.bgmPlayMode] ?? 0).clamp(0, 3);

  bool get isLocalVideoPlaying =>
      (_deviceStates[YoloProps.localVideo] ?? 0) == 1;

  bool get isScoreboardVisible =>
      (_deviceStates[YoloProps.scoreboardState] ?? 0) == 1;
  bool get isScoreboardTimerVisible =>
      (_deviceStates[YoloProps.scoreTimeState] ?? 0) == 1;
  bool get isScoreboardTimerRunning =>
      (_deviceStates[YoloProps.timeStartPause] ?? 0) == 1;

  int get homeScore => _homeScore;
  int get awayScore => _awayScore;
  int get activePtzPreset => _activePtzPreset;
  int get activeDeviceTab => _activeDeviceTab;

  Duration get liveElapsed => _liveStartTime == null
      ? Duration.zero
      : DateTime.now().difference(_liveStartTime!);

  Duration get recordElapsed => _recordStartTime == null
      ? Duration.zero
      : DateTime.now().difference(_recordStartTime!);

  VideoSource? get activeProgramSource {
    for (final s in _sources) {
      if (s.tally == SourceTallyState.program) return s;
    }
    return null;
  }

  VideoSource? get activePreviewSource {
    for (final s in _sources) {
      if (s.tally == SourceTallyState.preview) return s;
    }
    return null;
  }

  // --- Initialization & Persistence ---

  Future<void> _initPrefs({bool autoDiscoverOnStart = true}) async {
    _localWifiIp = await LanScanner.getLocalIpv4();
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRaw = prefs.getString(_prefsSavedDevicesKey);
      if (savedRaw != null && savedRaw.isNotEmpty) {
        _savedDevices = SavedDevice.decodeList(savedRaw);
      }
      final lastHost = prefs.getString(_prefsLastHostKey);
      if (lastHost != null && lastHost.isNotEmpty) {
        _host = lastHost;
      }
      final savedPtzHost = prefs.getString(_prefsPtzHostKey);
      if (savedPtzHost != null && savedPtzHost.isNotEmpty) {
        _ptzClient.host = savedPtzHost;
      }
      final savedPtzPort = prefs.getInt(_prefsPtzPortKey);
      if (savedPtzPort != null && savedPtzPort > 0) {
        _ptzClient.port = savedPtzPort;
      }
      final savedPtzTransport = prefs.getInt(_prefsPtzTransportKey);
      if (savedPtzTransport != null &&
          savedPtzTransport >= 0 &&
          savedPtzTransport < ViscaTransport.values.length) {
        _ptzClient.transport = ViscaTransport.values[savedPtzTransport];
      }
      final savedPtzPreview = prefs.getString(_prefsPtzPreviewUrlKey);
      if (savedPtzPreview != null) {
        _ptzPreviewUrl = savedPtzPreview;
      }
    } catch (_) {}
    notifyListeners();

    if (autoDiscoverOnStart &&
        !_disposed &&
        !isConnected &&
        !_isDemoMode &&
        _localWifiIp != null) {
      unawaited(scanLocalNetwork(autoConnect: true));
    }
  }

  Future<void> _persistSavedDevices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsSavedDevicesKey,
        SavedDevice.encodeList(_savedDevices),
      );
      if (_host.isNotEmpty) {
        await prefs.setString(_prefsLastHostKey, _host);
      }
    } catch (_) {}
  }

  // --- Connection Management ---

  Future<void> connectToDevice({
    required String host,
    int controlPort = YoloBoxPorts.controlWs,
    int webControlPort = YoloBoxPorts.webControlWs,
    int httpPort = YoloBoxPorts.webControlHttp,
    String? deviceName,
  }) async {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty) return;

    await exitDemoMode(notify: false);

    _host = cleanHost;
    _controlPort = controlPort;
    _webControlPort = webControlPort;
    _httpPort = httpPort;
    _supportedProperties = null;

    _saveDeviceEntry(
      SavedDevice(
        name: deviceName ?? 'YoloBox Ultra ($cleanHost)',
        host: cleanHost,
        controlPort: controlPort,
        webControlPort: webControlPort,
        httpPort: httpPort,
      ),
    );

    _webClient = WebControlClient(
      host: cleanHost,
      wsPort: webControlPort,
      httpPort: httpPort,
      onLog: _appendLog,
    );

    _connectionStatus = ConnectionStatus.connecting;
    notifyListeners();

    // Connect both engines concurrently.
    // Multi-HP Host Server will start automatically once YoloBox connection succeeds.
    unawaited(_wsClient.connect(cleanHost, port: controlPort));
    _startWebControlPolling();
  }

  Future<void> disconnect() async {
    _isDemoMode = false;
    _stopWebControlPolling();
    _webClient?.invalidateSession();
    _webClient = null;
    _webControlConnected = false;
    await _wsClient.disconnect(manual: true);
    if (_relayServer.isRunning) {
      await _relayServer.stop();
    }
    _connectionStatus = ConnectionStatus.disconnected;
    notifyListeners();
  }

  void _saveDeviceEntry(SavedDevice device) {
    _savedDevices.removeWhere((d) => d.host == device.host);
    _savedDevices.insert(0, device);
    if (_savedDevices.length > 8) {
      _savedDevices = _savedDevices.take(8).toList();
    }
    unawaited(_persistSavedDevices());
  }

  Future<void> removeSavedDevice(String host) async {
    _savedDevices.removeWhere((d) => d.host == host);
    await _persistSavedDevices();
    notifyListeners();
  }

  // --- LAN Discovery & Smart Auto-Connect ---

  Future<void> scanLocalNetwork({bool autoConnect = true}) async {
    if (_isScanning || _disposed) return;
    _isScanning = true;
    _scanProgress = 0;
    _discoveredDevices = [];
    _discoveredRelayHosts = [];
    _localWifiIp = await LanScanner.getLocalIpv4();
    _appendLog(
      'SCAN',
      'Scanning Wi-Fi LAN (IP HP ini: ${_localWifiIp ?? 'unknown'}) untuk HP Host & YoloBox...',
    );
    notifyListeners();

    bool autoJoinedHost = false;

    try {
      final result = await LanScanner.scanSubnet(
        controlPort: _controlPort,
        webControlPort: _webControlPort,
        relayPort: MultiPhoneRelayServer.defaultPort,
        onProgress: (p) {
          _scanProgress = p;
          notifyListeners();
        },
        onFoundYolobox: (device) {
          _discoveredDevices = [..._discoveredDevices, device];
          _appendLog(
            'SCAN',
            'Ditemukan YoloBox Ultra: ${device.ip} (8889:${device.hasControlPort}, 8887:${device.hasWebControlPort})',
          );
          notifyListeners();
        },
        onFoundRelayHost: (host) {
          _discoveredRelayHosts = [..._discoveredRelayHosts, host];
          _appendLog(
            'SCAN',
            'Ditemukan HP Host aktif: ${host.ip}:${host.port} (YoloBox: ${host.yoloboxIp ?? '-'})',
          );
          notifyListeners();

          // HP ke-2+: langsung auto-konek sebagai Relay Client begitu HP Host ditemukan!
          if (autoConnect &&
              !autoJoinedHost &&
              !_disposed &&
              !isConnected &&
              !_isDemoMode) {
            autoJoinedHost = true;
            _appendLog(
              'RELAY',
              'Auto-Connect: Langsung gabung ke HP Host ${host.ip}:${host.port} sebagai Relay Client!',
            );
            unawaited(connectRelayClient(host.ip, port: host.port));
          }
        },
      );

      _appendLog(
        'SCAN',
        'Scan selesai — ${result.relayHosts.length} HP Host, ${result.yoloboxDevices.length} YoloBox ditemukan.',
      );

      // Jika belum ada HP Host di jaringan & ditemukan YoloBox -> HP ini jadi HP pertama (Host)
      if (autoConnect &&
          !autoJoinedHost &&
          !_disposed &&
          !isConnected &&
          !_isDemoMode &&
          result.relayHosts.isEmpty &&
          result.yoloboxDevices.isNotEmpty) {
        final yolo = result.yoloboxDevices.first;
        _appendLog(
          'SCAN',
          'Auto-Connect: Belum ada HP Host — konek pertama ke YoloBox Ultra (${yolo.ip})!',
        );
        unawaited(connectToDevice(host: yolo.ip));
      }
    } catch (e) {
      _appendLog('SCAN', 'Scan error: $e', isError: true);
    } finally {
      _isScanning = false;
      _scanProgress = 1.0;
      notifyListeners();
    }
  }

  // --- Demo / Simulator Mode ---

  Future<void> enterDemoMode() async {
    await disconnect();
    _isDemoMode = true;
    _connectionStatus = ConnectionStatus.demo;
    _webControlConnected = true;
    _host = '192.168.1.188 (Demo)';

    _deviceStates
      ..clear()
      ..addAll({
        YoloProps.source(1): 1, // PGM
        YoloProps.source(2): 2, // PVW
        YoloProps.source(3): 0,
        YoloProps.source(4): 3, // Multi
        YoloProps.overlay(1): 1, // Lower Third ON
        YoloProps.liveState: 0,
        YoloProps.recordState: 0,
        YoloProps.ftb: 0,
        YoloProps.programAudio: 1,
        YoloProps.audioFade: 1,
        YoloProps.transitionMethod: 1, // Fade
        YoloProps.transitionDuration: 1, // 0.5s
        YoloProps.directorTransitionMethod: 1,
        YoloProps.switchMethod: 0, // PVW->PGM
        YoloProps.pgmOut1: 0,
        YoloProps.pgmOut2: 1,
        YoloProps.scoreboardState: 1,
        YoloProps.scoreTimeState: 1,
      });

    _sources = const [
      VideoSource(slotIndex: 1, directorId: 'hdmi1', name: 'HDMI 1 · Main Cam', tally: SourceTallyState.program),
      VideoSource(slotIndex: 2, directorId: 'hdmi2', name: 'HDMI 2 · Wide Shot', tally: SourceTallyState.preview),
      VideoSource(slotIndex: 3, directorId: 'hdmi3', name: 'HDMI 3 · Close-Up', tally: SourceTallyState.unselected),
      VideoSource(slotIndex: 4, directorId: 'hdmi4', name: 'HDMI 4 · Slides', tally: SourceTallyState.multiSelected),
      VideoSource(slotIndex: 5, directorId: 'usbc', name: 'USB-C · PTZ Cam', tally: SourceTallyState.unselected),
      VideoSource(slotIndex: 6, directorId: 'usba', name: 'USB-A · Overhead', tally: SourceTallyState.unselected),
      VideoSource(slotIndex: 7, directorId: 'ndi1', name: 'NDI · Remote Guest', tally: SourceTallyState.unselected),
      VideoSource(slotIndex: 8, directorId: 'sd1', name: 'SD · Intro Bumper', tally: SourceTallyState.unselected),
      VideoSource(slotIndex: 9, directorId: 'sd2', name: 'SD · Sponsor Loop', tally: SourceTallyState.unselected),
      VideoSource(slotIndex: 10, directorId: 'mv1', name: 'Side-by-Side PIP', tally: SourceTallyState.unselected),
    ];

    _overlays = const [
      OverlayItem(slotIndex: 1, materialId: 'ov1', name: 'Main Lower Third', isActive: true),
      OverlayItem(slotIndex: 2, materialId: 'ov2', name: 'Channel Logo Bug', isActive: false),
      OverlayItem(slotIndex: 3, materialId: 'ov3', name: 'Breaking Ticker', isActive: false),
      OverlayItem(slotIndex: 4, materialId: 'ov4', name: 'Guest Nameplate', isActive: false),
      OverlayItem(slotIndex: 5, materialId: 'ov5', name: 'Countdown Timer', isActive: false),
      OverlayItem(slotIndex: 6, materialId: 'ov6', name: 'QR Donation Box', isActive: false),
      OverlayItem(slotIndex: 7, materialId: 'ov7', name: 'Social Handles', isActive: false),
      OverlayItem(slotIndex: 8, materialId: 'ov8', name: 'Sponsor Banner', isActive: false),
      OverlayItem(slotIndex: 9, materialId: 'ov9', name: 'Standby Slate', isActive: false),
      OverlayItem(slotIndex: 10, materialId: 'ov10', name: 'Outro Credits', isActive: false),
    ];

    _mixerChannels = const [
      MixerChannel(id: 'program', name: 'PGM Master', volume: 0.85, isSelected: true, afv: false),
      MixerChannel(id: 'mic_in', name: 'MIC IN (XLR/3.5)', volume: 0.78, isSelected: true, afv: false),
      MixerChannel(id: 'line_in', name: 'LINE IN (Mixer)', volume: 0.72, isSelected: true, afv: false),
      MixerChannel(id: 'hdmi_1', name: 'HDMI 1 Audio', volume: 0.65, isSelected: true, afv: true),
      MixerChannel(id: 'hdmi_2', name: 'HDMI 2 Audio', volume: 0.50, isSelected: false, afv: true),
      MixerChannel(id: 'bgm', name: 'BGM Track', volume: 0.35, isSelected: true, afv: false),
    ];

    _telemetry = const DeviceTelemetry(
      deviceName: 'YoloBox Ultra (Simulator)',
      serialNumber: 'YBU-2026-DEMO01',
      firmwareVersion: 'v2.4.0',
      softwareVersion: 'Ultra OS 2.4.0',
      battery: '92%',
      bitrate: '8.4 Mbps',
      fps: '60 fps',
      cpu: '38%',
      memory: '4.1 / 8 GB',
      temperature: '43°C',
      uptime: '02:14:35',
      wifiSsid: 'Studio-5G-Pro',
      wifiIpv4: '192.168.1.188',
    );

    _homeScore = 2;
    _awayScore = 1;
    _appendLog('DEMO', 'Entered interactive YoloBox Ultra Simulator Mode');
    notifyListeners();
  }

  Future<void> exitDemoMode({bool notify = true}) async {
    if (!_isDemoMode) return;
    _isDemoMode = false;
    _webControlConnected = false;
    _connectionStatus = ConnectionStatus.disconnected;
    if (notify) notifyListeners();
  }

  void _recomputeConnectionStatus() {
    if (_isDemoMode) {
      _connectionStatus = ConnectionStatus.demo;
      return;
    }
    if (_isRelayClientMode) {
      _connectionStatus = _relayClientConnected
          ? ConnectionStatus.connected
          : ConnectionStatus.disconnected;
      return;
    }
    if (_wsClient.isConnected || _webControlConnected) {
      _connectionStatus = ConnectionStatus.connected;
      // HP pertama yang berhasil konek ke YoloBox langsung otomatis Start Host!
      if (!_relayServer.isRunning && !_isRelayClientMode) {
        unawaited(startRelayHost());
      }
      return;
    }
    _connectionStatus = _ws8889Status;
  }

  // --- Engine 1 (Port 8889) Callbacks ---

  void _handleWsConnectionChange(ConnectionStatus status) {
    if (_isDemoMode) return;
    _ws8889Status = status;
    _recomputeConnectionStatus();
    notifyListeners();

    if (status == ConnectionStatus.connected) {
      unawaited(_wsClient.fetchSpecification().then((spec) {
        if (spec != null) {
          _supportedProperties = spec;
          notifyListeners();
        }
      }));
    }
  }

  void _handleWsStateUpdate(
    String property,
    dynamic value,
    String? group,
    String? description,
  ) {
    final intVal = value is int ? value : int.tryParse('$value') ?? 0;
    _deviceStates[property] = intVal;

    // Live / Record timer tracking
    if (property == YoloProps.liveState) {
      if (intVal == 1 && _liveStartTime == null) {
        _liveStartTime = DateTime.now();
      } else if (intVal == 0) {
        _liveStartTime = null;
      }
    } else if (property == YoloProps.recordState) {
      if (intVal == 1 && _recordStartTime == null) {
        _recordStartTime = DateTime.now();
      } else if (intVal == 0) {
        _recordStartTime = null;
      }
    }

    // Source tally updates
    if (property.startsWith('preview_source_')) {
      final idx = int.tryParse(property.replaceFirst('preview_source_', ''));
      if (idx != null && idx >= 1 && idx <= _sources.length) {
        final updated = List<VideoSource>.from(_sources);
        updated[idx - 1] = updated[idx - 1].copyWith(
          tally: tallyFromInt(intVal),
          name: (description != null && description.isNotEmpty)
              ? description
              : updated[idx - 1].name,
        );
        _sources = updated;
      }
    }

    // Overlay state updates
    if (property.startsWith('Overlay_')) {
      final idx = int.tryParse(property.replaceFirst('Overlay_', ''));
      if (idx != null && idx >= 1 && idx <= _overlays.length) {
        final updated = List<OverlayItem>.from(_overlays);
        updated[idx - 1] = updated[idx - 1].copyWith(isActive: intVal == 1);
        _overlays = updated;
      }
    }

    notifyListeners();
  }

  // --- Engine 2 (Port 8887) Polling & Heartbeat ---

  void _startWebControlPolling() {
    _stopWebControlPolling();
    unawaited(refreshWebControlData());
    _webPollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(refreshWebControlData()),
    );
    // Keep YoloBox Ultra Web Control session alive every 5s to prevent 10s idle drop
    _webHeartbeatTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        if (_webClient != null && _webControlConnected && !_pollInFlight) {
          unawaited(_webClient!.heartbeat().catchError((_) => null));
        }
      },
    );
  }

  void _stopWebControlPolling() {
    _webPollTimer?.cancel();
    _webPollTimer = null;
    _webHeartbeatTimer?.cancel();
    _webHeartbeatTimer = null;
  }

  Future<void> refreshWebControlData() async {
    if (_isDemoMode || _webClient == null || _pollInFlight) return;
    _pollInFlight = true;

    try {
      final client = _webClient!;
      await client.ensureAuthenticated();

      // Sequential polling matches YoloBox Ultra's Web Control session model
      // and avoids concurrent upgrade requests invalidating the session cookie.
      final deviceStatus =
          await client.getDeviceStatus().catchError((_) => null);
      final liveStatus = await client.getLiveStatus().catchError((_) => null);
      final directors =
          await client.getDirectorList().catchError((_) => null);
      final materials =
          await client.getMaterialList().catchError((_) => null);
      final mixers = await client.getMixerList().catchError((_) => null);

      final anyOk = deviceStatus != null ||
          directors != null ||
          materials != null ||
          mixers != null;
      _webControlConnected = anyOk;
      _recomputeConnectionStatus();

      if (deviceStatus?['data'] is Map<String, dynamic>) {
        _telemetry = DeviceTelemetry.fromJson(
          deviceStatus!['data'] as Map<String, dynamic>,
        );
      }

      if (liveStatus?['data'] is Map &&
          (liveStatus!['data'] as Map)['result'] is Map) {
        final liveMap = (liveStatus['data'] as Map)['result'] as Map;
        final living = liveMap['living'] == true;
        _deviceStates[YoloProps.liveState] = living ? 1 : 0;
        if (living && liveMap['startTime'] is num) {
          _liveStartTime = DateTime.fromMillisecondsSinceEpoch(
            (liveMap['startTime'] as num).toInt(),
          );
        } else if (!living) {
          _liveStartTime = null;
        }
      }

      if (directors?['data'] is Map &&
          (directors!['data'] as Map)['result'] is List) {
        final list = (directors['data'] as Map)['result'] as List;
        final updated = List<VideoSource>.from(_sources);
        for (int i = 0; i < list.length && i < updated.length; i++) {
          final item = list[i];
          if (item is Map) {
            final rawId = item['id'];
            final id = rawId?.toString();
            final name = item['directorName']?.toString() ?? updated[i].name;
            final isSelected = item['isSelected'] == true;
            final thumbUrl = id != null
                ? client.buildSceneThumbnailUrl({'id': id})
                : null;
            updated[i] = updated[i].copyWith(
              directorId: id,
              rawDirectorId: rawId,
              name: name,
              tally: isSelected
                  ? SourceTallyState.program
                  : (updated[i].tally == SourceTallyState.program
                      ? SourceTallyState.unselected
                      : updated[i].tally),
              thumbnailUrl: thumbUrl,
            );
          }
        }
        _sources = updated;
      }

      if (materials?['data'] is Map &&
          (materials!['data'] as Map)['result'] is List) {
        final list = (materials['data'] as Map)['result'] as List;
        final updated = List<OverlayItem>.from(_overlays);
        for (int i = 0; i < list.length && i < updated.length; i++) {
          final item = list[i];
          if (item is Map) {
            final rawId = item['id'];
            final id = rawId?.toString();
            final name = item['name']?.toString() ??
                item['materialName']?.toString() ??
                id ??
                updated[i].name;
            final isSelected = item['isSelected'] == true;
            updated[i] = updated[i].copyWith(
              materialId: id,
              rawMaterialId: rawId,
              name: name,
              isActive: isSelected,
            );
          }
        }
        _overlays = updated;
      }

      if (mixers?['data'] is Map &&
          (mixers!['data'] as Map)['result'] is List) {
        final list = (mixers['data'] as Map)['result'] as List;
        _mixerChannels = list.whereType<Map>().map((item) {
          final rawId = item['id'] ?? item['mixerName'];
          final id = rawId?.toString() ?? 'ch';
          final name = item['mixerName']?.toString() ?? id;
          final rawVol = (item['volume'] is num)
              ? (item['volume'] as num).toDouble()
              : 0.7;
          final normVol = rawVol > 1.0 ? (rawVol / 100.0).clamp(0.0, 1.0) : rawVol.clamp(0.0, 1.0);
          return MixerChannel(
            id: id,
            rawId: rawId,
            name: name,
            volume: normVol,
            isSelected: item['isSelected'] != false,
            afv: item['AFV'] == true,
          );
        }).toList();
      }

      notifyListeners();
    } catch (_) {
      _webControlConnected = false;
      _recomputeConnectionStatus();
      notifyListeners();
    } finally {
      _pollInFlight = false;
    }
  }

  // --- Core Command Dispatch Helpers ---

  Future<void> _sendProperty({
    required String property,
    required int value,
    required String group,
    String description = '',
    bool optimistic = true,
  }) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('sendProperty', {
        'property': property,
        'value': value,
        'group': group,
        'description': description,
      });
      return;
    }

    if (_isDemoMode) {
      _deviceStates[property] = value;
      _appendLog('DEMO', 'Action: $property = $value ($group)');
      notifyListeners();
      return;
    }

    if (!_wsClient.isConnected) {
      _appendLog(
        'INFO',
        'Fitur "$description" memerlukan Control API (port $_controlPort). Saat ini hanya Web Control (port $_webControlPort) yang aktif di YoloBox.',
      );
      return;
    }

    if (optimistic) {
      _deviceStates[property] = value;
      notifyListeners();
    }

    final result = await _wsClient.sendAction(
      property: property,
      value: value,
      group: group,
      description: description,
    );

    if (!result.success) {
      _appendLog('WS-8889', 'Failed $property: ${result.error}', isError: true);
    }
  }

  // ===========================================================================
  // 1. VIDEO SOURCES & DIRECTOR MODE
  // ===========================================================================

  Future<void> selectVideoSource(int slotIndex) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('selectVideoSource', {'slotIndex': slotIndex});
      return;
    }
    if (slotIndex < 1 || slotIndex > _sources.length) return;
    final src = _sources[slotIndex - 1];

    if (_isDemoMode) {
      final isPvwMode = switchMethod == 0;
      _sources = _sources.map((s) {
        if (s.slotIndex == slotIndex) {
          return s.copyWith(
            tally: isPvwMode ? SourceTallyState.preview : SourceTallyState.program,
          );
        }
        if (isPvwMode && s.tally == SourceTallyState.preview) {
          return s.copyWith(tally: SourceTallyState.unselected);
        }
        if (!isPvwMode && s.tally == SourceTallyState.program) {
          return s.copyWith(tally: SourceTallyState.unselected);
        }
        return s;
      }).toList();
      _appendLog('DEMO', 'Selected ${src.name} (${isPvwMode ? 'PVW' : 'PGM'})');
      notifyListeners();
      return;
    }

    // If Control API (8889) is connected, use it first
    if (_wsClient.isConnected) {
      await _sendProperty(
        property: YoloProps.source(slotIndex),
        value: 0,
        group: YoloGroups.videoSource,
        description: src.name,
        optimistic: false,
      );
      return;
    }

    // Otherwise route directly to Web Control API (port 8887)
    if (_webClient != null && src.directorId != null) {
      _sources = _sources.map((s) {
        if (s.slotIndex == slotIndex) {
          return s.copyWith(tally: SourceTallyState.program);
        }
        if (s.tally == SourceTallyState.program) {
          return s.copyWith(tally: SourceTallyState.unselected);
        }
        return s;
      }).toList();
      notifyListeners();

      try {
        await _webClient!.sendOrder(WebControlOrders.directorChange, {
          'id': src.rawDirectorId ?? src.directorId,
          'isSelected': true,
        });
        unawaited(refreshWebControlData());
      } catch (e) {
        _appendLog('WEB-8887', 'Switch source error: $e', isError: true);
      }
    } else {
      _appendLog('INFO', 'Source ${src.name} belum memiliki ID dari YoloBox');
    }
  }

  Future<void> triggerPreviewToProgram() async {
    if (_isDemoMode) {
      final pvw = activePreviewSource;
      final pgm = activeProgramSource;
      if (pvw != null) {
        _sources = _sources.map((s) {
          if (s.slotIndex == pvw.slotIndex) {
            return s.copyWith(tally: SourceTallyState.program);
          }
          if (pgm != null && s.slotIndex == pgm.slotIndex) {
            return s.copyWith(tally: SourceTallyState.preview);
          }
          return s;
        }).toList();
      }
      _appendLog('DEMO', 'TAKE: Preview → Program');
      notifyListeners();
      return;
    }

    await _sendProperty(
      property: YoloProps.previewToProgram,
      value: 0,
      group: YoloGroups.preview,
      description: 'Preview To Program',
      optimistic: false,
    );
  }

  Future<void> setDirectorTransitionMethod(int modeIndex) async {
    await _sendProperty(
      property: YoloProps.directorTransitionMethod,
      value: modeIndex.clamp(0, 2),
      group: YoloGroups.preview,
      description: 'Director Transition Method',
    );
  }

  Future<void> setSwitchMethod(int modeIndex) async {
    await _sendProperty(
      property: YoloProps.switchMethod,
      value: modeIndex.clamp(0, 1),
      group: YoloGroups.preview,
      description: 'Switch Method',
    );
  }

  // ===========================================================================
  // 2. STREAM, RECORD & HDMI OUTPUTS
  // ===========================================================================

  Future<void> toggleGoLive() async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('toggleGoLive');
      return;
    }
    final next = isLive ? 0 : 1;
    if (_isDemoMode) {
      _deviceStates[YoloProps.liveState] = next;
      _liveStartTime = next == 1 ? DateTime.now() : null;
      _appendLog('DEMO', next == 1 ? 'LIVE STREAM STARTED' : 'LIVE STREAM STOPPED');
      notifyListeners();
      return;
    }

    if (_wsClient.isConnected) {
      await _sendProperty(
        property: YoloProps.liveState,
        value: next,
        group: YoloGroups.liveStreaming,
        description: 'Go Live/Pause Live',
      );
      _liveStartTime = next == 1 ? DateTime.now() : null;
      notifyListeners();
      return;
    }

    if (_webClient != null) {
      _deviceStates[YoloProps.liveState] = next;
      _liveStartTime = next == 1 ? DateTime.now() : null;
      notifyListeners();
      try {
        await _webClient!.sendOrder(WebControlOrders.liveStatus, {
          'status': next == 1 ? 'start' : 'stop',
        });
        unawaited(refreshWebControlData());
      } catch (e) {
        _appendLog('WEB-8887', 'Go Live error: $e', isError: true);
      }
    }
  }

  Future<void> toggleRecord() async {
    final next = isRecording ? 0 : 1;
    _recordStartTime = next == 1 ? DateTime.now() : null;
    await _sendProperty(
      property: YoloProps.recordState,
      value: next,
      group: YoloGroups.recording,
      description: 'Record/Stop Recording',
    );
  }

  Future<void> triggerProgramMax() async {
    await _sendProperty(
      property: YoloProps.previewMode,
      value: 1,
      group: YoloGroups.liveStream,
      description: 'Program Max',
    );
  }

  Future<void> setHdmiOut1Mode(int mode) async {
    await _sendProperty(
      property: YoloProps.pgmOut1,
      value: mode.clamp(0, 3),
      group: YoloGroups.preview,
      description: 'HDMI OUT1 Mode',
    );
  }

  Future<void> setHdmiOut2Mode(int mode) async {
    await _sendProperty(
      property: YoloProps.pgmOut2,
      value: mode.clamp(0, 3),
      group: YoloGroups.preview,
      description: 'HDMI OUT2 Mode',
    );
  }

  // ===========================================================================
  // 3. TRANSITIONS & FTB & AUTO-SWITCH
  // ===========================================================================

  Future<void> toggleFtb() async {
    await _sendProperty(
      property: YoloProps.ftb,
      value: isFtbActive ? 0 : 1,
      group: YoloGroups.preview,
      description: 'FTB',
    );
  }

  Future<void> setTransitionDuration(int index) async {
    await _sendProperty(
      property: YoloProps.transitionDuration,
      value: index.clamp(0, 5),
      group: YoloGroups.transitions,
      description: 'Transition Duration',
    );
  }

  Future<void> setTransitionEffect(int index) async {
    await _sendProperty(
      property: YoloProps.transitionMethod,
      value: index.clamp(0, 10),
      group: YoloGroups.transitions,
      description: 'Transition Method',
    );
  }

  Future<void> toggleAutoSwitch() async {
    await _sendProperty(
      property: YoloProps.autoSwitch,
      value: isAutoSwitchOn ? 0 : 1,
      group: YoloGroups.autoFunction,
      description: 'Auto Switch',
    );
  }

  Future<void> toggleVfa() async {
    await _sendProperty(
      property: YoloProps.vfa,
      value: isVfaOn ? 0 : 1,
      group: YoloGroups.autoFunction,
      description: 'VFA',
    );
  }

  // ===========================================================================
  // 4. OVERLAYS (1..10)
  // ===========================================================================

  Future<void> toggleOverlay(int slotIndex) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('toggleOverlay', {'slotIndex': slotIndex});
      return;
    }
    if (slotIndex < 1 || slotIndex > _overlays.length) return;
    final item = _overlays[slotIndex - 1];
    final nextActive = !item.isActive;

    final updated = List<OverlayItem>.from(_overlays);
    updated[slotIndex - 1] = item.copyWith(isActive: nextActive);
    _overlays = updated;
    notifyListeners();

    if (_isDemoMode) {
      _appendLog('DEMO', 'Overlay "${item.name}" -> ${nextActive ? 'ON' : 'OFF'}');
      return;
    }

    if (_wsClient.isConnected) {
      await _sendProperty(
        property: YoloProps.overlay(slotIndex),
        value: 0,
        group: YoloGroups.overlay,
        description: item.name,
        optimistic: false,
      );
      return;
    }

    if (_webClient != null && item.materialId != null) {
      try {
        await _webClient!.sendOrder(WebControlOrders.materialChange, {
          'id': item.rawMaterialId ?? item.materialId,
          'isSelected': nextActive,
        });
        unawaited(refreshWebControlData());
      } catch (e) {
        _appendLog('WEB-8887', 'Overlay error: $e', isError: true);
      }
    } else {
      _appendLog('INFO', 'Overlay ${item.name} belum memiliki ID dari YoloBox');
    }
  }

  // ===========================================================================
  // 5. AUDIO MIXER & BGM
  // ===========================================================================

  Future<void> toggleAudioFade() async {
    await _sendProperty(
      property: YoloProps.audioFade,
      value: isAudioFadeOn ? 0 : 1,
      group: YoloGroups.audio,
      description: 'Audio Fade',
    );
  }

  Future<void> toggleProgramAudio() async {
    await _sendProperty(
      property: YoloProps.programAudio,
      value: isProgramAudioOn ? 0 : 1,
      group: YoloGroups.audio,
      description: 'Program Audio',
    );
  }

  Future<void> adjustPgmVolume({required bool increase}) async {
    await _sendProperty(
      property: increase ? YoloProps.pgmVolumePlus : YoloProps.pgmVolumeReduce,
      value: 0,
      group: YoloGroups.audio,
      description: increase ? 'PGM Volume +' : 'PGM Volume -',
      optimistic: false,
    );
  }

  Future<void> adjustMonitorVolume({required bool increase}) async {
    await _sendProperty(
      property: increase
          ? YoloProps.monitorVolumePlus
          : YoloProps.monitorVolumeReduce,
      value: 0,
      group: YoloGroups.audio,
      description: increase ? 'Monitor Volume +' : 'Monitor Volume -',
      optimistic: false,
    );
  }

  Future<void> updateMixerChannel(
    String channelId, {
    double? volume,
    bool? isSelected,
    bool? afv,
  }) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('updateMixerChannel', {
        'channelId': channelId,
        'volume': volume,
        'isSelected': isSelected,
        'afv': afv,
      });
      return;
    }
    final idx = _mixerChannels.indexWhere((c) => c.id == channelId);
    if (idx != -1) {
      final updated = List<MixerChannel>.from(_mixerChannels);
      updated[idx] = updated[idx].copyWith(
        volume: volume,
        isSelected: isSelected,
        afv: afv,
      );
      _mixerChannels = updated;
      notifyListeners();
    }

    if (_isDemoMode) {
      _appendLog(
        'DEMO',
        'Mixer $channelId -> vol=${volume != null ? '${(volume * 100).round()}%' : '-'} on=$isSelected afv=$afv',
      );
      return;
    }

    if (_webClient == null) return;
    final dynamic rawChannelId =
        idx != -1 ? (_mixerChannels[idx].rawId ?? channelId) : channelId;
    final payload = <String, dynamic>{'id': rawChannelId};
    if (volume != null) {
      payload['volume'] = double.parse(volume.clamp(0.0, 1.0).toStringAsFixed(3));
    }
    if (isSelected != null) payload['isSelected'] = isSelected;
    if (afv != null) payload['AFV'] = afv;

    try {
      await _webClient!.sendOrder(WebControlOrders.mixerChange, payload);
    } catch (e) {
      _appendLog('WEB-8887', 'Mixer update failed: $e', isError: true);
    }
  }

  Future<void> toggleBgmPlayPause() async {
    await _sendProperty(
      property: YoloProps.bgmPlayStatus,
      value: isBgmPlaying ? 0 : 1,
      group: YoloGroups.backgroundMusic,
      description: 'Play/Pause BGM',
    );
  }

  Future<void> setBgmPlayMode(int index) async {
    await _sendProperty(
      property: YoloProps.bgmPlayMode,
      value: index.clamp(0, 3),
      group: YoloGroups.backgroundMusic,
      description: 'BGM Play Mode',
    );
  }

  Future<void> bgmNextTrack() async {
    await _sendProperty(
      property: YoloProps.bgmNextSong,
      value: 0,
      group: YoloGroups.backgroundMusic,
      description: 'Next BGM',
      optimistic: false,
    );
  }

  Future<void> bgmPrevTrack() async {
    await _sendProperty(
      property: YoloProps.bgmPrevSong,
      value: 0,
      group: YoloGroups.backgroundMusic,
      description: 'Previous BGM',
      optimistic: false,
    );
  }

  Future<void> adjustBgmVolume({required bool increase}) async {
    await _sendProperty(
      property: increase ? YoloProps.bgmVolumePlus : YoloProps.bgmVolumeMinus,
      value: 0,
      group: YoloGroups.backgroundMusic,
      description: increase ? 'BGM Volume +' : 'BGM Volume -',
      optimistic: false,
    );
  }

  // ===========================================================================
  // 6. SCOREBOARD & COMMENTS
  // ===========================================================================

  Future<void> toggleScoreboard() async {
    await _sendProperty(
      property: YoloProps.scoreboardState,
      value: isScoreboardVisible ? 0 : 1,
      group: YoloGroups.scoreboard,
      description: 'Scoreboard',
    );
  }

  Future<void> toggleScoreboardTimerVisible() async {
    await _sendProperty(
      property: YoloProps.scoreTimeState,
      value: isScoreboardTimerVisible ? 0 : 1,
      group: YoloGroups.scoreboard,
      description: 'Scoreboard Time',
    );
  }

  Future<void> toggleScoreboardTimerRun() async {
    await _sendProperty(
      property: YoloProps.timeStartPause,
      value: isScoreboardTimerRunning ? 0 : 1,
      group: YoloGroups.scoreboard,
      description: 'Time Start/Pause',
    );
  }

  Future<void> adjustTeamScore({required bool isHome, required int delta}) async {
    String prop;
    int modeValue;

    if (isHome) {
      _homeScore = (_homeScore + delta).clamp(0, 999);
      switch (delta) {
        case 1:
          prop = YoloProps.homePlus1;
          modeValue = 3;
        case 2:
          prop = YoloProps.homePlus2;
          modeValue = 4;
        case 3:
          prop = YoloProps.homePlus3;
          modeValue = 5;
        case -1:
          prop = YoloProps.homeMinus1;
          modeValue = 0;
        case -2:
          prop = YoloProps.homeMinus2;
          modeValue = 1;
        default:
          prop = YoloProps.homeMinus3;
          modeValue = 2;
      }
    } else {
      _awayScore = (_awayScore + delta).clamp(0, 999);
      switch (delta) {
        case 1:
          prop = YoloProps.awayPlus1;
          modeValue = 9;
        case 2:
          prop = YoloProps.awayPlus2;
          modeValue = 10;
        case 3:
          prop = YoloProps.awayPlus3;
          modeValue = 11;
        case -1:
          prop = YoloProps.awayMinus1;
          modeValue = 6;
        case -2:
          prop = YoloProps.awayMinus2;
          modeValue = 7;
        default:
          prop = YoloProps.awayMinus3;
          modeValue = 8;
      }
    }

    notifyListeners();
    await _sendProperty(
      property: prop,
      value: modeValue,
      group: YoloGroups.scoreboard,
      description: '${isHome ? 'Home' : 'Away'} Score ${delta > 0 ? '+$delta' : '$delta'}',
      optimistic: false,
    );
  }

  Future<void> featureComment() async {
    await _sendProperty(
      property: YoloProps.featureComment,
      value: 1,
      group: YoloGroups.comment,
      description: 'Feature The Comment',
      optimistic: false,
    );
  }

  Future<void> hideComment() async {
    await _sendProperty(
      property: YoloProps.hideComment,
      value: 0,
      group: YoloGroups.comment,
      description: 'Hide The Comment',
      optimistic: false,
    );
  }

  // ===========================================================================
  // 7. REPLAY, PTZ, LOCAL VIDEO, PDF, IMAGE, DEVICE TABS
  // ===========================================================================

  Future<void> toggleReplay() async {
    await _sendProperty(
      property: YoloProps.replayState,
      value: isReplayActive ? 0 : 1,
      group: YoloGroups.replay,
      description: 'Start/Stop Replay',
    );
  }

  Future<void> captureReplay() async {
    await _sendProperty(
      property: YoloProps.replayCapture,
      value: 0,
      group: YoloGroups.replay,
      description: 'Capture Replay',
      optimistic: false,
    );
  }

  Future<void> playLastReplay() async {
    await _sendProperty(
      property: YoloProps.playLast,
      value: 1,
      group: YoloGroups.replay,
      description: 'Play Last Replay',
      optimistic: false,
    );
  }

  Future<void> toggleMarkInOut() async {
    await _sendProperty(
      property: YoloProps.markReplay,
      value: isMarkInActive ? 0 : 1,
      group: YoloGroups.replay,
      description: 'Mark In / Out',
    );
  }

  Future<void> selectPtzPosition(int position) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('selectPtzPosition', {'position': position});
      return;
    }
    final pos = position.clamp(1, 5);
    _activePtzPreset = pos;
    notifyListeners();
    if (_ptzClient.isConfigured) {
      unawaited(_ptzClient.recallPreset(pos));
    }
    if (_isDemoMode || _wsClient.isConnected) {
      await _sendProperty(
        property: YoloProps.ptzPosition(pos),
        value: pos - 1,
        group: YoloGroups.ptz,
        description: 'PTZ Position $pos',
        optimistic: false,
      );
    }
  }

  Future<void> savePtzPreset(int position) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('savePtzPreset', {'position': position});
      return;
    }
    final pos = position.clamp(1, 5);
    _activePtzPreset = pos;
    notifyListeners();
    if (_isDemoMode) {
      _appendLog('DEMO', 'PTZ Preset $pos disimpan');
      return;
    }
    if (_ptzClient.isConfigured) {
      await _ptzClient.savePreset(pos);
    } else {
      _appendLog('PTZ', 'Isi IP Kamera PTZ (VISCA) dulu untuk menyimpan preset $pos');
    }
  }

  Future<void> configurePtzCamera({
    required String host,
    required int port,
    required ViscaTransport transport,
    String? previewUrl,
  }) async {
    _ptzClient.host = host.trim();
    _ptzClient.port = port;
    _ptzClient.transport = transport;
    if (previewUrl != null) {
      _ptzPreviewUrl = previewUrl.trim();
    }
    _appendLog('PTZ', 'PTZ Camera disimpan: ${_ptzClient.host}:${_ptzClient.port} (${transport.name})');
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsPtzHostKey, _ptzClient.host);
      await prefs.setInt(_prefsPtzPortKey, _ptzClient.port);
      await prefs.setInt(_prefsPtzTransportKey, transport.index);
      if (previewUrl != null) {
        await prefs.setString(_prefsPtzPreviewUrlKey, _ptzPreviewUrl);
      }
    } catch (_) {}
  }

  void setPtzPreviewSourceSlot(int slot) {
    _ptzPreviewSourceSlot = slot;
    notifyListeners();
  }

  /// Fetches live preview image bytes for BOTH standalone/Host phones
  /// (using authenticated Web Control session cookies) AND Relay Client phones
  /// (proxied through HP 1's `/preview` HTTP endpoint on port 8990).
  Future<Uint8List?> fetchPtzPreviewFrameBytes() async {
    if (_isDemoMode) return null;

    if (_isRelayClientMode && _relayClient.isConnected) {
      final hostIp = _relayClient.hostIp;
      final port = _relayClient.port;
      if (hostIp == null || hostIp.isEmpty) return null;

      final query = <String, String>{
        'slot': '$_ptzPreviewSourceSlot',
        '_t': '${DateTime.now().millisecondsSinceEpoch}',
      };
      if (_ptzPreviewSourceSlot == -1 && _ptzPreviewUrl.trim().isNotEmpty) {
        query['url'] = _ptzPreviewUrl.trim();
      }
      final uri = Uri(
        scheme: 'http',
        host: hostIp,
        port: port,
        path: '/preview',
        queryParameters: query,
      );
      final raw = await _simpleHttpGetBytes(uri);
      if (raw != null && raw.isNotEmpty) return Uint8List.fromList(raw);
      return null;
    }

    final bytes = await _fetchPreviewBytesForSlot(
      _ptzPreviewSourceSlot,
      _ptzPreviewUrl.trim().isNotEmpty ? _ptzPreviewUrl.trim() : null,
    );
    return bytes != null && bytes.isNotEmpty ? Uint8List.fromList(bytes) : null;
  }

  // Short-lived per-slot frame cache on Host so Relay Clients never get blank
  // frames when YoloBox Ultra briefly lags or drops a concurrent thumbnail fetch.
  final Map<String, ({List<int> bytes, DateTime fetchedAt})> _previewCache = {};

  Future<List<int>?> _fetchPreviewBytesForSlot(
    int slot,
    String? customUrl,
  ) async {
    String? targetUrl;
    bool useYoloAuth = false;

    if (slot == -1) {
      if (customUrl != null && customUrl.trim().isNotEmpty) {
        targetUrl = customUrl.trim();
      } else if (_ptzPreviewUrl.trim().isNotEmpty) {
        targetUrl = _ptzPreviewUrl.trim();
      } else if (_ptzClient.host.trim().isNotEmpty) {
        targetUrl = 'http://${_ptzClient.host.trim()}/snapshot.jpg';
      }
    } else if (slot == 0) {
      targetUrl = activeProgramSource?.thumbnailUrl ??
          (_sources.isNotEmpty ? _sources.first.thumbnailUrl : null);
      useYoloAuth = true;
    } else {
      final idx = slot - 1;
      if (idx >= 0 && idx < _sources.length) {
        targetUrl = _sources[idx].thumbnailUrl;
        useYoloAuth = true;
      }
    }

    if (targetUrl == null || targetUrl.isEmpty) return null;

    final cacheKey = '$slot|$targetUrl';
    final cached = _previewCache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) <
            const Duration(milliseconds: 800)) {
      return cached.bytes;
    }

    List<int>? fresh;
    if (useYoloAuth && _webClient != null) {
      fresh = await _webClient!.fetchImageBytes(targetUrl);
    } else {
      final sep = targetUrl.contains('?') ? '&' : '?';
      fresh = await _simpleHttpGetBytes(
        Uri.parse('$targetUrl${sep}_t=${DateTime.now().millisecondsSinceEpoch}'),
      );
    }

    if (fresh != null && fresh.isNotEmpty) {
      _previewCache[cacheKey] = (bytes: fresh, fetchedAt: DateTime.now());
      return fresh;
    }

    // Fallback to last known good frame so Relay Client preview never flickers blank!
    return cached?.bytes;
  }

  Future<List<int>?> _simpleHttpGetBytes(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 3500);
    try {
      final req = await client
          .getUrl(uri)
          .timeout(const Duration(milliseconds: 3500));
      req.headers.set('Accept', 'image/jpeg,image/png,*/*');
      final res = await req.close().timeout(const Duration(milliseconds: 3500));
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
      client.close(force: true);
    }
  }

  void setPtzPanTiltSpeed(int speed) {
    _ptzPanTiltSpeed = speed.clamp(1, 24);
    notifyListeners();
  }

  void setPtzZoomSpeed(int speed) {
    _ptzZoomSpeed = speed.clamp(0, 7);
    notifyListeners();
  }

  /// Press-and-hold PTZ arrow handler with 1-second Cruise Lock:
  /// - Hold < 1s then release -> momentary move, stops immediately on release.
  /// - Hold >= 1s -> locks continuous movement even after finger is released.
  /// - While locked, pressing any direction arrow again unlocks & sends STOP.
  void onPtzArrowPressStart(
    PtzDirection direction, {
    VoidCallback? onLocked,
  }) {
    _ptzLockTimer?.cancel();
    _ptzLockTimer = null;

    if (_ptzLockedDirection != PtzDirection.stop) {
      // Already in continuous Cruise Lock -> tap any arrow to STOP!
      _ptzLockedDirection = PtzDirection.stop;
      _suppressNextPtzRelease = true;
      _appendLog('PTZ', 'Cruise Lock dihentikan (STOP)');
      unawaited(ptzStop());
      return;
    }

    _suppressNextPtzRelease = false;
    unawaited(ptzMove(direction));

    _ptzLockTimer = Timer(const Duration(seconds: 1), () {
      if (_disposed) return;
      _ptzLockedDirection = direction;
      onLocked?.call();
      _appendLog(
        'PTZ',
        'LOCKED: ${direction.name.toUpperCase()} — terus bergerak, tekan panah lagi untuk STOP',
      );
      notifyListeners();
    });
  }

  void onPtzArrowPressEnd() {
    _ptzLockTimer?.cancel();
    _ptzLockTimer = null;

    if (_suppressNextPtzRelease) {
      _suppressNextPtzRelease = false;
      return;
    }

    // If held >= 2 seconds (Cruise Lock active), keep moving continuously!
    if (_ptzLockedDirection != PtzDirection.stop) {
      return;
    }

    unawaited(ptzStop());
  }

  Future<void> ptzMove(PtzDirection direction) async {
    _ptzActiveDirection = direction;
    if (direction == PtzDirection.stop) {
      _ptzLockedDirection = PtzDirection.stop;
    }
    notifyListeners();

    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('ptzMove', {
        'direction': direction.index,
        'speed': _ptzPanTiltSpeed,
      });
      return;
    }

    if (_isDemoMode) {
      _appendLog('DEMO', 'PTZ Move: ${direction.name.toUpperCase()} (spd $_ptzPanTiltSpeed)');
      return;
    }

    if (_ptzClient.isConfigured) {
      await _ptzClient.panTilt(
        direction,
        panSpeed: _ptzPanTiltSpeed,
        tiltSpeed: _ptzPanTiltSpeed.clamp(1, 20),
      );
    } else if (direction != PtzDirection.stop) {
      _appendLog('PTZ', 'Masukkan IP Kamera PTZ (VISCA) untuk kontrol panah arah');
    }
  }

  Future<void> ptzStop() => ptzMove(PtzDirection.stop);

  Future<void> ptzHome() async {
    _ptzLockTimer?.cancel();
    _ptzLockTimer = null;
    _ptzLockedDirection = PtzDirection.stop;
    _ptzActiveDirection = PtzDirection.stop;
    notifyListeners();

    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('ptzHome');
      return;
    }
    if (_isDemoMode) {
      _appendLog('DEMO', 'PTZ HOME');
      return;
    }
    if (_ptzClient.isConfigured) {
      await _ptzClient.home();
    } else {
      _appendLog('PTZ', 'Masukkan IP Kamera PTZ (VISCA) untuk tombol HOME');
    }
  }

  Future<void> ptzZoom(PtzZoomAction action) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('ptzZoom', {
        'action': action.index,
        'speed': _ptzZoomSpeed,
      });
      return;
    }
    if (_isDemoMode) {
      _appendLog('DEMO', 'PTZ Zoom: ${action.name.toUpperCase()} (spd $_ptzZoomSpeed)');
      return;
    }
    if (_ptzClient.isConfigured) {
      await _ptzClient.zoom(action, speed: _ptzZoomSpeed);
    } else if (action != PtzZoomAction.stop) {
      _appendLog('PTZ', 'Masukkan IP Kamera PTZ (VISCA) untuk Zoom In/Out');
    }
  }

  // ===========================================================================
  // 8. MULTI-HP RELAY (HOST / CLIENT) — 2+ HP KONTROL 1 YOLOBOX BERSAMAAN
  // ===========================================================================

  Future<bool> startRelayHost({int port = MultiPhoneRelayServer.defaultPort}) async {
    if (_isRelayClientMode) {
      await disconnectRelayClient();
    }
    _localWifiIp = await LanScanner.getLocalIpv4();
    final ok = await _relayServer.start(port: port);
    notifyListeners();
    return ok;
  }

  Future<void> stopRelayHost() async {
    await _relayServer.stop();
    notifyListeners();
  }

  Future<bool> connectRelayClient(
    String hostIp, {
    int port = MultiPhoneRelayServer.defaultPort,
  }) async {
    await stopRelayHost();
    await disconnect();
    _isRelayClientMode = true;
    _host = hostIp.trim();
    notifyListeners();
    final ok = await _relayClient.connect(hostIp, port: port);
    if (!ok) {
      _isRelayClientMode = false;
      _recomputeConnectionStatus();
      notifyListeners();
    }
    return ok;
  }

  Future<void> disconnectRelayClient() async {
    _isRelayClientMode = false;
    _relayClientConnected = false;
    await _relayClient.disconnect();
    _recomputeConnectionStatus();
    notifyListeners();
  }

  Map<String, dynamic> _buildRelaySnapshot() {
    return {
      'host': _host,
      'deviceStates': _deviceStates,
      'homeScore': _homeScore,
      'awayScore': _awayScore,
      'activePtzPreset': _activePtzPreset,
      'activeDeviceTab': _activeDeviceTab,
      'sources': _sources
          .map((s) => {
                'slotIndex': s.slotIndex,
                'directorId': s.directorId,
                'name': s.name,
                'tally': s.tally.index,
                'thumbnailUrl': s.thumbnailUrl,
              })
          .toList(),
      'overlays': _overlays
          .map((o) => {
                'slotIndex': o.slotIndex,
                'materialId': o.materialId,
                'name': o.name,
                'isActive': o.isActive,
              })
          .toList(),
      'mixerChannels': _mixerChannels
          .map((m) => {
                'id': m.id,
                'name': m.name,
                'volume': m.volume,
                'isSelected': m.isSelected,
                'afv': m.afv,
              })
          .toList(),
      'telemetry': {
        'deviceName': _telemetry.deviceName,
        'serialNumber': _telemetry.serialNumber,
        'firmwareVersion': _telemetry.firmwareVersion,
        'softwareVersion': _telemetry.softwareVersion,
        'battery': _telemetry.battery,
        'bitrate': _telemetry.bitrate,
        'fps': _telemetry.fps,
        'cpu': _telemetry.cpu,
        'memory': _telemetry.memory,
        'temperature': _telemetry.temperature,
        'upTime': _telemetry.uptime,
        'wifi': {
          'ssid': _telemetry.wifiSsid,
          'ipv4Address': _telemetry.wifiIpv4,
        },
      },
    };
  }

  void _applyRelaySnapshot(Map<String, dynamic> data) {
    if (data['deviceStates'] is Map) {
      _deviceStates
        ..clear()
        ..addAll((data['deviceStates'] as Map).map(
          (k, v) => MapEntry(k.toString(), v is int ? v : int.tryParse('$v') ?? 0),
        ));
    }
    if (data['homeScore'] is int) _homeScore = data['homeScore'] as int;
    if (data['awayScore'] is int) _awayScore = data['awayScore'] as int;
    if (data['activePtzPreset'] is int) {
      _activePtzPreset = data['activePtzPreset'] as int;
    }
    if (data['activeDeviceTab'] is int) {
      _activeDeviceTab = data['activeDeviceTab'] as int;
    }

    if (data['sources'] is List) {
      final relayHostIp = _relayClient.hostIp;
      final relayPort = _relayClient.port;
      _sources = (data['sources'] as List).whereType<Map>().map((s) {
        final tallyIdx = (s['tally'] is int) ? s['tally'] as int : 0;
        final slotIndex = (s['slotIndex'] as int?) ?? 1;
        final origThumb = s['thumbnailUrl']?.toString();
        final proxiedThumb = (origThumb != null &&
                origThumb.isNotEmpty &&
                relayHostIp != null &&
                relayHostIp.isNotEmpty)
            ? 'http://$relayHostIp:$relayPort/preview?slot=$slotIndex'
            : origThumb;
        return VideoSource(
          slotIndex: slotIndex,
          directorId: s['directorId']?.toString(),
          name: s['name']?.toString() ?? 'Source',
          tally: SourceTallyState.values[
              tallyIdx.clamp(0, SourceTallyState.values.length - 1)],
          thumbnailUrl: proxiedThumb,
        );
      }).toList();
    }

    if (data['overlays'] is List) {
      _overlays = (data['overlays'] as List).whereType<Map>().map((o) {
        return OverlayItem(
          slotIndex: (o['slotIndex'] as int?) ?? 1,
          materialId: o['materialId']?.toString(),
          name: o['name']?.toString() ?? 'Overlay',
          isActive: o['isActive'] == true,
        );
      }).toList();
    }

    if (data['mixerChannels'] is List) {
      _mixerChannels = (data['mixerChannels'] as List).whereType<Map>().map((m) {
        return MixerChannel(
          id: m['id']?.toString() ?? 'ch',
          name: m['name']?.toString() ?? 'Channel',
          volume: (m['volume'] is num) ? (m['volume'] as num).toDouble() : 0.7,
          isSelected: m['isSelected'] != false,
          afv: m['afv'] == true,
        );
      }).toList();
    }

    if (data['telemetry'] is Map<String, dynamic>) {
      _telemetry = DeviceTelemetry.fromJson(
        data['telemetry'] as Map<String, dynamic>,
      );
    }

    notifyListeners();
  }

  Future<void> _handleRelayCommand(
    String command,
    Map<String, dynamic> args,
  ) async {
    switch (command) {
      case 'selectVideoSource':
        await selectVideoSource((args['slotIndex'] as int?) ?? 1);
      case 'toggleGoLive':
        await toggleGoLive();
      case 'toggleOverlay':
        await toggleOverlay((args['slotIndex'] as int?) ?? 1);
      case 'updateMixerChannel':
        await updateMixerChannel(
          args['channelId']?.toString() ?? '',
          volume: (args['volume'] is num) ? (args['volume'] as num).toDouble() : null,
          isSelected: args['isSelected'] is bool ? args['isSelected'] as bool : null,
          afv: args['afv'] is bool ? args['afv'] as bool : null,
        );
      case 'switchDeviceTab':
        await switchDeviceTab((args['tabId'] as int?) ?? 1);
      case 'selectPtzPosition':
        await selectPtzPosition((args['position'] as int?) ?? 1);
      case 'savePtzPreset':
        await savePtzPreset((args['position'] as int?) ?? 1);
      case 'ptzMove':
        final dirIdx = (args['direction'] as int?) ?? PtzDirection.stop.index;
        if (args['speed'] is int) _ptzPanTiltSpeed = (args['speed'] as int).clamp(1, 24);
        await ptzMove(PtzDirection.values[
            dirIdx.clamp(0, PtzDirection.values.length - 1)]);
      case 'ptzHome':
        await ptzHome();
      case 'ptzZoom':
        final actIdx = (args['action'] as int?) ?? PtzZoomAction.stop.index;
        if (args['speed'] is int) _ptzZoomSpeed = (args['speed'] as int).clamp(0, 7);
        await ptzZoom(PtzZoomAction.values[
            actIdx.clamp(0, PtzZoomAction.values.length - 1)]);
      case 'sendProperty':
        await _sendProperty(
          property: args['property']?.toString() ?? '',
          value: (args['value'] as int?) ?? 0,
          group: args['group']?.toString() ?? '',
          description: args['description']?.toString() ?? '',
        );
    }
  }

  Future<void> toggleLocalVideo() async {
    await _sendProperty(
      property: YoloProps.localVideo,
      value: isLocalVideoPlaying ? 0 : 1,
      group: YoloGroups.localVideo,
      description: 'Play/Pause Local Video',
    );
  }

  Future<void> pdfNavigate({required bool next}) async {
    await _sendProperty(
      property: YoloProps.pdfMode,
      value: next ? 1 : 0,
      group: YoloGroups.liveStream,
      description: next ? 'PDF Next Page' : 'PDF Last Page',
      optimistic: false,
    );
  }

  Future<void> imageNavigate({required bool next}) async {
    await _sendProperty(
      property: next ? YoloProps.imagesNext : YoloProps.imagesLast,
      value: 0,
      group: YoloGroups.liveStream,
      description: next ? 'Image Next Page' : 'Image Last Page',
      optimistic: false,
    );
  }

  Future<void> switchDeviceTab(int tabId) async {
    if (_isRelayClientMode && _relayClient.isConnected) {
      _relayClient.sendCommand('switchDeviceTab', {'tabId': tabId});
      return;
    }
    _activeDeviceTab = tabId;
    notifyListeners();
    if (_isDemoMode || _wsClient.isConnected) {
      await _sendProperty(
        property: YoloProps.menuSwitch,
        value: tabId,
        group: YoloGroups.menu,
        description: 'Switch Device Tab $tabId',
        optimistic: false,
      );
      return;
    }
    if (_webClient != null) {
      try {
        await _webClient!.sendOrder(WebControlOrders.tabChange, {'id': tabId});
      } catch (e) {
        _appendLog('WEB-8887', 'Tab switch error: $e', isError: true);
      }
    }
  }

  // --- Logs ---

  void _appendLog(String source, String message, {bool isError = false}) {
    _logs.insert(
      0,
      ProtocolLogEntry(
        timestamp: DateTime.now(),
        source: source,
        message: message,
        isError: isError,
      ),
    );
    if (_logs.length > 100) {
      _logs.removeRange(100, _logs.length);
    }
    notifyListeners();
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ptzLockTimer?.cancel();
    _clockTimer?.cancel();
    _stopWebControlPolling();
    unawaited(_relayServer.stop());
    unawaited(_relayClient.disconnect());
    unawaited(_wsClient.dispose());
    super.dispose();
  }
}
