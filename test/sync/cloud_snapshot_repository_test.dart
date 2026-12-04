import 'dart:async';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/sync/cloud_snapshot_history.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/sync/cloud_sync_result.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late PactaDatabase database;
  late InMemoryCloudSnapshotRemote remote;
  late CloudSnapshotRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = PactaDatabase(NativeDatabase.memory());
    remote = InMemoryCloudSnapshotRemote();
    var successfulClockReads = 0;
    repository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: 'user-a',
      deviceId: 'device-a',
      deviceName: 'Phone A',
      now: () => DateTime.utc(
        2026,
        10,
        23,
      ).add(Duration(minutes: successfulClockReads++)),
    );
  });

  tearDown(() => database.close());

  test('successful upload persists a user-isolated local baseline', () async {
    final before = await repository.captureLocalState();
    expect(await repository.loadSyncResult(), isNull);
    await repository.inspectCloud();
    expect(await repository.loadSyncResult(), isNull);
    await repository.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: before.fingerprint,
    );
    final reopened = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: 'user-a',
      deviceId: 'device-a',
      deviceName: 'Phone A',
    );
    final result = (await reopened.loadSyncResult())!;
    expect(result.localFingerprint, before.fingerprint);
    expect(result.cloudRevision, 1);
    expect(result.succeededAt, DateTime.utc(2026, 10, 23));
    final other = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: 'user-b',
      deviceId: 'device-a',
      deviceName: 'Phone A',
    );
    expect(await other.loadSyncResult(), isNull);
    remote.available = false;
    await expectLater(
      repository.uploadLocal(
        expectedRevision: 1,
        expectedFingerprint: before.fingerprint,
      ),
      throwsStateError,
    );
    expect((await reopened.loadSyncResult())!.succeededAt, result.succeededAt);
  });

  test(
    'uploads optional manufacturer and model metadata without changing names',
    () async {
      await _addGoal(database, userId: 'user-a', id: 'goal-a', title: 'Cloud');
      final metadataRepository = CloudSnapshotRepository(
        database: database,
        remote: remote,
        userId: 'user-a',
        deviceId: 'device-a',
        deviceName: 'Phone A',
        deviceManufacturer: '  Example Corp  ',
        deviceModel: '  Example Phone  ',
      );
      final local = await metadataRepository.captureLocalState();

      final saved = await metadataRepository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: local.fingerprint,
      );
      final downloaded = await remote.download(userId: 'user-a');

      expect(saved.deviceName, 'Phone A');
      expect(saved.deviceManufacturer, 'Example Corp');
      expect(saved.deviceModel, 'Example Phone');
      expect(downloaded.deviceManufacturer, 'Example Corp');
      expect(downloaded.deviceModel, 'Example Phone');
    },
  );

  test(
    'empty and absent hardware metadata stays unknown on old snapshots',
    () async {
      await remote.upload(
        userId: 'user-a',
        expectedRevision: 0,
        payload: const {'schemaVersion': 1, 'userId': 'user-a', 'tables': {}},
        deviceId: 'old-device',
        deviceName: 'Older phone',
        dataUpdatedAt: DateTime.utc(2026, 10, 4),
        rowCount: 0,
        deviceManufacturer: '   ',
        deviceModel: '',
      );

      final inspected = await remote.inspect(userId: 'user-a');
      final downloaded = await remote.download(userId: 'user-a');

      expect(inspected?.deviceName, 'Older phone');
      expect(inspected?.deviceManufacturer, isNull);
      expect(inspected?.deviceModel, isNull);
      expect(downloaded.deviceName, 'Older phone');
      expect(downloaded.deviceManufacturer, isNull);
      expect(downloaded.deviceModel, isNull);
    },
  );

  for (final upload in [true, false]) {
    test(
      '${upload ? 'upload' : 'download'} remains completed if local history cannot be saved',
      () async {
        await _addGoal(
          database,
          userId: 'user-a',
          id: 'goal-a',
          title: 'Original',
        );
        final original = await repository.captureLocalState();
        await repository.uploadLocal(
          expectedRevision: 0,
          expectedFingerprint: original.fingerprint,
        );
        final previous = (await repository.loadSyncResult())!;
        await _addGoal(
          database,
          userId: 'user-a',
          id: 'goal-a',
          title: 'Edited',
        );
        final edited = await repository.captureLocalState();
        final failure = StateError('Device storage is unavailable');
        final failingRepository = CloudSnapshotRepository(
          database: database,
          remote: remote,
          userId: 'user-a',
          deviceId: 'device-a',
          deviceName: 'Phone A',
          syncResultStore: CloudSyncResultStore(
            preferencesLoader: () async => throw failure,
          ),
        );
        CloudSyncResultPersistenceException? outcome;
        try {
          if (upload) {
            await failingRepository.uploadLocal(
              expectedRevision: 1,
              expectedFingerprint: edited.fingerprint,
            );
          } else {
            await failingRepository.downloadCloud(
              expectedRevision: 1,
              expectedFingerprint: edited.fingerprint,
            );
          }
          fail('Expected a completed transfer with unsaved local history');
        } on CloudSyncResultPersistenceException catch (error) {
          outcome = error;
        }
        expect(outcome.cause, same(failure));
        expect(outcome.result.cloudRevision, upload ? 2 : 1);
        final expected = upload ? edited : original;
        expect(outcome.result.localFingerprint, expected.fingerprint);
        expect(
          (await repository.captureLocalState()).fingerprint,
          expected.fingerprint,
        );
        expect(
          (await remote.download(userId: 'user-a')).payload,
          expected.payload,
        );
        expect(
          (await repository.loadSyncResult())!.succeededAt,
          previous.succeededAt,
        );
        expect(
          (await repository.loadSyncResult())!.localFingerprint,
          previous.localFingerprint,
        );
      },
    );
  }

  test('historical success with unknown baseline stays unknown', () async {
    await const CloudSyncResultStore().save(
      'user-a',
      CloudSyncResult(
        succeededAt: DateTime.utc(2026, 10, 22),
        localFingerprint: null,
        cloudRevision: 3,
      ),
    );
    final result = (await repository.loadSyncResult())!;
    expect(result.succeededAt, DateTime.utc(2026, 10, 22));
    expect(result.localFingerprint, isNull);
    await repository.inspectCloud();
    expect((await repository.loadSyncResult())!.localFingerprint, isNull);
  });

  test(
    'round-trips a user snapshot and advances revision with device metadata',
    () async {
      await _addGoal(database, userId: 'user-a', id: 'goal-a', title: 'Cloud');
      final beforeUpload = await repository.captureLocalState();
      final saved = await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: beforeUpload.fingerprint,
      );

      expect(saved.revision, 1);
      expect(saved.deviceId, 'device-a');
      expect(saved.deviceName, 'Phone A');
      expect(saved.rowCount, 1);
      expect(saved.dataUpdatedAt.year, 2026);

      await _addGoal(
        database,
        userId: 'user-a',
        id: 'goal-a',
        title: 'Local edit',
      );
      await _addGoal(
        database,
        userId: 'user-b',
        id: 'goal-b',
        title: 'Other user',
      );
      final beforeDownload = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: beforeDownload.fingerprint,
      );

      final own = await (database.select(
        database.localGoals,
      )..where((row) => row.userId.equals('user-a'))).getSingle();
      final other = await (database.select(
        database.localGoals,
      )..where((row) => row.userId.equals('user-b'))).getSingle();
      expect(own.title, 'Cloud');
      expect(other.title, 'Other user');
    },
  );

  test(
    'whole snapshot restores the required National Focus card name',
    () async {
      await database
          .into(database.localNationalFocusCards)
          .insert(
            LocalNationalFocusCardsCompanion.insert(
              userId: 'user-a',
              id: 'card-a',
              name: '独立名称',
              triggerCondition: '开始工作',
              action: '打开文档',
              createdAt: DateTime.utc(2026, 10, 5),
              updatedAt: DateTime.utc(2026, 10, 5),
            ),
          );
      final beforeUpload = await repository.captureLocalState();
      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: beforeUpload.fingerprint,
      );
      await (database.delete(
        database.localNationalFocusCards,
      )..where((row) => row.userId.equals('user-a'))).go();
      final beforeDownload = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: beforeDownload.fingerprint,
      );
      final restored = await (database.select(
        database.localNationalFocusCards,
      )..where((row) => row.userId.equals('user-a'))).getSingle();
      expect(restored.name, '独立名称');
    },
  );

  test('snapshot omits local preferences, lifecycle, queue, and device calendar ids', () async {
    await database
        .into(database.localCalendarSources)
        .insert(
          LocalCalendarSourcesCompanion.insert(
            userId: 'user-a',
            sourceId: 'source-a',
            displayName: 'Personal',
            timeZoneId: 'Asia/Shanghai',
            localCalendarId: const Value('native-calendar-123'),
            isSelected: const Value(true),
            updatedAt: DateTime.utc(2026, 10, 4),
          ),
        );
    await database
        .into(database.focusSourceDevices)
        .insert(
          FocusSourceDevicesCompanion.insert(
            userId: 'user-a',
            deviceId: 'device-a',
          ),
        );
    final state = await repository.captureLocalState();
    final serialized = state.payload.toString();
    expect(serialized, isNot(contains('focus_preferences')));
    expect(serialized, isNot(contains('local_user_lifecycle_states')));
    expect(serialized, isNot(contains('task_sync_entries')));
    expect(serialized, isNot(contains('native-calendar-123')));
    expect(serialized, isNot(contains('focus_source_devices')));

    await repository.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: state.fingerprint,
    );
    await (database.delete(
      database.localCalendarSources,
    )..where((row) => row.userId.equals('user-a'))).go();
    final beforeDownload = await repository.captureLocalState();
    await repository.downloadCloud(
      expectedRevision: 1,
      expectedFingerprint: beforeDownload.fingerprint,
    );
    final restored = await (database.select(
      database.localCalendarSources,
    )..where((row) => row.userId.equals('user-a'))).getSingle();
    expect(restored.localCalendarId, null);
    expect(restored.isSelected, isFalse);
  });

  test(
    'preserves matching calendar import mapping from this device on download',
    () async {
      await database
          .into(database.localCalendarSources)
          .insert(
            LocalCalendarSourcesCompanion.insert(
              userId: 'user-a',
              sourceId: 'source-a',
              displayName: 'Cloud name',
              timeZoneId: 'Asia/Shanghai',
              localCalendarId: const Value('native-before-upload'),
              isSelected: const Value(true),
              updatedAt: DateTime.utc(2026, 10, 4),
            ),
          );
      final initial = await repository.captureLocalState();
      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: initial.fingerprint,
      );
      await database
          .into(database.localCalendarSources)
          .insertOnConflictUpdate(
            LocalCalendarSourcesCompanion.insert(
              userId: 'user-a',
              sourceId: 'source-a',
              displayName: 'Local name',
              timeZoneId: 'Asia/Shanghai',
              localCalendarId: const Value('native-current-device'),
              isSelected: const Value(true),
              updatedAt: DateTime.utc(2026, 10, 5),
            ),
          );
      final beforeDownload = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: beforeDownload.fingerprint,
      );

      final restored = await (database.select(
        database.localCalendarSources,
      )..where((row) => row.sourceId.equals('source-a'))).getSingle();
      expect(restored.displayName, 'Cloud name');
      expect(restored.localCalendarId, 'native-current-device');
      expect(restored.isSelected, isTrue);
    },
  );

  test('pausing focus after preview still rejects an upload despite checkpoint normalization', () async {
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      remote: InMemoryTaskRemote(),
      cloudSyncEnabled: false,
    );
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: 'Goal',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(title: 'Task', classification: null),
    );
    await tasks.dispose();
    var now = DateTime.utc(2026, 10, 25);
    var elapsed = Duration.zero;
    final focus = LocalFocusRepository(
      database: database,
      userId: 'user-a',
      remote: InMemoryFocusRemote(),
      cloudSyncEnabled: false,
      now: () => now,
      monotonicNow: () => elapsed,
    );
    try {
      final session = await focus.startSession(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
      );
      final preview = await repository.captureLocalState();
      now = now.add(const Duration(seconds: 3));
      elapsed += const Duration(seconds: 3);
      await focus.pauseSession(session.id, ruleText: 'Pause after preview');
      await expectLater(
        repository.uploadLocal(
          expectedRevision: 0,
          expectedFingerprint: preview.fingerprint,
        ),
        throwsStateError,
      );
      expect(await remote.inspect(userId: 'user-a'), isNull);
      expect(
        (await focus.getSession(session.id))!.status,
        FocusSessionStatus.paused,
      );
    } finally {
      await focus.dispose();
    }
  });

  test('设备标识读取期间取消后不再发出上传请求，也不写基线', () async {
    var cancelled = false;
    final deviceIdGate = Completer<String>();
    var deviceIdReads = 0;
    final gatedRepository = CloudSnapshotRepository(
      database: database,
      remote: remote,
      userId: 'user-a',
      deviceName: 'Phone A',
      deviceIdLoader: () {
        deviceIdReads++;
        return deviceIdGate.future;
      },
    );
    final before = await gatedRepository.captureLocalState();

    final uploading = gatedRepository.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: before.fingerprint,
      requestId: 'request-cancel',
      captured: before,
      isCancelled: () => cancelled,
    );
    // 上传参数求值期间就取消：关闭开关、切换账号或恢复备份都走这条路径。
    await Future<void>.delayed(Duration.zero);
    expect(deviceIdReads, 1);
    cancelled = true;
    deviceIdGate.complete('device-a');

    await expectLater(uploading, throwsA(isA<CloudUploadCancelled>()));
    expect(
      await remote.inspect(userId: 'user-a'),
      isNull,
      reason: '取消之后不得再发送旧快照',
    );
    expect(await gatedRepository.loadSyncResult(), isNull, reason: '取消后无成功基线');
    expect(await remote.history(userId: 'user-a'), isEmpty);
  });

  test('rejects overwrite if local data changes after confirmation', () async {
    await _addGoal(database, userId: 'user-a', id: 'goal-a', title: 'Cloud');
    final cloudBasis = await repository.captureLocalState();
    await repository.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: cloudBasis.fingerprint,
    );
    await _addGoal(
      database,
      userId: 'user-a',
      id: 'goal-a',
      title: 'Before prompt',
    );
    final confirmed = await repository.captureLocalState();
    await _addGoal(
      database,
      userId: 'user-a',
      id: 'goal-a',
      title: 'Changed after prompt',
    );

    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: confirmed.fingerprint,
      ),
      throwsA(isA<StateError>()),
    );
    final goal = await (database.select(
      database.localGoals,
    )..where((row) => row.id.equals('goal-a'))).getSingle();
    expect(goal.title, 'Changed after prompt');
  });

  test('rejects stale cloud revision before local replacement', () async {
    await _addGoal(database, userId: 'user-a', id: 'goal-a', title: 'A');
    final local = await repository.captureLocalState();
    final first = await repository.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: local.fingerprint,
    );
    await remote.upload(
      userId: 'user-a',
      expectedRevision: first.revision,
      payload: local.payload,
      deviceId: 'device-b',
      deviceName: 'Tablet B',
      dataUpdatedAt: local.dataUpdatedAt,
      rowCount: local.rowCount,
    );
    await _addGoal(
      database,
      userId: 'user-a',
      id: 'goal-a',
      title: 'Keep this',
    );
    final confirmed = await repository.captureLocalState();

    await expectLater(
      repository.downloadCloud(
        expectedRevision: first.revision,
        expectedFingerprint: confirmed.fingerprint,
      ),
      throwsA(isA<StateError>()),
    );
    final goal = await (database.select(
      database.localGoals,
    )..where((row) => row.id.equals('goal-a'))).getSingle();
    expect(goal.title, 'Keep this');
  });

  test(
    'rolls back deletion when SQLite rejects an insert mid-transaction',
    () async {
      await _addGoal(
        database,
        userId: 'user-a',
        id: 'goal-a',
        title: 'Keep on rollback',
      );
      await database
          .into(database.localCalendarSources)
          .insert(
            LocalCalendarSourcesCompanion.insert(
              userId: 'user-a',
              sourceId: 'source-a',
              displayName: 'Personal',
              timeZoneId: 'Asia/Shanghai',
              updatedAt: DateTime.utc(2026, 10, 4),
            ),
          );
      await database
          .into(database.localCalendarBlocks)
          .insert(
            LocalCalendarBlocksCompanion.insert(
              userId: 'user-a',
              sourceId: 'source-a',
              sourceEventId: 'event-a',
              occurrenceId: 'occurrence-a',
              eventIdentity: 'event-identity-a',
              title: 'Meeting',
              startsAt: DateTime.utc(2026, 10, 4, 10),
              endsAt: DateTime.utc(2026, 10, 4, 11),
              availability: 'busy',
              timeZoneId: 'Asia/Shanghai',
              updatedAt: DateTime.utc(2026, 10, 4),
            ),
          );
      final source = await repository.captureLocalState();
      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: source.fingerprint,
      );
      final successfulBeforeFailure = (await repository.loadSyncResult())!;
      await database.customStatement('''
        CREATE TRIGGER fail_calendar_snapshot_insert
        BEFORE INSERT ON local_calendar_blocks
        BEGIN
          SELECT RAISE(ABORT, 'simulated snapshot insert failure');
        END
        ''');

      await expectLater(
        repository.downloadCloud(
          expectedRevision: 1,
          expectedFingerprint: source.fingerprint,
        ),
        throwsA(anything),
      );
      final goal = await (database.select(
        database.localGoals,
      )..where((row) => row.id.equals('goal-a'))).getSingle();
      final blockAfter = await (database.select(
        database.localCalendarBlocks,
      )..where((row) => row.occurrenceId.equals('occurrence-a'))).getSingle();
      expect(
        (await repository.loadSyncResult())!.succeededAt,
        successfulBeforeFailure.succeededAt,
      );
      expect(goal.title, 'Keep on rollback');
      expect(blockAfter.endsAt.toUtc(), DateTime.utc(2026, 10, 4, 11));
    },
  );

  test(
    'allows uploading an active flow but blocks downloading over it',
    () async {
      await database
          .into(database.focusAppointments)
          .insert(
            FocusAppointmentsCompanion.insert(
              userId: 'user-a',
              id: 'appointment-a',
              taskId: 'task-a',
              mode: 'regular',
              durationSeconds: 1800,
              startedAt: DateTime.utc(2026, 10, 4, 10),
              endsAt: DateTime.utc(2026, 10, 4, 10, 15),
              status: 'active',
              updatedAt: DateTime.utc(2026, 10, 4, 10),
            ),
          );
      final state = await repository.captureLocalState();
      expect(state.hasUnfinishedFlow, isTrue);
      final cloud = await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: state.fingerprint,
      );
      await expectLater(
        repository.downloadCloud(
          expectedRevision: cloud.revision,
          expectedFingerprint: state.fingerprint,
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('validates the full payload before deleting local rows', () async {
    await _addGoal(database, userId: 'user-a', id: 'goal-a', title: 'Preserve');
    final malformed = <String, dynamic>{
      'schemaVersion': 1,
      'userId': 'user-a',
      'tables': <String, dynamic>{},
    };
    await remote.upload(
      userId: 'user-a',
      expectedRevision: 0,
      payload: malformed,
      deviceId: 'device-b',
      deviceName: 'Tablet B',
      dataUpdatedAt: DateTime.utc(2026, 10, 4),
      rowCount: 0,
    );
    final local = await repository.captureLocalState();

    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      ),
      throwsA(isA<StateError>()),
    );
    final goal = await (database.select(
      database.localGoals,
    )..where((row) => row.id.equals('goal-a'))).getSingle();
    expect(goal.title, 'Preserve');
  });

  test(
    'normalizes Goal and Task descriptions when restoring a snapshot',
    () async {
      final tasks = LocalTaskRepository(
        database: database,
        userId: 'user-a',
        remote: const UnavailableTaskRemoteDataSource(),
        cloudSyncEnabled: false,
      );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '本地目标',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '本地任务',
          classification: TaskClassification.regular,
        ),
      );
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      tables['local_goals'] = [
        for (final rawRow in tables['local_goals'] as List)
          Map<String, dynamic>.from(rawRow as Map)
            ..['description'] = '  云端目标\r\n说明  ',
      ];
      tables['local_tasks'] = [
        for (final rawRow in tables['local_tasks'] as List)
          Map<String, dynamic>.from(rawRow as Map)
            ..['description'] = '  云端任务\r\n说明  ',
      ];
      await remote.upload(
        userId: 'user-a',
        expectedRevision: 0,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        deviceId: 'device-b',
        deviceName: 'Tablet B',
        dataUpdatedAt: local.dataUpdatedAt,
        rowCount: local.rowCount,
      );

      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      );

      final restored = (await tasks.getGoals()).single;
      expect(restored.id, goal.id);
      expect(restored.description, '云端目标 说明');
      expect(restored.tasks.single.id, task.id);
      expect(restored.tasks.single.description, '云端任务 说明');

      final beforeInvalidDownload = await repository.captureLocalState();
      final tooLongDescription = List.filled(201, '👨‍👩‍👧‍👦').join();
      final invalidTables = Map<String, dynamic>.from(
        beforeInvalidDownload.payload['tables'] as Map,
      );
      invalidTables['local_goals'] = [
        for (final rawRow in invalidTables['local_goals'] as List)
          Map<String, dynamic>.from(rawRow as Map)
            ..['description'] = tooLongDescription,
      ];
      invalidTables['local_tasks'] = [
        for (final rawRow in invalidTables['local_tasks'] as List)
          Map<String, dynamic>.from(rawRow as Map)
            ..['description'] = tooLongDescription,
      ];
      await remote.upload(
        userId: 'user-a',
        expectedRevision: 1,
        payload: <String, dynamic>{
          ...beforeInvalidDownload.payload,
          'tables': invalidTables,
        },
        deviceId: 'device-b',
        deviceName: 'Tablet B',
        dataUpdatedAt: beforeInvalidDownload.dataUpdatedAt,
        rowCount: beforeInvalidDownload.rowCount,
      );

      await expectLater(
        repository.downloadCloud(
          expectedRevision: 2,
          expectedFingerprint: beforeInvalidDownload.fingerprint,
        ),
        throwsA(isA<StateError>()),
      );

      expect(
        (await repository.captureLocalState()).fingerprint,
        beforeInvalidDownload.fingerprint,
      );
      final preserved = (await tasks.getGoals()).single;
      expect(preserved.description, '云端目标 说明');
      expect(preserved.tasks.single.description, '云端任务 说明');
      await tasks.dispose();
    },
  );

  test(
    'rejects unexpected row columns without replacing local tasks',
    () async {
      final tasks = LocalTaskRepository(
        database: database,
        userId: 'user-a',
        remote: const UnavailableTaskRemoteDataSource(),
        cloudSyncEnabled: false,
      );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '保留目标',
          description: '本地目标描述',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '保留任务',
          description: '本地任务描述',
          classification: TaskClassification.regular,
        ),
      );
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      tables['local_goals'] = [
        for (final rawRow in tables['local_goals'] as List)
          Map<String, dynamic>.from(rawRow as Map)
            ..['title'] = '非法云端目标'
            ..['unexpected'] = 'must be rejected',
      ];
      await remote.upload(
        userId: 'user-a',
        expectedRevision: 0,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        deviceId: 'device-b',
        deviceName: 'Tablet B',
        dataUpdatedAt: local.dataUpdatedAt,
        rowCount: local.rowCount,
      );

      await expectLater(
        repository.downloadCloud(
          expectedRevision: 1,
          expectedFingerprint: local.fingerprint,
        ),
        throwsA(isA<StateError>()),
      );

      final preserved = (await tasks.getGoals()).single;
      expect(preserved.title, '保留目标');
      expect(preserved.description, '本地目标描述');
      expect(preserved.tasks.single.title, '保留任务');
      expect(preserved.tasks.single.description, '本地任务描述');
      await tasks.dispose();
    },
  );

  test(
    'rejects a version 2 snapshot that drops the stored preparation length',
    () async {
      final tasks = LocalTaskRepository(
        database: database,
        userId: 'user-a',
        remote: const UnavailableTaskRemoteDataSource(),
        cloudSyncEnabled: false,
      );
      final focus = LocalFocusRepository(
        database: database,
        userId: 'user-a',
        remote: InMemoryFocusRemote(),
        cloudSyncEnabled: false,
        now: () => DateTime.utc(2026, 11, 15, 8),
      );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '版本二严格目标',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '版本二严格任务',
          classification: TaskClassification.regular,
        ),
      );
      final appointment = await focus.startAppointment(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
        preparation: const Duration(minutes: 10),
      );
      await focus.cancelAppointment(
        appointmentId: appointment.id,
        failureReason: '版本二严格校验',
      );
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      tables['focus_appointments'] = [
        for (final rawRow in tables['focus_appointments'] as List)
          Map<String, dynamic>.from(rawRow as Map)
            ..remove('preparation_seconds'),
      ];
      await remote.upload(
        userId: 'user-a',
        expectedRevision: 0,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        deviceId: 'device-b',
        deviceName: 'Tablet B',
        dataUpdatedAt: local.dataUpdatedAt,
        rowCount: local.rowCount,
      );

      await expectLater(
        repository.downloadCloud(
          expectedRevision: 1,
          expectedFingerprint: local.fingerprint,
        ),
        throwsA(isA<StateError>()),
      );

      final preserved = (await focus.getAppointment(appointment.id))!;
      expect(preserved.preparationSeconds, 10 * 60);
      await focus.dispose();
      await tasks.dispose();
    },
  );

  test('rejects an unsupported snapshot schema version', () async {
    final local = await repository.captureLocalState();
    await remote.upload(
      userId: 'user-a',
      expectedRevision: 0,
      payload: <String, dynamic>{
        ...local.payload,
        'schemaVersion': cloudSnapshotSchemaVersion + 1,
      },
      deviceId: 'device-b',
      deviceName: 'Tablet B',
      dataUpdatedAt: local.dataUpdatedAt,
      rowCount: local.rowCount,
    );

    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects a version 2 payload that lost the owned schedules', () async {
    final local = await repository.captureLocalState();
    final tables = Map<String, dynamic>.from(local.payload['tables'] as Map)
      ..remove('local_schedules');
    await remote.upload(
      userId: 'user-a',
      expectedRevision: 0,
      payload: <String, dynamic>{...local.payload, 'tables': tables},
      deviceId: 'device-b',
      deviceName: 'Tablet B',
      dataUpdatedAt: local.dataUpdatedAt,
      rowCount: local.rowCount,
    );

    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('日程表'),
        ),
      ),
    );
  });

  test('rejects a version 2 payload whose appointments lost the preparation duration', () async {
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      remote: const UnavailableTaskRemoteDataSource(),
      cloudSyncEnabled: false,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'user-a',
      remote: InMemoryFocusRemote(),
      cloudSyncEnabled: false,
      now: () => DateTime.utc(2026, 11, 15, 8),
    );
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '缺列目标',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '缺列任务',
        classification: TaskClassification.regular,
      ),
    );
    final appointment = await focus.startAppointment(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
      preparation: const Duration(minutes: 10),
    );
    // 结束在途流程，否则下载会被“预约尚未结束”守卫挡在校验之前。
    await focus.cancelAppointment(
      appointmentId: appointment.id,
      failureReason: '缺列校验',
    );
    final local = await repository.captureLocalState();
    final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
    expect(
      (tables['focus_appointments'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((row) => row['id'] == appointment.id),
      containsPair('preparation_seconds', 10 * 60),
    );
    tables['focus_appointments'] = [
      for (final rawRow in tables['focus_appointments'] as List)
        Map<String, dynamic>.from(rawRow as Map)..remove('preparation_seconds'),
    ];
    expect(
      (tables['focus_appointments'] as List).cast<Map>().every(
        (row) => !row.containsKey('preparation_seconds'),
      ),
      isTrue,
    );
    await remote.upload(
      userId: 'user-a',
      expectedRevision: 0,
      payload: <String, dynamic>{...local.payload, 'tables': tables},
      deviceId: 'device-b',
      deviceName: 'Tablet B',
      dataUpdatedAt: local.dataUpdatedAt,
      rowCount: local.rowCount,
    );

    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('准备时长'),
        ),
      ),
    );
    await focus.dispose();
    await tasks.dispose();
  });

  test('rejects another users rows before any local replacement', () async {
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'user-a',
      remote: const UnavailableTaskRemoteDataSource(),
      cloudSyncEnabled: false,
    );
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '本地目标',
        description: '本机内容',
        classification: TaskClassification.regular,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '本地任务',
        description: '本机内容',
        classification: TaskClassification.regular,
      ),
    );
    final local = await repository.captureLocalState();
    final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
    tables['local_goals'] = [
      for (final rawRow in tables['local_goals'] as List)
        Map<String, dynamic>.from(rawRow as Map)..['title'] = '别人的云目标',
    ];
    tables['local_tasks'] = [
      for (final rawRow in tables['local_tasks'] as List)
        Map<String, dynamic>.from(rawRow as Map)..['user_id'] = 'user-b',
    ];
    await remote.upload(
      userId: 'user-a',
      expectedRevision: 0,
      payload: <String, dynamic>{...local.payload, 'tables': tables},
      deviceId: 'device-b',
      deviceName: 'Tablet B',
      dataUpdatedAt: local.dataUpdatedAt,
      rowCount: local.rowCount,
    );

    await expectLater(
      repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: local.fingerprint,
      ),
      throwsA(isA<StateError>()),
    );

    final preserved = (await tasks.getGoals()).single;
    expect(preserved.title, '本地目标');
    expect(preserved.description, '本机内容');
    expect(preserved.tasks.single.title, '本地任务');
    expect(preserved.tasks.single.description, '本机内容');
    await tasks.dispose();
  });

  group('v5 国策组载荷', () {
    test('v5 载荷把国策组、组成员与组归因完整往返', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await database.customStatement(
        "UPDATE local_national_focus_cards SET cascade_source_card_id = NULL, "
        "cascade_source_group_id = 'group-a', cascade_prior_state = 'lit' "
        "WHERE id = 'card-tree'",
      );
      final local = await repository.captureLocalState();
      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: local.fingerprint,
      );

      await database.delete(database.localNationalFocusFailures).go();
      await database.delete(database.localNationalFocusCards).go();
      await database.delete(database.localNationalFocusGroups).go();
      final beforeDownload = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: beforeDownload.fingerprint,
      );

      final group = await database
          .select(database.localNationalFocusGroups)
          .getSingle();
      expect(group.id, 'group-a');
      expect(group.name, '习惯组');
      expect(group.iconKey, 'lucide:layers');
      expect(group.allowedFailures, 1);
      expect(group.parentCardId, 'card-tree');
      final member = await (database.select(
        database.localNationalFocusCards,
      )..where((row) => row.id.equals('card-member'))).getSingle();
      expect(member.groupId, 'group-a');
      expect(member.parentId, isNull);
      expect(member.parentGroupId, isNull);
      final downstream = await (database.select(
        database.localNationalFocusCards,
      )..where((row) => row.id.equals('card-tree'))).getSingle();
      expect(downstream.groupId, isNull);
      expect(downstream.cascadeSourceGroupId, 'group-a');
      final failure = await database
          .select(database.localNationalFocusFailures)
          .getSingle();
      expect(failure.treeSnapshot, '{"cards": [], "groups": []}');
    });

    test('v4 载荷在 v5 之后整体拒绝', () async {
      final local = await repository.captureLocalState();
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{
          ...local.payload,
          'schemaVersion': cloudSnapshotSchemaVersion - 1,
        },
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('版本不受支持'),
        ),
      );
    });

    test('缺国策组表的载荷整体拒绝', () async {
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map)
        ..remove('local_national_focus_groups');
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('国策组表'),
        ),
      );
    });

    test('组成员卡缺组链接列时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      final cards = (tables['local_national_focus_cards'] as List)
          .cast<Map<String, dynamic>>();
      cards.firstWhere((row) => row['id'] == 'card-member').remove('group_id');
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>(),
      );
    });

    test('组成员带父节点时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      final cards = (tables['local_national_focus_cards'] as List)
          .cast<Map<String, dynamic>>();
      cards.firstWhere((row) => row['id'] == 'card-member')['parent_id'] =
          'card-tree';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('单层原子卡'),
        ),
      );
    });

    test('国策卡同时挂在卡片与国策组下时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      final cards = (tables['local_national_focus_cards'] as List)
          .cast<Map<String, dynamic>>();
      final treeCard = cards.firstWhere((row) => row['id'] == 'card-tree');
      treeCard['parent_id'] = 'card-member';
      treeCard['parent_group_id'] = 'group-a';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('同时挂在卡片与国策组下'),
        ),
      );
    });

    test('熄灭归因同时指向卡片与国策组时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      final cards = (tables['local_national_focus_cards'] as List)
          .cast<Map<String, dynamic>>();
      final treeCard = cards.firstWhere((row) => row['id'] == 'card-tree');
      treeCard['cascade_source_card_id'] = 'card-member';
      treeCard['cascade_source_group_id'] = 'group-a';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('熄灭归因同时指向卡片与国策组'),
        ),
      );
    });

    test('国策组容错项数为负时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_groups'] as List).single
              as Map<String, dynamic>)['allowed_failures'] =
          -1;
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('容错项数为负'),
        ),
      );
    });

    test('国策组同时挂在卡片与国策组下时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_groups'] as List).single
              as Map<String, dynamic>)['parent_group_id'] =
          'group-a';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('同时挂在卡片与国策组下'),
        ),
      );
    });

    test('国策组图标键带首尾空白时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_groups'] as List).single
              as Map<String, dynamic>)['icon_key'] =
          ' lucide:layers';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('图标键无效'),
        ),
      );
    });

    test('国策组父卡不存在时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_groups'] as List).single
              as Map<String, dynamic>)['parent_card_id'] =
          'card-missing';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('group parent card'),
        ),
      );
    });

    test('失败记录树快照退回 v4 裸数组时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_failures'] as List).single
              as Map<String, dynamic>)['tree_snapshot'] =
          '[]';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('失败树快照不是 v5 结构'),
        ),
      );
    });

    test('失败记录树快照缺 groups 数组时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_failures'] as List).single
              as Map<String, dynamic>)['tree_snapshot'] =
          '{"cards": []}';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('失败树快照不是 v5 结构'),
        ),
      );
    });
  });

  group('v6 国策卡编辑历史与卡链接载荷', () {
    test('v6 载荷把编辑历史与日程卡链接完整往返，且业务表共 20 张', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardEdit(database, userId: 'user-a');
      await _seedCardSchedule(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = local.payload['tables'] as Map<String, dynamic>;
      expect(tables.keys, hasLength(20));
      expect(
        tables.keys.toList().indexOf('local_national_focus_card_edits'),
        tables.keys.toList().indexOf('local_national_focus_cards') + 2,
        reason: '编辑历史必须排在卡片与强化等级之后，导入时引用目标已落库',
      );

      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: local.fingerprint,
      );
      await database.delete(database.localNationalFocusCardEdits).go();
      await database.delete(database.localSchedules).go();
      final beforeDownload = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: beforeDownload.fingerprint,
      );

      final edit = await database
          .select(database.localNationalFocusCardEdits)
          .getSingle();
      expect(edit.cardId, 'card-member');
      expect(edit.source, 'mcp');
      expect(edit.operation, 'mcp_update_card');
      expect(edit.name, '组成员');
      expect(edit.action, '执行');
      expect(edit.changedFieldsJson, '["name"]');
      expect(edit.editedAt.toUtc(), DateTime.utc(2026, 11, 20, 4));
      final schedule = await database
          .select(database.localSchedules)
          .getSingle();
      expect(schedule.nationalFocusCardId, 'card-member');
      expect(schedule.taskId, isNull);
    });

    test('日程挂到不存在的国策卡时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardSchedule(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_schedules'] as List).single
              as Map<String, dynamic>)['national_focus_card_id'] =
          'card-missing';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('National Focus schedule card'),
        ),
      );
    });

    test('日程同时挂任务与国策卡时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _addGoal(database, userId: 'user-a', id: 'goal-card', title: '目标');
      await _addTask(
        database,
        userId: 'user-a',
        goalId: 'goal-card',
        id: 'task-linked',
      );
      await _seedCardSchedule(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      // 两端都是真实引用：任务存在、卡片也存在，只有「同时挂两个」这一点违规。
      ((tables['local_schedules'] as List).single
              as Map<String, dynamic>)['task_id'] =
          'task-linked';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('同时挂在任务与国策卡上'),
        ),
      );
    });

    test('重复规则的国策卡链接与实例共用同一份契约', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardSchedule(database, userId: 'user-a', withRule: true);
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_schedule_recurrences'] as List).single
              as Map<String, dynamic>)['national_focus_card_id'] =
          'card-missing';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('National Focus schedule card'),
        ),
      );
    });

    test('缺编辑历史表的载荷整体拒绝', () async {
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map)
        ..remove('local_national_focus_card_edits');
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('国策卡编辑历史表'),
        ),
      );
    });

    test('编辑记录来源不是 app/mcp 时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardEdit(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_card_edits'] as List).single
              as Map<String, dynamic>)['source'] =
          'plugin';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('编辑来源不是 app 或 mcp'),
        ),
      );
    });

    test('编辑记录指向不存在的卡片时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardEdit(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_card_edits'] as List).single
              as Map<String, dynamic>)['card_id'] =
          'card-missing';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('National Focus card edit reference'),
        ),
      );
    });

    test('编辑记录强化等级越界时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardEdit(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_card_edits'] as List).single
              as Map<String, dynamic>)['active_strengthening_level'] =
          6;
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('强化等级越界'),
        ),
      );
    });

    test('编辑记录的 JSON 结构列不是数组时整体拒绝', () async {
      await _seedGroupTree(database, userId: 'user-a');
      await _seedCardEdit(database, userId: 'user-a');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_card_edits'] as List).single
              as Map<String, dynamic>)['changed_fields_json'] =
          '{"name": true}';
      await _expectSnapshotRejected(
        repository: repository,
        remote: remote,
        local: local,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        matcher: isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('改动字段不是 JSON 数组'),
        ),
      );
    });
  });

  group('传输进度、取消、超时与去重检测', () {
    test('uploadLocal 与 downloadCloud 按阶段上报进度并在提交期不可取消', () async {
      await _addGoal(database, userId: 'user-a', id: 'goal-1', title: 'Local');
      final initial = await repository.captureLocalState();
      final uploadStages = <CloudSyncTransferProgress>[];
      final uploaded = await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: initial.fingerprint,
        onProgress: uploadStages.add,
      );
      expect(uploaded.revision, 1);
      expect(uploadStages.length, greaterThanOrEqualTo(3));
      expect(uploadStages.first.fraction, greaterThan(0));
      expect(uploadStages.first.cancellable, isTrue);
      expect(uploadStages.last.fraction, 1.0);
      expect(uploadStages.last.cancellable, isFalse);
      for (var i = 1; i < uploadStages.length; i++) {
        expect(
          uploadStages[i].fraction,
          greaterThanOrEqualTo(uploadStages[i - 1].fraction),
        );
      }

      // 变更本地后下载覆盖，验证 downloadCloud 阶段及提交期 cancellable == false。
      await _addGoal(database, userId: 'user-a', id: 'goal-2', title: 'Extra');
      final changed = await repository.captureLocalState();
      final downloadStages = <CloudSyncTransferProgress>[];
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: changed.fingerprint,
        onProgress: downloadStages.add,
      );
      expect(downloadStages.length, greaterThanOrEqualTo(4));
      expect(downloadStages.first.cancellable, isTrue);
      expect(
        downloadStages.any(
          (stage) => !stage.cancellable && stage.fraction < 1.0,
        ),
        isTrue,
        reason: '进入原子写库提交阶段时必须标为不可取消',
      );
      expect(downloadStages.last.fraction, 1.0);
      expect(downloadStages.last.cancellable, isFalse);
    });

    test(
      'CloudSyncCancellationToken 在网络等待期间取消 uploadLocal 与 downloadCloud',
      () async {
        await _addGoal(
          database,
          userId: 'user-a',
          id: 'goal-1',
          title: 'First',
        );
        final gatedRemote = _GatedTransferRemote();
        final gatedRepo = CloudSnapshotRepository(
          database: database,
          remote: gatedRemote,
          userId: 'user-a',
          deviceId: 'device-a',
          deviceName: 'Phone A',
        );
        final local = await gatedRepo.captureLocalState();
        final uploadToken = CloudSyncCancellationToken();
        gatedRemote.uploadGate = Completer<void>();

        final uploadFuture = gatedRepo.uploadLocal(
          expectedRevision: 0,
          expectedFingerprint: local.fingerprint,
          cancellationToken: uploadToken,
        );
        await gatedRemote.uploadStarted.future;
        uploadToken.cancel();
        await expectLater(uploadFuture, throwsA(isA<CloudUploadCancelled>()));
        expect(await gatedRepo.loadSyncResult(), isNull);
        gatedRemote.uploadGate!.complete();
        gatedRemote.uploadGate = null;
        await Future<void>.delayed(Duration.zero);

        // 第一个请求放行后远端已有第 1 版；变更本机后测试下载取消不替换本机数据。
        await _addGoal(
          database,
          userId: 'user-a',
          id: 'goal-2',
          title: 'Local',
        );
        final beforeDownload = await gatedRepo.captureLocalState();
        final downloadToken = CloudSyncCancellationToken();
        gatedRemote.downloadGate = Completer<void>();

        final downloadFuture = gatedRepo.downloadCloud(
          expectedRevision: 1,
          expectedFingerprint: beforeDownload.fingerprint,
          cancellationToken: downloadToken,
        );
        await gatedRemote.downloadStarted.future;
        downloadToken.cancel();
        await expectLater(
          downloadFuture,
          throwsA(isA<CloudRestoreCancelled>()),
        );
        expect(
          (await gatedRepo.captureLocalState()).fingerprint,
          beforeDownload.fingerprint,
        );
        gatedRemote.downloadGate!.complete();
      },
    );

    test('网络超时在设定时间内抛出 TimeoutException', () async {
      await _addGoal(database, userId: 'user-a', id: 'goal-1', title: 'First');
      final gatedRemote = _GatedTransferRemote()
        ..uploadGate = Completer<void>();
      final gatedRepo = CloudSnapshotRepository(
        database: database,
        remote: gatedRemote,
        userId: 'user-a',
        deviceId: 'device-a',
        deviceName: 'Phone A',
      );
      final local = await gatedRepo.captureLocalState();
      await expectLater(
        gatedRepo.uploadLocal(
          expectedRevision: 0,
          expectedFingerprint: local.fingerprint,
          networkTimeout: const Duration(milliseconds: 30),
        ),
        throwsA(isA<TimeoutException>()),
      );
      gatedRemote.uploadGate!.complete();
    });

    test('isSyncedWithCloud 准确识别本机指纹与当前云端版本一致', () async {
      await _addGoal(database, userId: 'user-a', id: 'goal-1', title: 'First');
      final local = await repository.captureLocalState();
      expect(
        await repository.isSyncedWithCloud(local: local, cloud: null),
        isFalse,
      );

      final cloud = await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: local.fingerprint,
      );
      expect(
        await repository.isSyncedWithCloud(local: local, cloud: cloud),
        isTrue,
      );

      await _addGoal(
        database,
        userId: 'user-a',
        id: 'goal-2',
        title: 'Changed',
      );
      final modified = await repository.captureLocalState();
      expect(
        await repository.isSyncedWithCloud(local: modified, cloud: cloud),
        isFalse,
      );
    });
  });
}

class _GatedTransferRemote extends InMemoryCloudSnapshotRemote {
  Completer<void>? uploadGate;
  Completer<void>? downloadGate;
  final Completer<void> uploadStarted = Completer<void>();
  final Completer<void> downloadStarted = Completer<void>();

  @override
  Future<CloudSnapshotMetadata> upload({
    required String userId,
    required int expectedRevision,
    required Map<String, dynamic> payload,
    required String deviceId,
    required String deviceName,
    required DateTime dataUpdatedAt,
    required int rowCount,
    String? deviceManufacturer,
    String? deviceModel,
    String? requestId,
  }) async {
    if (!uploadStarted.isCompleted) uploadStarted.complete();
    await uploadGate?.future;
    return super.upload(
      userId: userId,
      expectedRevision: expectedRevision,
      payload: payload,
      deviceId: deviceId,
      deviceName: deviceName,
      dataUpdatedAt: dataUpdatedAt,
      rowCount: rowCount,
      deviceManufacturer: deviceManufacturer,
      deviceModel: deviceModel,
      requestId: requestId,
    );
  }

  @override
  Future<CloudSnapshotMetadata> download({required String userId}) async {
    if (!downloadStarted.isCompleted) downloadStarted.complete();
    await downloadGate?.future;
    return super.download(userId: userId);
  }
}

Future<void> _expectSnapshotRejected({
  required CloudSnapshotRepository repository,
  required InMemoryCloudSnapshotRemote remote,
  required CloudSnapshotLocalState local,
  required Map<String, dynamic> payload,
  required Matcher matcher,
}) async {
  await remote.upload(
    userId: 'user-a',
    expectedRevision: 0,
    payload: payload,
    deviceId: 'device-b',
    deviceName: 'Tablet B',
    dataUpdatedAt: local.dataUpdatedAt,
    rowCount: local.rowCount,
  );
  await expectLater(
    repository.downloadCloud(
      expectedRevision: 1,
      expectedFingerprint: local.fingerprint,
    ),
    throwsA(matcher),
  );
}

/// Seed one group under a plain tree card, one member card and one failure row
/// whose frozen tree is already the v5 \`{"cards", "groups"}\` object.
Future<void> _seedGroupTree(
  PactaDatabase database, {
  required String userId,
}) async {
  final now = DateTime.utc(2026, 11, 20, 4);
  await database
      .into(database.localNationalFocusCards)
      .insert(
        LocalNationalFocusCardsCompanion.insert(
          userId: userId,
          id: 'card-tree',
          name: '树上卡片',
          triggerCondition: '每天',
          action: '执行',
          isInTree: const Value(true),
          state: const Value('lit'),
          createdAt: now,
          updatedAt: now,
        ),
      );
  await database
      .into(database.localNationalFocusGroups)
      .insert(
        LocalNationalFocusGroupsCompanion.insert(
          userId: userId,
          id: 'group-a',
          name: '习惯组',
          iconKey: const Value('lucide:layers'),
          parentCardId: const Value('card-tree'),
          allowedFailures: const Value(1),
          createdAt: now,
          updatedAt: now,
        ),
      );
  await database
      .into(database.localNationalFocusCards)
      .insert(
        LocalNationalFocusCardsCompanion.insert(
          userId: userId,
          id: 'card-member',
          name: '组成员',
          triggerCondition: '每天',
          action: '执行',
          isInTree: const Value(true),
          groupId: const Value('group-a'),
          state: const Value('lit'),
          createdAt: now,
          updatedAt: now,
        ),
      );
  await database
      .into(database.localNationalFocusFailures)
      .insert(
        LocalNationalFocusFailuresCompanion.insert(
          userId: userId,
          id: 'failure-a',
          batchId: 'batch-a',
          cardId: 'card-member',
          checkpointAt: now,
          cause: 'missed',
          treeSnapshot: '{"cards": [], "groups": []}',
        ),
      );
}

/// Seed one append-only card edit history row pointing at \`card-member\`.
Future<void> _seedCardEdit(
  PactaDatabase database, {
  required String userId,
}) async {
  final now = DateTime.utc(2026, 11, 20, 4);
  await database
      .into(database.localNationalFocusCardEdits)
      .insert(
        LocalNationalFocusCardEditsCompanion.insert(
          id: 'edit-a',
          userId: userId,
          cardId: 'card-member',
          editedAt: now,
          source: 'mcp',
          operation: 'mcp_update_card',
          name: '组成员',
          action: '执行',
          changedFieldsJson: const Value('["name"]'),
        ),
      );
}

/// Seed one owned schedule linked to \`card-member\` (optionally with its rule).
Future<void> _seedCardSchedule(
  PactaDatabase database, {
  required String userId,
  bool withRule = false,
}) async {
  final now = DateTime.utc(2026, 11, 20, 4);
  if (withRule) {
    await database
        .into(database.localScheduleRecurrences)
        .insert(
          LocalScheduleRecurrencesCompanion.insert(
            userId: userId,
            id: 'rule-card',
            frequency: 'daily',
            firstDate: '2026-11-20',
            timeZoneId: 'Asia/Shanghai',
            title: const Value('卡日程'),
            nationalFocusCardId: const Value('card-member'),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }
  await database
      .into(database.localSchedules)
      .insert(
        LocalSchedulesCompanion.insert(
          userId: userId,
          id: 'schedule-card',
          title: '卡日程',
          startsAt: now,
          endsAt: now.add(const Duration(hours: 1)),
          nationalFocusCardId: const Value('card-member'),
          recurrenceId: Value(withRule ? 'rule-card' : null),
          recurrenceSeriesId: Value(withRule ? 'series-card' : null),
          recurrenceDate: Value(withRule ? '2026-11-20' : null),
          recurrenceTimeZoneId: Value(withRule ? 'Asia/Shanghai' : null),
          recurrenceStartMinutes: Value(withRule ? 600 : null),
          createdAt: now,
          updatedAt: now,
        ),
      );
}

Future<void> _addTask(
  PactaDatabase database, {
  required String userId,
  required String goalId,
  required String id,
}) async {
  final now = DateTime.utc(2026, 10, 4);
  await database
      .into(database.localTasks)
      .insertOnConflictUpdate(
        LocalTasksCompanion.insert(
          userId: userId,
          id: id,
          goalId: goalId,
          title: '任务',
          classification: 'regular',
          createdAt: now,
          updatedAt: now,
        ),
      );
}

Future<void> _addGoal(
  PactaDatabase database, {
  required String userId,
  required String id,
  required String title,
}) async {
  final now = DateTime.utc(2026, 10, 4);
  await database
      .into(database.localGoals)
      .insertOnConflictUpdate(
        LocalGoalsCompanion.insert(
          userId: userId,
          id: id,
          title: title,
          classification: 'regular',
          createdAt: now,
          updatedAt: now,
        ),
      );
}
