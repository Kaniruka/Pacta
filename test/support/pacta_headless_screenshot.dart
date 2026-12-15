import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/about_pacta_page.dart';
import 'package:pacta/src/theme/pacta_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool _pactaTestFontsLoaded = false;

/// 为无头 widget 截图一次性注册正文与全部图标字体。
///
/// 测试绑定不会自动注册 MaterialIcons、Lucide、Tabler 与 Cupertino 图标字体；
/// 缺失时截图里的所有图标会退化成占位方框。正文 MiSans 从仓库资源同步读入，
/// 图标字体从 Flutter SDK 缓存与 pub 包目录同步读入，避免在 fake-async 中
/// 因真实异步文件 I/O 挂起。
Future<void> loadPactaTestFonts() async {
  if (_pactaTestFontsLoaded) return;
  await _loadMiSansFont();
  await _loadMaterialIconsFont();
  await _loadPackageIconFonts();
  _pactaTestFontsLoaded = true;
}

Future<void> _loadMiSansFont() async {
  final fonts = <Future<ByteData>>[];
  for (final path in const [
    'assets/fonts/MiSans-Regular.ttf',
    'assets/fonts/MiSans-Medium.ttf',
    'assets/fonts/MiSans-Semibold.ttf',
    'assets/fonts/MiSans-Bold.ttf',
  ]) {
    final file = File(path);
    if (!file.existsSync()) continue;
    fonts.add(
      Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
    );
  }
  if (fonts.isEmpty) return;
  final loader = FontLoader(PactaFonts.family);
  for (final font in fonts) {
    loader.addFont(font);
  }
  await loader.load();
}

Future<void> _loadMaterialIconsFont() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    for (final path in [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      '$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    ]) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      await loader.load();
      return;
    }
  }
  try {
    final loader = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await loader.load();
  } catch (_) {
    // SDK 路径不可用时保持可诊断：截图里缺少 MaterialIcons 会直接显形。
  }
}

Future<void> _loadPackageIconFonts() async {
  final packageRoots = _packageRoots();
  for (final (family, package, asset) in const [
    (
      'packages/lucide_icons_flutter/Lucide',
      'lucide_icons_flutter',
      'assets/lucide.ttf',
    ),
    (
      'packages/flutter_tabler_icons/tabler-icons',
      'flutter_tabler_icons',
      'assets/fonts/tabler-icons.ttf',
    ),
    (
      'packages/cupertino_icons/CupertinoIcons',
      'cupertino_icons',
      'assets/CupertinoIcons.ttf',
    ),
  ]) {
    final root = packageRoots[package];
    if (root == null) continue;
    final file = File('$root/$asset');
    if (!file.existsSync()) continue;
    final loader = FontLoader(family)
      ..addFont(
        Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    await loader.load();
  }
}

Map<String, String> _packageRoots() {
  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) return const {};
  try {
    final decoded = jsonDecode(config.readAsStringSync());
    if (decoded is! Map<String, Object?>) return const {};
    final packages = decoded['packages'];
    if (packages is! List<Object?>) return const {};
    final roots = <String, String>{};
    for (final entry in packages) {
      if (entry is! Map<String, Object?>) continue;
      final name = entry['name'];
      final rootUri = entry['rootUri'];
      if (name is! String || rootUri is! String) continue;
      final uri = Uri.tryParse(rootUri);
      if (uri == null || !uri.isScheme('file')) continue;
      roots[name] = uri.toFilePath();
    }
    return roots;
  } on Object {
    return const {};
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
///
/// 页面仍有持续动画或真实异步加载时，`pumpAndSettle` 不会自己停下；
/// 这类页面传入 [settle]，用有界的真实异步等待替代默认结算。
Future<File> captureHeadlessScreenshot(
  WidgetTester tester, {
  required GlobalKey boundaryKey,
  required String relativePath,
  Size logicalSize = const Size(393, 873),
  double devicePixelRatio = 2.0,
  Future<void> Function(WidgetTester tester)? settle,
}) async {
  tester.view.devicePixelRatio = devicePixelRatio;
  tester.view.physicalSize = logicalSize * devicePixelRatio;
  addTearDown(tester.view.reset);

  if (settle != null) {
    await settle(tester);
  } else {
    await tester.pumpAndSettle();
  }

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
