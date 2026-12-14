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
///
/// 测试绑定不会自动注册 Material 图标字体与包内图标字体；这里一并从
/// Flutter SDK 缓存与 pub cache 加载，否则截图里的图标全部退化成方框。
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
  await _loadIconFonts();
}

Future<void> _loadIconFonts() async {
  try {
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await iconLoader.load();
  } catch (_) {
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null) {
      final file = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/'
        'materialicons-regular.otf',
      );
      if (file.existsSync()) {
        final iconLoader = FontLoader('MaterialIcons')
          ..addFont(
            Future<ByteData>.value(
              ByteData.sublistView(file.readAsBytesSync()),
            ),
          );
        await iconLoader.load();
      }
    }
  }

  final pubCache = _pubCacheDirectory();
  if (pubCache == null) return;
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
  ]) {
    final directories = Directory('$pubCache/hosted/pub.dev');
    if (!directories.existsSync()) continue;
    for (final entity in directories.listSync()) {
      final name = entity.path.replaceAll('\\', '/').split('/').last;
      if (!name.startsWith('$package-')) continue;
      final file = File('${entity.path}/$asset');
      if (!file.existsSync()) continue;
      final loader = FontLoader(family)
        ..addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      await loader.load();
      break;
    }
  }
}

String? _pubCacheDirectory() {
  final environment = Platform.environment;
  final explicit = environment['PUB_CACHE'];
  if (explicit != null && explicit.isNotEmpty) return explicit;
  if (Platform.isWindows) {
    final localAppData = environment['LOCALAPPDATA'];
    if (localAppData != null && localAppData.isNotEmpty) {
      return '$localAppData/Pub/Cache';
    }
  }
  final home = environment['HOME'];
  if (home != null && home.isNotEmpty) return '$home/.pub-cache';
  return null;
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
