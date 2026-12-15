import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';

import '../support/national_focus_toolbar.dart';

void main() {
  testWidgets('窄窗少量节点的确认、次级入口和放置状态保持可用', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    var now = DateTime.utc(2026, 10, 5, 19, 59);
    final repository = LocalNationalFocusRepository(
      database: database,
      userId: 'narrow-small-tree',
      now: () => now,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      // drift 在树页 dispose 取消订阅时会排一个零延迟定时器，需再推进两帧。
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await repository.dispose();
      await database.close();
    });
    final root = await repository.createCard(
      const NationalFocusCardDraft(
        name: '根国策',
        action: '安排今天',
        triggerCondition: '每天',
      ),
    );
    await repository.placeCard(cardId: root.id, parentId: null);
    await repository.lightCard(root.id);
    for (final name in ['每日阅读', '规律运动']) {
      final card = await repository.createCard(
        NationalFocusCardDraft(
          name: name,
          action: '完成今天的小行动',
          triggerCondition: '晚饭后',
        ),
      );
      await repository.placeCard(cardId: card.id, parentId: root.id);
    }
    // 一张留在卡片库的卡：用来验证窄窗下次级入口与放置状态。
    final libraryCard = await repository.createCard(
      const NationalFocusCardDraft(
        name: '记录收获',
        action: '写下一句话',
        triggerCondition: '读书后',
      ),
    );
    now = DateTime.utc(2026, 10, 5, 20, 1);
    await repository.settleDueCheckpoints();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pumpAndSettle();

    // 确认动作：窄窗下横幅可见、可点，并真的把待确认数清零。
    expect(find.text('今日有 1 个国策节点待确认'), findsOneWidget);
    await tester.tap(find.text('今日有 1 个国策节点待确认'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('national-focus-confirm-banner')),
      findsNothing,
    );
    expect(find.text('今日已确认'), findsNothing);
    // 确认成功的浮动 SnackBar 会短暂盖住底部工具胶囊，等它退场再操作。
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));

    // 次级入口：卡片库入口可达，库卡可进入「选择位置」状态。
    final libraryEntry = find.byKey(
      const ValueKey('national-focus-library-entry'),
    );
    expect(libraryEntry, findsOneWidget);
    await tester.tap(libraryEntry);
    await tester.pumpAndSettle();
    await tester.tap(find.text('放入国策树'));
    await tester.pumpAndSettle();
    expect(find.text('为「${libraryCard.name}」选择位置：点顶层或一个节点。'), findsOneWidget);

    // 放置状态：视图切换与隐藏控件在更多菜单中禁用，不叠加弹层；取消入口
    // 可达，取消后次级入口恢复可点。
    await openNationalFocusMoreMenu(tester);
    expect(
      tester
          .widget<MenuItemButton>(find.byKey(nationalFocusViewToggleKey))
          .onPressed,
      isNull,
      reason: '放置模式下不接受视图切换以外的结构改动',
    );
    expect(
      tester
          .widget<MenuItemButton>(find.byKey(nationalFocusImmersiveKey))
          .onPressed,
      isNull,
      reason: '放置模式下不可隐藏控件',
    );
    await closeNationalFocusMoreMenu(tester);
    await tester.tap(libraryEntry);
    await tester.pumpAndSettle();
    expect(find.text('国策卡片库'), findsNothing);
    expect(
      tester.widget<IconButton>(libraryEntry).onPressed,
      isNull,
      reason: '放置模式下不接受结构改动，卡片库入口禁用',
    );
    final cancel = find.byTooltip('取消选择位置');
    expect(cancel, findsOneWidget);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(
      tester.widget<IconButton>(libraryEntry).onPressed,
      isNotNull,
      reason: '取消放置后卡片库入口恢复可用',
    );
    expect(tester.takeException(), isNull);
    // 在测试体内卸载并推进时钟：树页 dispose 取消订阅时 drift 会排一个
    // 零延迟定时器，必须在 testWidgets 的挂起定时器检查前冲掉。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
