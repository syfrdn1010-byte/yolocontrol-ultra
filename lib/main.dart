import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'state/yolobox_controller.dart';
import 'theme/broadcast_theme.dart';
import 'ui/screens/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: BroadcastColors.surface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const YoloControlUltraApp());
}

class YoloControlUltraApp extends StatefulWidget {
  const YoloControlUltraApp({super.key});

  @override
  State<YoloControlUltraApp> createState() => _YoloControlUltraAppState();
}

class _YoloControlUltraAppState extends State<YoloControlUltraApp> {
  late final YoloBoxController _controller;

  @override
  void initState() {
    super.initState();
    _controller = YoloBoxController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YoloControl Ultra',
      debugShowCheckedModeBanner: false,
      theme: BroadcastTheme.dark(),
      home: HomeShell(controller: _controller),
    );
  }
}
