import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repeat.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

void main() {
  late PactaDatabase database;
  late LocalScheduleRepository repository;

  setUp(() {
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => DateTime.utc(2026, 11, 15, 1),
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  ScheduleDraft timedDraft({
    String title = '周会',
    DateTime? startsAt,
    int minutes = 60,
  }) {
    final start = startsAt ?? DateTime.utc(2026, 12, 19, 1);
    return ScheduleDraft(
      title: title,
      window: ScheduleWindow.timed(
        startsAt: start,
        endsAt: start.add(Duration(minutes: minutes)),
      ),
    );
  }

  Future<List<Schedule>> window(DateTime from, DateTime to) =>
      repository.getSchedules(from: from, to: to);

  String label(Schedule schedule) =>
      '${schedule.recurrenceDate}:${schedule.title}';

  String visibleLabel(Schedule schedule) =>
      '${formatRecurrenceDate(schedule.startsAt)}:${schedule.title}';

  test('多段重复日程再次编辑早段时保留系列结束日期与后续实例', () async {
    final series = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 12, 19, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
        endDate: '2026-12-31',
      ),
      timeZoneId: 'Etc/UTC',
    );

    await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-12-25')
          .id,
      draft: timedDraft(title: '后段', startsAt: DateTime.utc(2026, 12, 25, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    final result = await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-12-20')
          .id,
      draft: timedDraft(title: '改后', startsAt: DateTime.utc(2026, 12, 20, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    expect(result.rule.endDate, '2026-12-31');
    final rules = await repository.getRecurrenceRules();
    expect(rules, hasLength(2));
    expect(
      rules
          .map((rule) => rule.endDate)
          .reduce((left, right) => left!.compareTo(right!) >= 0 ? left : right),
      '2026-12-31',
    );

    final rows = await window(
      DateTime.utc(2026, 12, 18),
      DateTime.utc(2027, 1, 2),
    );
    expect(rows.map(label), [
      '2026-12-19:原始',
      for (var day = 20; day <= 31; day++) '2026-12-$day:改后',
    ]);
    expect(
      rows.map((schedule) => schedule.recurrenceDate).toSet(),
      hasLength(rows.length),
    );
  });

  test('改期早段且不传 repeat 时保留后段系列结束日期', () async {
    final series = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 12, 19, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
        endDate: '2026-12-31',
      ),
      timeZoneId: 'Etc/UTC',
    );
    await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-12-25')
          .id,
      draft: timedDraft(title: '后段', startsAt: DateTime.utc(2026, 12, 25, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    final result = await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-12-20')
          .id,
      draft: timedDraft(title: '改后', startsAt: DateTime.utc(2026, 12, 20, 2)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    expect(result.rule.endDate, '2026-12-31');
    final rows = await window(
      DateTime.utc(2026, 12, 18),
      DateTime.utc(2027, 1, 2),
    );
    expect(rows.map(label), [
      '2026-12-19:原始',
      for (var day = 20; day <= 31; day++) '2026-12-$day:改后',
    ]);
    expect(rows[1].startsAt, DateTime.utc(2026, 12, 20, 2));
  });

  test('本次及以后改到更早日期跨分段不产生同日重影', () async {
    final series = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 11, 13, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
      ),
      timeZoneId: 'Etc/UTC',
    );
    await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-27')
          .id,
      draft: timedDraft(title: '后移', startsAt: DateTime.utc(2026, 11, 30, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    final result = await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-26')
          .id,
      draft: timedDraft(title: '提前', startsAt: DateTime.utc(2026, 11, 25, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );
    expect(result.rule.firstDate, '2026-11-25');
    expect(result.rule.endDate, isNull);

    final rows = await window(
      DateTime.utc(2026, 11, 12),
      DateTime.utc(2026, 12, 6),
    );
    expect(rows.map(visibleLabel), [
      for (var day = 13; day <= 24; day++) '2026-11-$day:原始',
      for (var day = 25; day <= 30; day++) '2026-11-$day:提前',
      for (var day = 1; day <= 5; day++) '2026-12-0$day:提前',
    ]);
    expect(
      rows.map((schedule) => schedule.recurrenceDate).toSet(),
      hasLength(rows.length),
    );

    final again = await window(
      DateTime.utc(2026, 11, 12),
      DateTime.utc(2026, 12, 6),
    );
    expect(again.map((schedule) => schedule.id), rows.map((row) => row.id));
  });

  test('跨分段改到更早日期时保留已开始历史且不重复生成同日实例', () async {
    var now = DateTime.utc(2026, 11, 15, 1);
    await repository.dispose();
    repository = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
    final series = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 11, 13, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
      ),
      timeZoneId: 'Etc/UTC',
    );
    await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-27')
          .id,
      draft: timedDraft(title: '后移', startsAt: DateTime.utc(2026, 11, 30, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    now = DateTime.utc(2026, 12, 5, 12);
    final result = await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-26')
          .id,
      draft: timedDraft(title: '提前', startsAt: DateTime.utc(2026, 11, 25, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    expect(result.rule.firstDate, '2026-11-25');
    final rows = await window(
      DateTime.utc(2026, 11, 12),
      DateTime.utc(2026, 12, 9),
    );
    expect(rows.map(visibleLabel), [
      for (var day = 13; day <= 24; day++) '2026-11-$day:原始',
      '2026-11-25:提前',
      for (var day = 30; day <= 30; day++) '2026-11-$day:后移',
      for (var day = 1; day <= 5; day++) '2026-12-0$day:后移',
      for (var day = 6; day <= 8; day++) '2026-12-0$day:提前',
    ]);
    expect(
      rows.map((schedule) => schedule.recurrenceDate).toSet(),
      hasLength(rows.length),
    );
    expect(
      rows.map((schedule) => formatRecurrenceDate(schedule.startsAt)).toSet(),
      hasLength(rows.length),
    );

    final rules = await repository.getRecurrenceRules();
    final rulesById = {for (final rule in rules) rule.id: rule};
    for (final row in rows) {
      final owner = rulesById[row.recurrenceId];
      expect(owner, isNotNull, reason: '实例必须引用现存规则');
      final slot = shiftRecurrenceDate(row.recurrenceDate!, owner!.shiftDays);
      expect(
        slot.compareTo(owner.firstDate) >= 0 &&
            (owner.endDate == null || slot.compareTo(owner.endDate!) <= 0),
        isTrue,
        reason: '归属规则必须覆盖实例日期：$row',
      );
      expect(
        slot,
        formatRecurrenceDate(row.startsAt),
        reason: '非例外实例的规则可见槽位必须与实际日期一致：$row',
      );
    }
    final sorted = [...rules]
      ..sort((left, right) => left.firstDate.compareTo(right.firstDate));
    for (var index = 1; index < sorted.length; index++) {
      expect(
        sorted[index - 1].endDate == null ||
            sorted[index].firstDate.compareTo(sorted[index - 1].endDate!) > 0,
        isTrue,
        reason: '同一系列规则可见范围不得重叠',
      );
    }
    final summary = await repository.getSeriesRepeatRule(result.updated.id);
    expect(summary!.endDate, isNull);
  });

  test('系列级重复摘要返回当前分段规则与整个系列的结束日期', () async {
    final finite = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 12, 19, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
        endDate: '2026-12-31',
      ),
      timeZoneId: 'Etc/UTC',
    );
    await repository.editRecurringSchedule(
      finite.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-12-25')
          .id,
      draft: timedDraft(title: '后段', startsAt: DateTime.utc(2026, 12, 25, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    final earlyRow = (await window(
      DateTime.utc(2026, 12, 20),
      DateTime.utc(2026, 12, 21),
    )).single;
    final earlySummary = await repository.getSeriesRepeatRule(earlyRow.id);
    expect(earlySummary, isNotNull);
    expect(earlySummary!.frequency, ScheduleRepeatFrequency.daily);
    expect(earlySummary.endDate, '2026-12-31');

    final laterRow = (await window(
      DateTime.utc(2026, 12, 26),
      DateTime.utc(2026, 12, 27),
    )).single;
    expect(
      (await repository.getSeriesRepeatRule(laterRow.id))!.endDate,
      '2026-12-31',
    );

    final openEnded = await repository.createRecurringSchedule(
      draft: timedDraft(title: '开放', startsAt: DateTime.utc(2026, 11, 16, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.weekly,
        weekdays: {DateTime.monday},
      ),
      timeZoneId: 'Etc/UTC',
    );
    await repository.editRecurringSchedule(
      openEnded.occurrences[1].id,
      draft: timedDraft(title: '开放后段', startsAt: DateTime.utc(2026, 11, 23, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );
    final openRow = (await window(
      DateTime.utc(2026, 11, 16),
      DateTime.utc(2026, 11, 17),
    )).single;
    final openSummary = await repository.getSeriesRepeatRule(openRow.id);
    expect(openSummary!.weekdays, {DateTime.monday});
    expect(openSummary.endDate, isNull);

    final plain = await repository.createSchedule(timedDraft(title: '单次'));
    expect(await repository.getSeriesRepeatRule(plain.id), isNull);
  });

  test('本次及以后改期越过有限结束日期时自动顺延系列结束日期', () async {
    final series = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 12, 19, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
        endDate: '2026-12-21',
      ),
      timeZoneId: 'Etc/UTC',
    );

    final result = await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-12-20')
          .id,
      draft: timedDraft(title: '改后', startsAt: DateTime.utc(2026, 12, 25, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    expect(result.rule.firstDate, '2026-12-25');
    expect(result.rule.endDate, '2026-12-25');
    final rows = await window(
      DateTime.utc(2026, 12, 18),
      DateTime.utc(2026, 12, 27),
    );
    expect(rows.map(visibleLabel), ['2026-12-19:原始', '2026-12-25:改后']);
    expect(
      (await repository.getSeriesRepeatRule(result.updated.id))!.endDate,
      '2026-12-25',
    );
  });

  test('本次及以后保留已开始历史内容并保持归属规则覆盖其日期', () async {
    await repository.dispose();
    repository = LocalScheduleRepository(
      database: database,
      userId: 'user-a',
      now: () => DateTime.utc(2026, 11, 20, 12),
    );
    final series = await repository.createRecurringSchedule(
      draft: timedDraft(title: '原始', startsAt: DateTime.utc(2026, 11, 10, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
        endDate: '2026-11-30',
      ),
      timeZoneId: 'Etc/UTC',
    );
    await repository.deleteSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-14')
          .id,
    );
    await repository.setScheduleCompletion(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-12')
          .id,
      isCompleted: true,
    );

    await repository.editRecurringSchedule(
      series.occurrences
          .firstWhere((schedule) => schedule.recurrenceDate == '2026-11-12')
          .id,
      draft: timedDraft(title: '改后', startsAt: DateTime.utc(2026, 11, 12, 1)),
      scope: ScheduleRepeatScope.thisAndFuture,
    );

    final rows = await window(
      DateTime.utc(2026, 11, 9),
      DateTime.utc(2026, 12, 1),
    );
    expect(rows.map(label), [
      '2026-11-10:原始',
      '2026-11-11:原始',
      '2026-11-12:改后',
      for (var day = 13; day <= 20; day++)
        if (day != 14) '2026-11-$day:原始',
      for (var day = 21; day <= 30; day++) '2026-11-$day:改后',
    ]);
    expect(
      rows.firstWhere((row) => row.recurrenceDate == '2026-11-12').isCompleted,
      isTrue,
    );
    expect(
      rows.map((schedule) => schedule.recurrenceDate),
      isNot(contains('2026-11-14')),
    );

    final rules = await repository.getRecurrenceRules();
    final rulesById = {for (final rule in rules) rule.id: rule};
    for (final row in rows) {
      final rule = rulesById[row.recurrenceId];
      expect(rule, isNotNull, reason: '实例必须引用现存规则');
      final slot = shiftRecurrenceDate(row.recurrenceDate!, rule!.shiftDays);
      expect(
        slot.compareTo(rule.firstDate) >= 0 &&
            (rule.endDate == null || slot.compareTo(rule.endDate!) <= 0),
        isTrue,
        reason: '归属规则必须覆盖实例日期：$row',
      );
    }
    final sorted = [...rules]
      ..sort((left, right) => left.firstDate.compareTo(right.firstDate));
    for (var index = 1; index < sorted.length; index++) {
      expect(
        sorted[index - 1].endDate == null ||
            sorted[index].firstDate.compareTo(sorted[index - 1].endDate!) > 0,
        isTrue,
        reason: '同一系列规则可见范围不得重叠',
      );
    }
    expect(
      await repository.expandRecurrences(
        from: DateTime.utc(2026, 11, 9),
        to: DateTime.utc(2026, 12, 1),
      ),
      0,
    );
  });

  test('随机多段编辑保持规则不重叠、归属覆盖与无同日重复', () async {
    final random = Random(23);
    await repository.createRecurringSchedule(
      draft: timedDraft(title: '起点', startsAt: DateTime.utc(2026, 11, 16, 1)),
      repeat: const ScheduleRepeatSpec(
        frequency: ScheduleRepeatFrequency.daily,
      ),
      timeZoneId: 'Etc/UTC',
    );

    for (var step = 0; step < 60; step++) {
      final rows = await window(
        DateTime.utc(2026, 11, 15),
        DateTime.utc(2027, 1, 15),
      );
      expect(rows, isNotEmpty);
      final target = rows[random.nextInt(rows.length)];
      final action = random.nextInt(10);
      if (action == 0) {
        await repository.deleteSchedule(target.id);
        continue;
      }
      if (action == 1) {
        await repository.setScheduleCompletion(
          target.id,
          isCompleted: !target.isCompleted,
        );
        continue;
      }
      final shift = random.nextInt(9) - 3;
      final targetDate = parseRecurrenceDate(target.recurrenceDate!, '目标');
      final visible = DateTime.utc(
        targetDate.year,
        targetDate.month,
        targetDate.day + shift,
        1,
      );
      final draft = timedDraft(
        title: '步骤$step',
        startsAt: visible,
        minutes: 30 + random.nextInt(3) * 15,
      );
      if (action == 2) {
        await repository.editRecurringSchedule(
          target.id,
          draft: draft,
          scope: ScheduleRepeatScope.onlyThis,
        );
      } else {
        await repository.editRecurringSchedule(
          target.id,
          draft: draft,
          scope: ScheduleRepeatScope.thisAndFuture,
        );
      }
    }

    final rules = await repository.getRecurrenceRules();
    final rulesById = {for (final rule in rules) rule.id: rule};
    final rows = await window(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2027, 3, 1),
    );
    expect(rows, isNotEmpty);
    final referencedRuleIds = <String>{};
    final identities = <String>{};
    final actualDates = <String>{};
    for (final row in rows) {
      final rule = rulesById[row.recurrenceId];
      expect(rule, isNotNull, reason: '实例必须引用现存规则');
      referencedRuleIds.add(rule!.id);
      final slot = shiftRecurrenceDate(row.recurrenceDate!, rule.shiftDays);
      expect(
        slot.compareTo(rule.firstDate) >= 0 &&
            (rule.endDate == null || slot.compareTo(rule.endDate!) <= 0),
        isTrue,
        reason: '归属规则必须覆盖实例日期：${row.recurrenceDate} / $rule',
      );
      expect(
        identities.add(row.recurrenceDate!),
        isTrue,
        reason: '同一期不能出现重复身份：${row.recurrenceDate}',
      );
      if (!row.isRecurrenceException) {
        final date = formatRecurrenceDate(row.startsAt);
        expect(
          actualDates.add(date),
          isTrue,
          reason: '同一系列同一可见日期只能有一个非例外实例：$date',
        );
      }
    }
    for (final rule in rules) {
      expect(
        rule.endDate == null || rule.endDate!.compareTo(rule.firstDate) >= 0,
        isTrue,
      );
      expect(
        referencedRuleIds.contains(rule.id),
        isTrue,
        reason: '不得留下没有任何行引用的孤儿规则：$rule',
      );
    }
    final sorted = [...rulesById.values]
      ..sort((left, right) => left.firstDate.compareTo(right.firstDate));
    for (var index = 1; index < sorted.length; index++) {
      expect(
        sorted[index - 1].endDate == null ||
            sorted[index].firstDate.compareTo(sorted[index - 1].endDate!) > 0,
        isTrue,
        reason: '同一系列规则可见范围不得重叠：${sorted[index - 1]} / ${sorted[index]}',
      );
    }
    expect(referencedRuleIds, isNotEmpty);

    final again = await window(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2027, 3, 1),
    );
    expect(again.map((schedule) => schedule.id), rows.map((row) => row.id));
  });
}
