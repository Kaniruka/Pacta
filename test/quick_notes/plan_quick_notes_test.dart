import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/plan/plan_calendar_view.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

import '../support/test_database.dart';

/// R2 计划日历随手记：收起胶囊、原地展开、标签、编辑删除与换日草稿丢弃。
const _user = 'plan-quick-note-ui';

/// 2026-11-12T16:30Z 在东京已是 11 月 13 日 01:30。
final _now = DateTime.utc(2026, 11, 12, 16, 30);

class _Host {
  _Host(this.database, this.schedules, this.notes);

  final PactaDatabase database;
  final LocalScheduleRepository schedules;
  final LocalQuickNoteRepository notes;

  static _Host create() {
    final database = openTestDatabase();
    return _Host(
      database,
      LocalScheduleRepository(
        database: database,
        userId: _user,
        now: () => _now,
      ),
      LocalQuickNoteRepository(
        database: database,
        userId: _user,
        now: () => _now,
      ),
    );
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlanCalendarView(
              repository: schedules,
              goals: const [],
              displayTimeZoneId: 'Asia/Tokyo',
              quickNoteRepository: notes,
              now: () => _now,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 挂载中的 Stream 会让 Drift 的 close 一直等待：先卸载再关闭，并设上限。
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    const limit = Duration(seconds: 10);
    await schedules.dispose().timeout(limit, onTimeout: () {});
    await database.close().timeout(limit, onTimeout: () {});
  }
}

void main() {
  testWidgets('收起胶囊展开后可写一句与标签，日期键跟随账号时区', (tester) async {
    final host = _Host.create();
    try {
      await host.pump(tester);

      // 账号时区的今天是 11 月 13 日，不是 UTC 的 12 日。
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('plan-day-2026-11-13')),
          matching: find.text('今天'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('记一句此刻的想法、情绪或小事…'),
        findsOneWidget,
        reason: '收起时只有一行占位胶囊',
      );

      await tester.tap(find.byKey(const ValueKey('plan-quick-note-pill')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('plan-quick-note-editor')),
        findsOneWidget,
      );
      for (final tag in QuickNoteTag.values) {
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(ValueKey('plan-quick-note-tag-${tag.storageValue}')),
              )
              .selected,
          isFalse,
          reason: '三枚轻标签默认都不选',
        );
      }
      await tester.enterText(
        find.byKey(const ValueKey('plan-quick-note-field')),
        '今天有点忙',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('plan-quick-note-tag-mood')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('plan-quick-note-save')));
      await tester.pumpAndSettle();

      expect(find.text('今天有点忙'), findsOneWidget);
      expect(find.text('情绪'), findsOneWidget);
      final saved = await host.notes.listByDateRange(
        fromDateKey: '2026-11-13',
        toDateKey: '2026-11-13',
      );
      expect(saved.single.text, '今天有点忙');
      expect(saved.single.tag, QuickNoteTag.mood);
      expect(
        await host.notes.listByDateRange(
          fromDateKey: '2026-11-12',
          toDateKey: '2026-11-12',
        ),
        isEmpty,
        reason: 'UTC 还是 12 日，但账号时区已跨到 13 日',
      );
    } finally {
      await host.dispose(tester);
    }
  });

  testWidgets('可编辑与删除已有随手记，换日后不保留半句草稿', (tester) async {
    final host = _Host.create();
    try {
      final existing = await host.notes.create(
        dateKey: '2026-11-13',
        text: '旧句子',
        tag: QuickNoteTag.event,
      );
      await host.pump(tester);
      expect(find.text('旧句子'), findsOneWidget);

      await tester.tap(
        find.byKey(ValueKey('plan-quick-note-edit-${existing.id}')),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('plan-quick-note-field'));
      expect(tester.widget<TextField>(field).controller!.text, '旧句子');
      await tester.enterText(field, '改过的句子');
      await tester.tap(find.byKey(const ValueKey('plan-quick-note-tag-idea')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('plan-quick-note-save')));
      await tester.pumpAndSettle();

      final updated = (await host.notes.listByDateRange(
        fromDateKey: '2026-11-13',
        toDateKey: '2026-11-13',
      )).single;
      expect(updated.text, '改过的句子');
      expect(updated.tag, QuickNoteTag.idea);

      await tester.tap(
        find.byKey(ValueKey('plan-quick-note-delete-${existing.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.text('改过的句子'), findsNothing);
      expect(
        await host.notes.listByDateRange(
          fromDateKey: '2026-11-13',
          toDateKey: '2026-11-13',
        ),
        isEmpty,
      );

      // 输入到一半换一天：编辑器和草稿都必须清掉，也不能偷偷保存。
      await tester.tap(find.byKey(const ValueKey('plan-quick-note-pill')));
      await tester.pumpAndSettle();
      await tester.enterText(field, '半句草稿');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('plan-day-2026-11-14')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('plan-quick-note-editor')),
        findsNothing,
        reason: '换日后收起编辑器',
      );
      expect(
        find.byKey(const ValueKey('plan-quick-note-pill')),
        findsOneWidget,
      );
      expect(
        await host.notes.listByDateRange(
          fromDateKey: '2026-11-14',
          toDateKey: '2026-11-14',
        ),
        isEmpty,
      );
    } finally {
      await host.dispose(tester);
    }
  });
}
