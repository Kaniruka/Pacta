import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/personal_memory/personal_memory_page.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/pacta_headless_screenshot.dart';

/// M3 Expressive 刷新指示的无头截图。默认跳过，运行：
///
/// ```
/// flutter test test/tool/v07_refresh_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = '.scratch/refresh-ui';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  testWidgets('capture refresh states', (tester) async {
    await loadPactaTestFonts();

    Future<void> run({
      required String prefix,
      required Brightness brightness,
      required Size logicalSize,
    }) async {
      final repository = _MemoryRepository();
      final key = GlobalKey();
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = logicalSize * 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: pactaTheme(brightness),
            home: PersonalMemoryPage(
              repository: repository,
              writableMemoryGrantLabels: const ['Antigravity'],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> capture(String name) async {
        await tester.pump();
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final file = File('$_outDir/$prefix-$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
        });
        debugPrint('captured $_outDir/$prefix-$name.png');
      }

      final page = find.byKey(const ValueKey('personal-memory-page'));
      final gesture = await tester.startGesture(tester.getCenter(page));
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(0, 5));
        await tester.pump();
      }
      await capture('pull');
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(0, 5));
        await tester.pump();
      }
      await capture('armed');

      final gate = Completer<void>();
      repository.loadGate = gate;
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await capture('refreshing');

      gate.complete();
      await tester.pumpAndSettle();
      await capture('done');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    }

    await run(
      prefix: '393-light',
      brightness: Brightness.light,
      logicalSize: const Size(393, 873),
    );
    await run(
      prefix: '393-dark',
      brightness: Brightness.dark,
      logicalSize: const Size(393, 873),
    );
    await run(
      prefix: '360-light',
      brightness: Brightness.light,
      logicalSize: const Size(360, 800),
    );
  });
}

class _MemoryRepository implements PersonalMemoryRepository {
  Completer<void>? loadGate;

  @override
  Future<PersonalMemorySnapshot> load() async {
    final gate = loadGate;
    if (gate != null) await gate.future;
    return PersonalMemorySnapshot(memory: _memory, isCached: false);
  }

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

final _memory = PersonalMemory(
  revision: 4,
  updatedAt: DateTime.utc(2026, 12, 6, 9),
  coreSummary: '22:00 后进入低能量，不安排高强度建卡任务。',
  entries: [
    for (var index = 0; index < 6; index++)
      PersonalMemoryEntry(
        id: 'entry-$index',
        title: '记忆条目 $index',
        kind: PersonalMemoryKind.constraint,
        whenToRead: '排计划时',
        content: '这是第 $index 条记忆的正文。',
        updatedAt: DateTime.utc(2026, 12, 5, 8),
      ),
  ],
);
