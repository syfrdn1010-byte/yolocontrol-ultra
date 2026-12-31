import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

class GraphicsTab extends StatelessWidget {
  final YoloBoxController controller;

  const GraphicsTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final overlayCols = width >= 960
            ? 5
            : width >= 620
                ? 3
                : 2;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // 1. Overlays (1..10)
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    icon: Icons.layers_rounded,
                    title: 'Overlays & Graphics (1–10)',
                    subtitle: 'Tap untuk menampilkan / menyembunyikan overlay di Program',
                    iconColor: BroadcastColors.tallyMulti,
                    trailing: Text(
                      '${controller.overlays.where((o) => o.isActive).length} ACTIVE',
                      style: const TextStyle(
                        color: BroadcastColors.tallyMulti,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: overlayCols,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      mainAxisExtent: 64,
                    ),
                    itemCount: controller.overlays.length,
                    itemBuilder: (context, index) {
                      final ov = controller.overlays[index];
                      return TactilePad(
                        label: ov.name,
                        subtitle: ov.isActive ? 'ON AIR' : 'Slot ${ov.slotIndex}',
                        icon: ov.isActive
                            ? Icons.visibility_rounded
                            : Icons.layers_outlined,
                        isActive: ov.isActive,
                        activeColor: BroadcastColors.tallyMulti,
                        onTap: () => controller.toggleOverlay(ov.slotIndex),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2. Live Sports Scoreboard
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    icon: Icons.scoreboard_rounded,
                    title: 'Sports Scoreboard',
                    subtitle: 'Kontrol skor Home / Away & timer pertandingan secara real-time',
                    iconColor: BroadcastColors.warningAmber,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TactilePad(
                          label: 'Scoreboard',
                          subtitle: controller.isScoreboardVisible ? 'SHOWN' : 'HIDDEN',
                          icon: Icons.tv_rounded,
                          isActive: controller.isScoreboardVisible,
                          activeColor: BroadcastColors.tallyMulti,
                          onTap: controller.toggleScoreboard,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TactilePad(
                          label: 'Timer Display',
                          subtitle: controller.isScoreboardTimerVisible ? 'ON' : 'OFF',
                          icon: Icons.timer_outlined,
                          isActive: controller.isScoreboardTimerVisible,
                          activeColor: BroadcastColors.accentCyan,
                          onTap: controller.toggleScoreboardTimerVisible,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TactilePad(
                          label: controller.isScoreboardTimerRunning ? 'Pause' : 'Start',
                          subtitle: 'Clock',
                          icon: controller.isScoreboardTimerRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          isActive: controller.isScoreboardTimerRunning,
                          activeColor: BroadcastColors.warningAmber,
                          onTap: controller.toggleScoreboardTimerRun,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (width >= 600)
                    Row(
                      children: [
                        Expanded(
                          child: _TeamScoreCard(
                            title: 'HOME',
                            score: controller.homeScore,
                            color: BroadcastColors.tallyPreview,
                            onDelta: (d) => controller.adjustTeamScore(
                              isHome: true,
                              delta: d,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TeamScoreCard(
                            title: 'AWAY',
                            score: controller.awayScore,
                            color: BroadcastColors.tallyProgram,
                            onDelta: (d) => controller.adjustTeamScore(
                              isHome: false,
                              delta: d,
                            ),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _TeamScoreCard(
                      title: 'HOME',
                      score: controller.homeScore,
                      color: BroadcastColors.tallyPreview,
                      onDelta: (d) => controller.adjustTeamScore(
                        isHome: true,
                        delta: d,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _TeamScoreCard(
                      title: 'AWAY',
                      score: controller.awayScore,
                      color: BroadcastColors.tallyProgram,
                      onDelta: (d) => controller.adjustTeamScore(
                        isHome: false,
                        delta: d,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. Live Comments Overlay
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Live Comments Overlay',
                    subtitle: 'Tampilkan atau sembunyikan komentar penonton di layar live',
                    iconColor: BroadcastColors.accentCyan,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TactilePad(
                          label: 'Feature Comment',
                          icon: Icons.campaign_rounded,
                          isActive: true,
                          activeColor: BroadcastColors.accentCyan,
                          onTap: controller.featureComment,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TactilePad(
                          label: 'Hide Comment',
                          icon: Icons.comments_disabled_rounded,
                          onTap: controller.hideComment,
                        ),
                      ),
                    ],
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

class _TeamScoreCard extends StatelessWidget {
  final String title;
  final int score;
  final Color color;
  final ValueChanged<int> onDelta;

  const _TeamScoreCard({
    required this.title,
    required this.score,
    required this.color,
    required this.onDelta,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BroadcastColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Text(
                '$score',
                style: const TextStyle(
                  color: BroadcastColors.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final d in [1, 2, 3]) ...[
                Expanded(
                  child: _ScoreButton(
                    label: '+$d',
                    color: color,
                    filled: true,
                    onTap: () => onDelta(d),
                  ),
                ),
                if (d != 3) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final d in [-1, -2, -3]) ...[
                Expanded(
                  child: _ScoreButton(
                    label: '$d',
                    color: BroadcastColors.textSecondary,
                    filled: false,
                    onTap: () => onDelta(d),
                  ),
                ),
                if (d != -3) const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool filled;
  final VoidCallback onTap;

  const _ScoreButton({
    required this.label,
    required this.color,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? color.withValues(alpha: 0.2) : BroadcastColors.surfaceElevated,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: filled ? color.withValues(alpha: 0.6) : BroadcastColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: filled ? BroadcastColors.textPrimary : BroadcastColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
