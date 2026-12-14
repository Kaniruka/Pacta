import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/auth/auth_repository.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_check_circle.dart';

import '../support/board_host.dart';
import '../support/fake_auth_repository.dart';
import '../support/focus_session_seed.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// Public App navigation evidence for ticket 12: the Board entry, the two
/// calendars staying independent, pinned order/next task and account/zone
/// lifecycle. All repositories are in-memory; the clock is injected.
void main() {
  var now = DateTime.utc(2026, 11, 12, 10);

  Widget appHost({
    required TaskRepository tasks,
    required FocusRepository focus,
    required ScheduleRepository schedules,
    required ProfileRepository profile,
    AuthRepository? authRepository,
    String user = 'user-a',
  }) {
    return PactaApp(
      authRepository:
          authRepository ?? (FakeAuthRepository()..signedInUser = user),
      taskRepositoryFactory: (_) => tasks,
      focusRepositoryFactory: (_) => focus,
      scheduleRepositoryFactory: (_) => schedules,
      profileRepositoryFactory: (_) => profile,
      displayClock: () => now,
      cloudCheckClock: () => now,
      deviceTimeZoneIdReader: () async => null,
    );
  }

  Future<void> pumpApp(
    WidgetTester tester,
    Widget app, {
    Size size = const Size(1200, 900),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  testWidgets('看板打开月历：真实入口、账号时区与当前月', (tester) async {
    final database = openTestDatabase();
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final schedules = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    try {
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '季度发布',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '整理发布材料',
          classification: TaskClassification.regular,
        ),
      );
      await seedFocusSessions(
        database,
        userId: 'user-a',
        sessions: [
          FocusSession(
            id: 'app-entry',
            taskId: task.id,
            mode: FocusChainMode.regular,
            durationSeconds: 780,
            startedAt: DateTime.utc(2026, 11, 12, 2),
            endsAt: DateTime.utc(2026, 11, 12, 2, 13),
            completedAt: DateTime.utc(2026, 11, 12, 2, 13),
            status: FocusSessionStatus.completed,
            effectiveSeconds: 780,
            effectiveIntervals: [
              FocusTimeInterval(
                startedAt: DateTime.utc(2026, 11, 12, 2),
                endedAt: DateTime.utc(2026, 11, 12, 2, 13),
              ),
            ],
            reviewDisposition: FocusRecordDisposition.accepted,
          ),
        ],
      );
      await focus.settleDueSessions();

      await pumpApp(
        tester,
        appHost(
          tasks: tasks,
          focus: focus,
          schedules: schedules,
          profile: _FixedProfileRepository('Asia/Shanghai'),
        ),
        size: const Size(360, 800),
      );
      await openData(tester);
      // 数据页把同一条已结算事实同时放在月 KPI 与单日回溯里。
      expect(find.text('11月12日（今日）'), findsOneWidget);
      expect(find.text('13 分钟'), findsNWidgets(2));
      expect(find.text('2026年11月'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('board-focus-open-month')),
        findsNothing,
        reason: '完整月历入口随页面一起硬删除',
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await schedules.dispose();
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    }
  });

  testWidgets('数据“今天”与计划日历共用注入时钟', (tester) async {
    final database = openTestDatabase();
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final schedules = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    try {
      // 2026-11-12T10:00Z is 18:00 in Asia/Shanghai; this arrangement is on
      // that same account-local day and must count as today's.
      await schedules.createSchedule(
        ScheduleDraft(
          title: '今天的取快递',
          window: ScheduleWindow.timed(
            startsAt: DateTime.utc(2026, 11, 12, 8),
            endsAt: DateTime.utc(2026, 11, 12, 9),
          ),
        ),
      );
      await pumpApp(
        tester,
        appHost(
          tasks: tasks,
          focus: focus,
          schedules: schedules,
          profile: _FixedProfileRepository('Asia/Shanghai'),
        ),
        size: const Size(360, 800),
      );

      await openData(tester);
      // 数据页默认选中账号时区的今天；安排不再进入纯专注热力月历。
      expect(find.text('11月12日（今日）'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('board-focus-schedule-dot-12')),
        findsNothing,
      );

      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
      await openPlan(tester);
      await tester.tap(find.text('日历'));
      await tester.pumpAndSettle();
      expect(find.textContaining('11月12日'), findsOneWidget);
      expect(find.text('1 项安排'), findsOneWidget);
      expect(find.text('今天的取快递'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('plan-day-2026-11-12')),
          matching: find.text('今天'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await schedules.dispose();
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    }
  });

  testWidgets('计划日历完成独立事项不写入数据热力月历', (tester) async {
    final database = openTestDatabase();
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final schedules = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    try {
      final schedule = await schedules.createSchedule(
        ScheduleDraft(
          title: '取快递',
          window: ScheduleWindow.timed(
            startsAt: DateTime.utc(2026, 11, 12, 8),
            endsAt: DateTime.utc(2026, 11, 12, 9),
          ),
        ),
      );
      await pumpApp(
        tester,
        appHost(
          tasks: tasks,
          focus: focus,
          schedules: schedules,
          profile: _FixedProfileRepository('Asia/Shanghai'),
        ),
      );

      await openPlan(tester);
      await tester.tap(find.text('日历'));
      await tester.pumpAndSettle();

      final card = find.byKey(ValueKey('schedule-card-${schedule.id}'));
      expect(card, findsOneWidget);
      await tester.tap(
        find.descendant(of: card, matching: find.byType(PactaCheckCircle)),
      );
      await tester.pumpAndSettle();

      final stored = await schedules.getSchedules();
      expect(stored.single.isCompleted, isTrue);
      expect(await focus.getSessions(), isEmpty);

      await openData(tester);
      // 完成计划页的独立安排不会写入专注：单日回溯仍是 0 分钟，也没有
      // 任何失败状态或失败记录语言（热力图例的静态说明除外）。
      expect(find.text('2026年11月'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('data-day-duration-panel')),
          matching: find.text('0 分钟'),
        ),
        findsOneWidget,
      );
      expect(find.text('有失败记录'), findsNothing);
      expect(find.textContaining('条国策失败记录'), findsNothing);
      expect(
        find.byKey(const ValueKey('board-focus-lighting-dot-12')),
        findsNothing,
        reason: '完成安排不是手动点亮国策，不能写入点亮记录',
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await schedules.dispose();
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    }
  });

  testWidgets('看板保持置顶手序与每个目标的下一项任务', (tester) async {
    final database = openTestDatabase();
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final schedules = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    try {
      final reading = await tasks.createGoal(
        const GoalDraft(
          title: '阅读',
          classification: TaskClassification.regular,
        ),
      );
      final writing = await tasks.createGoal(
        const GoalDraft(
          title: '写作',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.createTask(
        reading.id,
        const TaskDraft(
          title: '读一章',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.createTask(
        writing.id,
        const TaskDraft(
          title: '写一段',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.setGoalPinned(reading.id, isPinned: true);
      await tasks.setGoalPinned(writing.id, isPinned: true);
      await tasks.reorderPinnedGoals([writing.id, reading.id]);

      // 置顶顺序与「下一项」属于看板组合本身；数据目的地是只读分析面，
      // 这里直接挂看板验证手序。
      await pumpApp(
        tester,
        boardHost(
          taskRepository: tasks,
          focusRepository: focus,
          scheduleRepository: schedules,
          profileRepository: _FixedProfileRepository('Asia/Shanghai'),
          now: () => now,
          userId: 'user-a',
          onOpenPlan: () {},
        ),
        size: const Size(1440, 1200),
      );

      expect(find.textContaining('下一项：写一段'), findsOneWidget);
      expect(find.textContaining('下一项：读一章'), findsOneWidget);
      expect(
        tester.getRect(find.text('写作')).top,
        lessThan(tester.getRect(find.text('阅读')).top),
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await schedules.dispose();
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    }
  });

  testWidgets('切账号后不显示上一账号数字，资料时区迟到不保留旧日分摊', (tester) async {
    final firstDatabase = openTestDatabase();
    final firstFocus = _ZoneScriptedFocusRepository();
    final firstTasks = LocalTaskRepository(
      database: firstDatabase,
      userId: 'user-a',
      now: () => now,
    );
    final firstSchedules = LocalScheduleRepository(
      database: firstDatabase,
      userId: 'user-a',
      now: () => now,
    );
    addTearDown(firstFocus.disposeControllers);

    final secondTasks = LocalTaskRepository(
      database: firstDatabase,
      userId: 'user-b',
      now: () => now,
    );
    final secondFocus = _SilentFocusRepository();
    final secondSchedules = LocalScheduleRepository(
      database: firstDatabase,
      userId: 'user-b',
      now: () => now,
    );
    addTearDown(secondFocus.disposeControllers);

    try {
      await pumpApp(
        tester,
        appHost(
          tasks: firstTasks,
          focus: firstFocus,
          schedules: firstSchedules,
          profile: _FixedProfileRepository('Asia/Shanghai'),
        ),
        size: const Size(360, 800),
      );
      await openData(tester);
      expect(find.text('13 分钟'), findsNWidgets(2));

      await tester.pumpWidget(
        appHost(
          tasks: secondTasks,
          focus: secondFocus,
          schedules: secondSchedules,
          profile: _FixedProfileRepository('Asia/Shanghai'),
          user: 'user-b',
        ),
      );
      await tester.pump();
      // 切号后的月投影仍在等待：加载菊花不停，只推进固定帧数，不 settle。
      await tester.tap(
        find.descendant(of: destinationHost(), matching: find.text('数据')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text('13 分钟'),
        findsNothing,
        reason: '切账号后等待新投影时，不能继续显示上一账号的数字',
      );

      final profile = _MutableProfileRepository();
      addTearDown(profile.disposeController);
      final zoneFocus = _ZoneScriptedFocusRepository();
      addTearDown(zoneFocus.disposeControllers);
      await tester.pumpWidget(
        appHost(
          tasks: secondTasks,
          focus: zoneFocus,
          schedules: secondSchedules,
          profile: profile,
        ),
      );
      await tester.pump();
      await tester.tap(
        find.descendant(of: destinationHost(), matching: find.text('数据')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      profile.emit('Asia/Shanghai');
      await tester.pumpAndSettle();
      expect(find.text('13 分钟'), findsNWidgets(2));

      profile.emit('America/New_York');
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump();
        final switched =
            zoneFocus.requestedTimeZoneIds.contains('America/New_York') &&
            find.text('13 分钟').evaluate().isEmpty;
        if (switched) break;
      }
      expect(zoneFocus.requestedTimeZoneIds, contains('America/New_York'));
      expect(find.text('13 分钟'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await firstSchedules.dispose();
      await firstTasks.dispose();
      await firstDatabase.close();
      await secondSchedules.dispose();
      await secondTasks.dispose();
    }
  });
}

class _FixedProfileRepository extends UnavailableProfileRepository {
  _FixedProfileRepository(this.timeZoneId);

  final String? timeZoneId;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.value(
    ProfileAccount(userId: 'user-a', displayTimeZoneId: timeZoneId),
  );

  @override
  Future<ProfileAccount> getProfile() async =>
      ProfileAccount(userId: 'user-a', displayTimeZoneId: timeZoneId);
}

class _MutableProfileRepository extends UnavailableProfileRepository {
  final _events = StreamController<String?>.broadcast();
  String? _current;

  void emit(String? timeZoneId) {
    _current = timeZoneId;
    _events.add(timeZoneId);
  }

  @override
  Stream<ProfileAccount> watchProfile() async* {
    yield ProfileAccount(userId: 'user-a', displayTimeZoneId: _current);
    yield* _events.stream.map(
      (timeZoneId) =>
          ProfileAccount(userId: 'user-a', displayTimeZoneId: timeZoneId),
    );
  }

  @override
  Future<ProfileAccount> getProfile() async =>
      ProfileAccount(userId: 'user-a', displayTimeZoneId: _current);

  void disposeController() => unawaited(_events.close());
}

class _ZoneScriptedFocusRepository extends UnavailableFocusRepository {
  final _silent = StreamController<FocusMonthMetrics>.broadcast();
  final requestedTimeZoneIds = <String>[];

  @override
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) {
    requestedTimeZoneIds.add(timeZoneId);
    if (timeZoneId != 'Asia/Shanghai') return _silent.stream;
    return Stream.value(_monthMetrics(month: month, timeZoneId: timeZoneId));
  }

  void disposeControllers() => unawaited(_silent.close());
}

class _SilentFocusRepository extends UnavailableFocusRepository {
  final _month = StreamController<FocusMonthMetrics>.broadcast();

  @override
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) => _month.stream;

  void disposeControllers() => unawaited(_month.close());
}

FocusMonthMetrics _monthMetrics({
  required DateTime month,
  String timeZoneId = 'Asia/Shanghai',
}) {
  final start = DateTime.utc(month.year, month.month);
  final count = DateTime.utc(start.year, start.month + 1, 0).day;
  return FocusMonthMetrics(
    displayTimeZoneId: timeZoneId,
    month: start,
    days: [
      for (var day = 1; day <= count; day++)
        FocusActivityDay(
          date: DateTime.utc(start.year, start.month, day),
          activeSeconds: day == 12 ? 780 : 0,
        ),
    ],
    totalActiveSeconds: 780,
    activeDayCount: 1,
  );
}
