import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/personal_memory/personal_memory_page.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/pacta_headless_screenshot.dart';

/// 无头截图：个人记忆空态卡的竖排按钮组在 360dp 下的呈现。默认跳过，运行：
///
/// ```
/// flutter test test/tool/vertical_button_group_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/vertical-button-group';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  testWidgets('capture', (tester) async {
    await loadPactaTestFonts();

    Future<void> capture(String name, Brightness brightness) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: pactaTheme(brightness),
            home: PersonalMemoryPage(
              repository: _EmptyMemoryRepository(),
              writableMemoryGrantLabels: const ['Antigravity'],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory(_outDir).createSync(recursive: true);
        File('$_outDir/$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
      debugPrint('captured $_outDir/$name.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }

    await capture('360-memory-empty-light', Brightness.light);
    await capture('360-memory-empty-dark', Brightness.dark);
  });
}

class _EmptyMemoryRepository implements PersonalMemoryRepository {
  @override
  Future<PersonalMemorySnapshot> load() async => const PersonalMemorySnapshot(
    memory: PersonalMemory.empty,
    isCached: false,
  );

  @override
  Future<PersonalMemorySnapshot> save({
    required int expectedRevision,
    required String coreSummary,
    required List<PersonalMemoryEntry> entries,
  }) => throw UnimplementedError();

  @override
  Future<PersonalMemorySnapshot> rollback({
    required int revision,
    required int expectedRevision,
  }) => throw UnimplementedError();

  @override
  Future<PersonalMemorySnapshot> clearAll({required int expectedRevision}) =>
      throw UnimplementedError();

  @override
  Future<List<PersonalMemoryHistorySummary>> listHistory({
    int limit = personalMemoryHistoryLimit,
  }) => throw UnimplementedError();

  @override
  Future<PersonalMemoryHistoryVersion> loadHistoryVersion(int revision) =>
      throw UnimplementedError();
}
