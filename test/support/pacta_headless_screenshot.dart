import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/about_pacta_page.dart';
import 'package:pacta/src/theme/pacta_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _misansLoaded = false;

/// 为无头 widget 测试加载随包 MiSans 字体，避免中文方块 fallback。
Future<void> loadPactaTestFonts() async {
  if (_misansLoaded) return;
  final loader = FontLoader(PactaFonts.family);
  const paths = <String>[
    'assets/fonts/MiSans-Regular.ttf',
    'assets/fonts/MiSans-Medium.ttf',
    'assets/fonts/MiSans-Semibold.ttf',
    'assets/fonts/MiSans-Bold.ttf',
  ];
  var loadedAny = false;
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    loadedAny = true;
  }
  if (loadedAny) {
    await loader.load();
    _misansLoaded = true;
  }
}

/// 关闭冷启动「本次更新内容」弹窗干扰，保证截图干净命中目标页面。
Future<void> suppressColdStartUpdatePromptsForScreenshot() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'pacta.update.last_seen_version': pactaAppVersion,
  });
}

/// 在无头测试中以指定逻辑尺寸和 DPI 渲染并保存 PNG 到 `.scratch/`。
///
/// [RepaintBoundary] 的 `toImage` 必须在 `tester.runAsync` 内执行，
/// 否则会在 `FakeAsync` 下永久挂起。
Future<File> captureHeadlessScreenshot(
  WidgetTester tester, {
  required GlobalKey boundaryKey,
  required String relativePath,
  Size logicalSize = const Size(393, 873),
  double devicePixelRatio = 2.0,
}) async {
  tester.view.devicePixelRatio = devicePixelRatio;
  tester.view.physicalSize = logicalSize * devicePixelRatio;
  addTearDown(tester.view.reset);

  await tester.pumpAndSettle();

  final file = File('.scratch/$relativePath');
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('RepaintBoundary not found for $relativePath');
    }
    final image = await boundary.toImage(pixelRatio: devicePixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) {
      throw StateError('Failed to encode PNG for $relativePath');
    }
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes.buffer.asUint8List());
  });
  return file;
}
