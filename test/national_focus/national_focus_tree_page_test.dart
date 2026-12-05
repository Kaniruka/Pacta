import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_shared_widgets.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_icon_sizes.dart';
import 'package:pacta/src/theme/pacta_spacing.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';
import 'package:pacta/src/ui/pacta_popup_menu_button.dart';

void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;
  var now = DateTime.utc(2026, 9, 25, 19, 59);

  setUp(() {
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'user-a',
      cloudSyncEnabled: false,
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<NationalFocusCard> createPlacedCard() async {
    final card = await repository.createCard(
      const NationalFocusCardDraft(
        name: '坐到书桌前',
        triggerCondition: '坐到书桌前',
        action: '先写下今天的第一步',
      ),
    );
    await repository.placeCard(cardId: card.id, parentId: null);
    return card;
  }

  Future<void> pumpNationalFocusUi(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> openNode(WidgetTester tester, NationalFocusCard card) async {
    final node = find.byKey(ValueKey('national-focus-node-${card.id}'));
    await tester.ensureVisible(node);
    await tester.tap(node);
    await tester.pumpAndSettle();
  }

  /// 宽森林：每棵根各带一个子节点，横向远远超出 360dp 视口。
  Future<List<NationalFocusCard>> createWideForest({int rootCount = 7}) async {
    final roots = <NationalFocusCard>[];
    for (var index = 0; index < rootCount; index++) {
      final root = await repository.createCard(
        NationalFocusCardDraft(
          name: '顶层节点 $index',
          triggerCondition: '条件 $index',
          action: '行动 $index',
        ),
      );
      await repository.placeCard(cardId: root.id, parentId: null);
      final child = await repository.createCard(
        NationalFocusCardDraft(
          name: '子节点 $index',
          triggerCondition: '父节点之后',
          action: '完成行动 $index',
        ),
      );
      await repository.placeCard(cardId: child.id, parentId: root.id);
      roots.add(root);
    }
    return roots;
  }

  /// 通过页头视图菜单切到详细视图；已处于详细视图时保持不变。
  Future<void> selectDetailedView(WidgetTester tester) async {
    if (find.text('简洁视图').evaluate().isEmpty) return;
    await tester.tap(find.text('简洁视图'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('详细视图').last);
    await tester.pumpAndSettle();
  }

  /// 取宽森林每棵根节点的屏幕矩形，供取景边界断言复用。
  List<Rect> rootRectsFor(
    WidgetTester tester,
    List<NationalFocusCard> roots,
  ) => [
    for (final root in roots)
      tester.getRect(find.byKey(ValueKey('national-focus-node-${root.id}'))),
  ];

  Rect leftmostRootRect(List<Rect> rects) => rects.reduce(
    (first, second) => first.left <= second.left ? first : second,
  );

  Rect rightmostRootRect(List<Rect> rects) => rects.reduce(
    (first, second) => first.left >= second.left ? first : second,
  );

  testWidgets('失败原因与分类相同时只展示一次且保留原记录', (tester) async {
    final card = await createPlacedCard();
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();
    expect((await repository.getFailures()).single.failureReason, '未完成今日确认');
    await tester.pumpWidget(
      MaterialApp(
        home: NationalFocusFailureHistoryPage(
          repository: repository,
          displayTimeZoneId: 'UTC',
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await tester.tap(find.textContaining('1 个节点'));
    await tester.pumpAndSettle();
    expect(find.text('未完成今日确认（未完成今日确认）'), findsNothing);
    expect(find.text('未完成今日确认'), findsWidgets);
    expect((await repository.getFailures()).single.failureReason, '未完成今日确认');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  for (final width in [320.0, 800.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('已填例外展开安全绘制并保留草稿 $width $brightness', (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final card = await repository.createCard(
          const NationalFocusCardDraft(
            name: '例外卡',
            action: '规则',
            exceptionNotes: '保留草稿',
          ),
        );
        final theme = ThemeData(brightness: brightness, useMaterial3: true);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: NationalFocusCardEditorPage(
              repository: repository,
              card: card,
            ),
          ),
        );
        await pumpNationalFocusUi(tester);
        // 底部保存按钮与「基础内容」白卡共用同一条页边距：左右缘像素对齐。
        final baseCard = find.byKey(
          const ValueKey('national-focus-editor-base-card'),
        );
        final saveButton = find.widgetWithText(FilledButton, '保存');
        expect(baseCard, findsOneWidget);
        expect(
          tester.getRect(saveButton).left,
          closeTo(tester.getRect(baseCard).left, 1),
        );
        expect(
          tester.getRect(saveButton).right,
          closeTo(tester.getRect(baseCard).right, 1),
        );
        // 表单字段比卡片再让出一档内缘，输入框不会压到白卡边线。
        final nameField = find.widgetWithText(TextFormField, '卡片名称');
        final fieldRect = tester.getRect(nameField);
        final cardRect = tester.getRect(baseCard);
        expect(fieldRect.left, greaterThan(cardRect.left));
        expect(fieldRect.right, lessThan(cardRect.right));
        expect(
          fieldRect.left - cardRect.left,
          greaterThanOrEqualTo(PactaSpacing.lg - 0.5),
          reason: '输入框左内缘至少让出一档 16dp',
        );
        final heading = find.text('例外与判例');
        await tester.ensureVisible(heading);
        final headingContext = tester.element(heading);
        expect(
          DefaultTextStyle.of(headingContext).style.fontSize,
          Theme.of(tester.element(heading)).textTheme.titleSmall!.fontSize,
        );
        await tester.tap(heading);
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        final tile = tester.widget<ExpansionTile>(find.byType(ExpansionTile));
        expect(tile.shape, const Border());
        expect(tile.collapsedShape, const Border());
        final field = find.widgetWithText(TextFormField, '保留草稿');
        final content = find.byKey(const ValueKey('pacta-disclosure-content'));
        expect(
          tester.getRect(field).top - tester.getRect(content).top,
          greaterThanOrEqualTo(8),
        );
        await tester.enterText(field, '新草稿');
        await tester.tap(heading);
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        await tester.tap(heading);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(TextFormField, '新草稿'), findsOneWidget);
        expect(
          DefaultTextStyle.of(tester.element(heading)).style.fontSize,
          Theme.of(tester.element(heading)).textTheme.titleSmall!.fontSize,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('视图入口为文字下拉菜单', (tester) async {
    await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    expect(find.text('简洁视图'), findsOneWidget);
    expect(find.byType(SegmentedButton<bool>), findsNothing);
    await tester.tap(find.text('简洁视图'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('详细视图').last);
    await tester.pumpAndSettle();
    expect(find.text('详细视图'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final width in [320.0, 800.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('三态操作首项固定 $width $brightness', (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final card = await createPlacedCard();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: NationalFocusTreePage(
                repository: repository,
                now: () => now,
              ),
            ),
          ),
        );
        await pumpNationalFocusUi(tester);
        Future<void> expectFirst(String title) async {
          await openNode(tester, card);
          final first = find.widgetWithText(FilledButton, title);
          expect(first, findsOneWidget);
          if (title == '确认') {
            final second = find.widgetWithText(OutlinedButton, '熄灭');
            expect(second, findsOneWidget);
            expect(tester.getRect(first).top, tester.getRect(second).top);
            expect(tester.getSize(first).width, tester.getSize(second).width);
          } else {
            expect(
              find.byKey(
                const ValueKey('national-focus-secondary-state-action'),
              ),
              findsNothing,
            );
          }
          expect(find.byType(Chip), findsNothing);
          expect(find.text('修改名称'), findsNothing);
          expect(find.text('节点 1'), findsNothing);
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
        }

        await expectFirst('点亮');
        await repository.lightCard(card.id);
        await pumpNationalFocusUi(tester);
        await expectFirst('熄灭');
        now = DateTime.utc(2026, 9, 25, 20);
        await repository.settleDueCheckpoints();
        await pumpNationalFocusUi(tester);
        await expectFirst('确认');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('卡片库溢出菜单只剩查看详情与删除，删除走确认框', (tester) async {
    await repository.createCard(
      const NationalFocusCardDraft(
        name: '库卡原名',
        triggerCondition: '开始前',
        action: '执行动作',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: NationalFocusCardLibraryPage(repository: repository)),
    );
    await pumpNationalFocusUi(tester);
    // 改名与编辑都收进详情页，列表卡片上不再重复这两个入口。
    expect(find.text('编辑卡片'), findsNothing);
    expect(find.text('修改名称'), findsNothing);
    await tester.tap(find.byTooltip('卡片操作'));
    await tester.pumpAndSettle();
    expect(find.text('查看详情'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('编辑卡片'), findsNothing);
    expect(find.text('修改名称'), findsNothing);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('删除国策卡？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await pumpNationalFocusUi(tester);
    expect(await repository.getLibraryCards(), isEmpty);
    // 没有失败快照引用时是永久删除：不会留在已删除列表里。
    expect(await repository.getDeletedCards(), isEmpty);
    expect(find.text('库卡原名'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('详情独立阅读完整要求与记录，返回保持原画布', (tester) async {
    final card = await repository.createCard(
      const NationalFocusCardDraft(
        name: '完整规则卡',
        action: '规则说明',
        exceptionNotes: '可暂停一次',
      ),
    );
    await repository.placeCard(cardId: card.id, parentId: null);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, card);
    await tester.tap(find.text('查看详情'));
    await tester.pumpAndSettle();
    expect(find.text('国策卡详情'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('触发条件'), findsNothing);
    expect(find.text('适用范围'), findsNothing);
    expect(find.text('国策规则'), findsOneWidget);
    expect(find.text('规则说明'), findsOneWidget);
    // Exceptions are a reading layer opened on demand.
    expect(find.text('例外与判例'), findsOneWidget);
    expect(find.text('可暂停一次'), findsNothing);
    await tester.tap(find.text('例外与判例'));
    await tester.pumpAndSettle();
    expect(find.text('可暂停一次'), findsOneWidget);
    // Strengthening management is only reachable from the card editor.
    expect(find.text('强化要求'), findsNothing);
    expect(find.text('记录'), findsOneWidget);
    // 连续天数只在名称旁的胶囊里出现一次，记录区不再重复写一遍。
    expect(find.byTooltip('当前连续点亮 0 天'), findsOneWidget);
    expect(find.byTooltip('历史最高连续点亮 0 天'), findsOneWidget);
    expect(find.textContaining('当前连续'), findsNothing);
    expect(find.textContaining('历史最高'), findsNothing);
    expect(find.textContaining('成功日'), findsNWidgets(2));
    expect(find.textContaining('内化进度'), findsOneWidget);
    expect(find.text('强化要求'), findsNothing);
    expect(
      find.byKey(const ValueKey('national-focus-detail-edit')),
      findsOneWidget,
    );
    expect(find.text('编辑卡片'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('national-focus-node-${card.id}')),
      findsOneWidget,
    );
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('父节点在上方且两个子节点并排，点击面板保持布局', (tester) async {
    final parent = await createPlacedCard();
    final children = <NationalFocusCard>[];
    for (var index = 0; index < 2; index++) {
      final card = await repository.createCard(
        NationalFocusCardDraft(
          name: '子节点 $index',
          triggerCondition: '条件',
          action: '行动',
        ),
      );
      await repository.placeCard(cardId: card.id, parentId: parent.id);
      children.add(card);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    Finder node(NationalFocusCard card) =>
        find.byKey(ValueKey('national-focus-node-${card.id}'));
    final parentRect = tester.getRect(node(parent));
    final firstRect = tester.getRect(node(children.first));
    final secondRect = tester.getRect(node(children.last));
    expect(parentRect.bottom, lessThan(firstRect.top));
    expect(firstRect.top, closeTo(secondRect.top, 0.1));
    final siblingRects = [firstRect, secondRect]
      ..sort((a, b) => a.left.compareTo(b.left));
    expect(siblingRects.first.right, lessThanOrEqualTo(siblingRects.last.left));
    await tester.tap(node(parent));
    await tester.pumpAndSettle();
    expect(find.text('查看详情'), findsOneWidget);
    expect(tester.getRect(node(parent)), parentRect);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('画布只显示适应屏幕图标，手势缩放后可恢复整树', (tester) async {
    await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final surface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final fitted = tester.widget<Transform>(canvas).transform.clone();
    expect(find.byTooltip('适应屏幕'), findsOneWidget);
    expect(find.text('适应屏幕'), findsNothing);
    expect(find.byTooltip('画布缩放'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
    final center = tester.getCenter(surface);
    final first = await tester.startGesture(
      center - const Offset(25, 0),
      pointer: 71,
    );
    final second = await tester.startGesture(
      center + const Offset(25, 0),
      pointer: 72,
    );
    await first.moveBy(const Offset(-25, 0));
    await second.moveBy(const Offset(25, 0));
    await tester.pump();
    expect(
      tester.widget<Transform>(canvas).transform.entry(0, 0),
      greaterThan(fitted.entry(0, 0)),
    );
    await first.up();
    await second.up();
    await tester.tap(find.byTooltip('适应屏幕'));
    await tester.pump();
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      orderedEquals(fitted.storage),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('整树初始适应小于原始比例时双指缩放仍有效', (tester) async {
    for (var index = 0; index < 8; index++) {
      final card = await repository.createCard(
        NationalFocusCardDraft(
          name: '顶层节点 $index',
          triggerCondition: '顶层节点 $index',
          action: '完成行动 $index',
        ),
      );
      await repository.placeCard(cardId: card.id, parentId: null);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final surface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final initialScale = tester.widget<Transform>(canvas).transform.entry(0, 0);
    expect(initialScale, lessThan(1));

    final center = tester.getCenter(surface);
    final first = await tester.startGesture(
      center + const Offset(-25, 0),
      kind: ui.PointerDeviceKind.touch,
      pointer: 61,
    );
    final second = await tester.startGesture(
      center + const Offset(25, 0),
      kind: ui.PointerDeviceKind.touch,
      pointer: 62,
    );
    await first.moveBy(const Offset(-25, 0));
    await second.moveBy(const Offset(25, 0));
    await tester.pump();
    final zoomedScale = tester.widget<Transform>(canvas).transform.entry(0, 0);
    expect(zoomedScale, greaterThan(initialScale));
    await first.up();
    await second.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('360dp 详细视图初始按可读比例取景、视口贴合树高且从第一棵根开始', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final roots = await createWideForest();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    await selectDetailedView(tester);

    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final surface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final canvasRect = tester.getRect(surface);
    final scale = tester.widget<Transform>(canvas).transform.entry(0, 0).abs();
    expect(
      scale,
      greaterThanOrEqualTo(0.85),
      reason: '360dp 详细视图初始缩放不应低于可读下限 0.85×',
    );
    expect(scale, lessThanOrEqualTo(1.0));
    // 两行详细卡 128 + 36 + 128 = 292dp；视口按初始 0.85× 的渲染高度
    // 贴合内容，而不是按未缩放树高留出 316dp 的空白带。
    expect(
      canvasRect.height,
      closeTo(292 * scale + 24, 1),
      reason: '详细视图视口应贴合渲染后的树内容高度，而不是固定占整屏约 65%',
    );
    expect(canvasRect.height, lessThan(0.65 * 800 - 1));

    final firstNode = tester.getRect(
      find.byKey(ValueKey('national-focus-node-${roots.first.id}')),
    );
    final rootRects = rootRectsFor(tester, roots);
    final leftmostRoot = leftmostRootRect(rootRects);
    final rightmostRoot = rightmostRootRect(rootRects);
    expect(leftmostRoot.left, greaterThanOrEqualTo(canvasRect.left - 0.5));
    expect(
      leftmostRoot.left,
      lessThanOrEqualTo(canvasRect.left + 40),
      reason: '内容超出视口时初始取景应从第一棵根开始，而不是落在整树几何中心',
    );
    expect(
      rightmostRoot.left,
      greaterThan(canvasRect.right),
      reason: '宽森林在可读比例下应超出视口，允许拖动查看',
    );
    expect(firstNode.top, greaterThanOrEqualTo(canvasRect.top - 0.5));
    expect(firstNode.bottom, lessThanOrEqualTo(canvasRect.bottom + 0.5));

    expect(find.byTooltip('适应屏幕'), findsOneWidget);
    expect(find.text('适应屏幕'), findsNothing);
    await tester.ensureVisible(find.byTooltip('适应屏幕'));
    await tester.tap(find.byTooltip('适应屏幕'));
    await tester.pump();
    final fittedCanvasRect = tester.getRect(surface);
    final fittedScale = tester
        .widget<Transform>(canvas)
        .transform
        .entry(0, 0)
        .abs();
    expect(fittedScale, lessThan(0.85), reason: '「适应屏幕」仍回到全览拟合');
    for (final root in roots) {
      final rect = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${root.id}')),
      );
      expect(rect.left, greaterThanOrEqualTo(fittedCanvasRect.left - 0.5));
      expect(rect.right, lessThanOrEqualTo(fittedCanvasRect.right + 0.5));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final size in const [Size(360, 800), Size(393, 873)]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '详细视图初始可读取景在 ${size.width}×${size.height} ${brightness.name} 下成立',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final roots = await createWideForest();
          await tester.pumpWidget(
            MaterialApp(
              theme: pactaTheme(brightness),
              home: Scaffold(
                body: NationalFocusTreePage(repository: repository),
              ),
            ),
          );
          await pumpNationalFocusUi(tester);
          await selectDetailedView(tester);

          final canvas = find.byKey(const ValueKey('national-focus-canvas'));
          final surface = find
              .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
              .first;
          final canvasRect = tester.getRect(surface);
          final scale = tester
              .widget<Transform>(canvas)
              .transform
              .entry(0, 0)
              .abs();
          expect(
            scale,
            greaterThanOrEqualTo(0.85),
            reason: '${brightness.name} 下详细视图初始缩放不应低于可读下限',
          );
          expect(scale, lessThanOrEqualTo(1.0));
          // 两行详细卡 128 + 36 + 128 = 292dp；视口按初始渲染比例贴合实际
          // 内容高度，不再按未缩放树高在内容上下留出空白带。
          expect(
            canvasRect.height,
            closeTo(292 * scale + 24, 1),
            reason: '详细视图视口应贴合渲染后的树内容高度',
          );
          final rootRects = rootRectsFor(tester, roots);
          final leftmost = leftmostRootRect(rootRects);
          final rightmost = rightmostRootRect(rootRects);
          expect(leftmost.left, greaterThanOrEqualTo(canvasRect.left - 0.5));
          expect(
            leftmost.left,
            lessThanOrEqualTo(canvasRect.left + 40),
            reason: '初始取景应从第一棵根开始',
          );
          expect(rightmost.left, greaterThan(canvasRect.right));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        },
      );
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('详细视图 2.0× 字号在 20:9 ${brightness.name} 下保持等价可读下限', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 873);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final roots = await createWideForest();
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(brightness),
          home: Scaffold(body: NationalFocusTreePage(repository: repository)),
        ),
      );
      await pumpNationalFocusUi(tester);
      await selectDetailedView(tester);

      final canvas = find.byKey(const ValueKey('national-focus-canvas'));
      final surface = find
          .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
          .first;
      final canvasRect = tester.getRect(surface);
      final scale = tester
          .widget<Transform>(canvas)
          .transform
          .entry(0, 0)
          .abs();
      expect(
        scale,
        greaterThanOrEqualTo(0.425 - 0.001),
        reason: '2.0× 字号的可读下限应按文本缩放换算为默认字号 0.85×',
      );
      expect(scale, lessThanOrEqualTo(1.0));
      // 两倍字号两行详细卡 192 + 36 + 192 = 420dp；0.425× 初始比例下
      // 实际渲染高度约 179dp，视口贴合它并加 24dp 内缘，而不是旧版
      // 按未缩放树高保留的 444dp 空白带。
      expect(
        canvasRect.height,
        closeTo(420 * scale + 24, 1),
        reason: '详细视图视口应贴合两倍字号下渲染后的树内容高度',
      );
      final rootRects = rootRectsFor(tester, roots);
      final leftmost = leftmostRootRect(rootRects);
      final rightmost = rightmostRootRect(rootRects);
      expect(leftmost.left, greaterThanOrEqualTo(canvasRect.left - 0.5));
      expect(leftmost.left, lessThanOrEqualTo(canvasRect.left + 40));
      expect(rightmost.left, greaterThan(canvasRect.right));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('简洁视图按可读比例取景、视口贴合树高并从第一棵根开始', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final roots = await createWideForest();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);

    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final surface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final canvasRect = tester.getRect(surface);
    final scale = tester.widget<Transform>(canvas).transform.entry(0, 0).abs();
    expect(scale, greaterThanOrEqualTo(0.8), reason: '简洁视图同样套用可读下限，首屏不再是极小缩略图');
    expect(scale, lessThanOrEqualTo(1.0));
    // 两行简洁节点 100 + 36 + 100 = 236dp；视口按初始比例的渲染高度
    // 贴合内容，而不是固定占整屏约 65% 留下大片空白。
    expect(
      canvasRect.height,
      closeTo(236 * scale + 24, 1),
      reason: '简洁视图视口应贴合渲染后的树内容高度',
    );
    final rootRects = rootRectsFor(tester, roots);
    final leftmost = leftmostRootRect(rootRects);
    final rightmost = rightmostRootRect(rootRects);
    expect(leftmost.left, greaterThanOrEqualTo(canvasRect.left - 0.5));
    expect(
      leftmost.left,
      lessThanOrEqualTo(canvasRect.left + 40),
      reason: '内容超出视口时初始取景应从第一棵根开始',
    );
    expect(rightmost.left, greaterThan(canvasRect.right));

    // 「适应屏幕」仍回到全览拟合：全部根节点落在视口内。
    expect(find.byTooltip('适应屏幕'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('适应屏幕'));
    await tester.tap(find.byTooltip('适应屏幕'));
    await tester.pump();
    final fittedCanvasRect = tester.getRect(surface);
    final fittedScale = tester
        .widget<Transform>(canvas)
        .transform
        .entry(0, 0)
        .abs();
    expect(fittedScale, lessThan(0.8), reason: '「适应屏幕」仍回到全览拟合');
    for (final root in roots) {
      final rect = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${root.id}')),
      );
      expect(rect.left, greaterThanOrEqualTo(fittedCanvasRect.left - 0.5));
      expect(rect.right, lessThanOrEqualTo(fittedCanvasRect.right + 0.5));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('详细视图内容不溢出时保持居中而非强制左上对齐', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final card = await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    await selectDetailedView(tester);

    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final surface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final canvasRect = tester.getRect(surface);
    final scale = tester.widget<Transform>(canvas).transform.entry(0, 0).abs();
    expect(scale, closeTo(1.0, 0.001), reason: '小树不放大也不缩小');
    expect(
      canvasRect.height,
      closeTo(200, 1),
      reason: '小树视口取内容高度 + 24dp，并保留 200dp 最小高度',
    );
    final nodeRect = tester.getRect(
      find.byKey(ValueKey('national-focus-node-${card.id}')),
    );
    expect(nodeRect.center.dx, closeTo(canvasRect.center.dx, 1));
    expect(nodeRect.top, greaterThanOrEqualTo(canvasRect.top - 0.5));
    expect(nodeRect.bottom, lessThanOrEqualTo(canvasRect.bottom + 0.5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('详细视图树高超出视口时从顶部开始取景', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final root = await repository.createCard(
      const NationalFocusCardDraft(
        name: '深层根节点',
        triggerCondition: '条件',
        action: '行动',
      ),
    );
    await repository.placeCard(cardId: root.id, parentId: null);
    var parent = root;
    for (var index = 1; index < 7; index++) {
      final child = await repository.createCard(
        NationalFocusCardDraft(
          name: '深层节点 $index',
          triggerCondition: '父节点之后',
          action: '行动 $index',
        ),
      );
      await repository.placeCard(cardId: child.id, parentId: parent.id);
      parent = child;
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    await selectDetailedView(tester);

    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final surface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final canvasRect = tester.getRect(surface);
    final scale = tester.widget<Transform>(canvas).transform.entry(0, 0).abs();
    expect(scale, greaterThanOrEqualTo(0.85));
    expect(
      canvasRect.height,
      closeTo(0.65 * 800, 1),
      reason: '树高超过可用高度时视口封顶为既有可用高度',
    );
    final rootRect = tester.getRect(
      find.byKey(ValueKey('national-focus-node-${root.id}')),
    );
    expect(
      rootRect.top,
      closeTo(canvasRect.top + 12, 1),
      reason: '树高超出视口时从顶部开始取景，而不是垂直居中落在树中部',
    );
    expect(rootRect.top, greaterThanOrEqualTo(canvasRect.top - 0.5));
    expect(rootRect.bottom, lessThanOrEqualTo(canvasRect.bottom + 0.5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('触屏单指滚动页面，双指移动画布且抬起一指即停止移动', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var parent = await createPlacedCard();
    for (var index = 0; index < 8; index++) {
      final child = await repository.createCard(
        NationalFocusCardDraft(
          name: '深层 $index',
          triggerCondition: '深层 $index',
          action: '行动',
        ),
      );
      await repository.placeCard(cardId: child.id, parentId: parent.id);
      parent = child;
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final gestureArea = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    final scrollPosition = tester.state<ScrollableState>(scrollable).position;
    final startScroll = scrollPosition.pixels;
    final center = tester.getCenter(gestureArea);
    expect(scrollPosition.maxScrollExtent, greaterThan(0));
    expect(center.dy, lessThan(tester.view.physicalSize.height));
    final original = tester.widget<Transform>(canvas).transform.clone();

    final one = await tester.startGesture(
      center,
      kind: ui.PointerDeviceKind.touch,
      pointer: 51,
    );
    await one.moveBy(const Offset(0, -100));
    await tester.pump();
    await one.moveBy(const Offset(0, -100));
    await tester.pump();
    expect(scrollPosition.pixels, greaterThan(startScroll));
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      orderedEquals(original.storage),
    );
    await one.up();
    await tester.pumpAndSettle();

    final touchCenter = tester.getCenter(gestureArea);
    final first = await tester.startGesture(
      touchCenter + const Offset(-35, 0),
      kind: ui.PointerDeviceKind.touch,
      pointer: 52,
    );
    final second = await tester.startGesture(
      touchCenter + const Offset(35, 0),
      kind: ui.PointerDeviceKind.touch,
      pointer: 53,
    );
    final beforePan = tester.widget<Transform>(canvas).transform.clone();
    await first.moveBy(const Offset(35, -55));
    await second.moveBy(const Offset(35, -55));
    await tester.pump();
    final afterPan = tester.widget<Transform>(canvas).transform.clone();
    expect(afterPan.storage, isNot(orderedEquals(beforePan.storage)));
    await first.moveBy(const Offset(-25, 0));
    await second.moveBy(const Offset(25, 0));
    await tester.pump();
    final afterPinch = tester.widget<Transform>(canvas).transform.clone();
    expect(afterPinch.entry(0, 0), greaterThan(afterPan.entry(0, 0)));
    await second.up();
    await first.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      orderedEquals(afterPinch.storage),
    );
    await first.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Windows 滚轮只在按住 Ctrl 时缩放画布', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // 简洁视图的视口高度现在贴合内容：单卡小树整页不再可滚，滚轮分流
    // 就无从验证。这里用一条超屏高链，让页面确实存在滚动余量。
    var parent = await createPlacedCard();
    for (var index = 0; index < 8; index++) {
      final child = await repository.createCard(
        NationalFocusCardDraft(
          name: '深层 $index',
          triggerCondition: '深层 $index',
          action: '行动',
        ),
      );
      await repository.placeCard(cardId: child.id, parentId: parent.id);
      parent = child;
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final area = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final center = tester.getCenter(area);
    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    final scrollPosition = tester.state<ScrollableState>(scrollable).position;
    final original = tester.widget<Transform>(canvas).transform.clone();
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 120)),
    );
    await tester.pump();
    expect(scrollPosition.pixels, greaterThan(0));
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      orderedEquals(original.storage),
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, -120)),
    );
    await tester.pump();
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      isNot(orderedEquals(original.storage)),
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    final mouseCenter = tester.getCenter(area);
    final beforeMousePan = tester.widget<Transform>(canvas).transform.clone();
    final mouse = await tester.startGesture(
      mouseCenter,
      kind: ui.PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await mouse.moveBy(const Offset(40, 25));
    await tester.pump();
    await mouse.moveBy(const Offset(20, 15));
    await tester.pump();
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      isNot(orderedEquals(beforeMousePan.storage)),
    );
    await mouse.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  Future<void> tapAction(WidgetTester tester, String label) async {
    final action = find.text(label);
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
  }

  Future<void> openRecords(WidgetTester tester) async {
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('失败记录'));
    await tester.pumpAndSettle();
  }

  testWidgets('外部入口直达失败记录，检查点说明已下线', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(
            repository: repository,
            now: () => now,
            displayTimeZoneLoader: () async => 'Asia/Tokyo',
          ),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('失败记录'));
    // MenuItemButton 在下一帧才回调 onPressed（先把焦点还给触发按钮）。
    await tester.pump();
    await pumpNationalFocusUi(tester);

    expect(find.text('国策失败记录'), findsOneWidget);
    expect(find.text('查看失败记录'), findsNothing);
    // 折叠式检查点说明与重复的「失败记录」蓝字标题均已下线，页内只留中性汇总与批次卡片。
    expect(find.text('检查点说明'), findsNothing);
    expect(find.textContaining('下次检查点'), findsNothing);
    expect(find.text('失败记录'), findsNothing);
    expect(find.text('还没有记录'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('失败批次打开只读历史树并浏览冻结要求', (tester) async {
    final parent = await createPlacedCard();
    final child = await repository.createCard(
      const NationalFocusCardDraft(
        name: '整理桌面',
        triggerCondition: '父节点点亮后',
        action: '收拾五分钟',
      ),
    );
    await repository.placeCard(cardId: child.id, parentId: parent.id);
    await repository.lightCard(parent.id);
    await repository.lightCard(child.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();
    await repository.updateCard(
      cardId: parent.id,
      draft: const NationalFocusCardDraft(
        name: '改过的名称',
        triggerCondition: '改过的条件',
        action: '改过的要求',
      ),
    );
    final failureCount = (await repository.getFailures()).length;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openRecords(tester);
    await tester.tap(find.textContaining('2 个节点'));
    await pumpNationalFocusUi(tester);
    expect(find.text('检查点时的完整树快照'), findsNothing);
    await tester.tap(find.text('查看当时树'));
    await pumpNationalFocusUi(tester);

    expect(find.text('当时树（只读）'), findsOneWidget);
    expect(find.text('检查点时的完整树快照'), findsOneWidget);
    // 只读说明收进顶栏唯一 ⓘ：点按后才出现，正文不再常驻一段免责文字。
    expect(find.textContaining('不能恢复、改写或用当前规则重算'), findsNothing);
    final info = find.byKey(const ValueKey('national-focus-failure-tree-info'));
    expect(info, findsOneWidget);
    await tester.tap(info);
    await tester.pump();
    expect(find.textContaining('不能恢复、改写或用当前规则重算'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    final frozenParent = find.byKey(
      ValueKey('national-focus-history-node-${parent.id}'),
    );
    expect(frozenParent, findsOneWidget);
    expect(
      find.descendant(of: frozenParent, matching: find.text('坐到书桌前')),
      findsOneWidget,
    );
    expect(find.text('改过的名称'), findsNothing);
    expect(find.text('改过的要求'), findsNothing);

    await tester.tap(frozenParent);
    await pumpNationalFocusUi(tester);
    expect(find.text('冻结要求'), findsOneWidget);
    expect(find.text('当时状态'), findsOneWidget);
    expect(find.text('坐到书桌前'), findsWidgets);
    expect(find.text('先写下今天的第一步'), findsWidgets);
    expect(find.text('改过的条件'), findsNothing);
    expect(find.text('改过的要求'), findsNothing);
    expect(find.widgetWithText(FilledButton, '点亮'), findsNothing);
    expect(find.widgetWithText(TextButton, '熄灭'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    Navigator.of(tester.element(find.text('冻结要求'))).pop();
    await pumpNationalFocusUi(tester);
    expect(find.text('冻结要求'), findsNothing);
    await tester.pageBack();
    await pumpNationalFocusUi(tester);
    await tester.pageBack();
    await pumpNationalFocusUi(tester);
    expect((await repository.getCard(parent.id)).name, '改过的名称');
    expect(await repository.getFailures(), hasLength(failureCount));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('从只读历史树返回失败记录保留分组与批次动作', (tester) async {
    final card = await createPlacedCard();
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(
            repository: repository,
            now: () => now,
            displayTimeZoneLoader: () async => 'UTC',
          ),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openRecords(tester);
    expect(find.text('失败记录'), findsNothing);
    expect(find.textContaining('未回顾'), findsWidgets);
    expect(find.text('检查点说明'), findsNothing);
    await tester.tap(find.textContaining('1 个节点'));
    await pumpNationalFocusUi(tester);
    expect(find.text('查看当时树'), findsOneWidget);
    await tester.tap(find.text('查看当时树'));
    await pumpNationalFocusUi(tester);
    expect(find.text('当时树（只读）'), findsOneWidget);

    await tester.pageBack();
    await pumpNationalFocusUi(tester);
    expect(find.text('国策失败记录'), findsOneWidget);
    expect(find.text('失败记录'), findsNothing);
    expect(find.text('查看当时树'), findsOneWidget);
    expect(find.text('补充说明'), findsNothing);
    await tester.tap(find.byTooltip('更多'));
    await pumpNationalFocusUi(tester);
    expect(find.text('补充说明'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await pumpNationalFocusUi(tester);
    expect(find.text('检查点说明'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('历史树画布可适配、平移与缩放', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final card = await createPlacedCard();
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openRecords(tester);
    await tester.tap(find.textContaining('1 个节点'));
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('查看当时树'));
    await pumpNationalFocusUi(tester);

    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    expect(canvas, findsOneWidget);
    await tester.ensureVisible(canvas);
    await pumpNationalFocusUi(tester);
    final area = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final before = tester.widget<Transform>(canvas).transform.clone();
    final mouse = await tester.startGesture(
      tester.getCenter(area),
      kind: ui.PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await mouse.moveBy(const Offset(40, 25));
    await tester.pump();
    await mouse.moveBy(const Offset(20, 15));
    await tester.pump();
    expect(
      tester.widget<Transform>(canvas).transform.storage,
      isNot(orderedEquals(before.storage)),
    );
    await mouse.up();
    expect(find.byTooltip('适应屏幕'), findsOneWidget);
    await tester.tap(find.byTooltip('适应屏幕'));
    await pumpNationalFocusUi(tester);
    expect(
      tester.widget<Transform>(canvas).transform.entry(0, 0),
      lessThanOrEqualTo(3.0),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('历史树按快照保留当时在卡片库的节点', (tester) async {
    final parent = await createPlacedCard();
    final child = await repository.createCard(
      const NationalFocusCardDraft(
        name: '子节点',
        triggerCondition: '父节点之后',
        action: '收拾五分钟',
      ),
    );
    await repository.placeCard(cardId: child.id, parentId: parent.id);
    await repository.lightCard(parent.id);
    await repository.lightCard(child.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await repository.moveCardToLibrary(child.id);
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();
    final snapshotChild = (await repository.getFailures()).first.treeSnapshot
        .singleWhere((card) => card.id == child.id);
    expect(snapshotChild.isInTree, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openRecords(tester);
    await tester.tap(find.textContaining('2 个节点'));
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('查看当时树'));
    await pumpNationalFocusUi(tester);
    expect(find.text('当时在卡片库（1）'), findsOneWidget);
    await tester.ensureVisible(find.text('当时在卡片库（1）'));
    await tester.tap(find.text('当时在卡片库（1）'));
    await pumpNationalFocusUi(tester);
    final libraryTile = find.text('卡片库内：子节点');
    await tester.ensureVisible(libraryTile);
    await pumpNationalFocusUi(tester);
    await tester.tap(libraryTile);
    await pumpNationalFocusUi(tester);
    expect(find.text('冻结要求'), findsOneWidget);
    expect(find.textContaining('当时在卡片库'), findsWidgets);
    expect(find.text('父节点之后'), findsOneWidget);
    expect(find.text('收拾五分钟'), findsWidgets);
    expect(find.widgetWithText(FilledButton, '点亮'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('历史树在窄屏与深色主题下可读且无绘制异常', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final card = await createPlacedCard();
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openRecords(tester);
    await tester.tap(find.textContaining('1 个节点'));
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('查看当时树'));
    await pumpNationalFocusUi(tester);
    final node = find.byKey(ValueKey('national-focus-history-node-${card.id}'));
    await tester.ensureVisible(node);
    await pumpNationalFocusUi(tester);
    expect(node, findsOneWidget);
    expect(find.text('坐到书桌前'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('页内标题、失败记录直达入口与节点面板维护', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(
            repository: repository,
            now: () => now,
            displayTimeZoneLoader: () async => 'Asia/Tokyo',
          ),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    expect(find.text('全部确认 (0)'), findsOneWidget);
    await openRecords(tester);
    expect(find.text('国策失败记录'), findsOneWidget);
    expect(find.text('下次检查点：2026-09-26 05:00 · Asia/Tokyo'), findsNothing);
    expect(find.text('检查点说明'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openNode(tester, card);
    expect(find.text('点亮'), findsOneWidget);
    expect(find.text('查看详情'), findsOneWidget);
    await tester.tap(find.text('查看详情'));
    await tester.pumpAndSettle();
    // 详情页的连续天数只由名称旁的胶囊承担，记录区不重复。
    expect(find.byType(NationalFocusStreakTags), findsOneWidget);
    expect(find.textContaining('累计成功日'), findsOneWidget);
    expect(find.byTooltip('当前连续点亮 0 天'), findsOneWidget);
    expect(find.byTooltip('历史最高连续点亮 0 天'), findsOneWidget);
    expect(find.textContaining('当前连续'), findsNothing);
    expect(find.byType(ExpansionTile), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openNode(tester, card);
    await tapAction(tester, '点亮');
    await pumpNationalFocusUi(tester);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.lit,
    );
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await pumpNationalFocusUi(tester);
    expect(find.text('全部确认 (1)'), findsOneWidget);
    await tester.tap(find.text('全部确认 (1)'));
    await pumpNationalFocusUi(tester);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.lit,
    );
    await openNode(tester, card);
    await tapAction(tester, '熄灭');
    await pumpNationalFocusUi(tester);
    expect(find.text('失败原因（可选）'), findsOneWidget);
    await tester.tap(find.text('暂不填写'));
    await pumpNationalFocusUi(tester);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.extinguished,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('待今日确认节点可直接主动熄灭，失败记录保留当时名称与说明', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard();
    await repository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, card);
    expect(find.text('确认'), findsOneWidget);
    await tapAction(tester, '熄灭');
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('暂不填写'));
    await pumpNationalFocusUi(tester);
    expect((await repository.getCard(card.id)).successfulDays, 1);
    expect((await repository.getCard(card.id)).failureReason, isNull);
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();
    await pumpNationalFocusUi(tester);
    await openRecords(tester);
    expect(find.text('国策失败记录'), findsOneWidget);
    await tester.tap(find.textContaining('（1 个节点）'));
    await pumpNationalFocusUi(tester);
    expect(find.text(card.name), findsWidgets);
    await tester.tap(find.byTooltip('更多'));
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('补充说明'));
    await pumpNationalFocusUi(tester);
    await tester.enterText(find.byType(TextFormField), '临时照顾家人');
    await tester.tap(find.text('保存'));
    await pumpNationalFocusUi(tester);
    await tester.tap(find.byTooltip('更多'));
    await pumpNationalFocusUi(tester);
    expect(find.text('编辑共同说明'), findsOneWidget);
    await tester.tap(find.text('编辑共同说明'));
    await pumpNationalFocusUi(tester);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '临时照顾家人',
    );
    await tester.tap(find.text('取消'));
    await pumpNationalFocusUi(tester);
    expect((await repository.getFailures()).single.sharedExplanation, '临时照顾家人');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('父节点熄灭级联后，后代在面板中不能点亮', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final parent = await createPlacedCard();
    final child = await repository.createCard(
      const NationalFocusCardDraft(
        name: '子节点',
        triggerCondition: '计划打开后',
        action: '先做第一项',
      ),
    );
    await repository.placeCard(cardId: child.id, parentId: parent.id);
    await repository.lightCard(parent.id);
    await repository.lightCard(child.id);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, parent);
    await tapAction(tester, '熄灭');
    await pumpNationalFocusUi(tester);
    expect(find.textContaining('也会熄灭 1 个后代'), findsOneWidget);
    await tester.tap(find.text('暂不填写'));
    await pumpNationalFocusUi(tester);
    expect(
      (await repository.getCard(child.id)).state,
      NationalFocusCardState.extinguished,
    );
    await openNode(tester, child);
    final primaryAction = find.byKey(
      const ValueKey('national-focus-primary-state-action'),
    );
    final light = tester.widget<FilledButton>(primaryAction);
    expect(light.onPressed, isNull);
    expect(
      find.descendant(of: primaryAction, matching: find.text('请先点亮父节点')),
      findsOneWidget,
    );
    expect(find.text('请先点亮父节点。'), findsNothing);
    await tester.tap(find.text('查看详情'));
    await tester.pumpAndSettle();
    expect(find.textContaining('因「${parent.name}」连带熄灭'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('卡片可改名，添加库中或新建子节点后自动放置但保持熄灭', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final parent = await createPlacedCard();
    final existing = await repository.createCard(
      const NationalFocusCardDraft(
        name: '已有子卡',
        triggerCondition: '触发',
        action: '行动',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, parent);
    expect(find.text('修改名称'), findsNothing);
    await tapAction(tester, '查看详情');
    await tester.pumpAndSettle();
    expect(find.text('修改名称'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('national-focus-detail-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '新的父名称');
    await tester.tap(find.text('保存'));
    await pumpNationalFocusUi(tester);
    expect((await repository.getCard(parent.id)).name, '新的父名称');
    expect(find.text('新的父名称'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openNode(tester, parent);
    await tapAction(tester, '添加子节点');
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('放入国策树'));
    await pumpNationalFocusUi(tester);
    final placed = await repository.getCard(existing.id);
    expect(placed.parentId, parent.id);
    expect(placed.state, NationalFocusCardState.extinguished);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  Future<void> createInLibrary(WidgetTester tester, String name) async {
    await tester.tap(
      find.byKey(const ValueKey('national-focus-library-create')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), name);
    await tester.enterText(find.byType(TextFormField).at(1), '执行行动');
    await tester.tap(find.text('保存到卡片库'));
    await pumpNationalFocusUi(tester);
  }

  testWidgets('普通卡片库新建后留在库中，不自动选择树位置', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await tester.tap(
      find.byKey(const ValueKey('national-focus-library-entry')),
    );
    await tester.pumpAndSettle();
    await createInLibrary(tester, '留在库中的卡');
    expect(find.text('国策卡片库'), findsOneWidget);
    expect((await repository.getLibraryCards()).single.name, '留在库中的卡');
    expect(await repository.getTreeCards(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('添加子节点中新建后直接挂到发起父节点且不点亮', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final parent = await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, parent);
    await tapAction(tester, '添加子节点');
    await tester.pumpAndSettle();
    await createInLibrary(tester, '新建的子国策');
    expect(find.text('国策卡片库'), findsNothing);
    final cards = await repository.getTreeCards();
    final child = cards.singleWhere((card) => card.id != parent.id);
    expect(child.name, '新建的子国策');
    expect(child.parentId, parent.id);
    expect(child.state, NationalFocusCardState.extinguished);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('添加待确认库卡保留原状态且提示确认，不自动点亮', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final parent = await createPlacedCard();
    await repository.lightCard(parent.id);
    final child = await repository.createCard(
      const NationalFocusCardDraft(
        name: '待恢复子卡',
        triggerCondition: '原条件',
        action: '原行动',
      ),
    );
    await repository.placeCard(cardId: child.id, parentId: null);
    await repository.lightCard(child.id);
    await repository.moveCardToLibrary(child.id);
    expect(
      (await repository.getCard(child.id)).state,
      NationalFocusCardState.pendingTodayConfirmation,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, parent);
    await tapAction(tester, '添加子节点');
    await tester.pumpAndSettle();
    await tester.tap(find.text('放入国策树'));
    await pumpNationalFocusUi(tester);
    final placed = await repository.getCard(child.id);
    expect(placed.parentId, parent.id);
    expect(placed.state, NationalFocusCardState.pendingTodayConfirmation);
    expect(find.textContaining('请确认。'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('有效节点不能移到熄灭父节点，移入库确认整子树语义', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final active = await createPlacedCard();
    final child = await repository.createCard(
      const NationalFocusCardDraft(
        name: '子卡',
        triggerCondition: '触发',
        action: '行动',
      ),
    );
    await repository.placeCard(cardId: child.id, parentId: active.id);
    final dark = await repository.createCard(
      const NationalFocusCardDraft(
        name: '熄灭父卡',
        triggerCondition: '触发',
        action: '行动',
      ),
    );
    await repository.placeCard(cardId: dark.id, parentId: null);
    await repository.lightCard(active.id);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, active);
    await tapAction(tester, '调整树中位置');
    await pumpNationalFocusUi(tester);
    await tester.tap(find.byKey(ValueKey('national-focus-node-${dark.id}')));
    await pumpNationalFocusUi(tester);
    expect((await repository.getCard(active.id)).parentId, isNull);
    await tester.tap(find.byTooltip('取消选择位置'));
    await pumpNationalFocusUi(tester);
    await openNode(tester, active);
    await tapAction(tester, '移入卡片库');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 张后代卡片将一起移入卡片库并解除父子关系'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '移入卡片库'));
    await pumpNationalFocusUi(tester);
    expect((await repository.getCard(active.id)).isInLibrary, isTrue);
    expect((await repository.getCard(child.id)).parentId, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('强化要求管理由编辑卡片进入', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await openNode(tester, card);
    expect(find.text('强化要求'), findsNothing);
    await tapAction(tester, '查看详情');
    await tester.tap(find.byKey(const ValueKey('national-focus-detail-edit')));
    await tester.pumpAndSettle();
    await tapAction(tester, '强化要求');
    await pumpNationalFocusUi(tester);
    expect(find.text('国策强化要求'), findsOneWidget);
    expect(find.text('基础要求'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('两倍字号窄屏节点和顶部操作可达且无裁切异常', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final card = await createPlacedCard();
    final longName = List.filled(12, '在重要工作开始之前保持专注').join();
    await repository.renameCard(cardId: card.id, name: longName);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    expect(
      find.byKey(const ValueKey('national-focus-library-entry')),
      findsOneWidget,
    );
    expect(find.byTooltip('更多'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('适应屏幕'));
    await tester.pump();
    final canvas = find.byKey(const ValueKey('national-focus-canvas'));
    final gestureSurface = find
        .ancestor(of: canvas, matching: find.byType(RawGestureDetector))
        .first;
    final canvasRect = tester.getRect(gestureSurface);
    for (final control in [find.byTooltip('适应屏幕')]) {
      final rect = tester.getRect(control);
      expect(rect.left, greaterThanOrEqualTo(canvasRect.left));
      expect(rect.right, lessThanOrEqualTo(canvasRect.right));
    }
    final node = find.byKey(ValueKey('national-focus-node-${card.id}'));
    await tester.ensureVisible(node);
    await tester.tap(node);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(longName),
      ),
      findsOneWidget,
    );
    expect(find.text('查看详情'), findsOneWidget);
    await tapAction(tester, '查看详情');
    expect(find.text('国策卡详情'), findsOneWidget);
    expect(find.text(longName), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('国策树内图标尺寸全部收口到 PactaIconSizes', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final allowed = <double>[
      PactaIconSizes.micro,
      PactaIconSizes.sm,
      PactaIconSizes.compact,
      PactaIconSizes.md,
      PactaIconSizes.lg,
      PactaIconSizes.hero,
      PactaIconSizes.heroLarge,
    ];
    void expectSemanticIcons(Finder scope, String label) {
      final icons = tester.widgetList<Icon>(
        find.descendant(of: scope, matching: find.byType(Icon)),
      );
      expect(icons, isNotEmpty, reason: '$label 至少要有一个图标');
      for (final icon in icons) {
        expect(
          icon.size,
          isNotNull,
          reason: '$label 的图标必须显式取 PactaIconSizes，不能落回默认 24dp',
        );
        expect(
          allowed,
          contains(icon.size),
          reason: '$label 的图标尺寸 ${icon.size} 不在语义尺度里',
        );
      }
    }

    final card = await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NationalFocusTreePage(repository: repository)),
      ),
    );
    await pumpNationalFocusUi(tester);
    final page = find.byType(NationalFocusTreePage);
    expectSemanticIcons(page, '简洁视图');
    await tester.tap(find.text('简洁视图'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('详细视图').last);
    await tester.pumpAndSettle();
    expectSemanticIcons(page, '详细视图');
    await openNode(tester, card);
    expectSemanticIcons(find.byType(BottomSheet), '节点面板');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('详细视图在窄屏两倍字号下无顶部状态条、有三行规则且不再有 根 胶囊', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final card = await createPlacedCard();
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.dark),
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);
    await tester.tap(find.text('简洁视图'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('详细视图').last);
    await tester.pumpAndSettle();

    final cardFinder = find.byKey(ValueKey('national-focus-card-${card.id}'));
    expect(cardFinder, findsOneWidget);
    expect(
      find.descendant(of: cardFinder, matching: find.byType(ColoredBox)),
      findsNothing,
      reason: '详细卡片不再有顶部 3dp 状态条',
    );
    // 顶层节点不再有「根」胶囊：根只由更粗的外框与外层 Semantics 表达。
    expect(
      find.descendant(of: cardFinder, matching: find.text('根')),
      findsNothing,
      reason: '详细卡片彻底移除 根 胶囊',
    );
    // 0 天：连续胶囊整块不渲染，也不留「连续 0 天」文字噪声。
    expect(
      find.descendant(
        of: cardFinder,
        matching: find.byType(NationalFocusStreakTags),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: cardFinder, matching: find.textContaining('连续 0 天')),
      findsNothing,
    );
    // 三态都不再在卡片里放状态文字胶囊。
    for (final label in const ['点亮', '确认', '熄灭']) {
      expect(
        find.descendant(of: cardFinder, matching: find.text(label)),
        findsNothing,
        reason: '详细卡片不再渲染 $label 状态文字',
      );
    }
    final rule = tester.widget<Text>(
      find.descendant(
        of: cardFinder,
        matching: find.text(card.effectiveAction),
      ),
    );
    expect(rule.maxLines, 3, reason: '两倍字号下规则升到最多三行');
    expect(rule.textAlign, TextAlign.start);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '详细视图最坏节点：180d/180d + 已内化 + 三行规则在 2 倍字号 ${brightness.name} 下不溢出',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final card = await createPlacedCard();
        // 180 个成功日是内化的判定线；直接改列，避免 180 次点亮拖慢用例。
        // 连续天数与历史最高同时给到三位数，胶囊行取最宽组合。
        await (database.update(
          database.localNationalFocusCards,
        )..where((row) => row.id.equals(card.id))).write(
          const LocalNationalFocusCardsCompanion(
            successfulDays: Value(180),
            currentConsecutiveDays: Value(180),
            bestConsecutiveDays: Value(180),
          ),
        );
        final internalized = await repository.getCard(card.id);
        expect(internalized.isTopLevel, isTrue);
        expect(internalized.isInternalized, isTrue);

        await tester.pumpWidget(
          MaterialApp(
            theme: pactaTheme(brightness),
            home: Scaffold(
              body: NationalFocusTreePage(
                repository: repository,
                now: () => now,
              ),
            ),
          ),
        );
        await pumpNationalFocusUi(tester);
        await tester.tap(find.text('简洁视图'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('详细视图').last);
        await tester.pumpAndSettle();

        final cardFinder = find.byKey(
          ValueKey('national-focus-card-${card.id}'),
        );
        expect(cardFinder, findsOneWidget);
        // 无顶部状态条，也没有状态文字胶囊。
        expect(
          find.descendant(of: cardFinder, matching: find.byType(ColoredBox)),
          findsNothing,
        );
        for (final label in const ['点亮', '确认', '熄灭']) {
          expect(
            find.descendant(of: cardFinder, matching: find.text(label)),
            findsNothing,
          );
        }
        // 胶囊行两枚同时在：连续天数（180d ×2）+ 已内化；「根」胶囊已移除。
        expect(
          find.descendant(
            of: cardFinder,
            matching: find.byType(NationalFocusStreakTags),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cardFinder, matching: find.text('根')),
          findsNothing,
          reason: '顶层节点不再渲染 根 胶囊',
        );
        final currentPill = find.descendant(
          of: cardFinder,
          matching: find.text('180d'),
        );
        expect(currentPill, findsNWidgets(2));
        final cardRect = tester.getRect(cardFinder);
        final pillFinders = <Finder>[
          currentPill.first,
          currentPill.last,
          find.descendant(of: cardFinder, matching: find.text('已内化')),
        ];
        for (final pillFinder in pillFinders) {
          expect(pillFinder, findsOneWidget, reason: '胶囊必须完整渲染');
          final rect = tester.getRect(pillFinder);
          expect(rect.left, greaterThanOrEqualTo(cardRect.left));
          expect(rect.right, lessThanOrEqualTo(cardRect.right));
          expect(rect.top, greaterThanOrEqualTo(cardRect.top));
          expect(rect.bottom, lessThanOrEqualTo(cardRect.bottom));
        }
        // 胶囊位于图标井右侧、标题正下方的右列，不回到整卡宽的独立一行。
        final nameRect = tester.getRect(
          find.descendant(of: cardFinder, matching: find.text(card.name)),
        );
        // 状态图标井里是唯一 18dp 图标：胶囊图标取 micro 档，因此这里能
        // 稳定拿到图标井右缘，与卡片当前状态无关。
        final iconRect = tester.getRect(
          find.descendant(
            of: cardFinder,
            matching: find.byWidgetPredicate(
              (widget) => widget is Icon && widget.size == PactaIconSizes.sm,
            ),
          ),
        );
        final tagsRect = tester.getRect(
          find.descendant(
            of: cardFinder,
            matching: find.byType(NationalFocusStreakTags),
          ),
        );
        expect(
          tagsRect.top,
          greaterThanOrEqualTo(nameRect.bottom),
          reason: '胶囊紧贴标题正下方',
        );
        expect(
          tagsRect.left,
          greaterThan(iconRect.right),
          reason: '胶囊在图标井右侧的标题列内',
        );
        // 头部与正文之间的 1dp 柔化分隔线在 2 倍字号下仍完整落在卡内，
        // 且严格夹在胶囊行与三行规则之间。
        final dividerRect = tester.getRect(
          find.byKey(const ValueKey('national-focus-node-rule-divider')),
        );
        expect(dividerRect.height, closeTo(1, 0.01));
        expect(dividerRect.left, greaterThanOrEqualTo(cardRect.left));
        expect(dividerRect.right, lessThanOrEqualTo(cardRect.right));
        expect(dividerRect.top, greaterThanOrEqualTo(tagsRect.bottom));
        expect(
          dividerRect.bottom,
          lessThanOrEqualTo(
            tester
                .getRect(
                  find.descendant(
                    of: cardFinder,
                    matching: find.text(card.effectiveAction),
                  ),
                )
                .top,
          ),
          reason: '分隔线在规则正文之上',
        );
        final rule = tester.widget<Text>(
          find.descendant(
            of: cardFinder,
            matching: find.text(card.effectiveAction),
          ),
        );
        expect(rule.maxLines, 3, reason: '两倍字号下规则最多三行');
        // Wrap 允许换行，但整张卡不得溢出：溢出会以 RenderFlex 异常上报。
        expect(tester.takeException(), isNull);
        // 页面持有周期计时器：先卸树再结束用例，避免残留 Timer 断言。
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      },
    );
  }

  // 纵轴对齐契约：页头、工具栏、每日结算与画布必须共用同一个 gutter 真源。
  for (final size in const [Size(393, 873), Size(1280, 800)]) {
    testWidgets('页头／工具栏／每日结算／画布共享同一 gutter 左缘 ${size.width}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await createPlacedCard();
      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: Scaffold(body: NationalFocusTreePage(repository: repository)),
        ),
      );
      await pumpNationalFocusUi(tester);

      final gutter = PactaSpacing.gutterFor(size.width);
      final header = tester.getRect(find.byType(PactaPageHeader));
      final headerTitle = tester.getRect(
        find.descendant(
          of: find.byType(PactaPageHeader),
          matching: find.text('国策树'),
        ),
      );
      expect(headerTitle.left, closeTo(header.left, 0.01));

      // 工具栏与页头同一内容列：视图下拉与页头左缘像素对齐。
      final viewMenu = tester.getRect(find.byType(PactaPopupMenuButton<bool>));
      expect(viewMenu.left, closeTo(header.left, 0.01));

      final summary = find.byKey(
        const ValueKey('national-focus-checkpoint-summary'),
      );
      expect(summary, findsOneWidget, reason: '每日结算不再另起一行悬置');
      final summaryRect = tester.getRect(summary);
      final canvas = find.byType(NationalFocusTreeCanvas);
      expect(canvas, findsOneWidget);

      // 每日结算与工具栏同排并贴右缘，不另起一行独占高度。
      expect(
        (summaryRect.center.dy - viewMenu.center.dy).abs(),
        lessThanOrEqualTo(2.0),
        reason: '摘要与工具栏同行对齐',
      );
      expect(
        summaryRect.bottom,
        lessThanOrEqualTo(viewMenu.bottom + 0.01),
        reason: '摘要与工具栏同排',
      );
      expect(summaryRect.right, closeTo(header.right, 0.01));

      if (size.width <= PactaSpacing.maxContentWidth) {
        // 窄屏共用同一条左缘纵轴：页头与画布左缘完全重合。
        expect(header.left, closeTo(gutter, 0.01));
        expect(tester.getRect(canvas).left, closeTo(gutter, 0.01));
      }
      expect(
        tester.getRect(canvas).left,
        closeTo(gutter, 0.01),
        reason: '画布横向边距同样来自 gutterFor',
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('祖先待确认与熄灭在操作面板中区分提示，覆盖独立子节点与组成员', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    });
    final root = await createPlacedCard();
    final child = await repository.createCard(
      const NationalFocusCardDraft(name: '子卡', action: '子行动'),
    );
    await repository.placeCard(cardId: child.id, parentId: root.id);
    final member = await repository.createCard(
      const NationalFocusCardDraft(name: '组成员', action: '成员行动'),
    );
    await repository.placeCard(cardId: member.id, parentId: null);
    final group = await repository.createGroup(
      draft: NationalFocusGroupDraft(name: '上级组', allowedFailures: 0),
      memberCardIds: [member.id],
      parentCardId: root.id,
    );
    final downstream = await repository.createCard(
      const NationalFocusCardDraft(name: '组下游', action: '下游行动'),
    );
    await repository.placeCard(cardId: downstream.id, parentGroupId: group.id);
    await repository.lightCard(root.id);
    await repository.lightCard(child.id);
    await repository.lightCard(member.id);
    await repository.lightCard(downstream.id);

    // 换日后全部进入待今日确认：子节点与组成员均被待确认祖先阻挡。
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await pumpNationalFocusUi(tester);

    Future<void> expectPrimaryButton({
      required NationalFocusCard card,
      required bool enabled,
      required String label,
    }) async {
      await openNode(tester, card);
      final primaryAction = find.byKey(
        const ValueKey('national-focus-primary-state-action'),
      );
      final button = tester.widget<FilledButton>(primaryAction);
      expect(button.onPressed != null, enabled);
      expect(
        find.descendant(of: primaryAction, matching: find.text(label)),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }

    await expectPrimaryButton(
      card: child,
      enabled: false,
      label: '请先确认父节点今日有效',
    );
    await expectPrimaryButton(
      card: member,
      enabled: false,
      label: '请先确认父节点今日有效',
    );
    await expectPrimaryButton(
      card: downstream,
      enabled: false,
      label: '请先确认父节点今日有效',
    );

    // 确认 root 后：child 与 member 解除阻挡；group 仍待确认故 downstream 仍受阻。
    await repository.lightCard(root.id);
    await pumpNationalFocusUi(tester);
    await expectPrimaryButton(card: child, enabled: true, label: '确认');
    await expectPrimaryButton(card: member, enabled: true, label: '确认');
    await expectPrimaryButton(
      card: downstream,
      enabled: false,
      label: '请先确认父节点今日有效',
    );

    // 确认 member 使 group 成为 lit 后，downstream 解除阻挡；若熄灭 root，
    // member 与 downstream 提示改为「请先点亮父节点」。
    await repository.lightCard(member.id);
    await pumpNationalFocusUi(tester);
    await expectPrimaryButton(card: downstream, enabled: true, label: '确认');

    await repository.extinguishCard(cardId: root.id);
    await pumpNationalFocusUi(tester);
    await expectPrimaryButton(card: member, enabled: false, label: '请先点亮父节点');
    await expectPrimaryButton(
      card: downstream,
      enabled: false,
      label: '请先点亮父节点',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
