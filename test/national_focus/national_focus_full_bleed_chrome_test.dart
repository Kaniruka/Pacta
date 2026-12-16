import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';

import '../support/button_visual_geometry.dart';
import '../support/national_focus_toolbar.dart';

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

  testWidgets('画布铺满视口，只剩待确认横幅与右侧工具坞', (tester) async {
    await placedCard('坐到书桌前');
    await pumpPage(tester);

    final surface = await canvasRect(tester);
    expect(surface, const Rect.fromLTWH(0, 0, 360, 800));
    expect(find.byType(CustomScrollView), findsNothing, reason: '没有外层滚动视图');
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(PactaPageHeader), findsNothing, reason: '实心页头已移除');
    expect(find.text('全部确认'), findsNothing, reason: '两行固定工具栏与旧确认文案已移除');

    final status = find.byKey(const ValueKey('national-focus-status-pill'));
    final confirm = find.byKey(const ValueKey('national-focus-confirm-banner'));
    final dock = find.byKey(const ValueKey('national-focus-tool-dock'));
    expect(status, findsNothing, reason: '潜规则每日结算胶囊已移除');
    expect(confirm, findsNothing, reason: 'N == 0 时待确认横幅完全隐藏');
    expect(dock, findsOneWidget);
    expect(find.text('今日已确认'), findsNothing, reason: '不再占位展示今日已确认');
    expect(
      find.byKey(const ValueKey('national-focus-immersive-restore')),
      findsNothing,
      reason: '画布左下角不得出现游离的沉浸恢复胶囊',
    );
    final dockRect = tester.getRect(dock);
    expect(dockRect.width, lessThanOrEqualTo(200), reason: '移动端工具胶囊收窄为轻盈短胶囊');
    expect(dockRect.center.dx, closeTo(180, 0.5));
    for (final key in const [
      'national-focus-more-menu',
      'national-focus-dock-fit',
      'national-focus-library-entry',
      'national-focus-create-menu',
    ]) {
      final control = find.byKey(ValueKey(key));
      expect(
        find.descendant(of: dock, matching: control),
        findsOneWidget,
        reason: '$key 保留在表层短胶囊',
      );
      final rect = tester.getRect(control);
      expect(rect.width, greaterThanOrEqualTo(44), reason: '$key 命中区');
      expect(rect.height, greaterThanOrEqualTo(44));
    }
    expect(
      tester.getRect(find.byKey(nationalFocusFitKey)).left,
      greaterThanOrEqualTo(
        tester.getRect(find.byKey(nationalFocusMoreMenuKey)).right - 0.5,
      ),
      reason: '适应屏幕紧邻更多菜单右侧',
    );
    for (final key in const [
      'national-focus-view-toggle',
      'national-focus-failures-entry',
      'national-focus-immersive-toggle',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: '$key 已收进更多菜单');
    }
    expect(find.byIcon(LucideIcons.moreVertical), findsOneWidget);
    expect(find.byIcon(LucideIcons.maximize), findsOneWidget);
    expect(find.byIcon(LucideIcons.layoutList), findsOneWidget);
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);
    final createTrigger = tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(const ValueKey('national-focus-create-menu')),
        matching: find.byType(IconButton),
      ),
    );
    expect(
      createTrigger.style?.backgroundColor?.resolve({}),
      Theme.of(tester.element(dock)).colorScheme.primaryContainer,
      reason: '`+` 新建以浅蓝主色容器作主操作锚点',
    );

    await openNationalFocusMoreMenu(tester);
    for (final label in const ['简约视图', '隐藏控件', '历史']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('适应屏幕'), findsNothing, reason: '适应屏幕已提升到表层工具栏');
    for (final icon in const [
      LucideIcons.layoutTemplate,
      LucideIcons.eyeOff,
      LucideIcons.history,
    ]) {
      expect(find.byIcon(icon), findsOneWidget);
    }
    expect(
      find.descendant(
        of: find.byKey(nationalFocusViewToggleKey),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
      reason: '简洁视图激活时菜单项带勾选反馈',
    );
    expect(find.byIcon(Icons.check), findsOneWidget, reason: '仅激活的开关项带勾选');
    expect(find.byType(Divider), findsNothing, reason: '菜单项保持统一间距，不再用分隔线切割');
    await closeNationalFocusMoreMenu(tester);
    expect(find.text('历史'), findsNothing);
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('Windows 右侧工具岛沿用竖屏顺序与样式', (tester) async {
    await placedCard('坐到书桌前');
    final windowsTheme = pactaTheme(Brightness.light)
        .copyWith(platform: TargetPlatform.windows);
    await pumpPage(tester, size: const Size(1280, 800), theme: windowsTheme);

    final dock = find.byKey(const ValueKey('national-focus-tool-dock'));
    expect(dock, findsOneWidget);
    final dockRect = tester.getRect(dock);
    expect(dockRect.width, lessThanOrEqualTo(80), reason: '纵排工具坞收窄为轻盈短胶囊');
    expect(dockRect.height, lessThanOrEqualTo(220), reason: '四枚入口不再堆成六枚长条');

    var previousBottom = double.negativeInfinity;
    for (final key in const [
      'national-focus-more-menu',
      'national-focus-dock-fit',
      'national-focus-library-entry',
      'national-focus-create-menu',
    ]) {
      final control = find.byKey(ValueKey(key));
      expect(
        find.descendant(of: dock, matching: control),
        findsOneWidget,
        reason: '$key 保留在表层工具坞',
      );
      final rect = tester.getRect(control);
      expect(rect.width, greaterThanOrEqualTo(44), reason: '$key 命中区');
      expect(rect.height, greaterThanOrEqualTo(44));
      expect(
        rect.center.dx,
        closeTo(dockRect.center.dx, 0.5),
        reason: '$key 与工具坞同一竖轴',
      );
      expect(
        rect.top,
        greaterThanOrEqualTo(previousBottom - 0.5),
        reason: '$key 按竖屏顺序自上而下排列',
      );
      previousBottom = rect.bottom;
    }
    for (final key in const [
      'national-focus-view-toggle',
      'national-focus-failures-entry',
      'national-focus-immersive-toggle',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: '$key 已收进更多菜单');
    }
    expect(find.byIcon(LucideIcons.moreVertical), findsOneWidget);
    expect(find.byIcon(LucideIcons.maximize), findsOneWidget);
    expect(find.byIcon(LucideIcons.layoutList), findsOneWidget);
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);
    final createTrigger = tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(const ValueKey('national-focus-create-menu')),
        matching: find.byType(IconButton),
      ),
    );
    expect(
      createTrigger.style?.backgroundColor?.resolve({}),
      Theme.of(tester.element(dock)).colorScheme.primaryContainer,
      reason: '`+` 新建以浅蓝主色容器作主操作锚点',
    );

    await openNationalFocusMoreMenu(tester);
    for (final label in const ['简约视图', '隐藏控件', '历史']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(
      tester.getRect(find.byKey(nationalFocusFailuresKey)).bottom,
      lessThanOrEqualTo(dockRect.top + 0.5),
      reason: '更多菜单向上展开，不遮挡工具坞',
    );
    await closeNationalFocusMoreMenu(tester);

    await tester.tap(find.byKey(nationalFocusCreateMenuKey));
    await tester.pumpAndSettle();
    expect(
      tester
          .getRect(
            find.byKey(const ValueKey('national-focus-create-card-option')),
          )
          .top,
      greaterThanOrEqualTo(dockRect.bottom - 0.5),
      reason: '新建菜单向下展开，不遮挡工具坞',
    );
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('有待确认节点时显示同款白卡横幅，点击直接确认并回到安静状态', (tester) async {
    final card = await placedCard('坐到书桌前');
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await pumpPage(tester);

    final banner = find.byKey(const ValueKey('national-focus-confirm-banner'));
    expect(banner, findsOneWidget);
    expect(find.text('今日有 1 个国策节点待确认'), findsOneWidget);
    expect(
      find.descendant(of: banner, matching: find.byIcon(Icons.hourglass_top)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: banner, matching: find.byIcon(Icons.chevron_right)),
      findsOneWidget,
    );
    final bannerRect = tester.getRect(banner);
    expect(bannerRect.left, closeTo(16, 0.01));
    expect(bannerRect.right, closeTo(344, 0.01));
    expect(bannerRect.height, greaterThanOrEqualTo(48));
    await tester.tap(banner);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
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

    await tapNationalFocusTool(tester, nationalFocusImmersiveKey);
    expect(
      find.byKey(const ValueKey('national-focus-tool-dock')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('national-focus-confirm-banner')),
      findsNothing,
    );
    final restore = find.byKey(
      const ValueKey('national-focus-immersive-restore'),
    );
    expect(restore, findsOneWidget);
    final restoreRect = tester.getRect(restore);
    expect(restoreRect.right, closeTo(360 - 16, 0.5), reason: '恢复浮钮停靠右下角页边距');
    expect(restoreRect.bottom, closeTo(800 - 16, 0.5), reason: '恢复浮钮停靠右下角页边距');
    final restoreVisual = buttonVisualRect(tester, restore);
    expect(
      restoreVisual.size,
      const Size(40, 40),
      reason: '40dp 圆形视觉面，48dp padded 命中盒',
    );
    expect(
      buttonTapTargetRect(tester, restore).size.height,
      greaterThanOrEqualTo(48),
    );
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

  testWidgets('Windows 右下角不再有缩放簇，滚轮直接缩放画布', (tester) async {
    await placedCard('坐到书桌前');
    final windowsTheme = pactaTheme(Brightness.light)
        .copyWith(platform: TargetPlatform.windows);
    await pumpPage(tester, size: const Size(1280, 800), theme: windowsTheme);

    expect(
      find.byKey(const ValueKey('national-focus-zoom-controls')),
      findsNothing,
    );
    expect(find.byTooltip('缩小画布'), findsNothing);
    expect(find.byTooltip('放大画布'), findsNothing);

    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final area = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    double scale() =>
        tester.widget<Transform>(canvas).transform.entry(0, 0).abs();
    final initial = scale();
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(area),
        scrollDelta: const Offset(0, -120),
      ),
    );
    await tester.pump();
    expect(scale(), greaterThan(initial), reason: '不按 Ctrl 的滚轮直接缩放画布');
    expect(tester.takeException(), isNull);
    await dismount(tester);
  });

  testWidgets('Android 画布不出现缩放簇', (tester) async {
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
