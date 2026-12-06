import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/auth/user_lifecycle.dart';
import 'package:pacta/src/auth/user_lifecycle_models.dart';
import 'package:pacta/src/personal_memory/personal_memory_repository.dart';
import 'package:pacta/src/sync/cloud_auto_upload_preference.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';

PersonalMemory _memory({int revision = 2}) => PersonalMemory(
  revision: revision,
  updatedAt: DateTime.utc(2026, 12, 6, 9),
  coreSummary: '账号级个人记忆，不应进入业务快照。',
  entries: [
    PersonalMemoryEntry(
      id: 'entry-1',
      title: '作息',
      kind: PersonalMemoryKind.constraint,
      whenToRead: '安排高强度任务前',
      content: '22:00 后不安排高强度任务。',
      updatedAt: DateTime.utc(2026, 12, 6, 8),
    ),
  ],
);

void main() {
  late PactaDatabase database;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = PactaDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('个人记忆缓存不属于业务快照，上传与恢复都不携带它', () async {
    const userId = 'user-a';
    final cache = InMemoryPersonalMemoryCacheStore();
    await cache.save(userId, _memory());
    final snapshot = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: userId,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      now: () => DateTime.utc(2026, 12, 6, 10),
    );
    await database
        .into(database.localGoals)
        .insert(
          LocalGoalsCompanion.insert(
            userId: userId,
            id: 'goal-a',
            title: '业务目标',
            classification: 'regular',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1),
          ),
        );

    final captured = await snapshot.captureLocalState();
    final tables = (captured.payload['tables'] as Map<String, dynamic>).keys;
    expect(tables, isNot(contains('personal_memory')));
    expect(tables, isNot(contains('local_personal_memory')));
    expect(tables, hasLength(20));

    // 云端恢复清空本机业务表：个人记忆缓存保持原样。
    final uploaded = await snapshot.captureLocalState();
    await snapshot.uploadLocal(
      expectedRevision: 0,
      expectedFingerprint: uploaded.fingerprint,
    );
    await database.delete(database.localGoals).go();
    final beforeRestore = await snapshot.captureLocalState();
    final cloud = await snapshot.inspectCloud();
    await snapshot.downloadCloud(
      expectedRevision: cloud!.revision,
      expectedFingerprint: beforeRestore.fingerprint,
    );

    expect((await cache.load(userId))?.coreSummary, contains('账号级个人记忆'));
  });

  test('重置所有记录不触碰个人记忆缓存', () async {
    const userId = 'user-a';
    final cache = InMemoryPersonalMemoryCacheStore();
    await cache.save(userId, _memory());
    final snapshot = CloudSnapshotRepository(
      database: database,
      remote: InMemoryCloudSnapshotRemote(),
      userId: userId,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      now: () => DateTime.utc(2026, 12, 6, 10),
    );
    await database
        .into(database.localGoals)
        .insert(
          LocalGoalsCompanion.insert(
            userId: userId,
            id: 'goal-a',
            title: '业务目标',
            classification: 'regular',
            createdAt: DateTime.utc(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1),
          ),
        );
    final state = await snapshot.captureLocalState();

    await snapshot.resetAllRecords(expectedFingerprint: state.fingerprint);

    expect(
      await (database.select(database.localGoals)).get(),
      hasLength(1),
      reason: '重置只清记录，不删目标本身',
    );
    expect((await cache.load(userId))?.coreSummary, contains('账号级个人记忆'));
  });

  test('账号清除同时删除个人记忆缓存，并按用户枚举发现残留', () async {
    const userId = 'old-user-id';
    final cache = InMemoryPersonalMemoryCacheStore();
    await cache.save(userId, _memory());
    expect(await cache.userIds(), [userId]);
    final auth = FakeAuthRepository();
    auth.lookupPurgeReceipts[userId] = UserPurgeReceipt(
      userId: userId,
      status: UserPurgeStatus.completed,
      purgedAt: DateTime.utc(2026, 12, 6),
    );
    final cleanup = UserPurgeCleanupRepository(
      authRepository: auth,
      database: database,
      personalMemoryStore: cache,
      autoUploadPreference: const CloudAutoUploadPreference(),
    );

    expect(await cleanup.purgeLocallyConfirmedUsers(), 1);
    expect(await cache.load(userId), isNull);
  });

  test('真实 SharedPreferences 缓存按用户键保存并可枚举清理', () async {
    final store = SharedPreferencesPersonalMemoryCacheStore();
    await store.save('user-a', _memory(revision: 5));
    await store.save('user-b', _memory(revision: 7));

    expect((await store.load('user-a'))?.revision, 5);
    expect((await store.userIds()), containsAll(['user-a', 'user-b']));

    await store.clear('user-a');
    expect(await store.load('user-a'), isNull);
    expect((await store.load('user-b'))?.revision, 7);
  });

  test('缓存 JSON 损坏时按空缓存处理，不抛出', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('pacta.device.personal_memory.user-a', '{oops');

    final store = SharedPreferencesPersonalMemoryCacheStore();
    expect(await store.load('user-a'), isNull);
  });

  test('资料清除标记不因业务行已清而重复清理个人记忆', () async {
    const userId = 'old-user-id';
    final cache = InMemoryPersonalMemoryCacheStore();
    await cache.save(userId, _memory());
    await database
        .into(database.localProfileAccounts)
        .insertOnConflictUpdate(
          LocalProfileAccountsCompanion.insert(
            userId: userId,
            updatedAt: DateTime.utc(2026, 12, 1),
            displayName: const Value('旧昵称'),
          ),
        );
    final auth = FakeAuthRepository();
    auth.lookupPurgeReceipts[userId] = UserPurgeReceipt(
      userId: userId,
      status: UserPurgeStatus.completed,
      purgedAt: DateTime.utc(2026, 12, 6),
    );
    final cleanup = UserPurgeCleanupRepository(
      authRepository: auth,
      database: database,
      personalMemoryStore: cache,
      autoUploadPreference: const CloudAutoUploadPreference(),
    );

    expect(await cleanup.purgeLocallyConfirmedUsers(), 1);
    expect(await cache.load(userId), isNull);
    expect(await cleanup.purgeLocallyConfirmedUsers(), 0);
  });
}
