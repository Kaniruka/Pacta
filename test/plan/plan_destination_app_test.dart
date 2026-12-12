import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_check_circle.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:pacta/src/ui/pacta_page_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';

/// 票 07「计划目的地」的 App 级覆盖：四目的地、目标/任务完整管理、
/// 置顶与手动顺序持久化、一条任务多条安排、独立事项、提醒存储，
/// 以及数据只保留摘要、安排完成与任务完成仍然分开。
const _user = 'plan-destination-app';

class _Harness {
  _Harness(this.database);

  final PactaDatabase database;
  late LocalTaskRepository tasks;
  late LocalFocusRepository focus;
  late LocalNationalFocusRepository nationalFocus;
  late LocalScheduleRepository schedules;

  /// 每次 pump 都按同一份数据库重建仓储，等价于「关掉应用再打开」。
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1000, 1400),
    DateTime Function() displayClock = DateTime.now,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tasks = LocalTaskRepository(database: database, userId: _user);
    focus = LocalFocusRepository(database: database, userId: _user);
    nationalFocus = LocalNationalFocusRepository(
      database: database,
      userId: _user,
    );
    schedules = LocalScheduleRepository(database: database, userId: _user);
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = _user,
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
        nationalFocusRepositoryFactory: (_) => nationalFocus,
        scheduleRepositoryFactory: (_) => schedules,
        displayClock: displayClock,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 挂载中的 StreamBuilder 会让 Drift close 一直等待，先卸载再关闭。
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    const limit = Duration(seconds: 10);
    await focus.dispose().timeout(limit, onTimeout: () {});
    await nationalFocus.dispose().timeout(limit, onTimeout: () {});
    await database.close().timeout(limit, onTimeout: () {});
  }
}

Finder _navigation() {
  final rail = find.byType(NavigationRail);
  return rail.evaluate().isNotEmpty ? rail : find.byType(NavigationBar);
}

Finder _navDestination(String label) =>
    find.descendant(of: _navigation(), matching: find.text(label));

Future<void> _openDestination(WidgetTester tester, String label) async {
  await tester.tap(_navDestination(label));
  await tester.pumpAndSettle();
}

/// 有些目的地会持续播放加载动画，只等固定帧数，避免 pumpAndSettle 超时。
Future<void> _switchDestination(WidgetTester tester, String label) async {
  await tester.tap(_navDestination(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openPlan(WidgetTester tester) => _openDestination(tester, '计划');

Future<void> _openCalendar(WidgetTester tester) async {
  await _openPlan(tester);
  await tester.tap(find.text('日历'));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Finder _taskTile(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ListTile));

/// 目标卡已不再提供内联图标栏：管理动作统一走"按住不动"的操作面板。
Future<void> _openGoalActions(WidgetTester tester, String title) async {
  await tester.longPress(find.text(title));
  await tester.pumpAndSettle();
}

/// 任务行同理：内层列表认领指针，弹出的是任务菜单而不是目标菜单。
Future<void> _openTaskActions(WidgetTester tester, String title) async {
  await tester.longPress(find.text(title));
  await tester.pumpAndSettle();
}

Finder _scheduleTile(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ListTile));

Future<void> _createGoal(WidgetTester tester, String title) async {
  await tester.tap(find.text('新建目标'));
  await tester.pumpAndSettle();
  await tester.enterText(_field('目标名称'), title);
  await tester.tap(find.text('保存'));
  await tester.pumpAndSettle();
}

/// 0 任务目标用可点的空态引导行起手：「添加任务」已移入目标长按菜单。
Future<void> _addTask(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text('暂无任务，点击添加'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('暂无任务，点击添加'));
  await tester.pumpAndSettle();
  await tester.enterText(_field('任务名称'), title);
  await tester.tap(find.text('保存'));
  await tester.pumpAndSettle();
}

Future<void> _createSchedule(
  WidgetTester tester,
  String title, {
  String? task,
  String? reminder,
}) async {
  await tester.ensureVisible(find.text('新建安排'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('新建安排'));
  await tester.pumpAndSettle();
  await tester.enterText(_field('名称'), title);
  // C7：关联目标改成三档分段控件。要关联任务先切到「关联任务」档，
  // 任务下拉才会出现；默认档是「独立事项」，那一档没有下拉。
  await tester.ensureVisible(find.text('关联任务'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('关联任务'));
  await tester.pumpAndSettle();
  if (task != null) {
    await tester.tap(find.byKey(const ValueKey('schedule-editor-task-link')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(task).last);
    await tester.pumpAndSettle();
  }
  if (reminder != null) {
    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(reminder).last);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('保存'));
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  // 平台时区是系统边界：测试固定为 UTC，日历日期与显示时区才可复现。
  setUp(() {
    // 目标级"隐藏已完成"偏好走内存实现：读取在首帧后完成，不抢拖拽手势。
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => call.method == 'getLocalTimezone' ? 'Etc/UTC' : null,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
  });

  testWidgets('四个目的地按顺序出现，计划页提供目标与日历两个视图', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(tester);

      const labels = ['计划', '践行', '数据', '我的'];
      for (final label in labels) {
        expect(_navDestination(label), findsOneWidget, reason: '目的地 $label');
      }
      for (var index = 1; index < labels.length; index++) {
        expect(
          _top(tester, _navDestination(labels[index])),
          greaterThan(_top(tester, _navDestination(labels[index - 1]))),
          reason: '目的地顺序',
        );
      }

      await _openPlan(tester);
      expect(find.byType(PlanPage), findsOneWidget);
      expect(find.text('目标与任务'), findsOneWidget);

      await tester.tap(find.text('日历'));
      await tester.pumpAndSettle();
      expect(find.text('新建安排'), findsOneWidget);
      expect(find.text('添加事项'), findsNothing);

      // 国策树与专注链是践行内部的两个视图。
      await _switchDestination(tester, '践行');
      expect(find.byType(NationalFocusTreePage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('practice-switcher-focus')));
      await tester.pumpAndSettle();
      expect(find.byType(FocusChainPage), findsOneWidget);
      expect(
        find.byType(NationalFocusTreePage, skipOffstage: false),
        findsOneWidget,
      );

      await _switchDestination(tester, '我的');
      expect(find.byType(MyPage), findsOneWidget);

      await _switchDestination(tester, '数据');
      expect(find.byType(BoardPage), findsOneWidget);
      // 数据页头标题是「数据」：底部导航也有同名文案，必须精确到页头。
      expect(
        find.descendant(
          of: find.byType(PactaPageHeader),
          matching: find.text('数据'),
        ),
        findsOneWidget,
      );
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('计划页完成目标与任务的新建、编辑、完成与删除', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(tester);
      await _openPlan(tester);

      await _createGoal(tester, '季度复盘');
      expect(find.text('季度复盘'), findsOneWidget);
      expect(find.text('暂无任务，未完成'), findsOneWidget);

      await _addTask(tester, '写提纲');
      expect(find.text('写提纲'), findsOneWidget);
      expect(find.text('1 项任务，进行中'), findsOneWidget);

      await tester.tap(find.text('写提纲'));
      await tester.pumpAndSettle();
      expect(find.text('编辑任务'), findsOneWidget);
      await tester.enterText(_field('任务名称'), '写提纲（修订）');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('写提纲（修订）'), findsOneWidget);
      expect(
        (await harness.tasks.getGoals()).single.tasks.single.title,
        '写提纲（修订）',
      );

      await tester.tap(
        find.descendant(
          of: _taskTile('写提纲（修订）'),
          matching: find.byType(PactaCheckCircle),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        (await harness.tasks.getGoals()).single.tasks.single.isComplete,
        isTrue,
      );
      expect(find.text('1 项任务，已完成'), findsOneWidget);

      await _openTaskActions(tester, '写提纲（修订）');
      expect(find.text('标记未完成'), findsOneWidget);
      await tester.tap(find.text('删除任务'));
      await tester.pumpAndSettle();
      expect(find.text('删除任务？'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('写提纲（修订）'), findsNothing);
      expect(find.text('季度复盘'), findsOneWidget);
      expect(find.text('暂无任务，未完成'), findsOneWidget);
      // C10：卡片底部不再挂「显示/隐藏已完成」按钮，切换只在目标长按菜单。
      expect(find.textContaining('已完成 ('), findsNothing);

      await _openGoalActions(tester, '季度复盘');
      await tester.tap(find.text('删除目标'));
      await tester.pumpAndSettle();
      expect(find.text('删除目标和任务？'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('季度复盘'), findsNothing);
      expect(find.text('还没有目标'), findsOneWidget);
      expect(await harness.tasks.getGoals(), isEmpty);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('置顶多个目标可手动排序，重开应用后顺序保持一致', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(tester);
      for (final title in ['目标甲', '目标乙', '目标丙']) {
        await harness.tasks.createGoal(
          GoalDraft(title: title, classification: TaskClassification.regular),
        );
      }
      await tester.pumpAndSettle();
      await _openPlan(tester);

      await _openGoalActions(tester, '目标乙');
      await tester.tap(find.text('置顶目标').last);
      await tester.pumpAndSettle();
      await _openGoalActions(tester, '目标甲');
      await tester.tap(find.text('置顶目标').last);
      await tester.pumpAndSettle();

      // 两处分区小标题都走谷歌蓝 PactaSectionHeader，不再是灰色小字。
      expect(find.byType(PactaSectionHeader), findsNWidgets(2));
      final pinnedHeader = find.widgetWithText(PactaSectionHeader, '置顶目标');
      final othersHeader = find.widgetWithText(PactaSectionHeader, '其他目标');
      expect(pinnedHeader, findsOneWidget);
      expect(othersHeader, findsOneWidget);
      // 工单 05：置顶分区有 2 项即可排序，提示只出现在「置顶目标」；
      // 相邻「其他目标」不再重复同一条提示。
      expect(find.text('长按拖动排序'), findsOneWidget);
      expect(
        find.descendant(of: pinnedHeader, matching: find.text('长按拖动排序')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: othersHeader, matching: find.text('长按拖动排序')),
        findsNothing,
      );
      final pinnedTitle = find.descendant(
        of: pinnedHeader,
        matching: find.text('置顶目标'),
      );
      expect(
        tester.widget<Text>(pinnedTitle).style?.color,
        Theme.of(tester.element(pinnedTitle)).colorScheme.primary,
        reason: '分区标题取主蓝色，与全站分组标题一致',
      );
      // 标题左缘与目标卡片对齐，组件默认的 4dp 内缩在计划页要归零。
      final pinnedCard = find
          .ancestor(of: find.text('目标乙'), matching: find.byType(Card))
          .first;
      expect(
        tester.getRect(pinnedTitle).left,
        closeTo(tester.getRect(pinnedCard).left, 0.5),
      );
      expect(
        _top(tester, find.text('目标乙')),
        lessThan(_top(tester, find.text('目标甲'))),
      );
      expect(
        _top(tester, find.text('目标甲')),
        lessThan(_top(tester, find.text('目标丙'))),
      );

      // 按住拖动直接改手动顺序：乙向下越过甲。
      final drag = await tester.startGesture(
        tester.getCenter(find.text('目标乙')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      for (var step = 0; step < 15; step++) {
        await drag.moveBy(const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(
        _top(tester, find.text('目标甲')),
        lessThan(_top(tester, find.text('目标乙'))),
      );
      expect(find.text('编辑目标'), findsNothing, reason: '拖拽不应弹出操作面板');

      final pinnedOrder = [
        for (final goal in await harness.tasks.getGoals())
          if (goal.isPinned) goal.title,
      ];
      expect(pinnedOrder, ['目标甲', '目标乙']);

      // 关掉应用再打开：顺序来自持久化数据，不是内存状态。
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await harness.pump(tester);
      await _openPlan(tester);
      expect(
        _top(tester, find.text('目标甲')),
        lessThan(_top(tester, find.text('目标乙'))),
      );
      expect(find.text('置顶目标'), findsOneWidget);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('一条任务可挂多条安排，提醒只存配置且完成安排不等于完成任务', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(tester);
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '写作',
          classification: TaskClassification.regular,
        ),
      );
      final task = await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '写报告',
          classification: TaskClassification.regular,
        ),
      );
      await tester.pumpAndSettle();
      await _openCalendar(tester);

      await _createSchedule(tester, '上午整理', task: '写报告', reminder: '提前 10 分钟');
      expect(find.text('上午整理'), findsOneWidget);
      expect(find.text('任务：写报告'), findsOneWidget);
      expect(find.text('提前 10 分钟提醒'), findsOneWidget);
      expect(find.textContaining('1 项安排'), findsOneWidget);

      await _createSchedule(tester, '下午复核', task: '写报告');
      expect(find.text('下午复核'), findsOneWidget);
      expect(find.textContaining('2 项安排'), findsOneWidget);

      final schedules = await harness.schedules.getSchedules();
      expect(schedules, hasLength(2));
      expect({for (final schedule in schedules) schedule.taskId}, {task.id});
      expect(
        schedules
            .singleWhere((schedule) => schedule.title == '上午整理')
            .reminderMinutesBefore,
        10,
      );

      await tester.tap(
        find.descendant(
          of: _scheduleTile('下午复核'),
          matching: find.byType(PactaCheckCircle),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        (await harness.schedules.getSchedules())
            .singleWhere((schedule) => schedule.title == '下午复核')
            .isCompleted,
        isTrue,
      );
      expect(
        (await harness.tasks.getGoals()).single.tasks.single.isComplete,
        isFalse,
        reason: '完成一条安排不等于完成专注，也不自动勾选任务',
      );

      await tester.tap(
        find.descendant(
          of: _scheduleTile('上午整理'),
          matching: find.byTooltip('安排操作'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除安排'));
      await tester.pumpAndSettle();
      expect(find.text('删除这条安排？'), findsOneWidget);
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('上午整理'), findsNothing);
      expect(find.text('下午复核'), findsOneWidget);
      expect(await harness.schedules.getSchedules(), hasLength(1));
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('独立事项可单独新建、改期、完成与删除，不需要目标或任务', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(tester);
      await _openCalendar(tester);

      await _createSchedule(tester, '取快递');
      expect(find.text('取快递'), findsOneWidget);
      expect(find.text('独立事项'), findsOneWidget);

      await tester.tap(_scheduleTile('取快递'));
      await tester.pumpAndSettle();
      expect(find.text('编辑安排'), findsOneWidget);
      await tester.enterText(_field('名称'), '取快递并寄件');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('取快递并寄件'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: _scheduleTile('取快递并寄件'),
          matching: find.byType(PactaCheckCircle),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        (await harness.schedules.getSchedules()).single.isCompleted,
        isTrue,
      );

      await tester.tap(
        find.descendant(
          of: _scheduleTile('取快递并寄件'),
          matching: find.byTooltip('安排操作'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('改期'));
      await tester.pumpAndSettle();
      expect(find.text('改期'), findsWidgets);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.text('取快递并寄件'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: _scheduleTile('取快递并寄件'),
          matching: find.byTooltip('安排操作'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除安排'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('取快递并寄件'), findsNothing);
      expect(await harness.schedules.getSchedules(), isEmpty);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('数据只保留摘要，任务管理与专注入口都在计划页', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(tester);
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '发布',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '整理素材',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.setGoalPinned(goal.id, isPinned: true);
      await tester.pumpAndSettle();
      await _openDestination(tester, '数据');

      // 默认视口 800x600 是单栏且没有国策节点：顶槽默认停在「国策状态」，
      // 置顶摘要收在「置顶目标（1）」胶囊后面。先断言胶囊与条数，再切页签；
      // 宽屏双栏没有胶囊，置顶摘要直接在当前版面里。
      final pinnedTab = find.byKey(const ValueKey('board-top-slot-pinned'));
      if (pinnedTab.evaluate().isNotEmpty) {
        expect(pinnedTab, findsOneWidget);
        expect(find.text('置顶目标（1）'), findsOneWidget);
        await tester.ensureVisible(pinnedTab);
        await tester.pumpAndSettle();
        await tester.tap(pinnedTab);
        await tester.pumpAndSettle();
      } else {
        expect(find.text('置顶目标'), findsOneWidget);
      }
      expect(find.text('发布'), findsOneWidget);
      expect(find.text('下一项：整理素材'), findsOneWidget);
      expect(find.text('整理素材'), findsNothing, reason: '数据不展开任务列表');
      expect(find.text('添加任务'), findsNothing);
      expect(find.byTooltip('开始专注'), findsNothing);
      // 原「国策状态」与「近期专注活动」融合为一张「专注与国策」卡片。
      expect(find.text('专注与国策'), findsOneWidget);

      await _openPlan(tester);
      expect(find.byType(PlanPage), findsOneWidget);
      expect(find.text('整理素材'), findsOneWidget);
      expect(find.byTooltip('开始专注'), findsOneWidget);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('数据「当日安排」子卡重复点按同一天仍重新定位计划日历', (tester) async {
    final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
    try {
      await harness.pump(
        tester,
        displayClock: () => DateTime.utc(2026, 11, 15, 12),
      );
      await _openDestination(tester, '数据');
      final schedulePanel = find.byKey(
        const ValueKey('board-focus-schedule-panel'),
      );
      await tester.ensureVisible(schedulePanel);
      await tester.pumpAndSettle();
      await tester.tap(schedulePanel);
      await tester.pumpAndSettle();

      expect(find.byType(PlanPage), findsOneWidget);
      expect(find.textContaining('11月15日（0 项安排）'), findsOneWidget);

      // 用户在日历里自己换到 20 日。
      await tester.tap(find.text('20'));
      await tester.pumpAndSettle();
      expect(find.textContaining('11月20日（0 项安排）'), findsOneWidget);

      // 回数据再次点同一个「当日安排」：新请求序号必须把日历重置回 15 日，
      // 不能被 PlanPage.didUpdateWidget 的相等判断吞掉。
      await _openDestination(tester, '数据');
      await tester.pumpAndSettle();
      await tester.ensureVisible(schedulePanel);
      await tester.pumpAndSettle();
      await tester.tap(schedulePanel);
      await tester.pumpAndSettle();
      expect(find.textContaining('11月15日（0 项安排）'), findsOneWidget);
      expect(find.textContaining('11月20日（0 项安排）'), findsNothing);
    } finally {
      await harness.dispose(tester);
    }
  });
}
