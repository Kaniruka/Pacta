import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';

/// T06：全幅国策树画布与二级冻结树的悬浮 chrome。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;
  var now = DateTime.utc(2026, 9, 25, 19, 59);

  setUp(() {
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'chrome-user',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<NationalFocusCard> placedCard(String name) async {
    final card = await repository.createCard(
      NationalFocusCardDraft(name: name, triggerCondition: name, action: '行动'),
    );
    await repository.placeCard(cardId: card.id, parentId: null);
    return card;
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(360, 800),
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? pactaTheme(Brightness.light),
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> dismount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<Rect> canvasRect(WidgetTester tester) async {
    final surface = find
        .ancestor(
          of: find.byKey(const ValueKey('national-focus-canvas')),
          matching: find.byType(RawGestureDetector),
        )
        .first;
    return tester.getRect(surface);
  }

  testWidgets('画布铺满视口，只剩状态/确认胶囊与右侧工具坞', (tester) async {
    await placedCard('坐到书桌前');
    await pumpPage(tester);

    final surface = await canvasRect(tester);
    expect(surface, const Rect.fromLTWH(0, 0, 360, 800));
    expect(find.byType(CustomScrollView), findsNothing, reason: '没有外层滚动视图');
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(PactaPageHeader), findsNothing, reason: '实心页头已移除');
    expect(find.text('全部确认'), findsNothing, reason: '两行固定工具栏与旧确认文案已移除');

    final status = find.byKey(const ValueKey('national-focus-status-pill'));
    final confirm = find.byKey(const ValueKey('national-focus-confirm-pill'));
    final dock = find.byKey(const ValueKey('national-focus-tool-dock'));
    expect(status, findsNothing, reason: '潜规则每日结算胶囊已移除');
    expect(confirm, findsNothing, reason: 'N == 0 时确认胶囊完全隐藏');
    expect(dock, findsOneWidget);
    expect(find.text('今日已确认'), findsNothing, reason: '不再占位展示今日已确认');
    expect(
      find.byKey(const ValueKey('national-focus-immersive-restore')),
      findsNothing,
      reason: '画布左下角不得出现游离的沉浸恢复胶囊',
    );
    expect(
      find.descendant(
        of: dock,
        matching: find.byKey(const ValueKey('national-focus-immersive-toggle')),
      ),
      findsOneWidget,
      reason: '沉浸画布开关集成在右侧工具坞内',
    );
    for (final key in const [
      'national-focus-view-toggle',
      'national-focus-create-menu',
      'national-focus-library-entry',
      'national-focus-dock-fit',
      'national-focus-failures-entry',
      'national-focus-immersive-toggle',
    ]) {
      final rect = tester.getRect(find.byKey(ValueKey(key)));
      expect(rect.width, greaterThanOrEqualTo(44), reason: '$key 命中区');
      expect(rect.height, greaterThanOrEqualTo(44));
    }
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('有待确认节点时确认胶囊是主按钮，确认后回到安静状态', (tester) async {
    final card = await placedCard('坐到书桌前');
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await pumpPage(tester);

    expect(find.text('确认（1）'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('national-focus-confirm-pill')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-confirm-pill')),
      findsNothing,
    );
    expect(find.text('今日已确认'), findsNothing);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.lit,
    );
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('沉浸画布隐藏全部浮层，右缘只留单枚恢复钮', (tester) async {
    await placedCard('坐到书桌前');
    await repository.lightCard((await repository.getTreeCards()).single.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await pumpPage(tester);

    await tester.tap(
      find.byKey(const ValueKey('national-focus-immersive-toggle')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-tool-dock')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('national-focus-confirm-pill')),
      findsNothing,
    );
    final restore = find.byKey(
      const ValueKey('national-focus-immersive-restore'),
    );
    expect(restore, findsOneWidget);
    final restoreRect = tester.getRect(restore);
    expect(restoreRect.right, closeTo(360 - 16, 0.5), reason: '停在与工具坞相同的右缘');
    expect(restoreRect.center.dy, closeTo(400, 1), reason: '纵向居中');
    expect(await canvasRect(tester), const Rect.fromLTWH(0, 0, 360, 800));

    await tester.tap(restore);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-tool-dock')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('Windows 右下角缩放簇可放大、缩小并适应屏幕', (tester) async {
    await placedCard('坐到书桌前');
    final windowsTheme = pactaTheme(Brightness.light)
        .copyWith(platform: TargetPlatform.windows);
    await pumpPage(tester, size: const Size(1280, 800), theme: windowsTheme);

    final controls = find.byKey(const ValueKey('national-focus-zoom-controls'));
    expect(controls, findsOneWidget);
    expect(
      find.descendant(of: controls, matching: find.byTooltip('缩小画布')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: controls, matching: find.byTooltip('放大画布')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: controls, matching: find.byTooltip('适应屏幕')),
      findsOneWidget,
    );

    double scale() => tester
        .widget<Transform>(find.byKey(const ValueKey('national-focus-canvas')))
        .transform
        .entry(0, 0)
        .abs();
    final initial = scale();
    await tester.tap(
      find.descendant(of: controls, matching: find.byTooltip('放大画布')),
    );
    await tester.pump();
    expect(scale(), greaterThan(initial));
    await tester.tap(
      find.descendant(of: controls, matching: find.byTooltip('缩小画布')),
    );
    await tester.pump();
    expect(scale(), closeTo(initial, 0.001));
    await tester.tap(
      find.descendant(of: controls, matching: find.byTooltip('适应屏幕')),
    );
    await tester.pump();
    expect(scale(), lessThanOrEqualTo(1.0));
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('Android 不出现 Windows 缩放簇', (tester) async {
    await placedCard('坐到书桌前');
    await pumpPage(tester);
    expect(
      find.byKey(const ValueKey('national-focus-zoom-controls')),
      findsNothing,
    );
    await dismount(tester);
  });

  testWidgets('冻结历史树以 44–48dp 悬浮返回钮替代 AppBar', (tester) async {
    final card = await placedCard('坐到书桌前');
    final failure = NationalFocusFailure(
      id: 'failure-1',
      batchId: 'batch-1',
      cardId: card.id,
      checkpointAt: DateTime.utc(2026, 9, 26, 4),
      cause: NationalFocusFailureCause.missedConfirmation,
      failureReason: '未完成今日确认',
      sharedExplanation: null,
      treeSnapshot: [
        NationalFocusCardSnapshot(
          id: card.id,
          name: card.name,
          triggerCondition: card.triggerCondition,
          action: card.action,
          isInTree: true,
          state: NationalFocusCardState.pendingTodayConfirmation,
          successfulDays: 1,
          currentConsecutiveDays: 1,
          bestConsecutiveDays: 1,
          maintenanceCycleStarted: false,
          createdAt: card.createdAt,
          updatedAt: card.updatedAt,
        ),
      ],
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => NationalFocusFailureTreePage(
                      failure: failure,
                      checkpointLabel: '2026-09-26 12:00',
                    ),
                  ),
                ),
                child: const Text('打开冻结树'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开冻结树'));
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsNothing, reason: '二级画布不再用实心 AppBar');
    expect(find.text('当时树（只读）'), findsOneWidget, reason: '标题改为悬浮胶囊');
    final back = find.byKey(const ValueKey('national-focus-failure-tree-back'));
    expect(back, findsOneWidget);
    final backRect = tester.getRect(back);
    expect(backRect.width, inInclusiveRange(44, 48));
    expect(backRect.height, inInclusiveRange(44, 48));
    expect(backRect.left, lessThan(24));
    final backMaterial = tester.widget<Material>(
      find.descendant(of: back, matching: find.byType(Material)).first,
    );
    expect(
      backMaterial.color,
      pactaTheme(Brightness.light).colorScheme.surfaceContainer,
      reason: '冻结树返回键沿用二级页返回键的扁平 Tonal 填充',
    );
    expect(backMaterial.elevation, 0);

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('打开冻结树'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
