import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_check_circle.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// 目标卡折叠/长按编辑、任务行紧凑高度以及预计时长单位换算与窄屏校验。
const _user = 'goal-task-interaction';

class _Harness {
  _Harness(this.database, this.tasks, this.focus, this.nationalFocus);

  final PactaDatabase database;
  final LocalTaskRepository tasks;
  final LocalFocusRepository focus;
  final LocalNationalFocusRepository nationalFocus;

  static Future<_Harness> create() async {
    final database = openTestDatabase();
    final now = DateTime(2026, 11, 13, 10);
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
}) async {
  useTestView(tester, size);
  await tester.pumpWidget(
    PactaApp(
      authRepository: FakeAuthRepository()..signedInUser = _user,
      taskRepositoryFactory: (_) => harness.tasks,
      focusRepositoryFactory: (_) => harness.focus,
      nationalFocusRepositoryFactory: (_) => harness.nationalFocus,
    ),
  );
  await tester.pumpAndSettle();
}

Finder _goalCard(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Card));

Finder _taskTile(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(ListTile));

void main() {
  testWidgets('目标卡只留单一展开箭头，管理动作走长按操作面板', (tester) async {
    final harness = await _Harness.create();
    try {
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '整理本周材料',
          description: '先核对本周计划与已交付内容',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '准备材料',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createGoal(
        const GoalDraft(
          title: '无描述目标',
          classification: TaskClassification.regular,
        ),
      );
      await _pumpApp(tester, harness);
      await openPlan(tester);

      for (final title in ['整理本周材料', '无描述目标']) {
        final card = _goalCard(title);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        final header = find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('goal-expand-toggle')),
        );
        expect(header, findsOneWidget, reason: '头部只剩唯一的展开/折叠箭头');
        for (final tooltip in ['编辑目标', '删除目标', '置顶目标', '上移置顶目标', '下移置顶目标']) {
          expect(
            find.descendant(of: card, matching: find.byTooltip(tooltip)),
            findsNothing,
            reason: '$tooltip 不应常驻目标卡头部',
          );
        }
        final cardRect = tester.getRect(card);
        final chevron = tester.getRect(header);
        expect(
          chevron.center.dx,
          greaterThan(cardRect.right - 56),
          reason: '展开箭头仍是头部右侧唯一的 48dp 动作槽',
        );
      }

      // 标题整体仍是折叠控制。
      expect(find.text('准备材料'), findsOneWidget);
      await tester.tap(find.text('整理本周材料'));
      await tester.pumpAndSettle();
      expect(find.text('准备材料'), findsNothing);
      expect(
        tester
            .widget<AnimatedRotation>(
              find.descendant(
                of: _goalCard('整理本周材料'),
                matching: find.byKey(const ValueKey('goal-expand-toggle')),
              ),
            )
            .turns,
        0,
        reason: '折叠后同一枚箭头旋转到向下',
      );
      await tester.tap(find.text('整理本周材料'));
      await tester.pumpAndSettle();
      expect(find.text('准备材料'), findsOneWidget);
      expect(
        tester
            .widget<AnimatedRotation>(
              find.descendant(
                of: _goalCard('整理本周材料'),
                matching: find.byKey(const ValueKey('goal-expand-toggle')),
              ),
            )
            .turns,
        0.5,
        reason: '重新展开后箭头回到向上',
      );

      // 按住不动打开操作面板：编辑不会顺带切换折叠状态。
      await tester.longPress(find.text('整理本周材料'));
      await tester.pumpAndSettle();
      expect(find.text('编辑目标'), findsOneWidget);
      expect(find.text('删除目标'), findsOneWidget);
      await tester.tap(find.text('编辑目标'));
      await tester.pumpAndSettle();
      expect(find.text('编辑目标'), findsOneWidget, reason: '编辑弹窗');
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.text('准备材料'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('任务没有可选信息时不占三行高且标题居中', (tester) async {
    final harness = await _Harness.create();
    try {
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '发布',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '整理素材',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '写提纲',
          description: '先写三段',
          estimatedMinutes: 45,
          classification: TaskClassification.regular,
        ),
      );
      await _pumpApp(tester, harness);
      await openPlan(tester);

      final emptyTile = _taskTile('整理素材');
      final filledTile = _taskTile('写提纲');
      final emptyRect = tester.getRect(emptyTile);
      final filledRect = tester.getRect(filledTile);
      final emptyTitle = tester.getRect(find.text('整理素材'));
      final emptyCheck = tester.getRect(
        find.descendant(of: emptyTile, matching: find.byType(PactaCheckCircle)),
      );
      expect(tester.widget<ListTile>(emptyTile).subtitle, isNull);
      expect(tester.widget<ListTile>(emptyTile).isThreeLine, isFalse);
      expect(
        emptyRect.height,
        lessThan(filledRect.height),
        reason: '空可选信息不应和被填满的任务一样高',
      );
      expect(emptyRect.height, lessThan(72), reason: '空可选信息行回到单行高度');
      expect(
        (emptyTitle.center.dy - emptyRect.center.dy).abs(),
        lessThan(1),
        reason: '只有标题时文字垂直居中，不留偏下的空白',
      );
      expect((emptyCheck.center.dy - emptyRect.center.dy).abs(), lessThan(1));
      expect(tester.widget<ListTile>(filledTile).subtitle, isNotNull);
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('预计时长可用分钟或小时并保持总时长', (tester) async {
    final harness = await _Harness.create();
    try {
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '发布',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '整理素材',
          classification: TaskClassification.regular,
        ),
      );
      await _pumpApp(tester, harness);
      await openPlan(tester);

      Future<void> openEditor() async {
        await tester.tap(find.text('整理素材'));
        await tester.pumpAndSettle();
      }

      Finder estimator() => find.ancestor(
        of: find.text('预计时长（可选）'),
        matching: find.byType(TextField),
      );

      Future<void> switchUnit(String label) async {
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await openEditor();
      expect(find.text('预计时长（可选）'), findsOneWidget);
      expect(find.textContaining('（分钟，可选）'), findsNothing);
      await tester.enterText(estimator(), '90');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('90 分钟'), findsOneWidget);

      await openEditor();
      expect(tester.widget<TextField>(estimator()).controller!.text, '90');
      await switchUnit('小时');
      expect(tester.widget<TextField>(estimator()).controller!.text, '1.5');
      await switchUnit('分钟');
      expect(tester.widget<TextField>(estimator()).controller!.text, '90');

      // 非法值给出明确错误且不关闭弹窗。
      await switchUnit('小时');
      await tester.enterText(estimator(), '0.01');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('按分钟'), findsOneWidget);

      // 空值清除。
      await tester.enterText(estimator(), '');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.textContaining('分钟', findRichText: true), findsNothing);
      expect(
        (await harness.tasks.getGoals()).first.tasks.first.estimatedMinutes,
        isNull,
      );

      // 1.5 小时 = 90 分钟精确换算。
      await openEditor();
      await switchUnit('小时');
      await tester.enterText(estimator(), '1.5');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('90 分钟'), findsOneWidget);
      final saved = (await harness.tasks.getGoals()).first.tasks.first;
      expect(saved.estimatedMinutes, 90);
      expect(tester.takeException(), isNull);

      // 1 分钟 → 小时 → 分钟 往返不因显示舍入漂移。
      await openEditor();
      await tester.enterText(estimator(), '1');
      await switchUnit('小时');
      final hoursText = tester.widget<TextField>(estimator()).controller!.text;
      expect(hoursText.startsWith('0.0166'), isTrue, reason: hoursText);
      await switchUnit('分钟');
      final backText = tester.widget<TextField>(estimator()).controller!.text;
      expect(backText, '1');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('1 分钟'), findsOneWidget);

      // 粘贴的非法文本不被静默过滤，给出明确错误。
      await openEditor();
      await tester.enterText(estimator(), '-1');
      expect(tester.widget<TextField>(estimator()).controller!.text, '-1');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.textContaining('请输入大于 0'), findsOneWidget);

      // 非整数分钟与超出范围的值都有明确错误。
      await switchUnit('小时');
      await tester.enterText(estimator(), '1.005');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.textContaining('按分钟需为整数'), findsOneWidget);
      await tester.enterText(estimator(), '999999999999999999');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.textContaining('超出可存储范围'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    } finally {
      await harness.dispose(tester);
    }
  });

  testWidgets('320 宽正常字号下预计时长行不溢出', (tester) async {
    final harness = await _Harness.create();
    try {
      final goal = await harness.tasks.createGoal(
        const GoalDraft(
          title: '发布',
          classification: TaskClassification.regular,
        ),
      );
      await harness.tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '整理素材',
          classification: TaskClassification.regular,
        ),
      );
      await _pumpApp(tester, harness, size: const Size(320, 800));
      await openPlan(tester);
      await tester.ensureVisible(find.text('整理素材'));
      await tester.tap(find.text('整理素材'));
      await tester.pumpAndSettle();
      final label = find.text('预计时长（可选）');
      await tester.ensureVisible(label);
      await tester.pumpAndSettle();
      expect(label, findsOneWidget);
      expect(find.text('单位'), findsOneWidget);
      final field = tester.getRect(
        find.ancestor(of: label, matching: find.byType(TextField)),
      );
      final dialog = tester.getRect(find.byType(AlertDialog));
      expect(field.left, greaterThanOrEqualTo(dialog.left));
      expect(field.right, lessThanOrEqualTo(dialog.right));
      expect(tester.takeException(), isNull);
    } finally {
      await harness.dispose(tester);
    }
  });
}
