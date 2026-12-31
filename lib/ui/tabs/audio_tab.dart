import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/yolobox_models.dart';
import '../../protocol/yolobox_constants.dart';
import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

class AudioTab extends StatelessWidget {
  final YoloBoxController controller;

  const AudioTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final mixerCols = width >= 960
            ? 3
            : width >= 600
                ? 2
                : 1;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // 1. Master Audio Controls
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    icon: Icons.tune_rounded,
                    title: 'Master Audio Control',
                    subtitle: 'Program Audio, Audio Fade, PGM & Monitor Gain',
                    iconColor: BroadcastColors.tallyMulti,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: width >= 540 ? 180 : (width - 60) / 2,
                        child: TactilePad(
                          label: 'Program Audio',
                          subtitle: controller.isProgramAudioOn ? 'ON AIR' : 'MUTED',
                          icon: controller.isProgramAudioOn
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          isActive: controller.isProgramAudioOn,
                          activeColor: BroadcastColors.tallyMulti,
                          onTap: controller.toggleProgramAudio,
                        ),
                      ),
                      SizedBox(
                        width: width >= 540 ? 180 : (width - 60) / 2,
                        child: TactilePad(
                          label: 'Audio Fade',
                          subtitle: controller.isAudioFadeOn ? 'ENABLED' : 'OFF',
                          icon: Icons.waves_rounded,
                          isActive: controller.isAudioFadeOn,
                          activeColor: BroadcastColors.accentCyan,
                          onTap: controller.toggleAudioFade,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _VolumeStepBlock(
                          title: 'PGM Master Volume',
                          onMinus: () => controller.adjustPgmVolume(increase: false),
                          onPlus: () => controller.adjustPgmVolume(increase: true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _VolumeStepBlock(
                          title: 'Monitor Headphone',
                          onMinus: () => controller.adjustMonitorVolume(increase: false),
                          onPlus: () => controller.adjustMonitorVolume(increase: true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2. Per-Channel Audio Mixer (Web Control API port 8887)
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    icon: Icons.equalizer_rounded,
                    title: 'Audio Mixer Channels',
                    subtitle: 'Fader 0–100%, Mute/On, dan AFV (Audio Follows Video)',
                    iconColor: BroadcastColors.accentCyan,
                    trailing: IconButton(
                      tooltip: 'Refresh Mixer',
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      onPressed: controller.refreshWebControlData,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (controller.mixerChannels.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: BroadcastColors.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BroadcastColors.borderSubtle),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded,
                              color: BroadcastColors.textMuted),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Channel mixer individual otomatis muncul saat terhubung ke Web Control (port 8887) atau aktifkan Demo Mode di tab Connect.',
                              style: TextStyle(
                                color: BroadcastColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: mixerCols,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        mainAxisExtent: 118,
                      ),
                      itemCount: controller.mixerChannels.length,
                      itemBuilder: (context, index) {
                        final ch = controller.mixerChannels[index];
                        return _MixerChannelStrip(
                          channel: ch,
                          onVolumeChanged: (val) => controller.updateMixerChannel(
                            ch.id,
                            volume: val,
                          ),
                          onToggleMute: () => controller.updateMixerChannel(
                            ch.id,
                            isSelected: !ch.isSelected,
                          ),
                          onToggleAfv: () => controller.updateMixerChannel(
                            ch.id,
                            afv: !ch.afv,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. BGM Music Console
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    icon: Icons.library_music_rounded,
                    title: 'Background Music (BGM)',
                    subtitle: 'Transport kontrol, play mode, dan volume BGM',
                    iconColor: BroadcastColors.purpleAccent,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TactilePad(
                          label: 'Prev',
                          icon: Icons.skip_previous_rounded,
                          onTap: controller.bgmPrevTrack,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TactilePad(
                          label: controller.isBgmPlaying ? 'Pause BGM' : 'Play BGM',
                          icon: controller.isBgmPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          isActive: controller.isBgmPlaying,
                          activeColor: BroadcastColors.purpleAccent,
                          onTap: controller.toggleBgmPlayPause,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TactilePad(
                          label: 'Next',
                          icon: Icons.skip_next_rounded,
                          onTap: controller.bgmNextTrack,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _VolumeStepBlock(
                          title: 'BGM Volume',
                          onMinus: () => controller.adjustBgmVolume(increase: false),
                          onPlus: () => controller.adjustBgmVolume(increase: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Play Mode',
                    style: TextStyle(
                      color: BroadcastColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: List.generate(YoloLabels.bgmPlayModes.length, (i) {
                      final selected = controller.bgmPlayModeIndex == i;
                      return ChoiceChip(
                        label: Text(YoloLabels.bgmPlayModes[i]),
                        selected: selected,
                        selectedColor:
                            BroadcastColors.purpleAccent.withValues(alpha: 0.25),
                        backgroundColor: BroadcastColors.surfaceElevated,
                        side: BorderSide(
                          color: selected
                              ? BroadcastColors.purpleAccent
                              : BroadcastColors.border,
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          controller.setBgmPlayMode(i);
                        },
                      );
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }
}

class _VolumeStepBlock extends StatelessWidget {
  final String title;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _VolumeStepBlock({
    required this.title,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: BroadcastColors.bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: BroadcastColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: BroadcastColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TactilePad(
                  label: 'VOL −',
                  minHeight: 42,
                  onTap: onMinus,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TactilePad(
                  label: 'VOL +',
                  minHeight: 42,
                  onTap: onPlus,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MixerChannelStrip extends StatelessWidget {
  final MixerChannel channel;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleAfv;

  const _MixerChannelStrip({
    required this.channel,
    required this.onVolumeChanged,
    required this.onToggleMute,
    required this.onToggleAfv,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (channel.volume * 100).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: BroadcastColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: channel.isSelected
              ? BroadcastColors.tallyMulti.withValues(alpha: 0.45)
              : BroadcastColors.border,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  channel.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: BroadcastColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // AFV Badge
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onToggleAfv();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: channel.afv
                        ? BroadcastColors.warningAmber.withValues(alpha: 0.22)
                        : BroadcastColors.bg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: channel.afv
                          ? BroadcastColors.warningAmber
                          : BroadcastColors.border,
                    ),
                  ),
                  child: Text(
                    'AFV',
                    style: TextStyle(
                      color: channel.afv
                          ? BroadcastColors.warningAmber
                          : BroadcastColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // ON / MUTE Badge
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onToggleMute();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: channel.isSelected
                        ? BroadcastColors.tallyMulti.withValues(alpha: 0.22)
                        : BroadcastColors.tallyProgram.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: channel.isSelected
                          ? BroadcastColors.tallyMulti
                          : BroadcastColors.tallyProgram,
                    ),
                  ),
                  child: Text(
                    channel.isSelected ? 'ON' : 'MUTE',
                    style: TextStyle(
                      color: channel.isSelected
                          ? BroadcastColors.tallyMulti
                          : BroadcastColors.tallyProgram,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: channel.volume.clamp(0.0, 1.0),
                  activeColor: channel.isSelected
                      ? BroadcastColors.tallyMulti
                      : BroadcastColors.textMuted,
                  onChanged: onVolumeChanged,
                ),
              ),
              SizedBox(
                width: 42,
                child: Text(
                  '$pct%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: BroadcastColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
