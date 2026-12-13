import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/time/account_time_zone.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cloud Snapshot v7 基础：随手记与国策点亮日志的持久化、快照往返、
/// `both` 归一以及「重置所有记录」覆盖。
void main() {
  late PactaDatabase database;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    database = PactaDatabase(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  group('TaskClassification.both 归一', () {
    test('模型层把存储的 both 直接读成 regular', () {
      expect(
        TaskClassification.fromStorage('both'),
        TaskClassification.regular,
      );
      expect(TaskClassification.fromStorage('elite'), TaskClassification.elite);
      expect(
        TaskClassification.fromStorage('regular'),
        TaskClassification.regular,
      );
      expect(
        () => TaskClassification.fromStorage('unknown'),
        throwsArgumentError,
      );
    });

    test('本地库里遗留的 both 行在读取时归一为 regular', () async {
      await _seedGoal(database, classification: 'both');
      final tasks = LocalTaskRepository(database: database, userId: 'user-a');
      addTearDown(tasks.dispose);
      final goal = (await tasks.getGoals()).single;
      expect(goal.classification, TaskClassification.regular);
    });

    test('新建目标与任务只写 elite / regular', () async {
      final tasks = LocalTaskRepository(database: database, userId: 'user-a');
      addTearDown(tasks.dispose);
      final goal = await tasks.createGoal(
        const GoalDraft(title: '新目标', classification: TaskClassification.elite),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '新任务',
          classification: TaskClassification.regular,
        ),
      );
      final rows = await database.select(database.localTasks).get();
      expect(rows.single.classification, 'regular');
      expect(task.classification, TaskClassification.regular);
      expect(goal.classification, TaskClassification.elite);
    });
  });

  group('QuickNoteRepository', () {
    test('按日期区间读写、编辑与删除，且标签可为空', () async {
      final notes = LocalQuickNoteRepository(
        database: database,
        userId: 'user-a',
        now: () => DateTime.utc(2026, 12, 12, 2),
      );
      final first = await notes.create(
        dateKey: '2026-12-11',
        text: '  今天状态不错  ',
        tag: QuickNoteTag.mood,
      );
      expect(first.text, '今天状态不错');
      expect(first.tag, QuickNoteTag.mood);
      final second = await notes.create(
        dateKey: '2026-12-12',
        text: '临时想到一个点子',
      );
      expect(second.tag, isNull);

      final inRange = await notes.listByDateRange(
        fromDateKey: '2026-12-11',
        toDateKey: '2026-12-11',
      );
      expect(inRange.map((note) => note.id), [first.id]);

      final edited = await notes.update(first.id, text: '改成一句更短的');
      expect(edited.text, '改成一句更短的');
      expect(edited.tag, QuickNoteTag.mood, reason: '不传 tag 时保留原标签');
      final retagged = await notes.update(first.id, tag: QuickNoteTag.idea);
      expect(retagged.tag, QuickNoteTag.idea);
      final cleared = await notes.update(first.id, tag: null);
      expect(cleared.tag, isNull, reason: '显式传 null 表示清除标签');

      await notes.delete(first.id);
      expect(
        await notes.listByDateRange(
          fromDateKey: '2026-12-01',
          toDateKey: '2026-12-31',
        ),
        hasLength(1),
      );
    });

    test('空文本与非法日期被拒绝', () async {
      final notes = LocalQuickNoteRepository(
        database: database,
        userId: 'user-a',
      );
      await expectLater(
        notes.create(dateKey: '2026-12-12', text: '   '),
        throwsArgumentError,
      );
      await expectLater(
        notes.create(dateKey: '2026-13-01', text: '越界日期'),
        throwsArgumentError,
      );
    });

    test('只读当前用户的行', () async {
      final mine = LocalQuickNoteRepository(
        database: database,
        userId: 'user-a',
      );
      final other = LocalQuickNoteRepository(
        database: database,
        userId: 'user-b',
      );
      await mine.create(dateKey: '2026-12-12', text: '我的记录');
      expect(
        await other.listByDateRange(
          fromDateKey: '2026-12-01',
          toDateKey: '2026-12-31',
        ),
        isEmpty,
      );
    });
  });

  group('国策点亮日志', () {
    test('追加日志时按账号显示时区计算公民日', () async {
      await _seedAccountTimeZone(database, 'Asia/Shanghai');
      await _seedCard(database, id: 'card-a');
      final logs = LocalNationalFocusLightingLogRepository(
        database: database,
        userId: 'user-a',
      );
      // UTC 12-11 17:30 = 上海 12-12 01:30，公民日应归到 12-12。
      final log = await logs.append(
        cardId: 'card-a',
        litAt: DateTime.utc(2026, 12, 11, 17, 30),
      );
      expect(log.dateKey, '2026-12-12');
      expect(log.litAt, DateTime.utc(2026, 12, 11, 17, 30));

      final listed = await logs.listByDateRange(
        fromDateKey: '2026-12-12',
        toDateKey: '2026-12-12',
      );
      expect(listed.single.id, log.id);
      expect(
        await logs.listByDateRange(
          fromDateKey: '2026-12-11',
          toDateKey: '2026-12-11',
        ),
        isEmpty,
      );
    });

    test('卡片不存在时拒绝追加', () async {
      final logs = LocalNationalFocusLightingLogRepository(
        database: database,
        userId: 'user-a',
      );
      await expectLater(logs.append(cardId: 'card-missing'), throwsStateError);
    });
  });

  group('AccountTimeZones.civilDateKey', () {
    test('账号无有效时区时按固定 UTC 归日，而不是设备时区', () {
      expect(
        AccountTimeZones.civilDateKey(DateTime.utc(2026, 12, 11, 23, 30)),
        '2026-12-11',
      );
      expect(
        AccountTimeZones.civilDateKey(
          DateTime.utc(2026, 12, 11, 23, 30),
          accountTimeZoneId: 'Asia/Tokyo',
        ),
        '2026-12-12',
      );
    });
  });

  group('Cloud Snapshot v7 往返', () {
    late InMemoryCloudSnapshotRemote remote;
    late CloudSnapshotRepository repository;

    setUp(() {
      remote = InMemoryCloudSnapshotRemote();
      repository = CloudSnapshotRepository(
        database: database,
        remote: remote,
        userId: 'user-a',
        deviceId: 'device-a',
        deviceName: 'Phone A',
        now: () => DateTime.utc(2026, 12, 12, 4),
      );
    });

    test('随手记与点亮日志随快照导出并在另一台设备恢复', () async {
      await _seedAccountTimeZone(database, 'Asia/Shanghai');
      await _seedCard(database, id: 'card-a');
      await LocalQuickNoteRepository(
        database: database,
        userId: 'user-a',
      ).create(dateKey: '2026-12-12', text: '记一句此刻', tag: QuickNoteTag.event);
      await LocalNationalFocusLightingLogRepository(
        database: database,
        userId: 'user-a',
      ).append(cardId: 'card-a', litAt: DateTime.utc(2026, 12, 12, 2));

      final local = await repository.captureLocalState();
      final tables = local.payload['tables'] as Map<String, dynamic>;
      expect(
        tables.keys,
        containsAll(<String>[
          'local_quick_notes',
          'local_national_focus_lighting_logs',
        ]),
      );
      expect(tables.keys, hasLength(22));
      expect(
        tables.keys.toList().indexOf('local_national_focus_lighting_logs'),
        tables.keys.toList().indexOf('local_national_focus_cards') + 1,
        reason: '点亮日志必须紧跟卡片，导入时引用目标已落库',
      );

      await repository.uploadLocal(
        expectedRevision: 0,
        expectedFingerprint: local.fingerprint,
      );
      await database.delete(database.localQuickNotes).go();
      await database.delete(database.localNationalFocusLightingLogs).go();
      final beforeDownload = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: beforeDownload.fingerprint,
      );

      final note = (await database
          .select(database.localQuickNotes)
          .getSingle());
      expect(note.dateKey, '2026-12-12');
      expect(note.noteText, '记一句此刻');
      expect(note.tag, 'event');
      final log =
          (await database.select(database.localNationalFocusLightingLogs).get())
              .single;
      expect(log.cardId, 'card-a');
      expect(log.dateKey, '2026-12-12');
    });

    test('导入时把旧 both 分类归一为 regular', () async {
      await _seedGoal(database, classification: 'regular');
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_goals'] as List).single
              as Map<String, dynamic>)['classification'] =
          'both';
      await remote.upload(
        userId: 'user-a',
        expectedRevision: 0,
        payload: <String, dynamic>{...local.payload, 'tables': tables},
        deviceId: 'device-b',
        deviceName: 'Tablet B',
        dataUpdatedAt: local.dataUpdatedAt,
        rowCount: local.rowCount,
      );
      final before = await repository.captureLocalState();
      await repository.downloadCloud(
        expectedRevision: 1,
        expectedFingerprint: before.fingerprint,
      );
      final goal = (await database.select(database.localGoals).getSingle());
      expect(goal.classification, 'regular');
    });

    test('缺少随手记表或点亮日志表的载荷整体拒绝', () async {
      for (final missing in const [
        'local_quick_notes',
        'local_national_focus_lighting_logs',
      ]) {
        final local = await repository.captureLocalState();
        final tables = Map<String, dynamic>.from(local.payload['tables'] as Map)
          ..remove(missing);
        await expectLater(
          _validate(repository, local, tables),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              contains('已整体拒绝'),
            ),
          ),
          reason: '缺 $missing 必须整体拒绝',
        );
      }
    });

    test('v6 载荷按版本校验整体拒绝，没有回退分支', () async {
      final local = await repository.captureLocalState();
      await expectLater(
        _validate(
          repository,
          local,
          Map<String, dynamic>.from(local.payload['tables'] as Map),
          schemaVersion: 6,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('云端快照版本不受支持'),
          ),
        ),
      );
    });

    test('点亮日志指向不存在的卡片时整体拒绝', () async {
      await _seedCard(database, id: 'card-a');
      await LocalNationalFocusLightingLogRepository(
        database: database,
        userId: 'user-a',
      ).append(cardId: 'card-a', litAt: DateTime.utc(2026, 12, 12, 2));
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_national_focus_lighting_logs'] as List).single
              as Map<String, dynamic>)['card_id'] =
          'card-missing';
      await expectLater(
        _validate(repository, local, tables),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('lighting log card reference'),
          ),
        ),
      );
    });

    test('随手记标签越界时整体拒绝', () async {
      await LocalQuickNoteRepository(
        database: database,
        userId: 'user-a',
      ).create(dateKey: '2026-12-12', text: '一条记录', tag: QuickNoteTag.mood);
      final local = await repository.captureLocalState();
      final tables = Map<String, dynamic>.from(local.payload['tables'] as Map);
      ((tables['local_quick_notes'] as List).single
              as Map<String, dynamic>)['tag'] =
          'angry';
      await expectLater(
        _validate(repository, local, tables),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('mood / event / idea'),
          ),
        ),
      );
    });

    test('重置所有记录清空随手记与点亮日志，保留卡片', () async {
      await _seedAccountTimeZone(database, 'Asia/Shanghai');
      await _seedCard(database, id: 'card-a');
      await LocalQuickNoteRepository(
        database: database,
        userId: 'user-a',
      ).create(dateKey: '2026-12-12', text: '会被清空');
      await LocalNationalFocusLightingLogRepository(
        database: database,
        userId: 'user-a',
      ).append(cardId: 'card-a', litAt: DateTime.utc(2026, 12, 12, 2));

      final before = await repository.captureLocalState();
      await repository.resetAllRecords(expectedFingerprint: before.fingerprint);

      expect(await database.select(database.localQuickNotes).get(), isEmpty);
      expect(
        await database.select(database.localNationalFocusLightingLogs).get(),
        isEmpty,
      );
      expect(
        await database.select(database.localNationalFocusCards).get(),
        hasLength(1),
        reason: '重置只清记录，卡片结构保留',
      );
    });

    test('彻底删卡与按批删失败历史一并清理对应点亮日志，不再留下悬空引用', () async {
      await _seedAccountTimeZone(database, 'Asia/Shanghai');
      final nf = LocalNationalFocusRepository(
        database: database,
        userId: 'user-a',
        now: () => DateTime.utc(2026, 12, 12, 2),
      );
      addTearDown(nf.dispose);
      final card = await nf.createCard(
        const NationalFocusCardDraft(name: '待删卡片', action: '行动'),
      );
      await nf.placeCard(cardId: card.id, parentId: null);
      await nf.lightCard(card.id);
      expect(
        await database.select(database.localNationalFocusLightingLogs).get(),
        hasLength(1),
      );

      // 情形 1：无失败历史引用时直接彻底删卡。
      await nf.moveCardToLibrary(card.id);
      final deletion = await nf.deleteCard(card.id);
      expect(deletion, NationalFocusCardDeletion.permanentlyDeleted);
      expect(
        await database.select(database.localNationalFocusLightingLogs).get(),
        isEmpty,
      );

      // 情形 2：受失败历史引用先软删除，按批删除失败历史后连同点亮日志清理，云快照校验通过。
      final card2 = await nf.createCard(
        const NationalFocusCardDraft(name: '带失败卡片', action: '行动'),
      );
      await nf.placeCard(cardId: card2.id, parentId: null);
      await nf.lightCard(card2.id);
      await database
          .into(database.localNationalFocusFailures)
          .insert(
            LocalNationalFocusFailuresCompanion.insert(
              userId: 'user-a',
              id: 'fail-1',
              batchId: 'batch-1',
              cardId: card2.id,
              checkpointAt: DateTime.utc(2026, 12, 12, 2),
              cause: 'unconfirmed',
              treeSnapshot: '{"cards":[{"id":"${card2.id}"}],"groups":[]}',
            ),
          );
      await nf.moveCardToLibrary(card2.id);
      expect(
        await nf.deleteCard(card2.id),
        NationalFocusCardDeletion.softDeleted,
      );
      await nf.deleteFailureBatch(batchId: 'batch-1');
      expect(
        await database.select(database.localNationalFocusLightingLogs).get(),
        isEmpty,
      );
      final local = await repository.captureLocalState();
      await expectLater(
        _validate(
          repository,
          local,
          Map<String, dynamic>.from(local.payload['tables'] as Map),
        ),
        completes,
      );
    });

    test('点亮日志的 lit_at 计入快照 latestDataTimestamp', () async {
      await _seedAccountTimeZone(database, 'Asia/Shanghai');
      await _seedCard(database, id: 'card-lit');
      final futureLitAt = DateTime.utc(2026, 12, 20, 8);
      await LocalNationalFocusLightingLogRepository(
        database: database,
        userId: 'user-a',
      ).append(cardId: 'card-lit', litAt: futureLitAt);
      final local = await repository.captureLocalState();
      expect(local.dataUpdatedAt.isAtSameMomentAs(futureLitAt), isTrue);
    });
  });
}

Future<void> _validate(
  CloudSnapshotRepository repository,
  dynamic local,
  Map<String, dynamic> tables, {
  int? schemaVersion,
}) async {
  // 每次校验都用全新远端：同一用例里多次上传不会互相顶掉 revision。
  final remote = InMemoryCloudSnapshotRemote();
  final fresh = CloudSnapshotRepository(
    database: repository.database,
    remote: remote,
    userId: repository.userId,
    deviceId: 'device-a',
    deviceName: 'Phone A',
  );
  final payload = <String, dynamic>{
    ...local.payload as Map<String, dynamic>,
    'tables': tables,
    'schemaVersion': schemaVersion ?? 7,
  };
  await remote.upload(
    userId: repository.userId,
    expectedRevision: 0,
    payload: payload,
    deviceId: 'device-b',
    deviceName: 'Tablet B',
    dataUpdatedAt: local.dataUpdatedAt as DateTime,
    rowCount: local.rowCount as int,
  );
  await fresh.downloadCloud(
    expectedRevision: 1,
    expectedFingerprint: local.fingerprint as String,
  );
}

Future<void> _seedGoal(
  PactaDatabase database, {
  required String classification,
}) async {
  await database
      .into(database.localGoals)
      .insert(
        LocalGoalsCompanion.insert(
          userId: 'user-a',
          id: 'goal-a',
          title: '目标',
          classification: classification,
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      );
}

Future<void> _seedCard(PactaDatabase database, {required String id}) async {
  await database
      .into(database.localNationalFocusCards)
      .insert(
        LocalNationalFocusCardsCompanion.insert(
          userId: 'user-a',
          id: id,
          name: '卡片',
          triggerCondition: '触发',
          action: '行动',
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      );
}

Future<void> _seedAccountTimeZone(
  PactaDatabase database,
  String timeZoneId,
) async {
  await database
      .into(database.localProfileAccounts)
      .insert(
        LocalProfileAccountsCompanion.insert(
          userId: 'user-a',
          timeZoneId: Value(timeZoneId),
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      );
}
