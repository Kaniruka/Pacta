import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repeat.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/time/national_focus_checkpoints.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'trigger-matrix-user';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late PactaDatabase database;
  late CloudAutoUploadSignalBus bus;
  late List<CloudAutoUploadScope> events;
  late LocalTaskRepository tasks;
  late LocalScheduleRepository schedules;
  late LocalQuickNoteRepository notes;
  late LocalFocusRepository focus;
  late LocalNationalFocusRepository tree;
  var now = DateTime.utc(2026, 12, 13, 10);
  var monotonic = Duration.zero;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2026, 12, 13, 10);
    monotonic = Duration.zero;
    database = PactaDatabase(NativeDatabase.memory());
    bus = CloudAutoUploadSignalBus();
    events = [];
    bus.bind(events.add);
    tasks = LocalTaskRepository(
      database: database,
      userId: _userId,
      autoUploadSignal: bus.notify,
    );
    schedules = LocalScheduleRepository(
      database: database,
      userId: _userId,
      now: () => now,
      autoUploadSignal: bus.notify,
    );
    notes = LocalQuickNoteRepository(
      database: database,
      userId: _userId,
      now: () => now,
      autoUploadSignal: bus.notify,
    );
    focus = LocalFocusRepository(
      database: database,
      userId: _userId,
      now: () => now,
      monotonicNow: () => monotonic,
      autoUploadSignal: bus.notify,
    );
    tree = LocalNationalFocusRepository(
      database: database,
      userId: _userId,
      now: () => now,
      autoUploadSignal: bus.notify,
    );
  });

  tearDown(() async {
    await focus.dispose();
    await tasks.dispose();
    await schedules.dispose();
    await tree.dispose();
    await database.close();
  });

  Future<Task> seedTask() async {
    final goal = await tasks.createGoal(
      const GoalDraft(title: '目标', classification: TaskClassification.regular),
    );
    return tasks.createTask(
      goal.id,
      const TaskDraft(title: '任务', classification: TaskClassification.regular),
    );
  }

  group('计划、日程与随手记', () {
    test('计划与任务的目标、任务写入各报告一次计划通道', () async {
      events.clear();
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '目标',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '任务',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.updateTask(
        task.id,
        const TaskDraft(
          title: '任务二',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.setTaskCompletion(task.id, isComplete: true);
      await tasks.deleteTask(task.id);

      expect(events, hasLength(5));
      expect(events, everyElement(CloudAutoUploadScope.planScheduleNotes));
    });

    test('日程新建、编辑、完成与删除各报告一次计划通道', () async {
      events.clear();
      final schedule = await schedules.createSchedule(
        ScheduleDraft(
          title: '写作',
          window: ScheduleWindow.timed(
            startsAt: now,
            endsAt: now.add(const Duration(hours: 1)),
          ),
        ),
      );
      await schedules.updateSchedule(
        schedule.id,
        ScheduleDraft(
          title: '写作二',
          window: ScheduleWindow.timed(
            startsAt: now,
            endsAt: now.add(const Duration(hours: 1)),
          ),
        ),
      );
      await schedules.setScheduleCompletion(schedule.id, isCompleted: true);
      await schedules.deleteSchedule(schedule.id);

      expect(events, hasLength(4));
      expect(events, everyElement(CloudAutoUploadScope.planScheduleNotes));
    });

    test('随手记写入报告计划通道', () async {
      events.clear();
      final note = await notes.create(dateKey: '2026-12-13', text: '记一句');
      await notes.update(note.id, text: '改一句');
      await notes.delete(note.id);
      expect(events, hasLength(3));
      expect(events, everyElement(CloudAutoUploadScope.planScheduleNotes));
    });

    test('日历浏览触发的重复日程懒物化不报告', () async {
      await schedules.createRecurringSchedule(
        draft: ScheduleDraft(
          title: '重复',
          window: ScheduleWindow.timed(
            startsAt: now,
            endsAt: now.add(const Duration(hours: 1)),
          ),
        ),
        repeat: const ScheduleRepeatSpec(
          frequency: ScheduleRepeatFrequency.daily,
        ),
        timeZoneId: 'Asia/Shanghai',
      );
      events.clear();

      await schedules.getSchedules(
        from: now.subtract(const Duration(days: 1)),
        to: now.add(const Duration(days: 30)),
      );
      await schedules.expandRecurrences(
        from: now,
        to: now.add(const Duration(days: 30)),
      );

      expect(events, isEmpty);
    });
  });

  group('专注与预约', () {
    test('进行中计时心跳不报告，结算完成才报告专注通道', () async {
      final task = await seedTask();
      events.clear();
      final session = await focus.startSession(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 10),
      );
      expect(events, isEmpty);

      // 未到期的轮询只写进行中时钟检查点（心跳），不报告。
      monotonic = const Duration(seconds: 1);
      now = now.add(const Duration(seconds: 1));
      await focus.settleDueSessions();
      expect(events, isEmpty);
      expect((await focus.getSession(session.id))!.status.isUnfinished, isTrue);

      monotonic = const Duration(minutes: 11);
      now = now.add(const Duration(minutes: 10));
      await focus.settleDueSessions();
      expect(events, [CloudAutoUploadScope.focusAppointmentSettlement]);
    });

    test('失败结算报告专注通道', () async {
      final task = await seedTask();
      final session = await focus.startSession(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 10),
      );
      events.clear();
      await focus.markSessionFailed(sessionId: session.id, failureReason: '分心');
      expect(events, contains(CloudAutoUploadScope.focusAppointmentSettlement));
    });

    test('预约准备完成结算报告专注通道', () async {
      final task = await seedTask();
      events.clear();
      final appointment = await focus.startAppointment(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 5),
        preparation: const Duration(minutes: 1),
      );
      expect(events, isEmpty);

      now = now.add(const Duration(minutes: 2));
      await focus.settleDueAppointments();
      expect(events, [CloudAutoUploadScope.focusAppointmentSettlement]);
      expect(
        (await focus.getAppointment(appointment.id))!.status,
        AppointmentPreparationStatus.succeeded,
      );
    });

    test('取消预约按结算失败处理并报告专注通道', () async {
      final task = await seedTask();
      final appointment = await focus.startAppointment(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 5),
        preparation: const Duration(minutes: 5),
      );
      events.clear();
      await focus.cancelAppointment(
        appointmentId: appointment.id,
        failureReason: '临时有事',
      );
      expect(events, [CloudAutoUploadScope.focusAppointmentSettlement]);
    });

    test('提前进入预约结算成功时报告专注通道', () async {
      final task = await seedTask();
      final appointment = await focus.startAppointment(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 5),
        preparation: const Duration(minutes: 5),
      );
      events.clear();
      await focus.enterAppointmentEarly(appointment.id);
      expect(events, [CloudAutoUploadScope.focusAppointmentSettlement]);
    });
  });

  group('国策', () {
    Future<NationalFocusCard> placedCard(String name) async {
      final card = await tree.createCard(
        NationalFocusCardDraft(name: name, action: '执行「$name」'),
      );
      await tree.placeCard(cardId: card.id, parentId: null);
      return card;
    }

    Future<NationalFocusCard> pendingCard(String name) async {
      final original = now;
      now = nationalFocusCheckpointAtOrBefore(
        original,
        timeZoneId: 'Asia/Shanghai',
      ).subtract(nationalFocusCheckpointPeriod);
      await tree.settleDueCheckpoints();
      final card = await placedCard(name);
      await tree.lightCard(card.id);
      now = nationalFocusCheckpointAtOrBefore(
        original,
        timeZoneId: 'Asia/Shanghai',
      );
      await tree.settleDueCheckpoints();
      return card;
    }

    test('结构编辑报告，临时点亮与熄灭不报告，每日确认报告', () async {
      final original = now;
      now = nationalFocusCheckpointAtOrBefore(
        original,
        timeZoneId: 'Asia/Shanghai',
      ).subtract(nationalFocusCheckpointPeriod);
      await tree.settleDueCheckpoints();
      final card = await placedCard('节点');
      await tree.lightCard(card.id);
      await tree.extinguishCard(cardId: card.id, failureReason: '测试');
      await tree.lightCard(card.id);
      events.clear();

      now = nationalFocusCheckpointAtOrBefore(
        original,
        timeZoneId: 'Asia/Shanghai',
      );
      await tree.settleDueCheckpoints();
      expect(events, isEmpty);

      final confirmed = await tree.confirmToday();
      expect(confirmed, greaterThan(0));
      expect(events, [CloudAutoUploadScope.nationalFocus]);
    });

    test('检查点内的单点确认报告，临时点亮不报告', () async {
      final card = await pendingCard('单点');
      events.clear();

      final windowEnd = nationalFocusCheckpointAtOrBefore(
        now,
        timeZoneId: 'Asia/Shanghai',
      ).add(nationalFocusCheckpointPeriod);
      await tree.lightCard(card.id, expectedConfirmationCheckpoint: windowEnd);
      expect(events, [CloudAutoUploadScope.nationalFocus]);
    });

    test('失败回顾与补充说明报告国策通道', () async {
      await database
          .into(database.localNationalFocusFailures)
          .insert(
            LocalNationalFocusFailuresCompanion.insert(
              userId: _userId,
              id: 'failure-1',
              batchId: 'batch-1',
              cardId: 'card-1',
              checkpointAt: now,
              cause: 'test',
              treeSnapshot: '{"cards":[],"groups":[]}',
            ),
          );
      events.clear();

      await tree.markFailureReviewed(batchId: 'batch-1');
      expect(events, [CloudAutoUploadScope.nationalFocus]);
      await tree.updateFailureExplanation(
        batchId: 'batch-1',
        explanation: '补充',
      );
      expect(events, [
        CloudAutoUploadScope.nationalFocus,
        CloudAutoUploadScope.nationalFocus,
      ]);

      // 重复回顾是幂等的，不再报告。
      await tree.markFailureReviewed(batchId: 'batch-1');
      expect(events, hasLength(2));
    });

    test('整批删除失败历史报告国策通道', () async {
      await database
          .into(database.localNationalFocusFailures)
          .insert(
            LocalNationalFocusFailuresCompanion.insert(
              userId: _userId,
              id: 'failure-delete',
              batchId: 'batch-delete',
              cardId: 'card-delete',
              checkpointAt: now,
              cause: 'test',
              treeSnapshot: '{"cards":[],"groups":[]}',
            ),
          );
      events.clear();

      await tree.deleteFailureBatch(batchId: 'batch-delete');
      expect(events, [CloudAutoUploadScope.nationalFocus]);
    });
  });

  group('严格排除项', () {
    test('云端下载、恢复历史备份与重置所有记录都不报告', () async {
      final remote = InMemoryCloudSnapshotRemote();
      final repository = CloudSnapshotRepository(
        database: database,
        remote: remote,
        userId: _userId,
        deviceId: 'device-a',
        deviceName: '设备（Windows）',
        now: () => now,
      );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '云端内容',
          classification: TaskClassification.regular,
        ),
      );
      final initialState = await repository.captureLocalState();
      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: initialState.fingerprint,
        source: 'manual',
      );
      await tasks.updateGoal(
        goal.id,
        const GoalDraft(
          title: '本机改动',
          classification: TaskClassification.regular,
        ),
      );
      events.clear();

      final local = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      );
      expect(events, isEmpty);

      final afterDownload = await repository.captureLocalState();
      await repository.restoreCloudVersion(
        revision: 1,
        expectedFingerprint: afterDownload.fingerprint,
      );
      expect(events, isEmpty);

      final beforeReset = await repository.captureLocalState();
      await repository.resetAllRecords(
        expectedFingerprint: beforeReset.fingerprint,
      );
      expect(events, isEmpty);
    });
  });
}
