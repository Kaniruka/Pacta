import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/app/app_providers.dart';
import 'package:pacta/src/focus/focus_chain_page.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/theme/pacta_theme.dart';

/// 工单 03 C4：选择任务页的「全部」按目标分组、可折叠，且折叠状态跨流刷新保留。
void main() {
  testWidgets('全部页按目标分组：沿用目标顺序、跳过没有未完成任务的目标', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(
        id: 'goal-a',
        title: '置顶目标',
        isPinned: true,
        tasks: [_task('task-a1', '目标 A 任务'), _task('task-a2', '目标 A 第二项')],
      ),
      _goal(
        id: 'goal-done',
        title: '已清空目标',
        tasks: [_done('task-done', '已完成任务')],
      ),
      _goal(id: 'goal-b', title: '普通目标', tasks: [_task('task-b1', '目标 B 任务')]),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    // 两个有未完成任务的目标各自成组，默认全部展开。
    expect(
      find.byKey(const ValueKey('focus-task-group-goal-a')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('focus-task-group-goal-b')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('focus-task-group-goal-done')),
      findsNothing,
    );

    // 顺序沿用仓储返回顺序（置顶在前）。
    final first = tester.getRect(
      find.byKey(const ValueKey('focus-task-group-goal-a')),
    );
    final second = tester.getRect(
      find.byKey(const ValueKey('focus-task-group-goal-b')),
    );
    expect(first.top, lessThan(second.top));

    // 组头：目标名 + 置顶标 + 未完成数量 + 展开/收起图标。
    final headerA = find.byKey(
      const ValueKey('focus-task-group-toggle-goal-a'),
    );
    expect(
      tester.getSize(headerA).height,
      greaterThanOrEqualTo(48),
      reason: '可点目标分组头满足 48dp 最小命中区',
    );
    expect(
      find.descendant(of: headerA, matching: find.text('置顶目标')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: headerA, matching: find.byIcon(Icons.push_pin)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: headerA, matching: find.text('2 项')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: headerA, matching: find.byIcon(Icons.expand_less)),
      findsOneWidget,
    );
    final headerB = find.byKey(
      const ValueKey('focus-task-group-toggle-goal-b'),
    );
    expect(
      find.descendant(of: headerB, matching: find.byIcon(Icons.push_pin)),
      findsNothing,
      reason: '未置顶的目标不画置顶标',
    );

    // 组内任务可见，副标题不再重复目标名前缀。
    expect(find.text('目标 A 任务'), findsOneWidget);
    expect(find.text('目标 B 任务'), findsOneWidget);
    expect(find.textContaining('置顶目标，'), findsNothing);
    expect(find.textContaining('普通目标，'), findsNothing);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('点组头折叠只收该组，图标翻到展开态', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(id: 'goal-a', title: '目标甲', tasks: [_task('task-a1', '甲组任务')]),
      _goal(id: 'goal-b', title: '目标乙', tasks: [_task('task-b1', '乙组任务')]),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    expect(find.text('甲组任务'), findsOneWidget);
    final headerA = find.byKey(
      const ValueKey('focus-task-group-toggle-goal-a'),
    );
    expect(
      tester.getSize(headerA).height,
      greaterThanOrEqualTo(48),
      reason: '可点目标分组头满足 48dp 最小命中区',
    );
    await tester.tap(headerA);
    await tester.pumpAndSettle();

    expect(find.text('甲组任务'), findsNothing, reason: '折叠后组内任务收起');
    expect(find.text('乙组任务'), findsOneWidget, reason: '另一组不受影响');
    expect(
      find.descendant(of: headerA, matching: find.byIcon(Icons.expand_more)),
      findsOneWidget,
    );
    // 折叠头仍在：数量与目标名保持可读。
    expect(
      find.descendant(of: headerA, matching: find.text('目标甲')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: headerA, matching: find.text('1 项')),
      findsOneWidget,
    );

    // 再点一次展开，组内任务回来。
    await tester.tap(headerA);
    await tester.pumpAndSettle();
    expect(find.text('甲组任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('流刷新重建列表后折叠状态不丢', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(id: 'goal-a', title: '目标甲', tasks: [_task('task-a1', '甲组任务')]),
      _goal(id: 'goal-b', title: '目标乙', tasks: [_task('task-b1', '乙组任务')]),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    final headerA = find.byKey(
      const ValueKey('focus-task-group-toggle-goal-a'),
    );
    expect(
      tester.getSize(headerA).height,
      greaterThanOrEqualTo(48),
      reason: '可点目标分组头满足 48dp 最小命中区',
    );
    await tester.tap(headerA);
    await tester.pumpAndSettle();
    expect(find.text('甲组任务'), findsNothing);

    // 流再发一帧（任务标题变化会让整页重建）：折叠状态必须保留。
    repository.emit([
      _goal(id: 'goal-a', title: '目标甲', tasks: [_task('task-a1', '甲组任务改名')]),
      _goal(id: 'goal-b', title: '目标乙', tasks: [_task('task-b1', '乙组任务')]),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('甲组任务改名'), findsNothing, reason: '流刷新后仍保持折叠');
    expect(find.text('乙组任务'), findsOneWidget);

    // 展开后能读到刷新后的新标题，说明折叠的是同一份实时数据。
    await tester.tap(headerA);
    await tester.pumpAndSettle();
    expect(find.text('甲组任务改名'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('精锐页仍是扁平列表：无分组头，副标题保留目标名', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(
        id: 'goal-a',
        title: '目标甲',
        tasks: [
          _task('task-a1', '甲组任务', classification: TaskClassification.elite),
        ],
      ),
      _goal(
        id: 'goal-b',
        title: '目标乙',
        tasks: [
          _task('task-b1', '乙组任务', classification: TaskClassification.elite),
        ],
      ),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    await tester.tap(find.text('精锐').first);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('focus-task-group-goal-a')), findsNothing);
    expect(find.byKey(const ValueKey('focus-task-group-goal-b')), findsNothing);
    expect(find.text('甲组任务'), findsOneWidget);
    expect(find.text('乙组任务'), findsOneWidget);
    // 扁平页没有组头承载目标名，副标题继续写出来。
    expect(find.textContaining('目标甲，'), findsOneWidget);
    expect(find.textContaining('目标乙，'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _dispose(tester);
  });

  testWidgets('360dp 两倍字号下分组头不溢出，数量与目标名都完整', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _GoalStreamRepository([
      _goal(
        id: 'goal-a',
        title: '一个名字相当长用来覆盖折行风险的目标',
        isPinned: true,
        tasks: [
          _task('task-a1', '任务一'),
          _task('task-a2', '任务二'),
          _task('task-a3', '任务三'),
        ],
      ),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository, textScale: 2, keepViewSize: true);

    expect(tester.takeException(), isNull);
    final header = tester.getRect(
      find.byKey(const ValueKey('focus-task-group-toggle-goal-a')),
    );
    expect(header.left, greaterThanOrEqualTo(0));
    expect(header.right, lessThanOrEqualTo(360));
    final titleFinder = find.descendant(
      of: find.byKey(const ValueKey('focus-task-group-toggle-goal-a')),
      matching: find.text('一个名字相当长用来覆盖折行风险的目标'),
    );
    final title = tester.renderObject<RenderParagraph>(titleFinder);
    expect(
      title.size.height,
      lessThanOrEqualTo(title.preferredLineHeight * 1.25),
      reason: '目标名单行省略但不折行、不溢出',
    );
    expect(tester.getRect(titleFinder).right, lessThanOrEqualTo(header.right));
    expect(find.text('3 项'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('目标分组整体落在一张 Card 上：按下高亮不洇到画布', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(id: 'goal-a', title: '目标甲', tasks: [_task('task-a1', '甲组任务')]),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    final group = find.byKey(const ValueKey('focus-task-group-goal-a'));
    expect(group, findsOneWidget);

    // 组根本身就是 Card：`focus-task-group-<id>` 这个 key 挂在 Card 上，
    // 而不是画布上的裸 Column + InkWell。裸 InkWell 没有容器色，按下高亮
    // 会洇到页面底布，与旁边真正的卡片形成两种点击反馈。
    final groupCard = tester.widget<Card>(group);
    expect(
      groupCard.clipBehavior,
      Clip.antiAlias,
      reason: '组卡必须裁剪，折叠头的高亮才不会溢出圆角',
    );

    final toggle = find.byKey(const ValueKey('focus-task-group-toggle-goal-a'));
    expect(
      find.descendant(of: group, matching: toggle),
      findsOneWidget,
      reason: '折叠头必须在同一张卡内',
    );

    // 按住折叠头：不抛异常，且高亮由 Card 的 Material 承担。
    final gesture = await tester.startGesture(tester.getCenter(toggle));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    await _dispose(tester);
  });

  testWidgets('组内任务不再各套一层 Card，组仍是一张卡', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(
        id: 'goal-a',
        title: '目标甲',
        tasks: [_task('task-a1', '甲组任务一'), _task('task-a2', '甲组任务二')],
      ),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    final group = find.byKey(const ValueKey('focus-task-group-goal-a'));
    // 两张任务行都在组 Card 内部，而不是各自成卡。
    for (final id in ['task-a1', 'task-a2']) {
      final tile = find.byKey(ValueKey('focus-task-card-$id'));
      expect(tile, findsOneWidget);
      expect(
        find.descendant(of: group, matching: tile),
        findsOneWidget,
        reason: '任务 $id 必须渲染在组 Card 内',
      );
    }
    expect(find.text('甲组任务一'), findsOneWidget);
    expect(find.text('甲组任务二'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('任务行整行点按开始，行尾不再重复实心主按钮', (tester) async {
    final repository = _GoalStreamRepository([
      _goal(id: 'goal-a', title: '目标甲', tasks: [_task('task-a1', '甲组任务一')]),
    ]);
    addTearDown(repository.dispose);
    await _pumpPicker(tester, repository);

    final tile = find.byKey(const ValueKey('focus-task-card-task-a1'));
    expect(tile, findsOneWidget);
    expect(
      find.descendant(of: tile, matching: find.byType(FilledButton)),
      findsNothing,
      reason: '整行已经是开始入口，行尾不再重复一颗实心按钮',
    );
    expect(
      find.descendant(of: tile, matching: find.byIcon(Icons.play_arrow)),
      findsOneWidget,
      reason: '行尾保留低强调的开始图标',
    );
    await _dispose(tester);
  });
}

Goal _goal({
  required String id,
  required String title,
  bool isPinned = false,
  List<Task> tasks = const [],
}) {
  final created = DateTime.utc(2026, 11, 1);
  return Goal(
    id: id,
    title: title,
    classification: TaskClassification.regular,
    createdAt: created,
    updatedAt: created,
    isPinned: isPinned,
    tasks: [for (final task in tasks) task.copyWith()],
  );
}

Task _task(
  String id,
  String title, {
  TaskClassification classification = TaskClassification.regular,
}) {
  final created = DateTime.utc(2026, 11, 1);
  return Task(
    id: id,
    goalId: 'goal',
    title: title,
    classification: classification,
    estimatedMinutes: 25,
    deadline: null,
    isComplete: false,
    createdAt: created,
    updatedAt: created,
  );
}

Task _done(String id, String title) =>
    _task(id, title).copyWith(isComplete: true);

Future<void> _pumpPicker(
  WidgetTester tester,
  _GoalStreamRepository repository, {
  double textScale = 1,
  bool keepViewSize = false,
}) async {
  if (!keepViewSize) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 900);
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        taskRepositoryProvider.overrideWithValue(repository),
        focusRepositoryProvider.overrideWithValue(
          const UnavailableFocusRepository(),
        ),
      ],
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: const FocusTaskPickerPage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 300));
}

/// 可多次发射目标快照的仓储：流刷新后折叠状态必须保留。
class _GoalStreamRepository extends UnavailableTaskRepository {
  _GoalStreamRepository(List<Goal> initial) : _latest = initial;

  final StreamController<List<Goal>> _controller =
      StreamController<List<Goal>>.broadcast();
  List<Goal> _latest;

  void emit(List<Goal> goals) {
    _latest = goals;
    if (!_controller.isClosed) {
      _controller.add(goals);
    }
  }

  @override
  Stream<List<Goal>> watchGoals({bool includeDeleted = false}) =>
      Stream.multi((sink) {
        sink.add(_latest);
        final sub = _controller.stream.listen(
          sink.add,
          onError: sink.addError,
          onDone: sink.close,
        );
        sink.onCancel = sub.cancel;
      });

  @override
  Future<void> dispose() => _controller.close();
}
