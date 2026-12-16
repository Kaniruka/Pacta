import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/pacta_headless_screenshot.dart';

/// Windows 主题下宽窗与窄窗的国策树画布截图：右下角不再有旧缩放簇。
/// 默认跳过，运行：
///
/// ```
/// flutter test test/tool/national_focus_zoom_screenshots_test.dart \
///   --dart-define=PACTA_SCREENSHOTS=true
/// ```
const _enabled = bool.fromEnvironment('PACTA_SCREENSHOTS', defaultValue: false);
const _outDir = 'national-focus-zoom';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_enabled) return;

  late PactaDatabase database;
  late LocalNationalFocusRepository repository;
  final now = DateTime.utc(2026, 12, 16, 12);

  setUp(() {
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'shot-user',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<void> seedTree() async {
    NationalFocusCard? parent;
    for (var index = 0; index < 4; index++) {
      final card = await repository.createCard(
        NationalFocusCardDraft(
          name: '示例国策 ${index + 1}',
          triggerCondition: '每日阅读 ${index + 1} 分钟',
          action: '完成阅读并记录',
        ),
      );
      await repository.placeCard(cardId: card.id, parentId: parent?.id);
      parent = card;
    }
  }

  testWidgets('capture Windows wide and narrow tree canvas', (tester) async {
    await loadPactaTestFonts();
    await seedTree();

    Future<void> settleTree(WidgetTester tester) async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    for (final brightness in Brightness.values) {
      for (final (name, size) in const [
        ('wide', Size(1280, 800)),
        ('narrow', Size(360, 800)),
      ]) {
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: pactaTheme(brightness)
                  .copyWith(platform: TargetPlatform.windows),
              home: Scaffold(
                body: NationalFocusTreePage(
                  repository: repository,
                  now: () => now,
                ),
              ),
            ),
          ),
        );
        await settleTree(tester);
        await captureHeadlessScreenshot(
          tester,
          boundaryKey: key,
          relativePath: '$_outDir/windows-$name-${brightness.name}.png',
          logicalSize: size,
          settle: settleTree,
        );
        debugPrint(
          'captured .scratch/$_outDir/windows-$name-${brightness.name}.png',
        );
      }
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
