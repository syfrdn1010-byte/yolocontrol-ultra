import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yolobox_ultra_controller/main.dart';
import 'package:yolobox_ultra_controller/services/visca_ptz_client.dart';
import 'package:yolobox_ultra_controller/state/yolobox_controller.dart';

void main() {
  test('YoloBoxController Demo Mode full switcher workflow', () async {
    final ctrl = YoloBoxController(autoDiscoverOnStart: false);
    addTearDown(ctrl.dispose);

    await ctrl.enterDemoMode();
    expect(ctrl.isDemoMode, isTrue);
    expect(ctrl.sources.length, 10);
    expect(ctrl.overlays.length, 10);
    expect(ctrl.mixerChannels.length, 6);

    // Switch source 3 to Preview, then TAKE to Program
    await ctrl.selectVideoSource(3);
    expect(ctrl.activePreviewSource?.slotIndex, 3);
    await ctrl.triggerPreviewToProgram();
    expect(ctrl.activeProgramSource?.slotIndex, 3);

    // Toggle FTB, Live, Record, Overlay, Scoreboard, PTZ
    await ctrl.toggleFtb();
    expect(ctrl.isFtbActive, isTrue);

    await ctrl.toggleGoLive();
    expect(ctrl.isLive, isTrue);

    await ctrl.toggleRecord();
    expect(ctrl.isRecording, isTrue);

    await ctrl.toggleOverlay(2);
    expect(ctrl.overlays[1].isActive, isTrue);

    final beforeHome = ctrl.homeScore;
    await ctrl.adjustTeamScore(isHome: true, delta: 3);
    expect(ctrl.homeScore, beforeHome + 3);

    await ctrl.selectPtzPosition(4);
    expect(ctrl.activePtzPreset, 4);

    // Audio mixer fader & AFV
    await ctrl.updateMixerChannel('hdmi_1', volume: 0.42, afv: false);
    final hdmi1 = ctrl.mixerChannels.firstWhere((c) => c.id == 'hdmi_1');
    expect(hdmi1.volume, closeTo(0.42, 0.001));
    expect(hdmi1.afv, isFalse);
  });

  testWidgets('YoloControlUltraApp renders cleanly on compact phone (360x800)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const YoloControlUltraApp());
    await tester.pump();

    expect(find.text('YoloControl Ultra'), findsOneWidget);
    expect(find.text('Video Sources (1–10)'), findsOneWidget);

    await tester.tap(find.text('Demo'));
    await tester.pump();
    expect(find.text('Simulator Mode'), findsOneWidget);

    for (final tab in ['Audio', 'Graphics', 'Production', 'Connect']) {
      await tester.tap(find.text(tab));
      await tester.pump();
    }
    expect(find.text('LAN Auto-Discovery (Wi-Fi Sama)'), findsOneWidget);
    expect(find.text('Multi-HP Control (2+ HP Bersamaan)'), findsOneWidget);
  });

  testWidgets('YoloControlUltraApp renders NavigationRail on tablet (1280x800)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const YoloControlUltraApp());
    await tester.pump();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Video Sources (1–10)'), findsOneWidget);

    await tester.tap(find.text('Production'));
    await tester.pump();
    expect(find.text('PTZ Camera Control'), findsOneWidget);
    expect(find.text('LIVE PREVIEW'), findsOneWidget);
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('ZOOM IN'), findsOneWidget);
  });

  test('PTZ 1-second hold locks direction until arrow is pressed again', () async {
    final ctrl = YoloBoxController(autoDiscoverOnStart: false);
    addTearDown(ctrl.dispose);
    await ctrl.enterDemoMode();

    // Short hold (< 1s) stops immediately on release
    ctrl.onPtzArrowPressStart(PtzDirection.left);
    expect(ctrl.ptzActiveDirection, PtzDirection.left);
    expect(ctrl.isPtzDirectionLocked, isFalse);
    ctrl.onPtzArrowPressEnd();
    expect(ctrl.ptzActiveDirection, PtzDirection.stop);

    // Long hold (>= 1s) locks direction and keeps moving on release
    ctrl.onPtzArrowPressStart(PtzDirection.right);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    expect(ctrl.isPtzDirectionLocked, isTrue);
    expect(ctrl.ptzLockedDirection, PtzDirection.right);

    // Releasing finger does NOT stop when locked
    ctrl.onPtzArrowPressEnd();
    expect(ctrl.isPtzDirectionLocked, isTrue);
    expect(ctrl.ptzActiveDirection, PtzDirection.right);

    // Tapping an arrow again stops & unlocks
    ctrl.onPtzArrowPressStart(PtzDirection.right);
    ctrl.onPtzArrowPressEnd();
    expect(ctrl.isPtzDirectionLocked, isFalse);
    expect(ctrl.ptzActiveDirection, PtzDirection.stop);
  });
}
