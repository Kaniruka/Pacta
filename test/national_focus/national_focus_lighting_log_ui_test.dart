import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';

import '../support/test_database.dart';

/// R7：手动点亮与复亮各写一条日志；每日确认不写。
const _user = 'lighting-log-ui';

void main() {
  testWidgets('手动点亮与复亮各写一条日志，每日确认不写', (tester) async {
    final database = openTestDatabase();
    // 12:00Z = 东京 9 月 25 日 21:00；20:00Z 已跨到 9 月 26 日 05:00。
    var now = DateTime.utc(2026, 9, 25, 12);
    final focus = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final logs = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: _user,
      now: () => now,
    );

    Future<List<NationalFocusLightingLog>> allLogs() => logs.listByDateRange(
      fromDateKey: '2026-09-01',
      toDateKey: '2026-09-30',
    );

    Future<void> settleUi() async {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }

    try {
      await database
          .into(database.localProfileAccounts)
          .insert(
            LocalProfileAccountsCompanion.insert(
              userId: _user,
              timeZoneId: const Value('Asia/Tokyo'),
              updatedAt: now,
            ),
          );
      final card = await focus.createCard(
        const NationalFocusCardDraft(name: '阅读十分钟', action: '翻开书'),
      );
      await focus.placeCard(cardId: card.id, parentId: null);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NationalFocusTreePage(
              repository: focus,
              now: () => now,
              lightingLogRepository: logs,
            ),
          ),
        ),
      );
      await settleUi();

      // 新卡在树中是熄灭态；手动点亮本身就是 R7 要记录的新点亮。
      await tester.tap(find.byKey(ValueKey('national-focus-node-${card.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('点亮'));
      await settleUi();
      expect((await focus.getCard(card.id)).state, NationalFocusCardState.lit);
      var written = await allLogs();
      expect(written, hasLength(1));
      expect(written.single.cardId, card.id);
      expect(written.single.dateKey, '2026-09-25', reason: '按写入时的账号时区公民日');

      // 手动熄灭后再点亮：复亮同样记一条。
      await tester.tap(find.byKey(ValueKey('national-focus-node-${card.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('熄灭'));
      await settleUi();
      await tester.tap(find.text('暂不填写'));
      await settleUi();
      expect(
        (await focus.getCard(card.id)).state,
        NationalFocusCardState.extinguished,
      );

      await tester.tap(find.byKey(ValueKey('national-focus-node-${card.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('点亮'));
      await settleUi();
      written = await allLogs();
      expect(written, hasLength(2));
      expect(written.last.dateKey, '2026-09-25');

      // 跨过 04:00 检查点后的每日确认：只续期，不写日志。
      now = DateTime.utc(2026, 9, 25, 20);
      await focus.settleDueCheckpoints();
      await settleUi();
      expect(
        (await focus.getCard(card.id)).state,
        NationalFocusCardState.pendingTodayConfirmation,
      );
      await tester.tap(find.byKey(ValueKey('national-focus-node-${card.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await settleUi();
      expect((await focus.getCard(card.id)).state, NationalFocusCardState.lit);
      expect(await allLogs(), hasLength(2), reason: '每日确认不写点亮日志');

      // 再次手动复亮：第二条日志落在新一天的账号时区公民日。
      await tester.tap(find.byKey(ValueKey('national-focus-node-${card.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('熄灭'));
      await settleUi();
      await tester.tap(find.text('暂不填写'));
      await settleUi();
      await tester.tap(find.byKey(ValueKey('national-focus-node-${card.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('点亮'));
      await settleUi();
      written = await allLogs();
      expect(written, hasLength(3));
      expect(written.last.dateKey, '2026-09-26');

      // 建组/加成员立即点亮时同样写入点亮日志；confirmToday 不写。
      final c1 = await focus.createCard(
        const NationalFocusCardDraft(name: '组卡一', action: '做一'),
      );
      final c2 = await focus.createCard(
        const NationalFocusCardDraft(name: '组卡二', action: '做二'),
      );
      now = now.add(const Duration(seconds: 1));
      final group = await focus.createGroup(
        draft: NationalFocusGroupDraft(name: '测试组', allowedFailures: 0),
        memberCardIds: [c1.id],
        lightUnlitMembers: true,
      );
      now = now.add(const Duration(seconds: 1));
      await focus.addCardToGroup(
        cardId: c2.id,
        groupId: group.id,
        lightImmediately: true,
      );
      written = await allLogs();
      expect(written, hasLength(5));
      expect(written.skip(3).map((e) => e.cardId), [c1.id, c2.id]);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await focus.dispose();
      await database.close();
    }
  });
}
