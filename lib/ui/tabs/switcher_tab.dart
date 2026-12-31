import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/yolobox_models.dart';
import '../../protocol/yolobox_constants.dart';
import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';

class SwitcherTab extends StatelessWidget {
  final YoloBoxController controller;

  const SwitcherTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isTablet = width >= 900;
        final sourceCols = width >= 1100
            ? 5
            : width >= 720
                ? 4
                : width >= 480
                    ? 3
                    : 2;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // 1. PROGRAM / PREVIEW Summary + TAKE Director Bar
            _DirectorControlDeck(controller: controller, isWide: width >= 640),
            const SizedBox(height: 12),

            // 2. 10 Video Sources Multiview Grid
            StudioCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    icon: Icons.grid_view_rounded,
                    title: 'Video Sources (1–10)',
                    subtitle: controller.switchMethod == 0
                        ? 'Director Mode: Tap untuk Preview, tekan TAKE untuk ke Program'
                        : 'Direct Mode: Tap langsung switch ke Program',
                    trailing: _TallyLegend(),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: sourceCols,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.55,
                    ),
                    itemCount: controller.sources.length,
                    itemBuilder: (context, index) {
                      final src = controller.sources[index];
                      return _VideoSourceTile(
                        source: src,
                        onTap: () => controller.selectVideoSource(src.slotIndex),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. Transitions + Auto Switch & HDMI Outputs (Responsive 2-col on tablet)
            if (isTablet)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _TransitionsCard(controller: controller),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: _AutoAndOutputsCard(controller: controller),
                  ),
                ],
              )
            else ...[
              _TransitionsCard(controller: controller),
              const SizedBox(height: 12),
              _AutoAndOutputsCard(controller: controller),
            ],
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }
}

class _DirectorControlDeck extends StatelessWidget {
  final YoloBoxController controller;
  final bool isWide;

  const _DirectorControlDeck({
    required this.controller,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    final pgmName = controller.activeProgramSource?.name ?? 'None';
    final pvwName = controller.activePreviewSource?.name ?? 'None';

    final busMonitors = Row(
      children: [
        Expanded(
          child: _BusReadout(
            badge: 'PGM',
            label: pgmName,
            color: BroadcastColors.tallyProgram,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _BusReadout(
            badge: 'PVW',
            label: pvwName,
            color: BroadcastColors.tallyPreview,
          ),
        ),
      ],
    );

    final takeButton = Material(
      color: BroadcastColors.tallyProgram,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.heavyImpact();
          controller.triggerPreviewToProgram();
        },
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              colors: [Color(0xFFEF4444), Color(0xFFB91C1C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: BroadcastColors.tallyProgram.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 22),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'TAKE (PVW → PGM)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final modeRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        // Switch Method: PVW->PGM vs Direct
        _SegmentedChipGroup(
          label: 'Switch',
          options: YoloLabels.switchMethods,
          selectedIndex: controller.switchMethod,
          activeColor: BroadcastColors.accentCyan,
          onSelect: controller.setSwitchMethod,
        ),
        // Director Transition: Cut / Fade / Wipe
        _SegmentedChipGroup(
          label: 'Take FX',
          options: YoloLabels.directorTransitionMethods,
          selectedIndex: controller.directorTransitionMethod,
          activeColor: BroadcastColors.tallyPreview,
          onSelect: controller.setDirectorTransitionMethod,
        ),
        TactilePad(
          label: 'Program Max',
          icon: Icons.fullscreen_rounded,
          isActive: controller.isProgramMax,
          activeColor: BroadcastColors.accentCyan,
          minHeight: 38,
          onTap: controller.triggerProgramMax,
        ),
      ],
    );

    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isWide)
            Row(
              children: [
                Expanded(flex: 3, child: busMonitors),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: takeButton),
              ],
            )
          else ...[
            busMonitors,
            const SizedBox(height: 10),
            takeButton,
          ],
          const SizedBox(height: 10),
          modeRow,
        ],
      ),
    );
  }
}

class _BusReadout extends StatelessWidget {
  final String badge;
  final String label;
  final Color color;

  const _BusReadout({
    required this.badge,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: BroadcastColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoSourceTile extends StatelessWidget {
  final VideoSource source;
  final VoidCallback onTap;

  const _VideoSourceTile({
    required this.source,
    required this.onTap,
  });

  Color get _tallyColor {
    switch (source.tally) {
      case SourceTallyState.program:
        return BroadcastColors.tallyProgram;
      case SourceTallyState.preview:
        return BroadcastColors.tallyPreview;
      case SourceTallyState.multiSelected:
        return BroadcastColors.tallyMulti;
      case SourceTallyState.unselected:
        return BroadcastColors.border;
    }
  }

  String? get _tallyLabel {
    switch (source.tally) {
      case SourceTallyState.program:
        return 'PGM';
      case SourceTallyState.preview:
        return 'PVW';
      case SourceTallyState.multiSelected:
        return 'MULTI';
      case SourceTallyState.unselected:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHighlighted = source.tally != SourceTallyState.unselected;

    return Material(
      color: BroadcastColors.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _tallyColor,
              width: isHighlighted ? 2.2 : 1,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isHighlighted
                  ? [
                      _tallyColor.withValues(alpha: 0.25),
                      BroadcastColors.surfaceElevated,
                    ]
                  : [
                      const Color(0xFF1A2233),
                      const Color(0xFF121826),
                    ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Live scene thumbnail if available from port 8080
              if (source.thumbnailUrl != null)
                Image.network(
                  source.thumbnailUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              // Subtle dark scrim for text legibility
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
              // Top row: Slot badge + Tally badge
              Positioned(
                top: 7,
                left: 8,
                right: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        'IN ${source.slotIndex}',
                        style: const TextStyle(
                          color: BroadcastColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (_tallyLabel != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _tallyColor,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          _tallyLabel!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // Bottom source name
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Text(
                  source.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: BroadcastColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransitionsCard extends StatelessWidget {
  final YoloBoxController controller;

  const _TransitionsCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            icon: Icons.auto_awesome_motion_rounded,
            title: 'Transitions & FTB',
            subtitle: '11 efek transisi & durasi switch YoloBox Ultra',
            iconColor: BroadcastColors.warningAmber,
            trailing: TactilePad(
              label: controller.isFtbActive ? 'FTB ACTIVE' : 'FTB',
              icon: Icons.tonality_rounded,
              isActive: controller.isFtbActive,
              activeColor: BroadcastColors.warningAmber,
              minHeight: 36,
              onTap: controller.toggleFtb,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Transition Effect',
            style: TextStyle(
              color: BroadcastColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: List.generate(YoloLabels.transitionEffects.length, (i) {
              final selected = controller.transitionEffectIndex == i;
              return ChoiceChip(
                label: Text(YoloLabels.transitionEffects[i]),
                selected: selected,
                selectedColor: BroadcastColors.accentCyan.withValues(alpha: 0.25),
                backgroundColor: BroadcastColors.surfaceElevated,
                side: BorderSide(
                  color: selected
                      ? BroadcastColors.accentCyan
                      : BroadcastColors.border,
                ),
                labelStyle: TextStyle(
                  color: selected
                      ? BroadcastColors.textPrimary
                      : BroadcastColors.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  controller.setTransitionEffect(i);
                },
              );
            }),
          ),
          const SizedBox(height: 12),
          const Text(
            'Transition Duration',
            style: TextStyle(
              color: BroadcastColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: List.generate(YoloLabels.transitionDurations.length, (i) {
              final selected = controller.transitionDurationIndex == i;
              return ChoiceChip(
                label: Text(YoloLabels.transitionDurations[i]),
                selected: selected,
                selectedColor: BroadcastColors.warningAmber.withValues(alpha: 0.25),
                backgroundColor: BroadcastColors.surfaceElevated,
                side: BorderSide(
                  color: selected
                      ? BroadcastColors.warningAmber
                      : BroadcastColors.border,
                ),
                labelStyle: TextStyle(
                  color: selected
                      ? BroadcastColors.textPrimary
                      : BroadcastColors.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  controller.setTransitionDuration(i);
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _AutoAndOutputsCard extends StatelessWidget {
  final YoloBoxController controller;

  const _AutoAndOutputsCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    return StudioCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            icon: Icons.settings_input_hdmi_rounded,
            title: 'Auto Switch & HDMI Outputs',
            subtitle: 'Kontrol Auto Switch, VFA, dan output HDMI OUT 1 & 2',
            iconColor: BroadcastColors.tallyMulti,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TactilePad(
                  label: 'Auto Switch',
                  subtitle: controller.isAutoSwitchOn ? 'ACTIVE' : 'OFF',
                  icon: Icons.autorenew_rounded,
                  isActive: controller.isAutoSwitchOn,
                  activeColor: BroadcastColors.tallyMulti,
                  onTap: controller.toggleAutoSwitch,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TactilePad(
                  label: 'VFA',
                  subtitle: controller.isVfaOn ? 'Audio Follow' : 'OFF',
                  icon: Icons.graphic_eq_rounded,
                  isActive: controller.isVfaOn,
                  activeColor: BroadcastColors.tallyMulti,
                  onTap: controller.toggleVfa,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'HDMI OUT 1 Mode',
            style: TextStyle(
              color: BroadcastColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          _SegmentedChipGroup(
            options: YoloLabels.hdmiOutModes,
            selectedIndex: controller.hdmiOut1Mode,
            activeColor: BroadcastColors.accentCyan,
            onSelect: controller.setHdmiOut1Mode,
          ),
          const SizedBox(height: 12),
          const Text(
            'HDMI OUT 2 Mode',
            style: TextStyle(
              color: BroadcastColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          _SegmentedChipGroup(
            options: YoloLabels.hdmiOutModes,
            selectedIndex: controller.hdmiOut2Mode,
            activeColor: BroadcastColors.purpleAccent,
            onSelect: controller.setHdmiOut2Mode,
          ),
        ],
      ),
    );
  }
}

class _SegmentedChipGroup extends StatelessWidget {
  final String? label;
  final List<String> options;
  final int selectedIndex;
  final Color activeColor;
  final ValueChanged<int> onSelect;

  const _SegmentedChipGroup({
    this.label,
    required this.options,
    required this.selectedIndex,
    required this.activeColor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: BroadcastColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BroadcastColors.borderSubtle),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (label != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  label!,
                  style: const TextStyle(
                    color: BroadcastColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ...List.generate(options.length, (i) {
              final selected = selectedIndex == i;
              return InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                  decoration: BoxDecoration(
                    color: selected
                        ? activeColor.withValues(alpha: 0.24)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: selected
                        ? Border.all(color: activeColor.withValues(alpha: 0.8))
                        : null,
                  ),
                  child: Text(
                    options[i],
                    style: TextStyle(
                      color: selected
                          ? BroadcastColors.textPrimary
                          : BroadcastColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _TallyLegend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _dot('PGM', BroadcastColors.tallyProgram),
        const SizedBox(width: 8),
        _dot('PVW', BroadcastColors.tallyPreview),
        const SizedBox(width: 8),
        _dot('MULTI', BroadcastColors.tallyMulti),
      ],
    );
  }

  Widget _dot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: BroadcastColors.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
