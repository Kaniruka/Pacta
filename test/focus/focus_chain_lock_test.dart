import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/app_providers.dart';
import 'package:pacta/src/focus/focus_appointment_preparation_page.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/focus/focus_setup_dialog.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/disabled_notifications.dart';

/// T03：任务分类与专注链 1:1 锁定，UI 与仓储/存储两层同时拒绝换链。
void main() {
  group('存储与仓储 1:1 执行锁', () {
    late PactaDatabase database;
    late LocalTaskRepository tasks;
    late LocalFocusRepository focus;
    var now = DateTime.utc(2026, 12, 13, 9);

    setUp(() {
      database = PactaDatabase(NativeDatabase.memory());
      tasks = LocalTaskRepository(
        database: database,
        userId: 'lock-a',
        now: () => now,
      );
      focus = LocalFocusRepository(
        database: database,
        userId: 'lock-a',
        now: () => now,
      );
    });

    tearDown(() async {
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    });

    Future<Task> seedTask(
      TaskClassification classification,
      String title,
    ) async {
      final goal = await tasks.createGoal(
        GoalDraft(title: '$title 目标', classification: classification),
      );
      return tasks.createTask(
        goal.id,
        TaskDraft(title: title, classification: classification),
      );
    }

    test('旧 both 存储值归一为普通链，精锐链仍被拒绝', () {
      expect(
        requireLockedChainMode('both', FocusChainMode.regular),
        FocusChainMode.regular,
      );
      expect(
        () => requireLockedChainMode('both', FocusChainMode.elite),
        throwsStateError,
      );
    });

    test('普通任务拒绝精锐链开始专注，精锐任务拒绝普通链', () async {
      final regular = await seedTask(TaskClassification.regular, '普通任务');
      final elite = await seedTask(TaskClassification.elite, '精锐任务');

      await expectLater(
        focus.startSession(
          taskId: regular.id,
          mode: FocusChainMode.elite,
          duration: const Duration(minutes: 25),
        ),
        throwsStateError,
      );
      await expectLater(
        focus.startSession(
          taskId: elite.id,
          mode: FocusChainMode.regular,
          duration: const Duration(minutes: 25),
        ),
        throwsStateError,
      );

      expect(await focus.getActiveSession(), isNull);
      expect(await focus.getSessions(), isEmpty, reason: '被拒绝的开始不落会话');
      expect(
        await focus.getLastMode(),
        FocusChainMode.regular,
        reason: '被拒绝的开始不写上次模式',
      );

      final regularSession = await focus.startSession(
        taskId: regular.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 5),
      );
      expect(regularSession.mode, FocusChainMode.regular);
      await focus.abandonSession(
        sessionId: regularSession.id,
        failureReason: '验收换任务',
      );
      final eliteSession = await focus.startSession(
        taskId: elite.id,
        mode: FocusChainMode.elite,
        duration: const Duration(minutes: 5),
      );
      expect(eliteSession.mode, FocusChainMode.elite);
    });

    test('预约准备开始与改配置都不能换链', () async {
      final regular = await seedTask(TaskClassification.regular, '普通任务');
      final elite = await seedTask(TaskClassification.elite, '精锐任务');

      await expectLater(
        focus.startAppointment(
          taskId: regular.id,
          mode: FocusChainMode.elite,
          duration: const Duration(minutes: 25),
        ),
        throwsStateError,
      );
      await expectLater(
        focus.startAppointment(
          taskId: elite.id,
          mode: FocusChainMode.regular,
          duration: const Duration(minutes: 25),
        ),
        throwsStateError,
      );

      final appointment = await focus.startAppointment(
        taskId: regular.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
      );
      await expectLater(
        focus.updateAppointment(
          appointmentId: appointment.id,
          taskId: regular.id,
          mode: FocusChainMode.elite,
          duration: const Duration(minutes: 45),
        ),
        throwsStateError,
      );
      final updated = await focus.updateAppointment(
        appointmentId: appointment.id,
        taskId: regular.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 45),
      );
      expect(updated.mode, FocusChainMode.regular);
      expect(updated.durationSeconds, 45 * 60);
    });
  });

  group('专注设置弹窗 1:1 锁定', () {
    late PactaDatabase database;
    late LocalTaskRepository tasks;
    late LocalFocusRepository focus;
    var focusDisposed = false;

    setUp(() {
      database = PactaDatabase(NativeDatabase.memory());
      tasks = LocalTaskRepository(database: database, userId: 'lock-ui');
      focus = LocalFocusRepository(database: database, userId: 'lock-ui');
      focusDisposed = false;
    });

    tearDown(() async {
      if (!focusDisposed) await focus.dispose();
      await tasks.dispose();
      await database.close();
    });

    /// 开始专注会挂上结算 watchdog；必须在本测试体内释放仓储，否则测试
    /// 结束校验会先报「Timer is still pending」。
    Future<void> disposeStartedFocus(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await focus.dispose();
      focusDisposed = true;
    }

    Future<Task> seedTask(TaskClassification classification) async {
      final goal = await tasks.createGoal(
        GoalDraft(title: '弹窗目标', classification: classification),
      );
      return tasks.createTask(
        goal.id,
        TaskDraft(title: '弹窗任务', classification: classification),
      );
    }

    Future<void> openDialog(WidgetTester tester, Task task) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            focusRepositoryProvider.overrideWithValue(focus),
            focusNotificationServiceProvider.overrideWithValue(
              DisabledFocusNotificationService(),
            ),
          ],
          child: MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showDialog<Object>(
                      context: context,
                      builder: (_) => FocusSetupDialog(task: task),
                    ),
                    child: const Text('打开'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
    }

    testWidgets('精锐任务固定精锐链：分段只读，开始后会话落在精锐链', (tester) async {
      final task = await seedTask(TaskClassification.elite);
      await openDialog(tester, task);

      final segmented = find.byKey(const ValueKey('focus-setup-mode-switch'));
      final button = tester.widget<SegmentedButton<FocusChainMode>>(segmented);
      expect(button.selected, {FocusChainMode.elite});
      expect(button.onSelectionChanged, isNull, reason: '弹窗不提供换链入口');

      await tester.tap(
        find.descendant(of: segmented, matching: find.text('普通链')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SegmentedButton<FocusChainMode>>(segmented).selected,
        {FocusChainMode.elite},
      );

      await tester.tap(find.text('开始倒计时'));
      await tester.pumpAndSettle();
      final session = (await focus.getActiveSession())!;
      expect(session.mode, FocusChainMode.elite);
      await disposeStartedFocus(tester);
    });

    testWidgets('普通任务固定普通链：弹窗首帧即选中普通链', (tester) async {
      final task = await seedTask(TaskClassification.regular);
      await openDialog(tester, task);

      final segmented = find.byKey(const ValueKey('focus-setup-mode-switch'));
      expect(
        tester.widget<SegmentedButton<FocusChainMode>>(segmented).selected,
        {FocusChainMode.regular},
      );
      await tester.tap(find.text('开始倒计时'));
      await tester.pumpAndSettle();
      expect((await focus.getActiveSession())!.mode, FocusChainMode.regular);
      await disposeStartedFocus(tester);
    });
  });

  group('预约准备页 1:1 锁定', () {
    late PactaDatabase database;
    late LocalTaskRepository tasks;
    late LocalFocusRepository focus;

    setUp(() {
      database = PactaDatabase(NativeDatabase.memory());
      tasks = LocalTaskRepository(database: database, userId: 'lock-page');
      focus = LocalFocusRepository(database: database, userId: 'lock-page');
    });

    tearDown(() async {
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    });

    Future<Task> seedTask(
      TaskClassification classification,
      String title,
    ) async {
      final goal = await tasks.createGoal(
        GoalDraft(title: '$title 目标', classification: classification),
      );
      return tasks.createTask(
        goal.id,
        TaskDraft(title: title, classification: classification),
      );
    }

    Future<void> pumpPage(
      WidgetTester tester,
      AppointmentPreparation appointment,
      String taskTitle,
    ) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            focusRepositoryProvider.overrideWithValue(focus),
            taskRepositoryProvider.overrideWithValue(tasks),
            focusNotificationServiceProvider.overrideWithValue(
              DisabledFocusNotificationService(),
            ),
          ],
          child: MaterialApp(
            theme: pactaTheme(Brightness.light),
            home: AppointmentPreparationPage(
              appointment: appointment,
              taskTitle: taskTitle,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('模式只读：点另一条链不改变选择，保存配置保持原链', (tester) async {
      final task = await seedTask(TaskClassification.regular, '普通预约任务');
      final appointment = await focus.startAppointment(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
      );
      await pumpPage(tester, appointment, task.title);

      final modeSwitch = find.byKey(const ValueKey('appointment-mode-switch'));
      final button = tester.widget<SegmentedButton<FocusChainMode>>(modeSwitch);
      expect(button.selected, {FocusChainMode.regular});
      expect(button.onSelectionChanged, isNull, reason: '准备页不提供换链入口');

      await tester.tap(
        find.descendant(of: modeSwitch, matching: find.text('精锐链')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(
        tester.widget<SegmentedButton<FocusChainMode>>(modeSwitch).selected,
        {FocusChainMode.regular},
      );

      await tester.enterText(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == '专注时长（分钟）',
        ),
        '30',
      );
      await tester.tap(find.text('保存配置（不重置准备时间）'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final updated = await focus.getAppointment(appointment.id);
      expect(updated?.mode, FocusChainMode.regular);
      expect(updated?.durationSeconds, 30 * 60);
      expect(updated?.taskId, task.id);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('切换到精锐任务时预约链自动跟随精锐链', (tester) async {
      final regular = await seedTask(TaskClassification.regular, '普通预约任务');
      final elite = await seedTask(TaskClassification.elite, '精锐预约任务');
      final appointment = await focus.startAppointment(
        taskId: regular.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
      );
      await pumpPage(tester, appointment, regular.title);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(elite.title).last);
      await tester.pumpAndSettle();

      final modeSwitch = find.byKey(const ValueKey('appointment-mode-switch'));
      expect(
        tester.widget<SegmentedButton<FocusChainMode>>(modeSwitch).selected,
        {FocusChainMode.elite},
        reason: '换到精锐任务后预约链跟随精锐链',
      );

      await tester.tap(find.text('保存配置（不重置准备时间）'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final updated = await focus.getAppointment(appointment.id);
      expect(updated?.taskId, elite.id);
      expect(updated?.mode, FocusChainMode.elite);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
