import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/auth/user_lifecycle_models.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_auto_upload_queue.dart';
import 'package:pacta/src/sync/cloud_auto_upload_signal.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserPurgeReceipt 授权判定', () {
    test(
      'only a completed receipt for the old identity authorizes cleanup',
      () {
        final completed = UserPurgeReceipt.fromJson({
          'user_id': 'old-user-id',
          'status': 'completed',
          'purged_at': '2026-09-26T05:00:00Z',
        });
        final pending = UserPurgeReceipt.fromJson({
          'user_id': 'old-user-id',
          'status': 'pending',
          'purged_at': null,
        });

        expect(completed.confirmsPurgedUser('old-user-id'), isTrue);
        expect(completed.confirmsPurgedUser('new-user-id'), isFalse);
        expect(pending.confirmsPurgedUser('old-user-id'), isFalse);
      },
    );

    test('a completed response without a purge time is not authorization', () {
      final incomplete = UserPurgeReceipt.fromJson({
        'user_id': 'old-user-id',
        'status': 'completed',
        'purged_at': null,
      });

      expect(incomplete.confirmsPurgedUser('old-user-id'), isFalse);
    });
  });

  group('UserLifecycleRepository 单用户确认清除', () {
    late PactaDatabase database;
    late FakeAuthRepository auth;
    late UserLifecycleRepository repository;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      database = openTestDatabase();
      auth = FakeAuthRepository();
      repository = UserLifecycleRepository(
        authRepository: auth,
        localAccess: LocalUserLifecycleAccess(
          database: database,
          userId: 'old-user-id',
        ),
      );
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'a completed receipt for the old identity clears only its local rows',
      () async {
        await _seedGoal(database, 'old-user-id');
        await _seedGoal(database, 'new-user-id');
        auth.lookupPurgeReceiptResult = UserPurgeReceipt(
          userId: 'old-user-id',
          status: UserPurgeStatus.completed,
          purgedAt: DateTime.utc(2026, 9, 26),
        );

        final cleaned = await repository.purgeLocalDataIfConfirmed(
          'old-user-id',
        );

        expect(cleaned, isTrue);
        expect(await _goalCount(database, 'old-user-id'), 0);
        expect(await _goalCount(database, 'new-user-id'), 1);
        expect(auth.purgeReceiptLookupIds, ['old-user-id']);
      },
    );

    test(
      'a missing, pending, or mismatched receipt leaves the cache intact',
      () async {
        await _seedGoal(database, 'old-user-id');
        auth.lookupPurgeReceiptResult = UserPurgeReceipt(
          userId: 'another-user-id',
          status: UserPurgeStatus.completed,
          purgedAt: DateTime.utc(2026, 9, 26),
        );

        expect(
          await repository.purgeLocalDataIfConfirmed('old-user-id'),
          isFalse,
        );
        expect(await _goalCount(database, 'old-user-id'), 1);

        auth.lookupPurgeReceiptResult = UserPurgeReceipt(
          userId: 'old-user-id',
          status: UserPurgeStatus.pending,
        );
        expect(
          await repository.purgeLocalDataIfConfirmed('old-user-id'),
          isFalse,
        );
        expect(await _goalCount(database, 'old-user-id'), 1);

        auth.lookupPurgeReceiptResult = null;
        expect(
          await repository.purgeLocalDataIfConfirmed('old-user-id'),
          isFalse,
        );
        expect(await _goalCount(database, 'old-user-id'), 1);
      },
    );

    test(
      'a receipt lookup error propagates without deleting cached data',
      () async {
        await _seedGoal(database, 'old-user-id');
        auth.purgeReceiptLookupError = StateError('network unavailable');

        await expectLater(
          repository.purgeLocalDataIfConfirmed('old-user-id'),
          throwsA(isA<StateError>()),
        );
        expect(await _goalCount(database, 'old-user-id'), 1);
      },
    );
  });

  group('UserPurgeCleanupRepository 启动清扫与队列清理', () {
    late PactaDatabase database;
    late FakeAuthRepository auth;
    late UserPurgeCleanupRepository cleanup;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      database = openTestDatabase();
      auth = FakeAuthRepository();
      cleanup = UserPurgeCleanupRepository(
        authRepository: auth,
        database: database,
      );
    });

    tearDown(() async {
      await database.close();
    });

    test(
      'startup sweep checks locally cached identities without active auth',
      () async {
        await _seedGoal(database, 'old-user-id');
        await _seedGoal(database, 'current-user-id');
        auth.lookupPurgeReceipts['old-user-id'] = UserPurgeReceipt(
          userId: 'old-user-id',
          status: UserPurgeStatus.completed,
          purgedAt: DateTime.utc(2026, 9, 26),
        );

        final purgedCount = await cleanup.purgeLocallyConfirmedUsers();

        expect(purgedCount, 1);
        expect(
          auth.purgeReceiptLookupIds,
          containsAll(['old-user-id', 'current-user-id']),
        );
        expect(await _goalCount(database, 'old-user-id'), 0);
        expect(await _goalCount(database, 'current-user-id'), 1);
      },
    );

    test('确认清除后一并删除冻结队列与开关，且不影响其他用户', () async {
      await _seedGoal(database, 'old-user-id');
      await _seedGoal(database, 'current-user-id');
      final store = InMemoryCloudAutoUploadQueueStore();
      await store.save('old-user-id', _frozenQueue('old-user-id'));
      await store.save(
        'current-user-id',
        const CloudAutoUploadQueue().recordIntent(
          CloudAutoUploadScope.nationalFocus,
          DateTime.utc(2026, 11, 13),
        ),
      );
      const preference = CloudAutoUploadPreference();
      await preference.save(
        'old-user-id',
        CloudAutoUploadScope.planScheduleNotes,
        false,
      );
      await preference.save(
        'current-user-id',
        CloudAutoUploadScope.planScheduleNotes,
        true,
      );
      auth.lookupPurgeReceipts['old-user-id'] = _receipt('old-user-id');
      final scoped = UserPurgeCleanupRepository(
        authRepository: auth,
        database: database,
        queueStore: store,
        autoUploadPreference: preference,
      );

      expect(await scoped.purgeLocallyConfirmedUsers(), 1);

      expect((await store.load('old-user-id')).hasWork, isFalse);
      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getKeys().where((key) => key.endsWith('.old-user-id')),
        isEmpty,
      );
      expect(await _goalCount(database, 'old-user-id'), 0);
      expect((await store.load('current-user-id')).pending, isTrue);
      expect(
        await preference.load('current-user-id'),
        CloudAutoUploadScope.values.toSet(),
      );
      expect(await _goalCount(database, 'current-user-id'), 1);
    });

    test('只剩队列残留的旧用户也按 receipt 清除，不依赖当前登录用户', () async {
      final store = InMemoryCloudAutoUploadQueueStore();
      await store.save('purged-only-queue', _frozenQueue('purged-only-queue'));
      await store.save(
        'queue-without-receipt',
        _frozenQueue('queue-without-receipt'),
      );
      auth.lookupPurgeReceipts['purged-only-queue'] = _receipt(
        'purged-only-queue',
      );
      final scoped = UserPurgeCleanupRepository(
        authRepository: auth,
        database: database,
        queueStore: store,
        autoUploadPreference: const CloudAutoUploadPreference(),
      );

      expect(await scoped.purgeLocallyConfirmedUsers(), 1);
      expect((await store.load('purged-only-queue')).hasWork, isFalse);
      expect((await store.load('queue-without-receipt')).hasWork, isTrue);
      expect(
        auth.purgeReceiptLookupIds,
        containsAll(['purged-only-queue', 'queue-without-receipt']),
      );
    });

    test('清除后留下只前进的资料清除代次，且不会被重复清扫', () async {
      await _seedGoal(database, 'old-user-id');
      await database
          .into(database.localProfileAccounts)
          .insertOnConflictUpdate(
            LocalProfileAccountsCompanion.insert(
              userId: 'old-user-id',
              updatedAt: DateTime.utc(2026, 11, 13),
              displayName: const Value('已清除昵称'),
            ),
          );
      auth.lookupPurgeReceipts['old-user-id'] = _receipt('old-user-id');

      expect(await cleanup.purgeLocallyConfirmedUsers(), 1);
      expect(
        await (database.select(database.localProfileAccounts)).get(),
        isEmpty,
      );
      var mark = await (database.select(
        database.localProfileClearMarks,
      )..where((row) => row.userId.equals('old-user-id'))).getSingle();
      expect(mark.generation, 1, reason: '清除代次必须前进');

      expect(await cleanup.purgeLocallyConfirmedUsers(), 0);
      mark = await (database.select(
        database.localProfileClearMarks,
      )..where((row) => row.userId.equals('old-user-id'))).getSingle();
      expect(mark.generation, 1);
    });

    test('清除队列失败时抛错保留 receipt，下次运行继续重试', () async {
      final store = _FailingClearStore();
      await store.save('old-user-id', _frozenQueue('old-user-id'));
      auth.lookupPurgeReceipts['old-user-id'] = _receipt('old-user-id');
      final scoped = UserPurgeCleanupRepository(
        authRepository: auth,
        database: database,
        queueStore: store,
        autoUploadPreference: const CloudAutoUploadPreference(),
      );

      store.clearFailure = StateError('disk busy');
      await expectLater(
        scoped.purgeLocallyConfirmedUsers(),
        throwsA(isA<StateError>()),
      );
      expect((await store.load('old-user-id')).hasWork, isTrue);

      store.clearFailure = null;
      expect(await scoped.purgeLocallyConfirmedUsers(), 1);
      expect((await store.load('old-user-id')).hasWork, isFalse);
      expect(
        auth.purgeReceiptLookupIds.where((id) => id == 'old-user-id'),
        hasLength(2),
      );
    });

    test(
      'lookup failure propagates and leaves that identity data intact',
      () async {
        await _seedGoal(database, 'old-user-id');
        auth.purgeReceiptLookupError = StateError('offline');

        await expectLater(
          cleanup.purgeLocallyConfirmedUsers(),
          throwsA(isA<StateError>()),
        );

        expect(await _goalCount(database, 'old-user-id'), 1);
      },
    );

    testWidgets(
      'application startup sweeps receipts before any user signs in',
      (tester) async {
        await _seedGoal(database, 'old-user-id');
        auth.signedInUser = null;
        auth.lookupPurgeReceipts['old-user-id'] = UserPurgeReceipt(
          userId: 'old-user-id',
          status: UserPurgeStatus.completed,
          purgedAt: DateTime.utc(2026, 9, 26),
        );

        await tester.pumpWidget(
          PactaApp(authRepository: auth, userPurgeCleanupRepository: cleanup),
        );
        await tester.pumpAndSettle();

        expect(auth.currentUserId, isNull);
        expect(auth.purgeReceiptLookupIds, contains('old-user-id'));
        expect(await _goalCount(database, 'old-user-id'), 0);
      },
    );
  });

  group('PactaDatabase 全表本地缓存清除', () {
    late PactaDatabase database;

    setUp(() {
      database = openTestDatabase();
    });

    tearDown(() async {
      await database.close();
    });

    test('completed receipt purges every old-identity cache and preserves new identity', () async {
      await _seedFullUser(database, 'old-user-id');
      await _seedFullUser(database, 'new-user-id');

      final cleaned = await database.purgeUserDataForReceipt(
        userId: 'old-user-id',
        receipt: UserPurgeReceipt(
          userId: 'old-user-id',
          status: UserPurgeStatus.completed,
          purgedAt: DateTime.utc(2026, 9, 26),
        ),
      );

      expect(cleaned, isTrue);
      await _expectUserRows(database, 'old-user-id', 0);
      await _expectUserRows(database, 'new-user-id', 20);
    });
  });
}

UserPurgeReceipt _receipt(String userId) => UserPurgeReceipt(
  userId: userId,
  status: UserPurgeStatus.completed,
  purgedAt: DateTime.utc(2026, 11, 13),
);

CloudAutoUploadQueue _frozenQueue(String userId) => CloudAutoUploadQueue(
  dirtyScopes: const {CloudAutoUploadScope.planScheduleNotes},
  requestedAt: DateTime.utc(2026, 11, 13),
  request: CloudAutoUploadAttempt(
    requestId: 'request-$userId',
    fingerprint: 'v7:0000000000000001',
    expectedRevision: 3,
    startedAt: DateTime.utc(2026, 11, 13),
    attempted: true,
  ),
);

class _FailingClearStore extends InMemoryCloudAutoUploadQueueStore {
  Object? clearFailure;

  @override
  Future<void> clear(String userId) async {
    final failure = clearFailure;
    if (failure != null) throw failure;
    await super.clear(userId);
  }
}

Future<void> _seedGoal(PactaDatabase database, String userId) => database
    .into(database.localGoals)
    .insert(
      LocalGoalsCompanion.insert(
        userId: userId,
        id: 'goal-$userId',
        title: 'Local cache',
        classification: 'regular',
        createdAt: DateTime.utc(2026, 9, 26),
        updatedAt: DateTime.utc(2026, 9, 26),
      ),
    );

Future<int> _goalCount(PactaDatabase database, String userId) async =>
    (await (database.select(
      database.localGoals,
    )..where((row) => row.userId.equals(userId))).get()).length;

Future<void> _seedFullUser(PactaDatabase db, String userId) async {
  final now = DateTime.utc(2026, 9, 26);
  await _seedGoal(db, userId);
  await db
      .into(db.localTasks)
      .insert(
        LocalTasksCompanion.insert(
          userId: userId,
          id: 'task-$userId',
          goalId: 'goal-$userId',
          title: 'Task',
          classification: 'regular',
          createdAt: now,
          updatedAt: now,
        ),
      );
  await db
      .into(db.localNationalFocusCards)
      .insert(
        LocalNationalFocusCardsCompanion.insert(
          name: '工作启动',
          userId: userId,
          id: 'card-$userId',
          triggerCondition: 'start work',
          action: 'write first step',
          createdAt: now,
          updatedAt: now,
        ),
      );
  await db
      .into(db.localNationalFocusStrengtheningLevels)
      .insert(
        LocalNationalFocusStrengtheningLevelsCompanion.insert(
          userId: userId,
          cardId: 'card-$userId',
          levelNumber: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
  await db
      .into(db.localNationalFocusCardEdits)
      .insert(
        LocalNationalFocusCardEditsCompanion.insert(
          id: 'edit-$userId',
          userId: userId,
          cardId: 'card-$userId',
          editedAt: now,
          source: 'app',
          operation: 'create_card',
          name: '工作启动',
          action: 'write first step',
        ),
      );
  await db
      .into(db.localNationalFocusMaintenance)
      .insert(
        LocalNationalFocusMaintenanceCompanion.insert(
          userId: userId,
          lastSettledCheckpointAt: now,
        ),
      );
  await db
      .into(db.localNationalFocusFailures)
      .insert(
        LocalNationalFocusFailuresCompanion.insert(
          userId: userId,
          id: 'failure-$userId',
          batchId: 'batch-$userId',
          cardId: 'card-$userId',
          checkpointAt: now,
          cause: 'missed_confirmation',
          treeSnapshot: '{"cards": [], "groups": []}',
        ),
      );
  await db
      .into(db.focusSessions)
      .insert(
        FocusSessionsCompanion.insert(
          userId: userId,
          id: 'session-$userId',
          taskId: 'task-$userId',
          mode: 'regular',
          durationSeconds: 60,
          startedAt: now,
          endsAt: now.add(const Duration(minutes: 1)),
          status: 'active',
        ),
      );
  await db
      .into(db.focusAppointments)
      .insert(
        FocusAppointmentsCompanion.insert(
          userId: userId,
          id: 'appointment-$userId',
          taskId: 'task-$userId',
          mode: 'regular',
          durationSeconds: 60,
          startedAt: now,
          endsAt: now.add(const Duration(minutes: 1)),
          status: 'active',
          updatedAt: now,
        ),
      );
  await db
      .into(db.focusSourceDevices)
      .insert(
        FocusSourceDevicesCompanion.insert(userId: userId, deviceId: 'device'),
      );
  await db
      .into(db.focusSyncSources)
      .insert(
        FocusSyncSourcesCompanion.insert(
          userId: userId,
          sourceId: 'source-$userId',
          deviceId: 'device',
          entityType: 'focus_session',
          entityId: 'session-$userId',
          occurredAt: now,
          payload: '{}',
        ),
      );
  await db
      .into(db.appointmentChainRecords)
      .insert(
        AppointmentChainRecordsCompanion.insert(userId: userId, updatedAt: now),
      );
  await db
      .into(db.focusNodes)
      .insert(
        FocusNodesCompanion.insert(
          userId: userId,
          id: 'node-$userId',
          sessionId: 'session-$userId',
          taskId: 'task-$userId',
          mode: 'regular',
          createdAt: now,
          effectiveSeconds: 60,
        ),
      );
  await db
      .into(db.focusChainRecords)
      .insert(
        FocusChainRecordsCompanion.insert(
          userId: userId,
          mode: 'regular',
          updatedAt: now,
        ),
      );
  await db
      .into(db.focusPreferences)
      .insert(
        FocusPreferencesCompanion.insert(userId: userId, lastMode: 'regular'),
      );
  await db
      .into(db.focusPrecedentRules)
      .insert(
        FocusPrecedentRulesCompanion.insert(
          userId: userId,
          id: 'rule-$userId',
          ruleText: 'pause for water',
          createdAt: now,
          updatedAt: now,
        ),
      );
  await db
      .into(db.taskSyncEntries)
      .insert(
        TaskSyncEntriesCompanion.insert(
          userId: userId,
          entityType: 'goal',
          entityId: 'goal-$userId',
          updatedAt: now,
        ),
      );
  await db
      .into(db.localCalendarSources)
      .insert(
        LocalCalendarSourcesCompanion.insert(
          userId: userId,
          sourceId: 'calendar-$userId',
          displayName: 'Calendar',
          timeZoneId: 'UTC',
          updatedAt: now,
        ),
      );
  await db
      .into(db.localCalendarBlocks)
      .insert(
        LocalCalendarBlocksCompanion.insert(
          userId: userId,
          sourceId: 'calendar-$userId',
          sourceEventId: 'event-$userId',
          occurrenceId: 'occurrence-$userId',
          eventIdentity: 'identity-$userId',
          title: 'Busy',
          startsAt: now,
          endsAt: now.add(const Duration(hours: 1)),
          availability: 'busy',
          timeZoneId: 'UTC',
          updatedAt: now,
        ),
      );
  await db
      .into(db.localUserLifecycleStates)
      .insert(
        LocalUserLifecycleStatesCompanion.insert(
          userId: userId,
          checkedAt: now,
        ),
      );
}

Future<void> _expectUserRows(PactaDatabase db, String userId, int count) async {
  final counts = [
    await (db.select(
      db.localGoals,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localTasks,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localNationalFocusCards,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localNationalFocusStrengtheningLevels,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localNationalFocusCardEdits,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localNationalFocusMaintenance,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localNationalFocusFailures,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusSessions,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusAppointments,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusSourceDevices,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusSyncSources,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.appointmentChainRecords,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusNodes,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusChainRecords,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusPreferences,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.focusPrecedentRules,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.taskSyncEntries,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localCalendarSources,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localCalendarBlocks,
    )..where((row) => row.userId.equals(userId))).get(),
    await (db.select(
      db.localUserLifecycleStates,
    )..where((row) => row.userId.equals(userId))).get(),
  ];

  expect(
    counts.map((rows) => rows.length).reduce((left, right) => left + right),
    count,
  );
}
