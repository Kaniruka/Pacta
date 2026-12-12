import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

const _rule = '允许短暂起身接水';
const _historyEntry = ValueKey('focus-history-entry');
const _allowanceManage = ValueKey('focus-allowance-manage');

void main() {
  testWidgets('进行中的专注可从专注链恢复进入', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await fixture.focus.startSession(
      taskId: fixture.taskId,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    await _openFocusChain(tester, fixture);

    expect(find.text('已有进行中的专注'), findsOneWidget);
    expect(find.text('已暂停的专注'), findsNothing);
    await tester.tap(find.text('返回专注'));
    await _boundedSettle(tester);

    expect(find.byType(FocusSessionPage), findsOneWidget);
    expect(find.text('专注进行中'), findsWidgets);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('暂停中的专注在专注链首屏显示暂停恢复条', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    final session = await fixture.focus.startSession(
      taskId: fixture.taskId,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    await fixture.focus.pauseSession(session.id, ruleText: _rule);
    await _openFocusChain(tester, fixture);

    expect(find.text('已暂停的专注'), findsOneWidget);
    expect(find.text('已有进行中的专注'), findsNothing);
    expect(find.text('返回专注'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('focus-recovery-session')),
        matching: find.byIcon(Icons.pause_circle_outline),
      ),
      findsOneWidget,
      reason: '暂停恢复条使用暂停图标',
    );
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('预约准备恢复条保留三个动作并可返回准备页', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await fixture.focus.startAppointment(
      taskId: fixture.taskId,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
      preparation: const Duration(minutes: 10),
    );
    await _openFocusChain(tester, fixture);

    expect(find.text('已有预约准备'), findsOneWidget);
    expect(find.text('返回准备'), findsOneWidget);
    expect(find.text('提前进入专注'), findsOneWidget);
    expect(find.text('取消预约'), findsOneWidget);

    await tester.tap(find.text('返回准备'));
    await _boundedSettle(tester);
    expect(find.byType(AppointmentPreparationPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('执行中的暂停仍可选择下必为例作为依据', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    final session = await fixture.focus.startSession(
      taskId: fixture.taskId,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    await _openFocusChain(tester, fixture);
    await tester.tap(find.text('返回专注'));
    await _boundedSettle(tester);
    expect(find.byType(FocusSessionPage), findsOneWidget);

    // 进行中操作区已重构：暂停变成上排左侧的 tonal 填充按钮。
    await tester.tap(find.byKey(const ValueKey('focus-session-pause-button')));
    await _boundedSettle(tester);
    expect(find.text('选择下必为例'), findsOneWidget);

    await tester.tap(find.text(_rule));
    await _boundedSettle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '确认暂停'));
    await _boundedSettle(tester);

    final paused = await fixture.focus.getActiveSession();
    expect(paused!.id, session.id);
    expect(paused.isPaused, isTrue);
    expect(paused.pauseRuleText, _rule);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('暂停时新建并使用的许可在返回专注链首屏后回填数量', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await fixture.focus.startSession(
      taskId: fixture.taskId,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    // 恢复条占据一段高度后，默认 800×600 视口会把许可入口挤出懒加载区；
    // 用常见手机高度让入口始终构建在树里，数量断言才真实有效。
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _openFocusChain(tester, fixture);
    expect(find.text('1 条持续许可'), findsOneWidget);

    await tester.tap(find.text('返回专注'));
    await _boundedSettle(tester);
    expect(find.byType(FocusSessionPage), findsOneWidget);

    // 暂停弹窗内直接新建一条规则并立即选用；首屏缓存必须随返回刷新。
    await tester.tap(find.byKey(const ValueKey('focus-session-pause-button')));
    await _boundedSettle(tester);
    expect(find.text('选择下必为例'), findsOneWidget);
    await tester.tap(find.text('新建并使用'));
    await _boundedSettle(tester);
    expect(find.text('新建并使用下必为例'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '允许查询相关资料');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await _boundedSettle(tester);
    expect(find.text('允许查询相关资料'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '确认暂停'));
    await _boundedSettle(tester);

    final paused = await fixture.focus.getActiveSession();
    expect(paused!.isPaused, isTrue);
    expect(paused.pauseRuleText, '允许查询相关资料');

    await tester.pageBack();
    await _boundedSettle(tester);
    expect(find.byType(FocusSessionPage), findsNothing);
    expect(find.text('2 条持续许可'), findsOneWidget);
    expect(find.text('1 条持续许可'), findsNothing);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('从预约进入专注暂停并新建许可后，返回专注链首屏同样回填数量', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await fixture.focus.startAppointment(
      taskId: fixture.taskId,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
      preparation: const Duration(minutes: 10),
    );
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _openFocusChain(tester, fixture);
    expect(find.text('1 条持续许可'), findsOneWidget);

    await tester.tap(find.text('返回准备'));
    await _boundedSettle(tester);
    expect(find.byType(AppointmentPreparationPage), findsOneWidget);

    await tester.tap(find.text('提前进入专注'));
    await _boundedSettle(tester);
    expect(find.byType(FocusSessionPage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('focus-session-pause-button')));
    await _boundedSettle(tester);
    expect(find.text('选择下必为例'), findsOneWidget);
    await tester.tap(find.text('新建并使用'));
    await _boundedSettle(tester);
    await tester.enterText(find.byType(TextField), '预约期间临时离席');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await _boundedSettle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '确认暂停'));
    await _boundedSettle(tester);

    await tester.pageBack();
    await _boundedSettle(tester);
    expect(find.byType(FocusSessionPage), findsNothing);
    expect(find.byType(AppointmentPreparationPage), findsNothing);
    expect(find.text('2 条持续许可'), findsOneWidget);
    expect(find.text('1 条持续许可'), findsNothing);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('专注链首屏的许可管理入口可新建规则并回填数量', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _openFocusChain(tester, fixture);
    expect(find.text('1 条持续许可'), findsOneWidget);

    await tester.ensureVisible(find.byKey(_allowanceManage));
    await _boundedSettle(tester);
    await tester.tap(find.byKey(_allowanceManage));
    await _boundedSettle(tester);
    expect(find.byType(PrecedentRulesPage), findsOneWidget);
    expect(find.text('下必为例'), findsWidgets);
    expect(find.text(_rule), findsOneWidget);

    await tester.tap(find.text('新建规则'));
    await _boundedSettle(tester);
    expect(find.text('新建下必为例'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '允许查询相关资料');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await _boundedSettle(tester);
    expect(find.text('允许查询相关资料'), findsOneWidget);

    await tester.pageBack();
    await _boundedSettle(tester);
    expect(find.text('2 条持续许可'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('专注链已挂载后从计划新建预约，恢复条实时出现并在取消后清除', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _openFocusChain(tester, fixture);
    expect(find.text('已有预约准备'), findsNothing);

    // Create the appointment through the real Plan entry after Focus Chain has
    // already mounted; the recovery strip must update without a session.
    await _openDestination(tester, '计划');
    await tester.ensureVisible(find.byTooltip('开始专注'));
    await _boundedSettle(tester);
    await tester.tap(find.byTooltip('开始专注'));
    await _boundedSettle(tester);
    await tester.tap(find.text('10 分钟'));
    await _boundedSettle(tester);
    await tester.tap(find.text('开始准备（10 分钟）'));
    await _boundedSettle(tester);
    expect(find.byType(AppointmentPreparationPage), findsOneWidget);

    await tester.pageBack();
    await _boundedSettle(tester);
    await _openDestination(tester, '专注链');
    expect(find.text('已有预约准备'), findsOneWidget);
    expect(find.text('返回准备'), findsOneWidget);
    expect(find.text('提前进入专注'), findsOneWidget);
    expect(find.text('取消预约'), findsOneWidget);
    expect(find.text('已有进行中的专注'), findsNothing);
    expect(await fixture.focus.getActiveSession(), isNull);

    await tester.tap(find.text('取消预约'));
    await _boundedSettle(tester);
    await tester.enterText(find.byType(TextField), '实时刷新验证');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await _boundedSettle(tester);
    expect(find.text('已有预约准备'), findsNothing);
    expect(find.text('返回准备'), findsNothing);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('计划入口恢复已创建的预约：进入准备页且不重开设置、不新增预约', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _openFocusChain(tester, fixture);

    // 先从计划页的真实入口创建预约：首次进入必须打开专注设置弹窗。
    await _openDestination(tester, '计划');
    await tester.ensureVisible(find.byTooltip('开始专注'));
    await _boundedSettle(tester);
    await tester.tap(find.byTooltip('开始专注'));
    await _boundedSettle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('10 分钟'));
    await _boundedSettle(tester);
    await tester.tap(find.text('开始准备（10 分钟）'));
    await _boundedSettle(tester);
    expect(find.byType(AppointmentPreparationPage), findsOneWidget);
    final appointment = (await fixture.focus.getActiveAppointment())!;
    expect(await fixture.focus.getAppointments(), hasLength(1));

    // 返回计划页后从同一任务再次进入：必须交接已有预约的准备页。
    await tester.pageBack();
    await _boundedSettle(tester);
    expect(find.byType(PlanPage), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('开始专注'));
    await _boundedSettle(tester);
    await tester.tap(find.byTooltip('开始专注'));
    await _boundedSettle(tester);

    expect(find.text('预约准备'), findsOneWidget);
    expect(find.byType(AppointmentPreparationPage), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing, reason: '已有活动预约时不再打开设置弹窗');
    expect((await fixture.focus.getActiveAppointment())?.id, appointment.id);
    expect(
      await fixture.focus.getAppointments(),
      hasLength(1),
      reason: '恢复已有预约不能新建第二个预约',
    );
    expect(await fixture.focus.getSessions(), isEmpty);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('历史入口在两种常见手机宽度下都可达', (tester) async {
    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      final fixture = await _Fixture.create();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        PactaApp(
          authRepository: fixture.auth,
          taskRepositoryFactory: (_) => fixture.tasks,
          focusRepositoryFactory: (_) => fixture.focus,
        ),
      );
      await _boundedSettle(tester);
      await _openFocusChain(tester, fixture, pump: false);
      expect(
        find.byKey(_historyEntry),
        findsOneWidget,
        reason: '${size.width}',
      );
      await tester.tap(find.byKey(_historyEntry));
      await _boundedSettle(tester);
      expect(find.text('专注历史'), findsWidgets);
      await tester.pageBack();
      await _boundedSettle(tester);
      await _disposeWidget(tester);
      await fixture.dispose();
    }
  });
}

Future<void> _openDestination(WidgetTester tester, String label) async {
  // 专注链是践行内部的视图：先落到践行，再点内部切换器，不依赖底栏布局。
  if (label == '专注链') {
    await tester.tap(
      find.descendant(of: destinationHost(), matching: find.text('践行')),
    );
    await _boundedSettle(tester);
    await tester.tap(find.byKey(const ValueKey('practice-switcher-focus')));
    await _boundedSettle(tester);
    return;
  }
  await tester.tap(
    find.descendant(of: destinationHost(), matching: find.text(label)),
  );
  await _boundedSettle(tester);
}

Future<void> _openFocusChain(
  WidgetTester tester,
  _Fixture fixture, {
  bool pump = true,
}) async {
  if (pump) {
    await tester.pumpWidget(
      PactaApp(
        authRepository: fixture.auth,
        taskRepositoryFactory: (_) => fixture.tasks,
        focusRepositoryFactory: (_) => fixture.focus,
      ),
    );
    await _boundedSettle(tester);
  }
  await _openDestination(tester, '专注链');
}

/// 有界等待：推进路由与对话框动画，不等周期性定时器。
Future<void> _boundedSettle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _disposeWidget(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 300));
}

class _Fixture {
  _Fixture({
    required this.database,
    required this.auth,
    required this.tasks,
    required this.focus,
    required this.taskId,
  });

  final PactaDatabase database;
  final FakeAuthRepository auth;
  final LocalTaskRepository tasks;
  final LocalFocusRepository focus;
  final String taskId;

  static Future<_Fixture> create() async {
    const userId = 'focus-chain-recovery';
    final database = PactaDatabase(NativeDatabase.memory());
    final tasks = LocalTaskRepository(database: database, userId: userId);
    var now = DateTime(2026, 11, 15, 9);
    final focus = LocalFocusRepository(
      database: database,
      userId: userId,
      now: () => now,
    );
    await focus.createPrecedentRule(text: _rule);
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '恢复入口验收',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '阅读一章，留下三个要点',
        classification: TaskClassification.regular,
        estimatedMinutes: 30,
      ),
    );
    return _Fixture(
      database: database,
      auth: FakeAuthRepository()..signedInUser = userId,
      tasks: tasks,
      focus: focus,
      taskId: task.id,
    );
  }

  Future<void> dispose() async {
    await database.close();
  }
}
