import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../protocol/yolobox_constants.dart';
import '../../services/visca_ptz_client.dart';
import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

class ProductionTab extends StatefulWidget {
  final YoloBoxController controller;

  const ProductionTab({super.key, required this.controller});

  @override
  State<ProductionTab> createState() => _ProductionTabState();
}

class _ProductionTabState extends State<ProductionTab> {
  late final TextEditingController _ptzIpCtrl;
  late final TextEditingController _ptzPortCtrl;
  late final TextEditingController _ptzPreviewUrlCtrl;
  late ViscaTransport _ptzTransport;
  bool _showPtzSettings = false;

  @override
  void initState() {
    super.initState();
    _ptzIpCtrl = TextEditingController(text: widget.controller.ptzHost);
    _ptzPortCtrl = TextEditingController(text: '${widget.controller.ptzPort}');
    _ptzPreviewUrlCtrl = TextEditingController(
      text: widget.controller.ptzPreviewUrl,
    );
    _ptzTransport = widget.controller.ptzTransport;
  }

  @override
  void dispose() {
    _ptzIpCtrl.dispose();
    _ptzPortCtrl.dispose();
    _ptzPreviewUrlCtrl.dispose();
    super.dispose();
  }

  void _savePtzConfig() {
    final port = int.tryParse(_ptzPortCtrl.text.trim()) ?? 52381;
    widget.controller.configurePtzCamera(
      host: _ptzIpCtrl.text.trim(),
      port: port,
      transport: _ptzTransport,
      previewUrl: _ptzPreviewUrlCtrl.text.trim(),
    );
    setState(() => _showPtzSettings = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Konfigurasi kamera PTZ (VISCA & Preview) disimpan')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

        final ptzCard = StudioCard(
          borderColor: BroadcastColors.purpleAccent.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                icon: Icons.control_camera_rounded,
                title: 'PTZ Camera Control',
                subtitle: controller.isPtzConfigured
                    ? 'VISCA: ${controller.ptzHost}:${controller.ptzPort} · Tahan panah untuk geser'
                    : 'Tahan panah arah & zoom (set IP kamera PTZ di ikon gear)',
                iconColor: BroadcastColors.purpleAccent,
                trailing: IconButton(
                  tooltip: 'Setting IP Kamera PTZ (VISCA)',
                  icon: Icon(
                    _showPtzSettings ? Icons.close_rounded : Icons.settings_rounded,
                    size: 20,
                    color: BroadcastColors.purpleAccent,
                  ),
                  onPressed: () {
                    setState(() {
                      if (!_showPtzSettings) {
                        _ptzIpCtrl.text = controller.ptzHost;
                        _ptzPortCtrl.text = '${controller.ptzPort}';
                        _ptzPreviewUrlCtrl.text = controller.ptzPreviewUrl;
                        _ptzTransport = controller.ptzTransport;
                      }
                      _showPtzSettings = !_showPtzSettings;
                    });
                  },
                ),
              ),
              if (_showPtzSettings) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: BroadcastColors.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: BroadcastColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'VISCA over IP Camera & Preview Setup',
                        style: TextStyle(
                          color: BroadcastColors.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _ptzIpCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'PTZ Camera IP',
                                hintText: '192.168.2.170',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _ptzPortCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Port',
                                hintText: '52381',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _ptzPreviewUrlCtrl,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Direct PTZ Snapshot URL (opsional)',
                          hintText: 'http://192.168.2.170/snapshot.jpg',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('UDP Sony (52381)'),
                            selected: _ptzTransport == ViscaTransport.udpSonyHeader,
                            onSelected: (_) => setState(() {
                              _ptzTransport = ViscaTransport.udpSonyHeader;
                              _ptzPortCtrl.text = '52381';
                            }),
                          ),
                          ChoiceChip(
                            label: const Text('UDP Raw (1259)'),
                            selected: _ptzTransport == ViscaTransport.udpRaw,
                            onSelected: (_) => setState(() {
                              _ptzTransport = ViscaTransport.udpRaw;
                              _ptzPortCtrl.text = '1259';
                            }),
                          ),
                          ChoiceChip(
                            label: const Text('TCP (5678)'),
                            selected: _ptzTransport == ViscaTransport.tcpRaw,
                            onSelected: (_) => setState(() {
                              _ptzTransport = ViscaTransport.tcpRaw;
                              _ptzPortCtrl.text = '5678';
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: BroadcastColors.purpleAccent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _savePtzConfig,
                          icon: const Icon(Icons.save_rounded, size: 18),
                          label: const Text('Simpan Konfigurasi PTZ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // LIVE VIDEO PREVIEW MONITOR RIGHT ABOVE THE PTZ D-PAD
              _PtzLivePreviewMonitor(controller: controller),
              const SizedBox(height: 12),

              // Directional Arrow D-Pad + Zoom Controls
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 3x3 8-Way PTZ Directional Arrow D-Pad
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: 204,
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _PtzArrowKey(
                                    icon: Icons.north_west_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.upLeft,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.upLeft,
                                    isDiagonal: true,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.upLeft,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                  const SizedBox(width: 6),
                                  _PtzArrowKey(
                                    icon: Icons.keyboard_arrow_up_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.up,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.up,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.up,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                  const SizedBox(width: 6),
                                  _PtzArrowKey(
                                    icon: Icons.north_east_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.upRight,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.upRight,
                                    isDiagonal: true,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.upRight,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _PtzArrowKey(
                                    icon: Icons.keyboard_arrow_left_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.left,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.left,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.left,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                  const SizedBox(width: 6),
                                  // Center HOME / STOP button
                                  Material(
                                    color: controller.isPtzDirectionLocked
                                        ? BroadcastColors.warningAmber
                                            .withValues(alpha: 0.28)
                                        : BroadcastColors.purpleAccent
                                            .withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        HapticFeedback.mediumImpact();
                                        if (controller.isPtzDirectionLocked) {
                                          controller.ptzStop();
                                        } else {
                                          controller.ptzHome();
                                        }
                                      },
                                      child: Container(
                                        width: 62,
                                        height: 56,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: controller.isPtzDirectionLocked
                                                ? BroadcastColors.warningAmber
                                                : BroadcastColors.purpleAccent,
                                            width: 1.4,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              controller.isPtzDirectionLocked
                                                  ? Icons.stop_rounded
                                                  : Icons.home_rounded,
                                              size: 18,
                                              color: controller.isPtzDirectionLocked
                                                  ? BroadcastColors.warningAmber
                                                  : BroadcastColors.textPrimary,
                                            ),
                                            Text(
                                              controller.isPtzDirectionLocked
                                                  ? 'STOP'
                                                  : 'HOME',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w900,
                                                color: controller.isPtzDirectionLocked
                                                    ? BroadcastColors.warningAmber
                                                    : BroadcastColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  _PtzArrowKey(
                                    icon: Icons.keyboard_arrow_right_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.right,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.right,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.right,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _PtzArrowKey(
                                    icon: Icons.south_west_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.downLeft,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.downLeft,
                                    isDiagonal: true,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.downLeft,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                  const SizedBox(width: 6),
                                  _PtzArrowKey(
                                    icon: Icons.keyboard_arrow_down_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.down,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.down,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.down,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                  const SizedBox(width: 6),
                                  _PtzArrowKey(
                                    icon: Icons.south_east_rounded,
                                    isActive: controller.ptzActiveDirection ==
                                        PtzDirection.downRight,
                                    isLocked: controller.ptzLockedDirection ==
                                        PtzDirection.downRight,
                                    isDiagonal: true,
                                    onPressStart: () =>
                                        controller.onPtzArrowPressStart(
                                      PtzDirection.downRight,
                                      onLocked: HapticFeedback.heavyImpact,
                                    ),
                                    onPressEnd: controller.onPtzArrowPressEnd,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Zoom In / Zoom Out Column
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        _PtzZoomButton(
                          label: 'ZOOM IN',
                          sublabel: 'Tele (+)',
                          icon: Icons.zoom_in_rounded,
                          onPressStart: () =>
                              controller.ptzZoom(PtzZoomAction.zoomIn),
                          onPressEnd: () =>
                              controller.ptzZoom(PtzZoomAction.stop),
                        ),
                        const SizedBox(height: 10),
                        _PtzZoomButton(
                          label: 'ZOOM OUT',
                          sublabel: 'Wide (−)',
                          icon: Icons.zoom_out_rounded,
                          onPressStart: () =>
                              controller.ptzZoom(PtzZoomAction.zoomOut),
                          onPressEnd: () =>
                              controller.ptzZoom(PtzZoomAction.stop),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Speed Slider
              Row(
                children: [
                  const Text(
                    'Pan/Tilt Speed',
                    style: TextStyle(
                      color: BroadcastColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 24,
                      divisions: 23,
                      value: controller.ptzPanTiltSpeed.toDouble(),
                      activeColor: BroadcastColors.purpleAccent,
                      onChanged: (v) =>
                          controller.setPtzPanTiltSpeed(v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 26,
                    child: Text(
                      '${controller.ptzPanTiltSpeed}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: BroadcastColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),
              const Text(
                'Presets (Tap = Recall · Tahan = Save VISCA)',
                style: TextStyle(
                  color: BroadcastColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: List.generate(5, (i) {
                  final pos = i + 1;
                  final active = controller.activePtzPreset == pos;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < 4 ? 7 : 0),
                      child: GestureDetector(
                        onLongPress: () {
                          HapticFeedback.heavyImpact();
                          controller.savePtzPreset(pos);
                        },
                        child: TactilePad(
                          label: 'P$pos',
                          subtitle: 'Preset',
                          isActive: active,
                          activeColor: BroadcastColors.purpleAccent,
                          minHeight: 54,
                          onTap: () => controller.selectPtzPosition(pos),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );

        final replayCard = StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                icon: Icons.replay_10_rounded,
                title: 'Multicam Replay 2.0',
                subtitle: 'Instant replay, capture highlight, dan Mark In / Out',
                iconColor: BroadcastColors.warningAmber,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TactilePad(
                      label: controller.isReplayActive
                          ? 'Stop Replay'
                          : 'Start Replay',
                      subtitle: controller.isReplayActive ? 'PLAYING' : 'STANDBY',
                      icon: controller.isReplayActive
                          ? Icons.stop_rounded
                          : Icons.play_circle_outline_rounded,
                      isActive: controller.isReplayActive,
                      activeColor: BroadcastColors.warningAmber,
                      onTap: controller.toggleReplay,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TactilePad(
                      label: 'Capture Replay',
                      subtitle: 'Save Clip',
                      icon: Icons.fiber_smart_record_rounded,
                      activeColor: BroadcastColors.tallyProgram,
                      onTap: controller.captureReplay,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TactilePad(
                      label: 'Play Last',
                      subtitle: 'Instant Clip',
                      icon: Icons.fast_rewind_rounded,
                      onTap: controller.playLastReplay,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TactilePad(
                      label: controller.isMarkInActive ? 'Mark Out' : 'Mark In',
                      subtitle: controller.isMarkInActive ? 'MARKING...' : 'Set Range',
                      icon: Icons.bookmark_border_rounded,
                      isActive: controller.isMarkInActive,
                      activeColor: BroadcastColors.accentCyan,
                      onTap: controller.toggleMarkInOut,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        final mediaCard = StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                icon: Icons.perm_media_rounded,
                title: 'Local Video, PDF & Image Slides',
                subtitle: 'Kontrol playback video SD Card, slide PDF, dan galeri gambar',
                iconColor: BroadcastColors.accentCyan,
              ),
              const SizedBox(height: 12),
              TactilePad(
                label: controller.isLocalVideoPlaying
                    ? 'Pause Local Video'
                    : 'Play Local Video',
                subtitle: controller.isLocalVideoPlaying ? 'PLAYING' : 'PAUSED',
                icon: controller.isLocalVideoPlaying
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_filled_rounded,
                isActive: controller.isLocalVideoPlaying,
                activeColor: BroadcastColors.tallyMulti,
                onTap: controller.toggleLocalVideo,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TactilePad(
                      label: 'PDF Prev',
                      icon: Icons.chevron_left_rounded,
                      onTap: () => controller.pdfNavigate(next: false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TactilePad(
                      label: 'PDF Next',
                      icon: Icons.chevron_right_rounded,
                      onTap: () => controller.pdfNavigate(next: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TactilePad(
                      label: 'Image Prev',
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: () => controller.imageNavigate(next: false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TactilePad(
                      label: 'Image Next',
                      icon: Icons.arrow_forward_ios_rounded,
                      onTap: () => controller.imageNavigate(next: true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

        final deviceTabCard = StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                icon: Icons.tablet_android_rounded,
                title: 'YoloBox Ultra Screen Tab',
                subtitle: 'Ganti tab menu yang tampil di layar fisik YoloBox Ultra',
                iconColor: BroadcastColors.tallyPreview,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: YoloLabels.deviceTabs.entries.map((entry) {
                  final selected = controller.activeDeviceTab == entry.key;
                  return TactilePad(
                    label: entry.value,
                    isActive: selected,
                    activeColor: BroadcastColors.tallyPreview,
                    minHeight: 44,
                    onTap: () => controller.switchDeviceTab(entry.key),
                  );
                }).toList(),
              ),
            ],
          ),
        );

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (isWide) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: ptzCard),
                  const SizedBox(width: 12),
                  Expanded(child: replayCard),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: mediaCard),
                  const SizedBox(width: 12),
                  Expanded(child: deviceTabCard),
                ],
              ),
            ] else ...[
              ptzCard,
              const SizedBox(height: 12),
              replayCard,
              const SizedBox(height: 12),
              mediaCard,
              const SizedBox(height: 12),
              deviceTabCard,
            ],
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }
}

/// Live 16:9 PTZ Camera Video Preview Monitor placed directly above the D-Pad.
/// Supports gapless auto-refreshing frames from YoloBox Ultra (port 8080) or
/// a direct PTZ Camera HTTP Snapshot URL, plus an interactive Demo viewfinder.
class _PtzLivePreviewMonitor extends StatefulWidget {
  final YoloBoxController controller;

  const _PtzLivePreviewMonitor({required this.controller});

  @override
  State<_PtzLivePreviewMonitor> createState() => _PtzLivePreviewMonitorState();
}

class _PtzLivePreviewMonitorState extends State<_PtzLivePreviewMonitor> {
  Timer? _refreshTimer;
  Uint8List? _frameBytes;
  bool _previewPlaying = true;
  bool _fetching = false;
  bool _lastFetchFailed = false;

  @override
  void initState() {
    super.initState();
    _startPreviewTimer();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _startPreviewTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
      const Duration(milliseconds: 600),
      (_) => unawaited(_fetchNextFrame()),
    );
  }

  Future<void> _fetchNextFrame() async {
    if (!_previewPlaying || _fetching || !mounted) return;
    if (widget.controller.isDemoMode) return;

    _fetching = true;
    try {
      final bytes = await widget.controller.fetchPtzPreviewFrameBytes();
      if (!mounted) return;
      if (bytes != null && bytes.isNotEmpty) {
        setState(() {
          _frameBytes = bytes;
          _lastFetchFailed = false;
        });
      } else {
        setState(() => _lastFetchFailed = true);
      }
    } catch (_) {
      if (mounted) setState(() => _lastFetchFailed = true);
    } finally {
      _fetching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final selectedSlot = ctrl.ptzPreviewSourceSlot;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Preview Source Bar
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: (_previewPlaying && (ctrl.isConnected || ctrl.isPtzConfigured))
                    ? BroadcastColors.tallyProgram.withValues(alpha: 0.2)
                    : BroadcastColors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: (_previewPlaying && (ctrl.isConnected || ctrl.isPtzConfigured))
                      ? BroadcastColors.tallyProgram
                      : BroadcastColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.videocam_rounded,
                    size: 12,
                    color: _previewPlaying
                        ? BroadcastColors.tallyProgram
                        : BroadcastColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _previewPlaying ? 'LIVE PREVIEW' : 'PAUSED',
                    style: TextStyle(
                      color: _previewPlaying
                          ? BroadcastColors.textPrimary
                          : BroadcastColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: BroadcastColors.bg,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: BroadcastColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    dropdownColor: BroadcastColors.surfaceElevated,
                    value: selectedSlot,
                    style: const TextStyle(
                      color: BroadcastColors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                    items: [
                      const DropdownMenuItem<int>(
                        value: 0,
                        child: Text('YoloBox: Active Program (PGM)'),
                      ),
                      ...ctrl.sources.map(
                        (s) => DropdownMenuItem<int>(
                          value: s.slotIndex,
                          child: Text('YoloBox IN ${s.slotIndex}: ${s.name}'),
                        ),
                      ),
                      const DropdownMenuItem<int>(
                        value: -1,
                        child: Text('Direct PTZ Camera URL'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _frameBytes = null;
                          _lastFetchFailed = false;
                        });
                        ctrl.setPtzPreviewSourceSlot(val);
                      }
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: _previewPlaying ? 'Pause Preview' : 'Resume Preview',
              icon: Icon(
                _previewPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 20,
                color: BroadcastColors.accentCyan,
              ),
              onPressed: () => setState(() => _previewPlaying = !_previewPlaying),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // 16:9 Viewfinder Frame
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF06080D),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: ctrl.ptzActiveDirection != PtzDirection.stop
                    ? BroadcastColors.purpleAccent
                    : BroadcastColors.border,
                width: ctrl.ptzActiveDirection != PtzDirection.stop ? 1.8 : 1,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (ctrl.isDemoMode)
                  _DemoPtzViewfinder(
                    direction: ctrl.ptzActiveDirection,
                    preset: ctrl.activePtzPreset,
                  )
                else if (_frameBytes != null)
                  Image.memory(
                    _frameBytes!,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                else
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _lastFetchFailed
                                ? Icons.videocam_off_outlined
                                : Icons.live_tv_rounded,
                            size: 30,
                            color: BroadcastColors.textMuted,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _lastFetchFailed
                                ? 'Menunggu frame preview kamera...\nPastikan YoloBox (port 8080) atau Snapshot URL kamera aktif.'
                                : 'PTZ Camera Live Preview\nPilih input YoloBox atau isi Snapshot URL di ikon gear (⚙)',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: BroadcastColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Subtle Broadcast Crosshair Overlay
                IgnorePointer(
                  child: Center(
                    child: Icon(
                      Icons.add_rounded,
                      size: 22,
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                ),

                // Active movement / Cruise Lock / preset HUD badge
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: ctrl.isPtzDirectionLocked
                          ? BroadcastColors.warningAmber.withValues(alpha: 0.9)
                          : Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      ctrl.isPtzDirectionLocked
                          ? 'LOCKED: ${ctrl.ptzLockedDirection.name.toUpperCase()} · TEKAN PANAH UNTUK STOP'
                          : ctrl.ptzActiveDirection != PtzDirection.stop
                              ? 'MOVING: ${ctrl.ptzActiveDirection.name.toUpperCase()} · TAHAN 1s LOCK'
                              : 'PRESET P${ctrl.activePtzPreset} · SPD ${ctrl.ptzPanTiltSpeed}',
                      style: TextStyle(
                        color: ctrl.isPtzDirectionLocked
                            ? Colors.black
                            : BroadcastColors.textPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoPtzViewfinder extends StatelessWidget {
  final PtzDirection direction;
  final int preset;

  const _DemoPtzViewfinder({
    required this.direction,
    required this.preset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0xFF1F2A44), Color(0xFF0A0F1A)],
          radius: 0.9,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_rounded,
              color: BroadcastColors.accentCyan,
              size: 30,
            ),
            const SizedBox(height: 4),
            Text(
              'DEMO PTZ CAM · PRESET P$preset',
              style: const TextStyle(
                color: BroadcastColors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            Text(
              direction == PtzDirection.stop
                  ? 'Tahan panah 1 detik untuk Cruise Lock'
                  : 'PAN/TILT → ${direction.name.toUpperCase()}',
              style: const TextStyle(
                color: BroadcastColors.accentCyan,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PtzArrowKey extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final bool isLocked;
  final bool isDiagonal;
  final VoidCallback onPressStart;
  final VoidCallback onPressEnd;

  const _PtzArrowKey({
    required this.icon,
    required this.isActive,
    this.isLocked = false,
    this.isDiagonal = false,
    required this.onPressStart,
    required this.onPressEnd,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = isLocked
        ? BroadcastColors.warningAmber
        : BroadcastColors.purpleAccent;
    final highlighted = isActive || isLocked;

    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        onPressStart();
      },
      onTapUp: (_) => onPressEnd(),
      onTapCancel: onPressEnd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: 62,
        height: 56,
        decoration: BoxDecoration(
          color: highlighted
              ? activeColor.withValues(alpha: 0.35)
              : BroadcastColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted ? activeColor : BroadcastColors.border,
            width: highlighted ? 1.8 : 1,
          ),
        ),
        child: Icon(
          icon,
          size: isDiagonal ? 20 : 30,
          color: highlighted
              ? Colors.white
              : (isDiagonal
                  ? BroadcastColors.textMuted
                  : BroadcastColors.textPrimary),
        ),
      ),
    );
  }
}

class _PtzZoomButton extends StatefulWidget {
  final String label;
  final String sublabel;
  final IconData icon;
  final VoidCallback onPressStart;
  final VoidCallback onPressEnd;

  const _PtzZoomButton({
    required this.label,
    required this.sublabel,
    required this.icon,
    required this.onPressStart,
    required this.onPressEnd,
  });

  @override
  State<_PtzZoomButton> createState() => _PtzZoomButtonState();
}

class _PtzZoomButtonState extends State<_PtzZoomButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _pressed = true);
        widget.onPressStart();
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onPressEnd();
      },
      onTapCancel: () {
        setState(() => _pressed = false);
        widget.onPressEnd();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: double.infinity,
        height: 82,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _pressed
              ? BroadcastColors.accentCyan.withValues(alpha: 0.3)
              : BroadcastColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _pressed
                ? BroadcastColors.accentCyan
                : BroadcastColors.border,
            width: _pressed ? 1.6 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              widget.icon,
              size: 24,
              color: _pressed
                  ? BroadcastColors.accentCyan
                  : BroadcastColors.textPrimary,
            ),
            const SizedBox(height: 4),
            Text(
              widget.label,
              style: const TextStyle(
                color: BroadcastColors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              widget.sublabel,
              style: const TextStyle(
                color: BroadcastColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
