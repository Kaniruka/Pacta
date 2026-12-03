import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repeat.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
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

  test('卡被删除后既有链接保留，但新关联被拒绝', () async {
    final card = await createCard('晨间阅读');
    final schedule = await scheduleRepository.createSchedule(
      draft(cardId: card.id),
    );
    await focusRepository.deleteCard(card.id);

    // 已有关联仍可编辑其它字段：不因为卡被删除就卡住用户。
    // 链接身份保留成悬空 id，界面据此显示「已删除的国策卡：X」。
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
