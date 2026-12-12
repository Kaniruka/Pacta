import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

import '../support/test_database.dart';

/// R2 随手记仓储：一句短句、可选单枚标签、账号时区公民日键与独立清理。
void main() {
  test('create 修剪文本，按公民日与创建时间排序，可按区间读取', () async {
    final database = openTestDatabase();
    addTearDown(database.close);
    var now = DateTime.utc(2026, 11, 12, 9);
    final repository = LocalQuickNoteRepository(
      database: database,
      userId: 'quick-note-user',
      now: () => now,
    );

    final tomorrow = await repository.create(
      dateKey: '2026-11-13',
      text: '  明天的事  ',
      tag: QuickNoteTag.event,
    );
    now = now.add(const Duration(minutes: 1));
    final todayMorning = await repository.create(
      dateKey: '2026-11-12',
      text: '今天上午',
    );
    now = now.add(const Duration(minutes: 1));
    final todayAfternoon = await repository.create(
      dateKey: '2026-11-12',
      text: '今天下午',
      tag: QuickNoteTag.mood,
    );

    expect(tomorrow.text, '明天的事');
    expect(tomorrow.tag, QuickNoteTag.event);

    final month = await repository.listByDateRange(
      fromDateKey: '2026-11-01',
      toDateKey: '2026-11-30',
    );
    expect(month.map((note) => note.id), [
      todayMorning.id,
      todayAfternoon.id,
      tomorrow.id,
    ], reason: '早的日期在前，同日按创建时间');

    final oneDay = await repository.listByDateRange(
      fromDateKey: '2026-11-12',
      toDateKey: '2026-11-12',
    );
    expect(oneDay.map((note) => note.text), ['今天上午', '今天下午']);
    expect(oneDay.last.tag, QuickNoteTag.mood);

    final empty = await repository.listByDateRange(
      fromDateKey: '2026-11-14',
      toDateKey: '2026-11-20',
    );
    expect(empty, isEmpty);
  });

  test('update 修改文本与标签并可清空标签；delete 只作用于当前账号', () async {
    final database = openTestDatabase();
    addTearDown(database.close);
    var now = DateTime.utc(2026, 11, 12, 9);
    final repository = LocalQuickNoteRepository(
      database: database,
      userId: 'owner',
      now: () => now,
    );
    final other = LocalQuickNoteRepository(
      database: database,
      userId: 'other',
      now: () => now,
    );

    final note = await repository.create(
      dateKey: '2026-11-12',
      text: '第一版',
      tag: QuickNoteTag.mood,
    );
    now = now.add(const Duration(minutes: 1));
    final updated = await repository.update(note.id, text: '第二版', tag: null);
    expect(updated.text, '第二版');
    expect(updated.tag, isNull, reason: 'tag: null 明确清空标签');
    expect(updated.createdAt.isAtSameMomentAs(note.createdAt), isTrue);

    now = now.add(const Duration(minutes: 1));
    final textOnly = await repository.update(note.id, text: '第三版');
    expect(textOnly.text, '第三版');
    expect(textOnly.tag, isNull);

    await expectLater(other.update(note.id, text: '越权修改'), throwsStateError);
    await other.delete(note.id);
    expect(
      (await repository.listByDateRange(
        fromDateKey: '2026-11-12',
        toDateKey: '2026-11-12',
      )).single.text,
      '第三版',
      reason: '其他账号不能删除我的随手记',
    );

    await repository.delete(note.id);
    expect(
      await repository.listByDateRange(
        fromDateKey: '2026-11-12',
        toDateKey: '2026-11-12',
      ),
      isEmpty,
    );
  });

  test('空白与超长文本被拒绝，跨账号读取互不可见', () async {
    final database = openTestDatabase();
    addTearDown(database.close);
    final repository = LocalQuickNoteRepository(
      database: database,
      userId: 'owner',
    );
    final other = LocalQuickNoteRepository(database: database, userId: 'other');

    await expectLater(
      repository.create(dateKey: '2026-11-12', text: '   '),
      throwsArgumentError,
    );
    await expectLater(
      repository.create(
        dateKey: '2026-11-12',
        text: 'x' * (LocalQuickNoteRepository.textMaxGraphemes + 1),
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.listByDateRange(
        fromDateKey: '2026-11-13',
        toDateKey: '2026-11-12',
      ),
      throwsArgumentError,
    );

    await repository.create(dateKey: '2026-11-12', text: '只有我能看到');
    expect(
      await other.listByDateRange(
        fromDateKey: '2026-11-01',
        toDateKey: '2026-11-30',
      ),
      isEmpty,
    );
  });

  test('重置清理删除该账号的随手记与点亮记录，不触碰其他账号', () async {
    final database = openTestDatabase();
    addTearDown(database.close);
    final notesA = LocalQuickNoteRepository(database: database, userId: 'a');
    final notesB = LocalQuickNoteRepository(database: database, userId: 'b');
    final focusA = LocalNationalFocusRepository(
      database: database,
      userId: 'a',
    );
    final focusB = LocalNationalFocusRepository(
      database: database,
      userId: 'b',
    );
    final logsA = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: 'a',
    );
    final logsB = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: 'b',
    );
    try {
      await notesA.create(dateKey: '2026-11-12', text: '账号 A 的随手记');
      await notesB.create(dateKey: '2026-11-12', text: '账号 B 的随手记');
      final cardA = await focusA.createCard(
        const NationalFocusCardDraft(name: 'A 的国策', action: '做 A'),
      );
      final cardB = await focusB.createCard(
        const NationalFocusCardDraft(name: 'B 的国策', action: '做 B'),
      );
      await logsA.append(
        cardId: cardA.id,
        litAt: DateTime.utc(2026, 11, 12, 9),
      );
      await logsB.append(
        cardId: cardB.id,
        litAt: DateTime.utc(2026, 11, 12, 9),
      );

      await database.transaction(() => deleteV7UserRows(database, 'a'));

      expect(
        await notesA.listByDateRange(
          fromDateKey: '2026-11-01',
          toDateKey: '2026-11-30',
        ),
        isEmpty,
        reason: '重置所有记录会清空随手记',
      );
      expect(
        await logsA.listByDateRange(
          fromDateKey: '2026-11-01',
          toDateKey: '2026-11-30',
        ),
        isEmpty,
        reason: '重置所有记录会清空点亮日志',
      );
      expect(
        (await notesB.listByDateRange(
          fromDateKey: '2026-11-01',
          toDateKey: '2026-11-30',
        )).single.text,
        '账号 B 的随手记',
      );
      expect(
        await logsB.listByDateRange(
          fromDateKey: '2026-11-01',
          toDateKey: '2026-11-30',
        ),
        hasLength(1),
      );
    } finally {
      await focusA.dispose();
      await focusB.dispose();
    }
  });
}
