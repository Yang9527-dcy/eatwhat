import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'logic/daily_controller.dart';
import 'logic/daily_perf_logger.dart';
import 'services/daily_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  ui.FragmentProgram? program;
  try {
    program = await ui.FragmentProgram.fromAsset('shaders/glass_lens.frag');
  } catch (error) {
    // The glass surfaces still work as frosted glass without the shader.
    debugPrint('日尝：折射着色器未能加载，将使用磨砂降级材质。$error');
  }

  final controller = DailyController(storage: FileDailyStorage());
  await controller.load();
  runApp(
    DailyApp(controller: controller, program: program, showLaunchSplash: true),
  );
  DailyPerfLogger.startIfEnabled();
}
