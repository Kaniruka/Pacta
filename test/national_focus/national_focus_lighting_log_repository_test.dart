import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

import '../support/test_database.dart';

/// R7 点亮日志仓储：只在手动点亮时追加，日期按账号显示时区公民日冻结。
void main() {
  test('append 按账号显示时区记下公民日，区间读取与 watch 同口径', () async {
    final database = openTestDatabase();
    addTearDown(database.close);
    const userId = 'lighting-log-user';
    final focus = LocalNationalFocusRepository(
      database: database,
      userId: userId,
    );
    final logs = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: userId,
    );
    try {
      await database
          .into(database.localProfileAccounts)
          .insert(
            LocalProfileAccountsCompanion.insert(
              userId: userId,
              timeZoneId: const Value('Asia/Tokyo'),
              updatedAt: DateTime.utc(2026, 11, 1),
            ),
          );
      final card = await focus.createCard(
        const NationalFocusCardDraft(name: '早睡', action: '十一点关灯'),
      );

      // 16:30Z 在东京已是 11 月 13 日 01:30：日期键必须跟随账号时区。
      final lateNight = await logs.append(
        cardId: card.id,
        litAt: DateTime.utc(2026, 11, 12, 16, 30),
      );
      expect(lateNight.dateKey, '2026-11-13');
      expect(
        lateNight.litAt.isAtSameMomentAs(DateTime.utc(2026, 11, 12, 16, 30)),
        isTrue,
      );

      final evening = await logs.append(
        cardId: card.id,
        litAt: DateTime.utc(2026, 11, 12, 10),
      );
      expect(evening.dateKey, '2026-11-12');

      final day13 = await logs.listByDateRange(
        fromDateKey: '2026-11-13',
        toDateKey: '2026-11-13',
      );
      expect(day13.map((log) => log.id), [lateNight.id]);
      final bothDays = await logs.listByDateRange(
        fromDateKey: '2026-11-12',
        toDateKey: '2026-11-13',
      );
      expect(bothDays.map((log) => log.id), [evening.id, lateNight.id]);

      final watched = await logs
          .watchByDateRange(fromDateKey: '2026-11-12', toDateKey: '2026-11-13')
          .first;
      expect(watched.map((log) => log.id), [evening.id, lateNight.id]);
    } finally {
      await focus.dispose();
    }
  });

  test('其他账号不可见，也不能给不属于自己的卡片追加日志', () async {
    final database = openTestDatabase();
    addTearDown(database.close);
    final focusA = LocalNationalFocusRepository(
      database: database,
      userId: 'owner-a',
    );
    final focusB = LocalNationalFocusRepository(
      database: database,
      userId: 'owner-b',
    );
    final logsA = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: 'owner-a',
    );
    final logsB = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: 'owner-b',
    );
    try {
      final cardA = await focusA.createCard(
        const NationalFocusCardDraft(name: 'A 的卡', action: '做 A'),
      );
      await logsA.append(
        cardId: cardA.id,
        litAt: DateTime.utc(2026, 11, 12, 9),
      );

      expect(
        await logsB.listByDateRange(
          fromDateKey: '2026-11-01',
          toDateKey: '2026-11-30',
        ),
        isEmpty,
        reason: '点亮日志按账号隔离',
      );
      await expectLater(
        logsB.append(cardId: cardA.id, litAt: DateTime.utc(2026, 11, 12, 9)),
        throwsStateError,
        reason: '其他账号不能给不属于自己的卡片写日志',
      );
    } finally {
      await focusA.dispose();
      await focusB.dispose();
    }
  });
}
