import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// T03：计划页目标卡/任务行保持零分类徽章、零锁图标，任务行保留独立 ▶；
/// 任务编辑时分类只读，目标的新任务默认分类仍可编辑。
const _user = 'plan-clean-rows';

class _Harness {
  _Harness(this.database, this.tasks, this.focus, this.nationalFocus);

  final PactaDatabase database;
  final LocalTaskRepository tasks;
  final LocalFocusRepository focus;
  final LocalNationalFocusRepository nationalFocus;

  static Future<_Harness> create() async {
    final database = openTestDatabase();
    final now = DateTime(2026, 12, 13, 10);
    return _Harness(
      database,
      LocalTaskRepository(database: database, userId: _user, now: () => now),
      LocalFocusRepository(database: database, userId: _user, now: () => now),
      LocalNationalFocusRepository(
        database: database,
        userId: _user,
        now: () => now,
      ),
    );
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await focus.dispose();
    await nationalFocus.dispose();
    await tasks.dispose();
    await database.close();
  }
}

Future<void> _pumpApp(
  WidgetTester tester,
  _Harness harness, {
  Size size = const Size(1000, 1200),
  Brightness brightness = Brightness.light,
}) async {
  useTestView(tester, size);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(
    PactaApp(
      authRepository: FakeAuthRepository()..signedInUser = _user,
      taskRepositoryFactory: (_) => harness.tasks,
      focusRepositoryFactory: (_) => harness.focus,
      nationalFocusRepositoryFactory: (_) => harness.nationalFocus,
    ),
  );
  await tester.pumpAndSettle();
  await openPlan(tester);
}

Finder _goalCard(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Card));

Finder _taskTile(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ListTile));

void main() {
  testWidgets('目标卡与任务行零分类徽章、零锁图标，任务行保留独立 ▶', (tester) async {
    final harness = await _Harness.create();
    try {
      final eliteGoal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '季度复盘',
          classification: TaskClassification.elite,
        ),
      );
      await harness.tasks.createTask(
        eliteGoal.id,
        const TaskDraft(
          title: '整理数据与结论',
          classification: TaskClassification.elite,
        ),
      );
      final regularGoal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '日常整理',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        regularGoal.id,
        const TaskDraft(
          title: '清空收件箱',
          classification: TaskClassification.regular,
        ),
      );
      await _pumpApp(tester, harness);

      for (final title in ['季度复盘', '日常整理']) {
        final card = _goalCard(title);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        for (final noisy in ['默认精锐', '默认普通', '精锐', '普通', '🔒']) {
          expect(
            find.descendant(of: card, matching: find.text(noisy)),
            findsNothing,
            reason: '$title 卡片不应出现「$noisy」',
          );
        }
        expect(
          find.descendant(of: card, matching: find.byIcon(Icons.lock)),
          findsNothing,
          reason: '$title 卡片不应出现锁图标',
        );
        expect(
          find.descendant(of: card, matching: find.byIcon(Icons.lock_outline)),
          findsNothing,
          reason: '$title 卡片不应出现锁图标',
        );
      }

      for (final title in ['整理数据与结论', '清空收件箱']) {
        final tile = _taskTile(title);
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: tile,
            matching: find.byIcon(Icons.play_arrow_rounded),
          ),
          findsOneWidget,
          reason: '$title 行尾保留独立 ▶',
        );
        expect(
          find.descendant(of: tile, matching: find.text('专注')),
          findsNothing,
          reason: '$title 行不再出现「专注」文字胶囊',
        );
        expect(
          find.descendant(of: tile, matching: find.text('精锐')),
          findsNothing,
          reason: '$title 行不显示分类标签',
        );
        expect(
          find.descendant(of: tile, matching: find.text('普通')),
          findsNothing,
          reason: '$title 行不显示分类标签',
        );
        expect(
          find.descendant(of: tile, matching: find.byIcon(Icons.lock)),
          findsNothing,
          reason: '$title 行不显示锁图标',
        );
      }
      expect(tester.takeException(), isNull);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('360dp 暗色下同样零徽章且 ▶ 单行可达', (tester) async {
    final harness = await _Harness.create();
    try {
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '窄屏目标',
          classification: TaskClassification.elite,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '窄屏任务',
          classification: TaskClassification.elite,
        ),
      );
      await _pumpApp(
        tester,
        harness,
        size: const Size(360, 800),
        brightness: Brightness.dark,
      );
      final card = _goalCard('窄屏目标');
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      for (final noisy in ['默认精锐', '默认普通', '精锐', '普通', '🔒']) {
        expect(
          find.descendant(of: card, matching: find.text(noisy)),
          findsNothing,
        );
      }
      final tile = _taskTile('窄屏任务');
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: tile,
          matching: find.byIcon(Icons.play_arrow_rounded),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('任务编辑分类只读，目标默认分类仍可改并作用于新任务', (tester) async {
    final harness = await _Harness.create();
    try {
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '默认分类验收',
          classification: TaskClassification.regular,
        ),
      );
      final task = await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '既有任务',
          classification: TaskClassification.elite,
        ),
      );
      await _pumpApp(tester, harness, size: const Size(1000, 1400));

      // 编辑既有任务：分类只读，分类下拉不提供 onChanged。
      await tester.ensureVisible(find.text('既有任务'));
      await tester.tap(find.text('既有任务'));
      await tester.pumpAndSettle();
      expect(find.text('编辑任务'), findsOneWidget);
      final readOnly = tester
          .widget<DropdownButtonFormField<TaskClassification>>(
            find.byType(DropdownButtonFormField<TaskClassification>),
          );
      expect(readOnly.onChanged, isNull, reason: '创建后分类不可在弹窗中修改');
      expect(find.text('适用专注链'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('精锐'),
        ),
        findsOneWidget,
        reason: '只读展示当前分类',
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // 编辑目标：默认分类仍可编辑。
      await tester.ensureVisible(find.text('默认分类验收'));
      await tester.longPress(find.text('默认分类验收'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑目标'));
      await tester.pumpAndSettle();
      final editable = tester
          .widget<DropdownButtonFormField<TaskClassification>>(
            find.byType(DropdownButtonFormField<TaskClassification>),
          );
      expect(editable.onChanged, isNotNull, reason: '目标默认分类保持可编辑');

      await tester.tap(find.text('普通'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('精锐').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      final goals = await harness.tasks.getGoals();
      final updatedGoal = goals.firstWhere((entry) => entry.id == goal.id);
      expect(updatedGoal.classification, TaskClassification.elite);
      final created = await harness.tasks.createTask(
        goal.id,
        const TaskDraft(title: '新建任务', classification: null),
      );
      expect(created.classification, TaskClassification.elite);
      expect(
        (await harness.tasks.getGoals())
            .firstWhere((entry) => entry.id == goal.id)
            .tasks
            .firstWhere((entry) => entry.id == task.id)
            .classification,
        TaskClassification.elite,
        reason: '既有任务分类不受目标默认值影响',
      );
      expect(tester.takeException(), isNull);
    } finally {
      await harness.dispose(tester);
    }
  });
}
