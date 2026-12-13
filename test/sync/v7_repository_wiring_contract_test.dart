import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/update/business_write_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';

/// v7 业务仓储接线契约测试：
/// 1) 云端下载后 [invalidateAfterCloudDownload] 刷新全部 7 个业务仓储；
/// 2) 强制更新 [BusinessWriteGate] 拦截全部 6 个可写业务仓储；
/// 3) 5 个支持分项自动上传的仓储写入时发出对应 [CloudAutoUploadScope] 信号。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('invalidateAfterCloudDownload 刷新全部 7 个业务仓储 Provider', (
    tester,
  ) async {
    final db = PactaDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var taskBuilds = 0;
    var focusBuilds = 0;
    var nationalBuilds = 0;
    var calendarBuilds = 0;
    var scheduleBuilds = 0;
    var quickNoteBuilds = 0;
    var lightingLogBuilds = 0;
    WidgetRef? capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository()..signedInUser = 'wiring-user',
          ),
          taskRepositoryFactoryProvider.overrideWithValue((userId) {
            taskBuilds++;
            return LocalTaskRepository(database: db, userId: userId);
          }),
          focusRepositoryFactoryProvider.overrideWithValue((userId) {
            focusBuilds++;
            return LocalFocusRepository(database: db, userId: userId);
          }),
          nationalFocusRepositoryFactoryProvider.overrideWithValue((userId) {
            nationalBuilds++;
            return LocalNationalFocusRepository(database: db, userId: userId);
          }),
          calendarRepositoryFactoryProvider.overrideWithValue((userId) {
            calendarBuilds++;
            return const UnavailableSystemCalendarImportRepository();
          }),
          scheduleRepositoryFactoryProvider.overrideWithValue((userId) {
            scheduleBuilds++;
            return LocalScheduleRepository(database: db, userId: userId);
          }),
          quickNoteRepositoryFactoryProvider.overrideWithValue((userId) {
            quickNoteBuilds++;
            return LocalQuickNoteRepository(database: db, userId: userId);
          }),
          lightingLogRepositoryFactoryProvider.overrideWithValue((userId) {
            lightingLogBuilds++;
            return LocalNationalFocusLightingLogRepository(
              database: db,
              userId: userId,
            );
          }),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              ref.watch(taskRepositoryProvider);
              ref.watch(focusRepositoryProvider);
              ref.watch(nationalFocusRepositoryProvider);
              ref.watch(calendarRepositoryProvider);
              ref.watch(scheduleRepositoryProvider);
              ref.watch(quickNoteRepositoryProvider);
              ref.watch(lightingLogRepositoryProvider);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(taskBuilds, 1);
    expect(focusBuilds, 1);
    expect(nationalBuilds, 1);
    expect(calendarBuilds, 1);
    expect(scheduleBuilds, 1);
    expect(quickNoteBuilds, 1);
    expect(lightingLogBuilds, 1);

    await tester.runAsync(() => invalidateAfterCloudDownload(capturedRef!));
    await tester.pump();

    expect(taskBuilds, 2);
    expect(focusBuilds, 2);
    expect(nationalBuilds, 2);
    expect(calendarBuilds, 2);
    expect(scheduleBuilds, 2);
    expect(quickNoteBuilds, 2);
    expect(lightingLogBuilds, 2);
  });

  test('全部 6 个可写业务仓储均接入 BusinessWriteGate 拒绝写入', () async {
    final db = PactaDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    const gate = BusinessWriteGate(_alwaysFalse);
    final tasks = LocalTaskRepository(
      database: db,
      userId: 'gate-user',
      writeGate: gate,
    );
    final focus = LocalFocusRepository(
      database: db,
      userId: 'gate-user',
      writeGate: gate,
    );
    final national = LocalNationalFocusRepository(
      database: db,
      userId: 'gate-user',
      writeGate: gate,
    );
    final schedules = LocalScheduleRepository(
      database: db,
      userId: 'gate-user',
      writeGate: gate,
    );
    final quickNotes = LocalQuickNoteRepository(
      database: db,
      userId: 'gate-user',
      writeGate: gate,
    );
    final lightingLogs = LocalNationalFocusLightingLogRepository(
      database: db,
      userId: 'gate-user',
      writeGate: gate,
    );
    addTearDown(() async {
      await tasks.dispose();
      await focus.dispose();
      await national.dispose();
      await schedules.dispose();
    });

    await expectLater(
      tasks.createGoal(
        const GoalDraft(title: 'G', classification: TaskClassification.regular),
      ),
      throwsA(isA<BusinessWritesFrozenException>()),
    );
    await expectLater(
      focus.startSession(
        taskId: 'missing',
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 10),
      ),
      throwsA(isA<BusinessWritesFrozenException>()),
    );
    await expectLater(
      national.createCard(
        const NationalFocusCardDraft(
          name: 'C',
          triggerCondition: 'T',
          action: 'A',
        ),
      ),
      throwsA(isA<BusinessWritesFrozenException>()),
    );
    await expectLater(
      schedules.createSchedule(
        ScheduleDraft(
          title: 'S',
          window: ScheduleWindow.timed(
            startsAt: DateTime.utc(2026, 12, 13, 9),
            endsAt: DateTime.utc(2026, 12, 13, 10),
          ),
        ),
      ),
      throwsA(isA<BusinessWritesFrozenException>()),
    );
    await expectLater(
      quickNotes.create(dateKey: '2026-12-13', text: 'N'),
      throwsA(isA<BusinessWritesFrozenException>()),
    );
    await expectLater(
      lightingLogs.append(cardId: 'c1'),
      throwsA(isA<BusinessWritesFrozenException>()),
    );
  });

  test('5 个分项自动上传仓储均触发对应 CloudAutoUploadScope 信号', () async {
    final db = PactaDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final emitted = <CloudAutoUploadScope>[];
    var clock = DateTime.utc(2026, 12, 13, 8);
    DateTime nextClock() => clock = clock.add(const Duration(seconds: 1));

    final tasks = LocalTaskRepository(
      database: db,
      userId: 'signal-user',
      now: nextClock,
      autoUploadSignal: emitted.add,
    );
    final focus = LocalFocusRepository(
      database: db,
      userId: 'signal-user',
      now: nextClock,
      autoUploadSignal: emitted.add,
    );
    final national = LocalNationalFocusRepository(
      database: db,
      userId: 'signal-user',
      now: nextClock,
      autoUploadSignal: emitted.add,
    );
    final schedules = LocalScheduleRepository(
      database: db,
      userId: 'signal-user',
      now: nextClock,
      autoUploadSignal: emitted.add,
    );
    final quickNotes = LocalQuickNoteRepository(
      database: db,
      userId: 'signal-user',
      now: nextClock,
      autoUploadSignal: emitted.add,
    );
    addTearDown(() async {
      await tasks.dispose();
      await focus.dispose();
      await national.dispose();
      await schedules.dispose();
    });

    final goal = await tasks.createGoal(
      const GoalDraft(title: 'G', classification: TaskClassification.regular),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(title: 'T', classification: TaskClassification.regular),
    );
    await schedules.createSchedule(
      ScheduleDraft(
        title: 'S',
        window: ScheduleWindow.timed(
          startsAt: DateTime.utc(2026, 12, 13, 9),
          endsAt: DateTime.utc(2026, 12, 13, 10),
        ),
      ),
    );
    await quickNotes.create(dateKey: '2026-12-13', text: '随手记');
    await national.createCard(
      const NationalFocusCardDraft(
        name: 'C',
        triggerCondition: 'T',
        action: 'A',
      ),
    );
    final session = await focus.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 10),
    );
    await focus.abandonSession(sessionId: session.id, failureReason: '测试结算');

    expect(emitted, contains(CloudAutoUploadScope.planScheduleNotes));
    expect(emitted, contains(CloudAutoUploadScope.nationalFocus));
    expect(emitted, contains(CloudAutoUploadScope.focusAppointmentSettlement));
  });
}

bool _alwaysFalse() => false;
