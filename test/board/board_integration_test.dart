import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';

import '../support/fake_auth_repository.dart';
import '../support/focus_session_seed.dart';
import '../support/plan_navigation.dart';

void main() {
  for (final activeDays in [0, 1, 7]) {
    testWidgets('融合卡片 $activeDays 日活动在实际宽度切换后保留事实和顺序', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final database = PactaDatabase(NativeDatabase.memory());
      const user = 'support';
      var now = DateTime(2026, 11, 12, 10);
      final tasks = LocalTaskRepository(
        database: database,
        userId: user,
        now: () => now,
      );
      final focus = LocalFocusRepository(
        database: database,
        userId: user,
        now: () => now,
      );
      final tree = LocalNationalFocusRepository(
        database: database,
        userId: user,
        now: () => now,
      );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '今日目标',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '准备材料',
          classification: TaskClassification.regular,
        ),
      );
      // 看板只显示置顶目标摘要与下一项任务；完整列表在计划页。
      await tasks.setGoalPinned(goal.id, isPinned: true);
      for (var day = 0; day < activeDays; day++) {
        final start = DateTime(2026, 11, 12 - day, 8);
        final end = start.add(const Duration(minutes: 13));
        await seedFocusSessions(
          database,
          userId: user,
          sessions: [
            FocusSession(
              id: 'day-$day',
              taskId: task.id,
              mode: FocusChainMode.regular,
              durationSeconds: 780,
              startedAt: start,
              endsAt: end,
              completedAt: end,
              status: FocusSessionStatus.completed,
              effectiveSeconds: 780,
              effectiveIntervals: [
                FocusTimeInterval(startedAt: start, endedAt: end),
              ],
              reviewDisposition: FocusRecordDisposition.accepted,
            ),
          ],
        );
      }
      await focus.settleDueSessions();
      if (activeDays > 0) {
        final card = await tree.createCard(
          const NationalFocusCardDraft(
            name: '先写第一步',
            triggerCondition: '开始前',
            action: '写一步',
          ),
        );
        await tree.placeCard(cardId: card.id, parentId: null);
        await tree.lightCard(card.id);
        now = DateTime(2026, 11, 13, 10);
        await tree.settleDueCheckpoints();
        now = DateTime(2026, 11, 12, 10);
      }
      try {
        tester.view.physicalSize = const Size(1200, 800);
        await tester.pumpWidget(
          PactaApp(
            authRepository: FakeAuthRepository()..signedInUser = user,
            taskRepositoryFactory: (_) => tasks,
            focusRepositoryFactory: (_) => focus,
            nationalFocusRepositoryFactory: (_) => tree,
            displayClock: () => now,
          ),
        );
        await tester.pumpAndSettle();
        await openData(tester);
        for (final width in [
          1200.0,
          1041.0,
          1040.0,
          1039.0,
          546.0,
          320.0,
          1200.0,
        ]) {
          tester.view.physicalSize = Size(width, 800);
          await tester.pumpAndSettle();
          final title = tester.getRect(
            find.descendant(
              of: find.byType(PactaPageHeader),
              matching: find.text('数据'),
            ),
          );
          final fusedCard = tester.getRect(
            find.byKey(const ValueKey('board-focus-national-card')),
          );
          if (tester.getSize(find.byType(BoardPage)).width >= 960) {
            // 宽屏双栏不出现顶槽切换胶囊：置顶摘要留在左栏。
            expect(
              find.byKey(const ValueKey('board-top-slot-pinned')),
              findsNothing,
              reason: '两栏布局不重复渲染顶槽置顶视图',
            );
            // 有置顶目标时宽屏两栏：左侧置顶摘要，右侧 420dp 融合卡，
            // 两栏顶部对齐；页头仍横跨整页。
            final pinnedTitle = tester.getRect(find.text('置顶目标'));
            // 置顶标题所在行（标题 + 管理按钮）的顶边就是左栏起点。
            final pinnedRow = tester.getRect(
              find
                  .ancestor(of: find.text('置顶目标'), matching: find.byType(Row))
                  .first,
            );
            expect(fusedCard.left, greaterThan(pinnedTitle.right));
            expect(fusedCard.top, greaterThan(title.bottom));
            expect(
              fusedCard.top,
              moreOrLessEquals(pinnedRow.top, epsilon: 0.5),
              reason: '宽屏两栏顶部对齐',
            );
          } else {
            // 单栏：置顶目标并进融合卡顶槽的胶囊切换，不再压成独立超高
            // 区块。先切到置顶目标确认下一项完整可读，再切回国策状态让
            // 后续断言看到今日计数。
            final pinnedTab = find.byKey(
              const ValueKey('board-top-slot-pinned'),
            );
            await tester.ensureVisible(pinnedTab);
            await tester.pumpAndSettle();
            await tester.tap(pinnedTab);
            await tester.pumpAndSettle();
            final pinnedSummary = find.textContaining('下一项：准备材料');
            expect(pinnedSummary, findsOneWidget);
            expect(
              tester.getRect(pinnedSummary).top,
              greaterThan(fusedCard.top),
              reason: '置顶目标在融合卡顶槽内，而不是融合卡上方的独立区块',
            );
            expect(
              tester.getRect(pinnedSummary).bottom,
              lessThan(tester.getRect(find.text('专注热力月历')).top),
              reason: '顶槽仍在热力月历之上，月历保持首屏主角',
            );
            await tester.tap(
              find.byKey(const ValueKey('board-top-slot-status')),
            );
            await tester.pumpAndSettle();
          }
          // 卡片顶部：当前展示月份 + 今日国策实时状态。
          expect(find.text('2026年11月'), findsOneWidget);
          expect(
            find.text(activeDays == 0 ? '国策树尚无节点' : '待确认 1'),
            findsOneWidget,
          );
          // 中部热力月历：选中今天，按 5 档专注热力铺底色。
          expect(find.text('专注热力月历'), findsOneWidget);
          final todayCell = find.byKey(const ValueKey('board-focus-day-12'));
          expect(todayCell, findsOneWidget);
          expect(
            find.descendant(of: todayCell, matching: find.text('今')),
            findsOneWidget,
          );
          // 底部日期详情：今天与真实专注时长。
          expect(find.text('11月12日（今日）'), findsOneWidget);
          // 详情按“选中的这一天”给时长，不是整月或近 7 天汇总。
          expect(find.text(activeDays == 0 ? '0 分钟' : '13 分钟'), findsOneWidget);
          expect(tester.takeException(), isNull, reason: 'width=$width');
          // 今天没有安排时只保留「今日安排（0 项）」标题，空态正文已删除。
          await tester.scrollUntilVisible(
            find.text('今日安排（0 项）'),
            200,
            scrollable: find
                .descendant(
                  of: find.byType(BoardPage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(find.text('今日安排（0 项）'), findsOneWidget);
          expect(find.text('今天还没有安排。'), findsNothing);
          expect(tester.takeException(), isNull, reason: 'width=$width');
          await tester.scrollUntilVisible(
            find.descendant(
              of: find.byType(PactaPageHeader),
              matching: find.text('数据'),
            ),
            -300,
            scrollable: find
                .descendant(
                  of: find.byType(BoardPage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
        }
        // 今日国策状态整卡可点：直达国策树。
        await tester.ensureVisible(
          find.byKey(const ValueKey('board-today-national-focus')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('board-today-national-focus')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NationalFocusTreePage), findsOneWidget);
        if (activeDays > 0) {
          expect(find.text('全部确认（1）'), findsOneWidget);
        }
        expect(find.byTooltip('更多'), findsOneWidget);
        // 国策树现在是践行内部的视图：切回数据核对置顶摘要仍在。
        await openData(tester);
        expect(find.textContaining('下一项：准备材料'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await focus.dispose();
        await tree.dispose();
        await database.close();
      }
    });
  }
  testWidgets('320宽长任务仍完整呈现预计、已专注、待核对和截止并可开始', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = PactaDatabase(NativeDatabase.memory());
    final now = DateTime(2026, 11, 12, 10);
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'readable',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'readable',
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: 'readable',
      now: () => now,
    );
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '发布前逐项核实跨团队验收与产品规划的长目标名称',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      TaskDraft(
        title: '整理发布清单并核对跨团队交付材料的长中文任务',
        description: '先检查版本说明、截图和所有待确认事项',
        estimatedMinutes: 120,
        deadline: DateTime(2026, 11, 15, 18, 30),
        classification: TaskClassification.regular,
      ),
    );
    for (final disposition in [
      FocusRecordDisposition.accepted,
      FocusRecordDisposition.pendingReview,
    ]) {
      final start = DateTime(
        2026,
        11,
        11,
        disposition == FocusRecordDisposition.accepted ? 9 : 10,
      );
      final end = start.add(const Duration(minutes: 13));
      await seedFocusSessions(
        database,
        userId: 'readable',
        sessions: [
          FocusSession(
            id: disposition.name,
            taskId: task.id,
            mode: FocusChainMode.regular,
            durationSeconds: 780,
            startedAt: start,
            endsAt: end,
            completedAt: end,
            status: FocusSessionStatus.completed,
            effectiveSeconds: 780,
            effectiveIntervals: [
              FocusTimeInterval(startedAt: start, endedAt: end),
            ],
            reviewDisposition: disposition,
          ),
        ],
      );
    }
    await focus.settleDueSessions();
    try {
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = 'readable',
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
        ),
      );
      await tester.pumpAndSettle();
      await openPlan(tester);
      for (final fact in ['120 分钟', '已专注 13 分钟', '截止 2026-11-15 18:30']) {
        final text = find.textContaining(fact);
        expect(text, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(text);
        expect(paragraph.didExceedMaxLines, isFalse, reason: '$fact 必须直接可读');
      }
      final play = find.byTooltip('开始专注');
      expect(tester.getSize(play).width, greaterThanOrEqualTo(40));
      expect(tester.getRect(play).right, lessThanOrEqualTo(320));
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(find.text('开始专注'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.text(task.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await focus.dispose();
      await tree.dispose();
      await database.close();
    }
  });

  testWidgets('看板保留国策与近期投入摘要，计划保留任务进度与专注入口', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var now = DateTime.utc(2026, 9, 22, 8);
    final taskRepository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      now: () => now,
    );
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
      now: () => now,
    );
    final nationalFocusRepository = LocalNationalFocusRepository(
      database: database,
      userId: 'user@example.com',
      now: () => now,
    );
    final goal = await taskRepository.createGoal(
      const GoalDraft(title: '发布', classification: TaskClassification.regular),
    );
    final task = await taskRepository.createTask(
      goal.id,
      const TaskDraft(
        title: '整理发布材料',
        classification: TaskClassification.regular,
        estimatedMinutes: 10,
      ),
    );
    final session = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    now = now.add(const Duration(minutes: 13));
    await focusRepository.abandonSession(
      sessionId: session.id,
      failureReason: '验证看板采用实际投入时间',
    );
    final card = await nationalFocusRepository.createCard(
      const NationalFocusCardDraft(
        name: '开始工作前',
        triggerCondition: '开始工作前',
        action: '写下第一步',
      ),
    );
    await nationalFocusRepository.placeCard(cardId: card.id, parentId: null);
    await nationalFocusRepository.lightCard(card.id);
    now = DateTime.utc(2026, 9, 22, 20, 1);
    await nationalFocusRepository.settleDueCheckpoints();

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        taskRepositoryFactory: (_) => taskRepository,
        focusRepositoryFactory: (_) => focusRepository,
        nationalFocusRepositoryFactory: (_) => nationalFocusRepository,
        displayClock: () => now,
      ),
    );
    await tester.pumpAndSettle();
    await openData(tester);

    // 融合卡片：今日国策实时状态 + 专注热力月历 + 日期详情。
    expect(find.text('专注与国策'), findsOneWidget);
    expect(find.textContaining('检查点'), findsNothing);
    expect(find.text('时区'), findsNothing);
    expect(find.text('日历来源'), findsNothing);
    expect(find.text('待确认 1'), findsOneWidget);
    await tester.ensureVisible(find.text('专注热力月历'));
    // 9月22日的 13 分钟专注落在日期详情里，不是“近期 7 天”汇总。
    expect(find.text('9月22日（今日）'), findsOneWidget);
    expect(find.text('13 分钟'), findsOneWidget);
    // 今天选中时不在日期详情重复国策汇总，只由顶部「今日国策状态」说一次。
    expect(find.textContaining('国策记录'), findsNothing);
    // 完整任务列表与开始入口迁到计划：看板不再展开全部任务。
    expect(find.text('整理发布材料'), findsNothing);

    await openPlan(tester);
    expect(find.text('整理发布材料'), findsOneWidget);
    expect(find.textContaining('已专注 13 分钟'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('开始专注'));
    await tester.tap(find.byTooltip('开始专注'));
    await tester.pumpAndSettle();
    expect(find.text('开始专注'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('整理发布材料'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await openData(tester);
    expect(find.byType(BoardPage), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('board-today-national-focus')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('board-today-national-focus')));
    await tester.pumpAndSettle();
    expect(find.text('全部确认（1）'), findsOneWidget);
    expect(find.byTooltip('更多'), findsOneWidget);
    expect(find.text('失败记录'), findsNothing);
    expect(find.text('整理发布材料'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('计划页可按目标收起任务，并限制长目标和任务名称的行数', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var fixtureNow = DateTime.utc(2026, 10, 8, 8);
    final taskRepository = LocalTaskRepository(
      database: database,
      userId: 'user@example.com',
      now: () => fixtureNow,
    );
    final focusRepository = LocalFocusRepository(
      database: database,
      userId: 'user@example.com',
    );
    final nationalFocusRepository = LocalNationalFocusRepository(
      database: database,
      userId: 'user@example.com',
    );
    final longGoalTitle = List.filled(8, '用于验证长目标名称显示高度的文字').join();
    final longTaskTitle = List.filled(10, '用于验证长任务名称不会撑高看板的文字').join();
    final firstGoal = await taskRepository.createGoal(
      GoalDraft(
        title: longGoalTitle,
        classification: TaskClassification.regular,
      ),
    );
    await taskRepository.createTask(
      firstGoal.id,
      TaskDraft(
        title: longTaskTitle,
        classification: TaskClassification.regular,
      ),
    );
    fixtureNow = fixtureNow.add(const Duration(minutes: 1));
    final secondGoal = await taskRepository.createGoal(
      const GoalDraft(title: '另一个目标', classification: TaskClassification.elite),
    );
    await taskRepository.createTask(
      secondGoal.id,
      const TaskDraft(title: '另一个任务', classification: TaskClassification.elite),
    );

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'user@example.com',
        taskRepositoryFactory: (_) => taskRepository,
        focusRepositoryFactory: (_) => focusRepository,
        nationalFocusRepositoryFactory: (_) => nationalFocusRepository,
      ),
    );
    await tester.pumpAndSettle();
    await openPlan(tester);

    expect(find.text(longTaskTitle), findsOneWidget);
    final goalTitle = tester.widget<Text>(find.text(longGoalTitle));
    final taskTitle = tester.widget<Text>(find.text(longTaskTitle));
    expect(goalTitle.maxLines, 2);
    expect(goalTitle.overflow, TextOverflow.ellipsis);
    expect(taskTitle.maxLines, 2);
    expect(taskTitle.overflow, TextOverflow.ellipsis);

    final firstGoalCard = find.ancestor(
      of: find.text(longGoalTitle),
      matching: find.byType(Card),
    );
    final collapseButton = find.descendant(
      of: firstGoalCard,
      matching: find.byTooltip('收起任务'),
    );
    await tester.ensureVisible(collapseButton);
    await tester.tap(find.text(longGoalTitle));
    await tester.pumpAndSettle();

    expect(find.text(longTaskTitle), findsNothing);
    expect(
      find.descendant(of: firstGoalCard, matching: find.text('添加任务')),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.text('另一个任务'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('另一个任务'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(longGoalTitle),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('1 项任务'), findsWidgets);
    final collapsedCountFinder = find.descendant(
      of: firstGoalCard,
      matching: find.text('1 项任务，进行中'),
    );
    expect(collapsedCountFinder, findsOneWidget);
    final collapsedCount = tester.widget<Text>(collapsedCountFinder);
    expect(collapsedCount.data, '1 项任务，进行中');
    expect(collapsedCount.maxLines, isNull);
    final theme = Theme.of(tester.element(collapsedCountFinder));
    expect(collapsedCount.style?.fontSize, theme.textTheme.bodySmall?.fontSize);
    expect(collapsedCount.style?.color, theme.colorScheme.onSurfaceVariant);

    final expandButton = find.descendant(
      of: firstGoalCard,
      matching: find.byTooltip('展开任务'),
    );
    await tester.ensureVisible(expandButton);
    await tester.tap(expandButton);
    await tester.pumpAndSettle();
    expect(find.text(longTaskTitle), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('启动目的地的回顾提示与计划正文之间保留间距，卡片不贴边', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = PactaDatabase(NativeDatabase.memory());
    const user = 'board-pinned-gap';
    final now = DateTime(2026, 11, 12, 10);
    final tasks = LocalTaskRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '置顶目标',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '准备材料',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.setGoalPinned(goal.id, isPinned: true);
    await seedFocusSessions(
      database,
      userId: user,
      sessions: [
        FocusSession(
          id: 'clock-review-gap',
          taskId: task.id,
          mode: FocusChainMode.regular,
          durationSeconds: 1500,
          startedAt: DateTime(2026, 11, 12, 9),
          endsAt: DateTime(2026, 11, 12, 9, 25),
          completedAt: DateTime(2026, 11, 12, 9, 25),
          status: FocusSessionStatus.completed,
          effectiveSeconds: 1500,
          effectiveIntervals: [
            FocusTimeInterval(
              startedAt: DateTime(2026, 11, 12, 9),
              endedAt: DateTime(2026, 11, 12, 9, 25),
              measuredDurationSeconds: 1500,
              clockReviewStatus: FocusClockReviewStatus.pending,
            ),
          ],
          reviewDisposition: FocusRecordDisposition.accepted,
        ),
      ],
    );

    try {
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = user,
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          displayClock: () => now,
        ),
      );
      await tester.pumpAndSettle();

      // 时钟核对提示跟随启动目的地（计划）出现在首屏顶部；正文（页头）
      // 紧随其后，两者之间至少留 8dp，卡片不贴边。
      final promptText = find.textContaining('段专注时间待核对');
      expect(promptText, findsOneWidget);
      final promptCard = find
          .ancestor(of: promptText, matching: find.byType(Card))
          .first;
      final header = find.byType(PactaPageHeader);
      expect(header, findsOneWidget);
      expect(
        tester.getRect(header).top - tester.getRect(promptCard).bottom,
        greaterThanOrEqualTo(PactaSpacing.sm),
        reason: '启动提示与计划正文之间至少留 8dp',
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await focus.dispose();
      await tree.dispose();
      await database.close();
    }
  });

  testWidgets('跨 960dp 与 2 倍字号重排：置顶目标随布局切换并重算默认页签', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final database = PactaDatabase(NativeDatabase.memory());
    const user = 'board-late-cards';
    final now = DateTime(2026, 11, 12, 10);
    final tasks = LocalTaskRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    // 广播流：看板与常驻的国策树页会各自订阅同一份卡片投影。
    final cards = StreamController<List<NationalFocusCard>>.broadcast();
    final tree = _LateTreeRepository(cards.stream);
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '季度目标',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '准备材料',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.setGoalPinned(goal.id, isPinned: true);

    // 卡片未到达时页面停在无限动画的加载态：只能有限推进，不能 pumpAndSettle。
    Future<void> pumpFrames() async {
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    try {
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = user,
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          displayClock: () => now,
        ),
      );
      await pumpFrames();
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('数据'),
        ),
      );
      await pumpFrames();

      // 1200dp / 1x：两栏，置顶摘要在左栏，顶槽不重复渲染胶囊。
      expect(find.text('置顶目标'), findsOneWidget);
      expect(find.byKey(const ValueKey('board-top-slot-pinned')), findsNothing);
      expect(
        find.byKey(ValueKey('board-pinned-goal-${goal.id}')),
        findsOneWidget,
      );

      // 2 倍字号把同一宽度压回单栏：置顶目标并进顶槽胶囊。
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await pumpFrames();
      expect(
        find.byKey(const ValueKey('board-top-slot-pinned')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('board-top-slot-status')),
        findsOneWidget,
      );
      // 国策卡片尚未到达：默认页签仍是国策状态，不预先替用户选置顶。
      expect(
        find.byKey(ValueKey('board-pinned-goal-${goal.id}')),
        findsNothing,
      );

      cards.add([_litCard('late-card')]);
      await pumpFrames();
      // 异步迟到的卡片触发默认页签重算：全部确认 → 直接落在置顶目标。
      expect(
        find.byKey(ValueKey('board-pinned-goal-${goal.id}')),
        findsOneWidget,
      );
      expect(find.textContaining('下一项：准备材料'), findsOneWidget);

      // 回到 1x：重新两栏，摘要在左栏，顶槽胶囊消失。
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      await pumpFrames();
      expect(find.byKey(const ValueKey('board-top-slot-pinned')), findsNothing);
      expect(
        find.byKey(ValueKey('board-pinned-goal-${goal.id}')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await cards.close();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
      await database.close();
    }
  });

  testWidgets('宽屏960dp以上无置顶时融合卡单栏最多720dp并水平居中', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = PactaDatabase(NativeDatabase.memory());
    const user = 'board-unpinned-wide';
    final now = DateTime(2026, 11, 12, 10);
    final tasks = LocalTaskRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    // 有目标但不置顶：宽屏不画左栏摘要，融合卡走居中单栏。
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '暂不置顶的季度目标',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '暂不置顶的任务',
        classification: TaskClassification.regular,
      ),
    );
    try {
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = user,
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          displayClock: () => now,
        ),
      );
      await tester.pumpAndSettle();
      await openData(tester);

      final boardRect = tester.getRect(find.byType(BoardPage));
      expect(
        boardRect.width,
        greaterThanOrEqualTo(960),
        reason: '前提：看板内容宽度进入 ≥960dp 的宽屏布局',
      );
      // 无置顶且无读取错误：宽屏不绘制左栏置顶摘要，也不再渲染顶槽胶囊。
      expect(find.text('置顶目标'), findsNothing);
      expect(find.byKey(const ValueKey('board-top-slot-pinned')), findsNothing);

      final cardRect = tester.getRect(
        find.byKey(const ValueKey('board-focus-national-card')),
      );
      expect(
        cardRect.width,
        lessThanOrEqualTo(720),
        reason: '无置顶时单栏内容最大 720dp',
      );
      expect(
        cardRect.center.dx,
        moreOrLessEquals(boardRect.center.dx, epsilon: 0.5),
        reason: '无置顶时单栏在看板内水平居中',
      );
      expect(
        (cardRect.left - boardRect.left) - (boardRect.right - cardRect.right),
        moreOrLessEquals(0, epsilon: 0.5),
        reason: '720dp 上限两侧留白对称',
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tree.dispose();
      await focus.dispose();
      await database.close();
    }
  });
}

class _LateTreeRepository extends UnavailableNationalFocusRepository {
  _LateTreeRepository(this.cards);

  final Stream<List<NationalFocusCard>> cards;

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => cards;

  @override
  Stream<List<NationalFocusFailure>> watchFailures() => Stream.value(const []);

  @override
  Future<void> settleDueCheckpoints() async {}
}

NationalFocusCard _litCard(String id) => NationalFocusCard(
  id: id,
  name: '迟到节点',
  triggerCondition: '开始前',
  action: '写一步',
  isInTree: true,
  state: NationalFocusCardState.lit,
  createdAt: DateTime.utc(2026, 9, 1),
  updatedAt: DateTime.utc(2026, 9, 1),
  currentConsecutiveDays: 5,
);
