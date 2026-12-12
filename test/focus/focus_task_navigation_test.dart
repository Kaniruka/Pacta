import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

void main() {
  testWidgets('专注主页不预览任务，二级页筛选并保留取消设置后的筛选', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final tasks = LocalTaskRepository(database: database, userId: 'navigation');
    final focus = LocalFocusRepository(
      database: database,
      userId: 'navigation',
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: 'navigation',
    );
    addTearDown(database.close);
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '导航验收目标',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '普通任务',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '精锐任务',
        classification: TaskClassification.elite,
        estimatedMinutes: 40,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '双模式任务',
        classification: TaskClassification.regular,
      ),
    );
    final completed = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '已完成任务',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.setTaskCompletion(completed.id, isComplete: true);
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'navigation',
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
        nationalFocusRepositoryFactory: (_) => tree,
      ),
    );
    await tester.pumpAndSettle();
    await openDestination(tester, '专注链');
    expect(find.text('普通任务'), findsNothing);
    expect(find.text('精锐任务'), findsNothing);
    expect(find.text('可选任务 3 个'), findsOneWidget);
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    expect(find.text('普通任务'), findsOneWidget);
    expect(find.text('精锐任务'), findsOneWidget);
    expect(find.text('双模式任务'), findsOneWidget);
    expect(find.text('已完成任务'), findsNothing);
    // 「全部」页按目标分组：目标名只在折叠头上出现一次，组内副标题
    // 不再重复「导航验收目标，」前缀。
    expect(find.text('导航验收目标'), findsOneWidget, reason: '目标名只在分组头上出现一次');
    expect(find.textContaining('导航验收目标，'), findsNothing);
    // 无预计时长的任务只写「尚未专注」，不再出现「预计时长：未设置」占位。
    expect(find.text('尚未专注'), findsNWidgets(2));
    expect(find.textContaining('未设置'), findsNothing);
    expect(find.text('已专注 0 分 / 40 分钟'), findsOneWidget);
    await tester.tap(find.text('精锐').first);
    await tester.pumpAndSettle();
    expect(find.text('普通任务'), findsNothing);
    expect(find.text('双模式任务'), findsNothing, reason: '旧双分类任务已归一为普通');
    await tester.tap(find.text('精锐任务'));
    await tester.pumpAndSettle();
    expect(find.text('开始倒计时'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('普通任务'), findsNothing);
    expect(find.text('精锐任务'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('选择任务'), findsOneWidget);
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('双模式任务'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('普通链')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
  testWidgets('大量任务取消和返回设置保持筛选与屏幕位置，启动后返回主页', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final h = _Harness();
    addTearDown(h.database.close);
    final goal = await h.tasks.createGoal(
      const GoalDraft(
        title: '长列表目标',
        classification: TaskClassification.regular,
      ),
    );
    for (var i = 0; i < 60; i++) {
      h.now = h.now.add(const Duration(seconds: 1));
      await h.tasks.createTask(
        goal.id,
        TaskDraft(title: '浏览任务 $i', classification: TaskClassification.regular),
      );
    }
    await h.show(tester);
    expect(find.text('可选任务 60 个'), findsOneWidget);
    expect(find.text('浏览任务 0'), findsNothing);
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('普通').first);
    await tester.pumpAndSettle();
    // PageView 自身也是一个 Scrollable：只让当前任务列表滚动。
    final taskList = find.descendant(
      of: find.byKey(const ValueKey('focus-task-picker-pager')),
      matching: find.byType(ListView),
    );
    await tester.scrollUntilVisible(
      find.text('浏览任务 30'),
      300,
      scrollable: find.descendant(
        of: taskList,
        matching: find.byType(Scrollable),
      ),
      maxScrolls: 100,
    );
    await tester.ensureVisible(find.text('浏览任务 30'));
    await tester.pumpAndSettle();
    final position = tester.getTopLeft(find.text('浏览任务 30'));
    await tester.tap(find.text('浏览任务 30'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('浏览任务 30')), position);
    await tester.tap(find.text('浏览任务 30'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('浏览任务 30')), position);
    await tester.tap(find.text('浏览任务 30'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始倒计时'));
    await tester.pumpAndSettle();
    final session = (await h.focus.getActiveSession())!;
    expect(session.mode, FocusChainMode.regular);
    expect(session.durationSeconds, 25 * 60);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('选择任务'), findsOneWidget);
    expect(find.text('全部'), findsNothing);
    expect((await h.focus.getActiveSession())?.id, session.id);
    expect(await h.focus.getSessions(), hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('普通任务固定普通链：弹窗不提供换链，预约记录保持普通链', (tester) async {
    final h = _Harness();
    addTearDown(h.database.close);
    final goal = await h.tasks.createGoal(
      const GoalDraft(
        title: '模式目标',
        classification: TaskClassification.regular,
      ),
    );
    await h.tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '可选模式任务',
        classification: TaskClassification.regular,
      ),
    );
    await h.show(tester);
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('可选模式任务'));
    await tester.pumpAndSettle();
    // 普通任务 1:1 锁定普通链：分段只读，点另一条链不改变选择。
    final modeSwitch = find.byKey(const ValueKey('focus-setup-mode-switch'));
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('普通链')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<SegmentedButton<FocusChainMode>>(modeSwitch)
          .onSelectionChanged,
      isNull,
      reason: '分类锁定后弹窗不提供换链入口',
    );
    await tester.tap(
      find.descendant(of: modeSwitch, matching: find.text('精锐链')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<SegmentedButton<FocusChainMode>>(modeSwitch).selected,
      {FocusChainMode.regular},
    );
    await tester.tap(find.text('开始准备（15 分钟）'));
    await tester.pumpAndSettle();
    final appointment = (await h.focus.getActiveAppointment())!;
    expect(appointment.mode, FocusChainMode.regular);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await h.focus.cancelAppointment(
      appointmentId: appointment.id,
      failureReason: '导航模式回归验证',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await h.show(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('可选模式任务'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<FocusChainMode>>(
            find.byKey(const ValueKey('focus-setup-mode-switch')),
          )
          .selected,
      {FocusChainMode.regular},
      reason: '普通任务始终固定在普通链',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('从计划页开始的普通任务专注固定普通链，下次选择仍为普通链', (tester) async {
    final h = _Harness();
    addTearDown(h.database.close);
    final goal = await h.tasks.createGoal(
      const GoalDraft(
        title: '入口目标',
        classification: TaskClassification.regular,
      ),
    );
    await h.tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '入口任务',
        classification: TaskClassification.regular,
      ),
    );
    await h.show(tester);
    await openDestination(tester, '计划');
    await tester.tap(find.byTooltip('开始专注'));
    await tester.pumpAndSettle();
    expect(find.text('普通链'), findsOneWidget);
    await tester.tap(find.text('开始倒计时'));
    await tester.pumpAndSettle();
    final session = (await h.focus.getActiveSession())!;
    expect(session.mode, FocusChainMode.regular);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await h.focus.abandonSession(sessionId: session.id, failureReason: '测试结束');
    await tester.pumpAndSettle();
    await openDestination(tester, '专注链');
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('入口任务'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<FocusChainMode>>(
            find.byKey(const ValueKey('focus-setup-mode-switch')),
          )
          .selected,
      {FocusChainMode.regular},
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('窄屏两倍字号恢复长任务预约时准备配置可读且不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final h = _Harness();
    addTearDown(h.database.close);
    final goal = await h.tasks.createGoal(
      const GoalDraft(
        title: '恢复目标',
        classification: TaskClassification.regular,
      ),
    );
    final task = await h.tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '准备一项名称很长的任务并保留原来的预约',
        classification: TaskClassification.regular,
      ),
    );
    final appointment = await h.focus.startAppointment(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    await h.show(tester);
    await tester.ensureVisible(find.text('选择任务'));
    await tester.tap(find.text('选择任务'));
    await tester.pumpAndSettle();
    // 配置卡里的 TextField 自带一个横向 Scrollable，页面因此不止一个
    // Scrollable；scrollUntilVisible 不指定时会对 find.byType(Scrollable)
    // 取 single，直接抛 Too many elements。这里锁定纵向的外层列表。
    await tester.scrollUntilVisible(
      find.text('准备配置'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('准备配置'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect((await h.focus.getActiveAppointment())?.id, appointment.id);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  for (final state in ['active', 'paused', 'appointment']) {
    testWidgets('原任务完成并删除后入口恢复 $state 原流程', (tester) async {
      final h = _Harness();
      addTearDown(h.database.close);
      final goal = await h.tasks.createGoal(
        const GoalDraft(
          title: '原目标',
          classification: TaskClassification.regular,
        ),
      );
      final task = await h.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '原任务',
          classification: TaskClassification.regular,
        ),
      );
      final String id;
      if (state == 'appointment') {
        id = (await h.focus.startAppointment(
          taskId: task.id,
          mode: FocusChainMode.regular,
          duration: const Duration(minutes: 40),
        )).id;
      } else {
        id = (await h.focus.startSession(
          taskId: task.id,
          mode: FocusChainMode.regular,
          duration: const Duration(minutes: 40),
        )).id;
        if (state == 'paused') {
          await h.focus.pauseSession(id, ruleText: '必要时允许短暂离开');
        }
      }
      await h.tasks.setTaskCompletion(task.id, isComplete: true);
      await h.tasks.deleteGoal(goal.id);
      await h.show(tester);
      expect(find.text('可选任务 0 个'), findsOneWidget);
      await tester.ensureVisible(find.text('选择任务'));
      await tester.tap(find.text('选择任务'));
      await tester.pumpAndSettle();
      expect(find.text('原任务（已删除）'), findsOneWidget);
      if (state == 'appointment') {
        expect(find.text('预约准备'), findsOneWidget);
        expect((await h.focus.getActiveAppointment())?.id, id);
        expect(await h.focus.getAppointments(), hasLength(1));
        expect(await h.focus.getSessions(), isEmpty);
      } else {
        expect((await h.focus.getActiveSession())?.id, id);
        expect((await h.focus.getActiveSession())?.isPaused, state == 'paused');
        expect(await h.focus.getSessions(), hasLength(1));
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('选择任务'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  }
}

class _Harness {
  var now = DateTime.utc(2026, 10, 23, 8);
  final database = PactaDatabase(NativeDatabase.memory());
  late final tasks = LocalTaskRepository(
    database: database,
    userId: 'flows',
    now: () => now,
  );
  late final focus = LocalFocusRepository(
    database: database,
    userId: 'flows',
    now: () => now,
  );
  late final tree = LocalNationalFocusRepository(
    database: database,
    userId: 'flows',
  );
  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'flows',
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
        nationalFocusRepositoryFactory: (_) => tree,
      ),
    );
    await tester.pumpAndSettle();
    await openDestination(tester, '专注链');
  }
}
