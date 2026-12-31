import 'package:material_ui/material_ui.dart';

import '../../protocol/yolobox_constants.dart';
import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

class ProductionTab extends StatelessWidget {
  final YoloBoxController controller;

  const ProductionTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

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

        final ptzCard = StudioCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                icon: Icons.control_camera_rounded,
                title: 'PTZ Camera Presets',
                subtitle: 'Recall posisi preset PTZ 1 hingga 5',
                iconColor: BroadcastColors.purpleAccent,
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(5, (i) {
                  final pos = i + 1;
                  final active = controller.activePtzPreset == pos;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < 4 ? 7 : 0),
                      child: TactilePad(
                        label: 'P$pos',
                        subtitle: 'Preset',
                        isActive: active,
                        activeColor: BroadcastColors.purpleAccent,
                        minHeight: 60,
                        onTap: () => controller.selectPtzPosition(pos),
                      ),
                    ),
                  );
                }),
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
                  Expanded(child: replayCard),
                  const SizedBox(width: 12),
                  Expanded(child: ptzCard),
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
              replayCard,
              const SizedBox(height: 12),
              ptzCard,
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
