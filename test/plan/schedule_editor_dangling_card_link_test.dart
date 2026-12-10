import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/plan/schedule_editor_dialogs.dart';
import 'package:pacta/src/schedules/schedule_models.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

/// 旧数据里的悬空国策卡关联：编辑器必须能打开并把链接规范化掉，
/// 同时软删除的卡仍以只读的「已删除」项保留原链接。
const _userId = 'dangling-card-link-user';
final _now = DateTime.utc(2026, 3, 1, 12);

void main() {
  late PactaDatabase database;
  late LocalScheduleRepository repository;

  setUp(() {
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalScheduleRepository(
      database: database,
      userId: _userId,
      now: () => _now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  testWidgets('悬空卡链接按独立事项打开，保存时清空关联', (tester) async {
    // 直接写入一行「旧数据」：national_focus_card_id 在任何卡片表里都不存在。
    await database
        .into(database.localSchedules)
        .insert(
          LocalSchedulesCompanion.insert(
            userId: _userId,
            id: 'legacy-schedule',
            title: '旧日程',
            startsAt: DateTime.utc(2026, 3, 14, 9),
            endsAt: DateTime.utc(2026, 3, 14, 10),
            nationalFocusCardId: const Value('ghost-card'),
            createdAt: _now,
            updatedAt: _now,
          ),
        );
    final schedule = (await repository.getSchedules()).single;
    expect(schedule.nationalFocusCardId, 'ghost-card');

    ScheduleEditorResult? saved;
    await _pumpHost(
      tester,
      schedule: schedule,
      cards: const [],
      onResult: (result) => saved = result,
    );

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('schedule-editor-link-mode')),
      findsOneWidget,
    );
    expect(
      find.text('关联国策卡'),
      findsNothing,
      reason: '没有可关联的卡时不出现国策卡档，更不能用悬空 id 作下拉初值',
    );
    expect(
      find.byKey(const ValueKey('schedule-editor-card-link')),
      findsNothing,
    );
    expect(tester.takeException(), isNull, reason: '打开编辑器不能因悬空 id 断言');

    await tester.tap(find.byKey(const ValueKey('schedule-editor-save')));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.draft.nationalFocusCardId, isNull);

    final updated = await repository.updateSchedule(schedule.id, saved!.draft);
    expect(updated.nationalFocusCardId, isNull);
    final row = await (database.select(
      database.localSchedules,
    )..where((candidate) => candidate.id.equals(schedule.id))).getSingle();
    expect(row.nationalFocusCardId, isNull, reason: '保存一次即规范化为独立事项');
    expect(row.title, '旧日程', reason: '只清关联，其他字段保持原样');
  });

  testWidgets('软删除的卡仍以只读项保留，保存不丢失原关联', (tester) async {
    final schedule = Schedule(
      id: 'soft-schedule',
      title: '晨间阅读',
      startsAt: DateTime.utc(2026, 3, 14, 9),
      endsAt: DateTime.utc(2026, 3, 14, 10),
      nationalFocusCardId: 'soft-card',
      createdAt: _now,
      updatedAt: _now,
    );
    final deletedCard = NationalFocusCard(
      id: 'soft-card',
      name: '晨间阅读',
      triggerCondition: '早八后',
      action: '读十页',
      isInTree: false,
      state: NationalFocusCardState.extinguished,
      createdAt: _now,
      updatedAt: _now,
      deletedAt: _now,
    );

    ScheduleEditorResult? saved;
    await _pumpHost(
      tester,
      schedule: schedule,
      cards: [deletedCard],
      onResult: (result) => saved = result,
    );

    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    expect(find.text('关联国策卡'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('schedule-editor-card-link')),
      findsOneWidget,
    );
    expect(find.text('已删除的国策卡：晨间阅读'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('schedule-editor-save')));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(
      saved!.draft.nationalFocusCardId,
      'soft-card',
      reason: '软删除的卡行仍在，原链接保持',
    );
  });
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required Schedule schedule,
  required List<NationalFocusCard> cards,
  required void Function(ScheduleEditorResult result) onResult,
}) async {
  tester.view.physicalSize = const Size(411, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: pactaTheme(Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                final result = await showScheduleEditor(
                  context,
                  goals: const [],
                  displayTimeZoneId: 'Etc/UTC',
                  initialDay: DateTime(2026, 3, 14),
                  initial: schedule,
                  now: () => _now,
                  nationalFocusCards: cards,
                );
                if (result != null) onResult(result);
              },
              child: const Text('打开编辑器'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
