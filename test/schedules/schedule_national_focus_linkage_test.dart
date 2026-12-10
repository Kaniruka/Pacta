import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repeat.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/sync/cloud_snapshot_payload_codec.dart';
import 'package:pacta/src/sync/cloud_snapshot_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

/// C7：安排与国策卡的点亮计划联动。
///
/// 关联存在安排一侧（`national_focus_card_id`），与 `task_id` 互斥：一条安排
/// 只能服务于任务或国策卡其中之一。软删除的卡仍保留既有链接，但指向已删除
/// 卡的新关联一律拒绝。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository focusRepository;
  late LocalScheduleRepository scheduleRepository;

  var now = DateTime.utc(2026, 12, 4, 9);
  const userId = 'c7-user';

  setUp(() {
    now = DateTime.utc(2026, 12, 4, 9);
    database = PactaDatabase(NativeDatabase.memory());
    focusRepository = LocalNationalFocusRepository(
      database: database,
      userId: userId,
      now: () => now,
    );
    scheduleRepository = LocalScheduleRepository(
      database: database,
      userId: userId,
      now: () => now,
    );
  });

  tearDown(() async {
    await scheduleRepository.dispose();
    await focusRepository.dispose();
    await database.close();
  });

  Future<NationalFocusCard> createCard(String name) =>
      focusRepository.createCard(
        NationalFocusCardDraft(
          name: name,
          triggerCondition: '早八后',
          action: '读十页',
        ),
      );

  ScheduleWindow window() => ScheduleWindow.timed(
    startsAt: DateTime.utc(2026, 12, 5, 1),
    endsAt: DateTime.utc(2026, 12, 5, 2),
  );

  ScheduleDraft draft({String title = '阅读', String? taskId, String? cardId}) =>
      ScheduleDraft(
        title: title,
        window: window(),
        taskId: taskId,
        nationalFocusCardId: cardId,
      );

  test('createSchedule 写入 nationalFocusCardId', () async {
    final card = await createCard('晨间阅读');
    final schedule = await scheduleRepository.createSchedule(
      draft(cardId: card.id),
    );
    expect(schedule.nationalFocusCardId, card.id);
    expect(schedule.taskId, isNull);
  });

  test('watchSchedulesForNationalFocusCard 只返回该卡的安排', () async {
    final cardA = await createCard('晨间阅读');
    final cardB = await createCard('夜间复盘');
    final cardC = await createCard('午间散步');
    await scheduleRepository.createSchedule(
      draft(title: 'A', cardId: cardA.id),
    );
    await scheduleRepository.createSchedule(
      draft(title: 'B', cardId: cardB.id),
    );
    await scheduleRepository.createSchedule(draft(title: 'C'));

    final forA = await scheduleRepository
        .watchSchedulesForNationalFocusCard(cardA.id)
        .first;
    expect(forA.map((schedule) => schedule.title), ['A']);

    final forB = await scheduleRepository
        .watchSchedulesForNationalFocusCard(cardB.id)
        .first;
    expect(forB.map((schedule) => schedule.title), ['B']);

    final forC = await scheduleRepository
        .watchSchedulesForNationalFocusCard(cardC.id)
        .first;
    expect(forC, isEmpty);
  });

  test('空白 cardId 返回空流，不落到"不过滤"的全量查询', () async {
    await createCard('晨间阅读');
    await scheduleRepository.createSchedule(draft());
    final result = await scheduleRepository
        .watchSchedulesForNationalFocusCard('   ')
        .first;
    expect(result, isEmpty);
  });

  test('关联不存在的国策卡被拒绝', () async {
    await expectLater(
      scheduleRepository.createSchedule(draft(cardId: 'not-a-card')),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('国策卡不存在'),
        ),
      ),
    );
  });

  test('同时关联任务与国策卡被拒绝', () async {
    final card = await createCard('晨间阅读');
    await expectLater(
      scheduleRepository.createSchedule(
        draft(taskId: 'any-task', cardId: card.id),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('只能关联任务或国策卡其中之一'),
        ),
      ),
    );
  });

  test('updateSchedule 能在独立事项与关联国策卡之间来回切换', () async {
    final card = await createCard('晨间阅读');
    final schedule = await scheduleRepository.createSchedule(draft());
    expect(schedule.nationalFocusCardId, isNull);

    final linked = await scheduleRepository.updateSchedule(
      schedule.id,
      draft(cardId: card.id),
    );
    expect(linked.nationalFocusCardId, card.id);

    final unlinked = await scheduleRepository.updateSchedule(
      schedule.id,
      draft(),
    );
    expect(unlinked.nationalFocusCardId, isNull);
  });

  test('卡被软删除后既有链接保留，但新关联被拒绝', () async {
    final card = await createCard('晨间阅读');
    final schedule = await scheduleRepository.createSchedule(
      draft(cardId: card.id),
    );
    // 失败历史会让删除走软删除：卡片行仍在已删除列表里。
    await database
        .into(database.localNationalFocusFailures)
        .insert(
          LocalNationalFocusFailuresCompanion.insert(
            userId: userId,
            id: 'failure-${card.id}',
            batchId: 'batch-${card.id}',
            cardId: card.id,
            checkpointAt: now,
            cause: 'missed',
            treeSnapshot: '{"cards": [], "groups": []}',
          ),
        );
    expect(
      await focusRepository.deleteCard(card.id),
      NationalFocusCardDeletion.softDeleted,
    );

    // 已有关联仍可编辑其它字段：不因为卡被软删除就卡住用户。
    // 链接身份保留成原 id，界面据此显示「已删除的国策卡：X」。
    final edited = await scheduleRepository.updateSchedule(
      schedule.id,
      draft(title: '阅读（改期）', cardId: card.id),
    );
    expect(edited.nationalFocusCardId, card.id);
    expect(edited.title, '阅读（改期）');

    // 但新关联指向已删除的卡会被拒绝。
    await expectLater(
      scheduleRepository.createSchedule(draft(title: '新计划', cardId: card.id)),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('国策卡不存在或已删除'),
        ),
      ),
    );
  });

  test('硬删除卡片会一并清空日程与重复规则上的关联', () async {
    final card = await focusRepository.createCard(
      NationalFocusCardDraft(
        name: '晨间阅读',
        triggerCondition: '早八后',
        action: '读十页',
        strengtheningLevels: const [
          NationalFocusStrengtheningLevel(levelNumber: 1, action: '读二十页'),
        ],
        activeStrengtheningLevel: 1,
      ),
    );
    expect(card.isInTree, isFalse);
    final single = await scheduleRepository.createSchedule(
      draft(cardId: card.id),
    );
    final series = await scheduleRepository.createRecurringSchedule(
      draft: draft(title: '阅读计划', cardId: card.id),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.weekly,
        weekdays: {5},
      ),
      timeZoneId: 'Etc/UTC',
    );
    expect(series.rule.nationalFocusCardId, card.id);
    expect(
      series.occurrences.every(
        (instance) => instance.nationalFocusCardId == card.id,
      ),
      isTrue,
    );

    expect(
      await focusRepository.deleteCard(card.id),
      NationalFocusCardDeletion.permanentlyDeleted,
    );

    final scheduleRows = await database.select(database.localSchedules).get();
    expect(scheduleRows, isNotEmpty);
    expect(
      scheduleRows.every((row) => row.nationalFocusCardId == null),
      isTrue,
      reason: '硬删除后不能再留下悬空卡引用',
    );
    final ruleRows = await database
        .select(database.localScheduleRecurrences)
        .get();
    expect(ruleRows, isNotEmpty);
    expect(
      ruleRows.every((row) => row.nationalFocusCardId == null),
      isTrue,
      reason: '规则模板也必须清空，否则懒展开的新实例会再带悬空链接',
    );
    // 卡片、强化等级与编辑历史都随永久删除消失。
    expect(
      await database
          .select(database.localNationalFocusStrengtheningLevels)
          .get(),
      isEmpty,
    );
    expect(
      await database.select(database.localNationalFocusCardEdits).get(),
      isEmpty,
    );
    await expectLater(focusRepository.getCard(card.id), throwsStateError);

    // 除关联外，普通日程的内容保持原样。
    final heldRow = scheduleRows.singleWhere((row) => row.id == single.id);
    expect(heldRow.title, '阅读');
    expect(heldRow.taskId, isNull);
    expect(heldRow.startsAt.toUtc(), single.startsAt.toUtc());
    expect(heldRow.endsAt.toUtc(), single.endsAt.toUtc());
  });

  test('硬删除卡片后本机快照仍通过引用校验', () async {
    final card = await createCard('晨间阅读');
    await scheduleRepository.createSchedule(draft(cardId: card.id));
    await scheduleRepository.createRecurringSchedule(
      draft: draft(title: '阅读计划', cardId: card.id),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.weekly,
        weekdays: {5},
      ),
      timeZoneId: 'Etc/UTC',
    );
    expect(
      await focusRepository.deleteCard(card.id),
      NationalFocusCardDeletion.permanentlyDeleted,
    );

    final snapshot = CloudSnapshotRepository(
      database: database,
      remote: const UnavailableCloudSnapshotRemote(),
      userId: userId,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      now: () => now,
    );
    final state = await snapshot.captureLocalState();
    // 与服务端 PT426 同一套引用规则：悬空卡链接会让整份载荷被拒绝。
    await CloudSnapshotPayloadCodec(
      database: database,
      userId: userId,
    ).validatePayload(state.payload);
  });

  test('旧数据里的悬空链接在编辑时被规范化，而不是原样写回', () async {
    final card = await createCard('晨间阅读');
    final schedule = await scheduleRepository.createSchedule(
      draft(cardId: card.id),
    );
    expect(
      await focusRepository.deleteCard(card.id),
      NationalFocusCardDeletion.permanentlyDeleted,
    );
    // 模拟修复前遗留、或界面缓存的旧链接：库里重新出现悬空 id。
    await (database.update(database.localSchedules)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.equals(schedule.id)))
        .write(LocalSchedulesCompanion(nationalFocusCardId: Value(card.id)));

    // 编辑器带回过期的卡片列表时仍会提交原 id；仓储必须把它规范化成 null。
    final edited = await scheduleRepository.updateSchedule(
      schedule.id,
      draft(title: '阅读（改期）', cardId: card.id),
    );
    expect(edited.nationalFocusCardId, isNull);
    expect(edited.title, '阅读（改期）');
    final row = await (database.select(
      database.localSchedules,
    )..where((candidate) => candidate.id.equals(schedule.id))).getSingle();
    expect(row.nationalFocusCardId, isNull);

    final snapshot = CloudSnapshotRepository(
      database: database,
      remote: const UnavailableCloudSnapshotRemote(),
      userId: userId,
      deviceId: 'device-a',
      deviceName: 'Phone A',
      now: () => now,
    );
    final state = await snapshot.captureLocalState();
    await CloudSnapshotPayloadCodec(
      database: database,
      userId: userId,
    ).validatePayload(state.payload);
  });

  test('重复安排把 nationalFocusCardId 写进规则模板并落到实例', () async {
    final card = await createCard('晨间阅读');
    final series = await scheduleRepository.createRecurringSchedule(
      draft: draft(cardId: card.id),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.weekly,
        weekdays: {5},
      ),
      timeZoneId: 'Etc/UTC',
    );
    expect(series.rule.nationalFocusCardId, card.id);
    expect(series.occurrences, isNotEmpty);
    for (final instance in series.occurrences) {
      expect(instance.nationalFocusCardId, card.id);
    }
  });

  test('关联从不自动点亮卡片', () async {
    final card = await createCard('晨间阅读');
    final schedule = await scheduleRepository.createSchedule(
      draft(cardId: card.id),
    );
    await scheduleRepository.deleteSchedule(schedule.id);
    final reloaded = await focusRepository.getCard(card.id);
    expect(
      reloaded.state,
      isNot(NationalFocusCardState.lit),
      reason: '只有用户在国策页亲自点亮才会改变状态',
    );
  });
}
