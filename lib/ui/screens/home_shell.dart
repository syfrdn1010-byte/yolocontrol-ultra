import 'package:material_ui/material_ui.dart';

import '../../state/yolobox_controller.dart';
import '../../theme/broadcast_theme.dart';
import '../tabs/audio_tab.dart';
import '../tabs/connection_tab.dart';
import '../tabs/graphics_tab.dart';
import '../tabs/production_tab.dart';
import '../tabs/switcher_tab.dart';
import '../widgets/top_status_bar.dart';

class HomeShell extends StatefulWidget {
  final YoloBoxController controller;

  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _destinations = [
    (
      label: 'Switcher',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
    (
      label: 'Audio',
      icon: Icons.equalizer_outlined,
      selectedIcon: Icons.equalizer_rounded,
    ),
    (
      label: 'Graphics',
      icon: Icons.layers_outlined,
      selectedIcon: Icons.layers_rounded,
    ),
    (
      label: 'Production',
      icon: Icons.videocam_outlined,
      selectedIcon: Icons.videocam_rounded,
    ),
    (
      label: 'Connect',
      icon: Icons.wifi_tethering_outlined,
      selectedIcon: Icons.wifi_tethering_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final useRail = width >= 720;

        final pages = [
          SwitcherTab(controller: widget.controller),
          AudioTab(controller: widget.controller),
          GraphicsTab(controller: widget.controller),
          ProductionTab(controller: widget.controller),
          ConnectionTab(controller: widget.controller),
        ];

        final showDisconnectedBanner =
            !widget.controller.isConnected && _selectedIndex != 4;

        final content = Column(
          children: [
            TopStatusBar(
              controller: widget.controller,
              onTapConnection: () => setState(() => _selectedIndex = 4),
            ),
            if (showDisconnectedBanner)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                color: BroadcastColors.accentCyan.withValues(alpha: 0.12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 16,
                      color: BroadcastColors.accentCyan,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Belum terhubung ke YoloBox Ultra. Hubungkan via Wi-Fi LAN atau coba Demo Mode.',
                        style: TextStyle(
                          color: BroadcastColors.textPrimary,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                      ),
                      onPressed: () => widget.controller.enterDemoMode(),
                      child: const Text(
                        'Demo',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                      ),
                      onPressed: () => setState(() => _selectedIndex = 4),
                      child: const Text(
                        'Connect',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: pages,
              ),
            ),
          ],
        );

        return Scaffold(
          body: SafeArea(
            child: useRail
                ? Row(
                    children: [
                      NavigationRail(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: (idx) =>
                            setState(() => _selectedIndex = idx),
                        labelType: NavigationRailLabelType.all,
                        destinations: _destinations
                            .map(
                              (d) => NavigationRailDestination(
                                icon: Icon(d.icon),
                                selectedIcon: Icon(d.selectedIcon),
                                label: Text(d.label),
                              ),
                            )
                            .toList(),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: content),
                    ],
                  )
                : content,
          ),
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  height: 64,
                  onDestinationSelected: (idx) =>
                      setState(() => _selectedIndex = idx),
                  destinations: _destinations
                      .map(
                        (d) => NavigationDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selectedIcon),
                          label: d.label,
                        ),
                      )
                      .toList(),
                ),
        );
      },
    );
  }
}
