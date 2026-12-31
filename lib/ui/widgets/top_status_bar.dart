import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/yolobox_models.dart';
import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

/// Persistent top broadcast status & quick-action bar (GO LIVE, REC, FTB, Telemetry).
class TopStatusBar extends StatelessWidget {
  final YoloBoxController controller;
  final VoidCallback onTapConnection;

  const TopStatusBar({
    super.key,
    required this.controller,
    required this.onTapConnection,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final brandPill = InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTapConnection,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: BroadcastColors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _statusColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: _statusColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _statusColor.withValues(alpha: 0.6),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'YoloControl Ultra',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: BroadcastColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  Text(
                    _statusSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final ftbButton = _QuickActionButton(
      label: 'FTB',
      isActive: controller.isFtbActive,
      activeColor: BroadcastColors.warningAmber,
      icon: Icons.tonality_rounded,
      onTap: () => controller.toggleFtb(),
    );

    final recButton = _QuickActionButton(
      label: controller.isRecording
          ? formatDurationHms(controller.recordElapsed)
          : 'REC',
      isActive: controller.isRecording,
      activeColor: BroadcastColors.tallyProgram,
      icon: Icons.fiber_manual_record_rounded,
      onTap: () => controller.toggleRecord(),
    );

    final liveButton = _QuickActionButton(
      label: controller.isLive
          ? 'LIVE ${formatDurationHms(controller.liveElapsed)}'
          : 'GO LIVE',
      isActive: controller.isLive,
      activeColor: BroadcastColors.tallyProgram,
      icon: Icons.sensors_rounded,
      emphasize: true,
      onTap: () => _confirmLiveToggle(context),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: BroadcastColors.surface,
        border: Border(
          bottom: BorderSide(color: BroadcastColors.borderSubtle),
        ),
      ),
      child: isWide
          ? Row(
              children: [
                brandPill,
                const SizedBox(width: 12),
                Expanded(child: _TelemetryStrip(telemetry: controller.telemetry)),
                const SizedBox(width: 8),
                ftbButton,
                const SizedBox(width: 6),
                recButton,
                const SizedBox(width: 6),
                liveButton,
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: brandPill),
                    const SizedBox(width: 8),
                    liveButton,
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ftbButton,
                    const SizedBox(width: 6),
                    recButton,
                    const SizedBox(width: 8),
                    if (controller.isConnected)
                      Expanded(
                        child: _TelemetryStrip(telemetry: controller.telemetry),
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  Future<void> _confirmLiveToggle(BuildContext context) async {
    if (!controller.isLive) {
      await controller.toggleGoLive();
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BroadcastColors.surface,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: BroadcastColors.tallyProgram),
            SizedBox(width: 8),
            Text('Stop Live Stream?'),
          ],
        ),
        content: const Text(
          'Live stream sedang berlangsung. Yakin ingin menghentikan siaran pada YoloBox Ultra?',
          style: TextStyle(color: BroadcastColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: BroadcastColors.tallyProgram,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Stop Live'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await controller.toggleGoLive();
    }
  }

  Color get _statusColor {
    switch (controller.connectionStatus) {
      case ConnectionStatus.connected:
        return BroadcastColors.tallyMulti;
      case ConnectionStatus.demo:
        return BroadcastColors.accentCyan;
      case ConnectionStatus.connecting:
      case ConnectionStatus.reconnecting:
        return BroadcastColors.warningAmber;
      case ConnectionStatus.error:
        return BroadcastColors.tallyProgram;
      case ConnectionStatus.disconnected:
        return BroadcastColors.textMuted;
    }
  }

  String get _statusSubtitle {
    switch (controller.connectionStatus) {
      case ConnectionStatus.connected:
        return '${controller.host} · ${controller.activeEngineSummary}';
      case ConnectionStatus.demo:
        return 'Simulator Mode';
      case ConnectionStatus.connecting:
        return 'Connecting...';
      case ConnectionStatus.reconnecting:
        return 'Reconnecting...';
      case ConnectionStatus.error:
        return 'Connection Error';
      case ConnectionStatus.disconnected:
        return 'Tap to Connect';
    }
  }
}

class _QuickActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final Color activeColor;
  final bool emphasize;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.activeColor,
    required this.onTap,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isActive
        ? activeColor
        : (emphasize
            ? activeColor.withValues(alpha: 0.16)
            : BroadcastColors.surfaceElevated);
    final fg = isActive
        ? Colors.white
        : (emphasize ? activeColor : BroadcastColors.textSecondary);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () {
          HapticFeedback.mediumImpact();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isActive || emphasize ? activeColor : BroadcastColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TelemetryStrip extends StatelessWidget {
  final DeviceTelemetry telemetry;

  const _TelemetryStrip({required this.telemetry});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _MetricChip(icon: Icons.battery_charging_full, value: telemetry.battery),
          _MetricChip(icon: Icons.speed_rounded, value: telemetry.bitrate),
          _MetricChip(icon: Icons.videocam_outlined, value: telemetry.fps),
          _MetricChip(icon: Icons.memory_rounded, value: 'CPU ${telemetry.cpu}'),
          _MetricChip(icon: Icons.thermostat_rounded, value: telemetry.temperature),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final IconData icon;
  final String value;

  const _MetricChip({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: BroadcastColors.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BroadcastColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: BroadcastColors.textMuted),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(
              color: BroadcastColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
