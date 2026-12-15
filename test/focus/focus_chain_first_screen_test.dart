import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/chain_signals_card.dart'
    show
        appointmentEntryRule,
        appointmentNoteKey,
        focusChainNoteKey,
        focusDurationRule;
import 'package:pacta/src/focus/chain_signals_repository.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

/// Public entry points of the 专注链 first screen.
const historyEntry = ValueKey('focus-history-entry');
const chainList = ValueKey('focus-chain-list');
const chainTable = ValueKey('focus-chain-table');
const signalsSurface = ValueKey('focus-chain-signals');
const allowanceEntry = ValueKey('focus-allowance-entry');
const allowanceManage = ValueKey('focus-allowance-manage');
const taskPickerEntry = ValueKey('focus-task-picker-entry');

const orderRule = '允许短暂起身接水';
const materialRule = '允许查询与本次任务相关的资料';

void main() {
  testWidgets('专注链首屏在 360×800 同屏呈现全部信息块与许可管理入口', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _pumpApp(
      tester,
      fixture,
      width: 360,
      height: 800,
      topInset: 24,
      bottomInset: 48,
    );

    await _openFocusChain(tester);

    for (final key in [
      chainTable,
      signalsSurface,
      allowanceEntry,
      focusChainNoteKey,
      taskPickerEntry,
      historyEntry,
    ]) {
      expect(find.byKey(key), findsOneWidget, reason: '$key 应保留在首屏');
    }
    // 说明折成提示后，首屏仍要能点开读到原句（不只是图标存在）。
    expect(find.text(focusDurationRule), findsNothing);
    await tester.tap(find.byKey(focusChainNoteKey));
    await tester.pumpAndSettle();
    expect(find.text(focusDurationRule), findsOneWidget);
    Tooltip.dismissAllToolTips();
    await tester.pumpAndSettle();
    // 启动卡只保留标题/可选任务与「选择任务」主按钮，历史入口收进底部
    // 与「下必为例」同组的分段卡片。
    final startCard = find.byKey(const ValueKey('focus-start-card'));
    final history = find.byKey(historyEntry);
    final bottom = find.byKey(const ValueKey('focus-chain-bottom-entries'));
    expect(find.descendant(of: startCard, matching: history), findsNothing);
    expect(find.descendant(of: bottom, matching: history), findsOneWidget);
    expect(
      find.descendant(of: bottom, matching: find.byKey(allowanceEntry)),
      findsOneWidget,
    );
    expect(find.text('专注历史'), findsOneWidget);
    expect(find.text('6 条记录，累计 2 小时 30 分'), findsOneWidget);
    final startRect = tester.getRect(startCard);
    final titleRect = tester.getRect(find.text('开始一次专注'));
    final subtitleRect = tester.getRect(find.text('可选任务 2 个'));
    final buttonRect = tester.getRect(find.byKey(taskPickerEntry));
    expect(titleRect.left, closeTo(startRect.left + 16, 0.5));
    expect(subtitleRect.top, greaterThanOrEqualTo(titleRect.bottom));
    expect(subtitleRect.left, closeTo(titleRect.left, 0.5));
    expect(buttonRect.left, greaterThan(subtitleRect.right));
    expect(buttonRect.center.dy, closeTo(startRect.center.dy, 1));
    expect(startRect.height, lessThanOrEqualTo(72), reason: '启动卡收紧为利落横向布局');
    expect(
      tester.getRect(history).bottom,
      lessThanOrEqualTo(tester.getRect(find.byKey(allowanceEntry)).top),
    );
    for (final entry in [history, find.byKey(allowanceEntry)]) {
      final well = find.descendant(
        of: entry,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(well, findsOneWidget, reason: '复用浅蓝圆形图标井');
      final decoration =
          tester.widget<Container>(well).decoration! as BoxDecoration;
      expect(
        decoration.color,
        Theme.of(tester.element(well)).colorScheme.secondaryContainer,
      );
      expect(tester.getSize(well), const Size(32, 32));
      expect(
        find.descendant(of: entry, matching: find.byIcon(Icons.chevron_right)),
        findsOneWidget,
      );
    }
    // 表头行已删除：三条链各自成段，连续次数以 `#N` 胶囊呈现，
    // 历史最高跟在自己那条链下读。
    expect(find.text('当前连续'), findsNothing);
    expect(find.text('历史最高'), findsNothing);
    for (final chain in ['精锐链', '普通链', '预约链']) {
      expect(find.text(chain), findsOneWidget);
    }
    expect(find.text('#3'), findsNWidgets(2));
    expect(find.text('#0'), findsOneWidget);
    expect(find.textContaining('最高 '), findsNWidgets(3));
    expect(find.text('累计'), findsNWidgets(3));
    expect(find.text('平均'), findsNWidgets(3));
    expect(find.text('选择任务'), findsOneWidget);
    expect(find.text('可选任务 2 个'), findsOneWidget);

    // 许可管理入口只做入口：完整 CRUD 在专注链管理页。
    expect(find.text(orderRule), findsNothing);
    expect(find.text('2 条持续许可'), findsOneWidget);
    await tester.tap(find.byKey(allowanceManage));
    await tester.pumpAndSettle();
    expect(find.text(orderRule), findsOneWidget);
    expect(find.text(materialRule), findsOneWidget);
    expect(find.text('新建规则'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 所有信息块都完整落在首屏视口内；底部新增的统一滚动缓冲只留空白，
    // 滚动量不得超过缓冲，不能隐藏任何信息块。
    final listRect = tester.getRect(find.byKey(chainList));
    for (final key in [
      taskPickerEntry,
      chainTable,
      signalsSurface,
      focusChainNoteKey,
      historyEntry,
      allowanceEntry,
    ]) {
      final rect = tester.getRect(find.byKey(key));
      expect(
        rect.top,
        greaterThanOrEqualTo(listRect.top - 0.5),
        reason: '360×800 $key 在首屏视口内',
      );
      expect(
        rect.bottom,
        lessThanOrEqualTo(listRect.bottom + 0.5),
        reason: '360×800 $key 完整落在首屏视口内',
      );
    }
    expect(
      _maxScrollExtent(tester),
      lessThanOrEqualTo(
        PactaSpacing.scrollBottomPadding(tester.element(find.byKey(chainList))),
      ),
      reason: '超出首屏的滚动量只来自底部滚动缓冲',
    );
    expect(tester.takeException(), isNull);
    _printBounds(tester, '360x800');
    await _disposeWidget(tester);
  });

  testWidgets('我的不再重复承载下必为例管理面且管理仍从专注链进入', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _pumpApp(
      tester,
      fixture,
      width: 360,
      height: 800,
      topInset: 24,
      bottomInset: 48,
    );

    await _openDestination(tester, '我的');
    await tester.scrollUntilVisible(
      find.text('通知与设备权限'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(MyPage),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 40,
    );
    await tester.pump();
    expect(find.text('新建规则'), findsNothing);
    expect(find.byTooltip('编辑下必为例'), findsNothing);
    expect(find.text(orderRule), findsNothing);
    expect(find.text(materialRule), findsNothing);

    await _openFocusChain(tester);
    expect(find.text('2 条持续许可'), findsOneWidget);
    await tester.tap(find.byKey(allowanceManage));
    await tester.pumpAndSettle();
    expect(find.text('新建规则'), findsOneWidget);
    expect(find.text(orderRule), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _disposeWidget(tester);
  });

  testWidgets('预约恢复与长信号在 360×800/390×844 下全部信息完整可达', (tester) async {
    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      final fixture = await _Fixture.create();
      await _saveLongSignals(fixture);
      await fixture.focus.startAppointment(
        taskId: await _primaryTaskId(fixture),
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
        preparation: const Duration(minutes: 10),
      );
      await _pumpApp(tester, fixture, width: size.width, height: size.height);
      await _openFocusChain(tester);
      expect(find.text('已有预约准备'), findsOneWidget);
      // 入口句不占正文，提示挂在预约链标题行并留在首屏；展开交互由组件测试覆盖。
      expect(find.text(appointmentEntryRule), findsNothing);
      expect(find.byKey(appointmentNoteKey), findsOneWidget);
      await _expectAllInformationVisible(tester, _sizeLabel(size));
      await _disposeWidget(tester);
      await fixture.dispose();
    }
  });

  testWidgets('预约恢复与长信号在 360×800/390×844 下全部信息完整可达', (tester) async {
    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      final fixture = await _Fixture.create();
      await _saveLongSignals(fixture);
      await fixture.focus.startAppointment(
        taskId: await _primaryTaskId(fixture),
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
        preparation: const Duration(minutes: 10),
      );
      await _pumpApp(tester, fixture, width: size.width, height: size.height);
      await _openFocusChain(tester);
      await _expectAllInformationVisible(tester, _sizeLabel(size));
      await _disposeWidget(tester);
      await fixture.dispose();
    }
  });
  testWidgets('专注链首屏在 390×844 与 360×800 布局一致且一屏容纳', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _pumpApp(
      tester,
      fixture,
      width: 390,
      height: 844,
      topInset: 47,
      bottomInset: 34,
    );
    await _openFocusChain(tester);

    expect(find.byKey(chainTable), findsOneWidget);
    expect(find.text('#3'), findsNWidgets(2));
    expect(_maxScrollExtent(tester), 0, reason: '390×844 常见手机高度应一屏容纳');
    expect(tester.takeException(), isNull);
    _printBounds(tester, '390x844');
    await _disposeWidget(tester);
  });

  testWidgets('320×568 极小窗口可滚动且不裁切全部信息块', (tester) async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    await _pumpApp(
      tester,
      fixture,
      width: 320,
      height: 568,
      topInset: 24,
      bottomInset: 48,
    );
    await _openFocusChain(tester);

    expect(_maxScrollExtent(tester), greaterThan(0), reason: '极小窗口允许滚动，不宣称无滚动');
    // 开始专注行动卡现在位于列表顶部：先断言它，再一路向下滚到其它信息块。
    const keys = {
      'start': taskPickerEntry,
      'table': chainTable,
      'note': focusChainNoteKey,
      'signals': signalsSurface,
      'allowance': allowanceEntry,
    };
    final blocks = <String, Object?>{};
    for (final entry in keys.entries) {
      await tester.scrollUntilVisible(
        find.byKey(entry.value),
        120,
        scrollable: _chainScrollable(tester),
        maxScrolls: 40,
      );
      await tester.pump();
      expect(
        find.byKey(entry.value),
        findsOneWidget,
        reason: '${entry.key} 可滚动到达',
      );
      final rect = tester.getRect(find.byKey(entry.value));
      expect(rect.width, greaterThan(0), reason: '${entry.key} 未被裁切');
      expect(rect.right, lessThanOrEqualTo(320), reason: '${entry.key} 未横向裁切');
      blocks[entry.key] = _rectJson(rect);
    }
    expect(tester.takeException(), isNull);
    // ignore: avoid_print
    print(
      '[focus-chain-bounds] ${jsonEncode({'viewport': '320x568', 'maxScrollExtent': _maxScrollExtent(tester), 'blocks': blocks})}',
    );
    await _disposeWidget(tester);
  });
}

Future<void> _saveLongSignals(_Fixture fixture) => fixture.signals.save(
  const ChainSignalTexts(
    focusMarker: '戴上耳机，坐到书桌前，关闭消息提醒，把手机翻面并打开当前任务的第一页',
    appointmentTriggerSignal: '合上手机，倒一杯水，把桌面清空',
  ),
);

Future<String> _primaryTaskId(_Fixture fixture) async {
  final goals = await fixture.tasks.getGoals(includeDeleted: true);
  for (final goal in goals) {
    for (final task in goal.tasks) {
      if (!task.isDeleted &&
          task.classification == TaskClassification.regular) {
        return task.id;
      }
    }
  }
  throw StateError('首屏 fixture 缺少未删除的普通任务');
}

String _sizeLabel(Size size) => '${size.width.toInt()}×${size.height.toInt()}';

Future<void> _expectAllInformationVisible(
  WidgetTester tester,
  String viewport,
) async {
  final scrollable = _chainScrollable(tester);
  final state = tester.state<ScrollableState>(scrollable);
  final list = tester.getRect(find.byKey(chainList));
  // 三条链各自成段后每条链多出一行「累计/平均」：360×800 的预约恢复态
  // （恢复条 + 3 条链 + 2 行信号 + 许可入口）需要一档以内的滚动。开始专注
  // 行动卡已并入列表顶部，这里把上限放宽到「行动卡 + 一档 48dp」，页面仍
  // 不能退化成需要长滚。
  expect(
    state.position.maxScrollExtent,
    lessThanOrEqualTo(160),
    reason: '$viewport 预约恢复态只允许行动卡与一档以内的滚动',
  );

  // 预约恢复条钉在列表顶部：先断言四段文案在第一屏完整可见。
  for (final label in ['已有预约准备', '返回准备', '提前进入专注', '取消预约']) {
    final rect = tester.getRect(find.text(label));
    expect(
      rect.bottom,
      lessThanOrEqualTo(list.bottom + 0.5),
      reason: '$viewport $label 完整可见',
    );
  }

  // 其余信息块逐个滚入视口后断言完整可见、未被裁切。
  for (final key in [
    historyEntry,
    chainTable,
    focusChainNoteKey,
    signalsSurface,
    allowanceEntry,
  ]) {
    await tester.scrollUntilVisible(
      find.byKey(key),
      64,
      scrollable: scrollable,
      maxScrolls: 12,
    );
    await tester.pump();
    final rect = tester.getRect(find.byKey(key));
    expect(
      rect.top,
      greaterThanOrEqualTo(list.top - 0.5),
      reason: '$viewport $key 顶部在可视列表内',
    );
    expect(
      rect.bottom,
      lessThanOrEqualTo(list.bottom + 0.5),
      reason: '$viewport $key 底部在可视列表内',
    );
    expect(
      rect.left,
      greaterThanOrEqualTo(list.left - 0.5),
      reason: '$viewport $key 左侧未被裁切',
    );
    expect(
      rect.right,
      lessThanOrEqualTo(list.right + 0.5),
      reason: '$viewport $key 右侧未被裁切',
    );
  }
}

Future<void> _pumpApp(
  WidgetTester tester,
  _Fixture fixture, {
  required double width,
  required double height,
  double topInset = 0,
  double bottomInset = 0,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: topInset, bottom: bottomInset);
  tester.view.viewPadding = FakeViewPadding(top: topInset, bottom: bottomInset);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    PactaApp(
      authRepository: fixture.auth,
      taskRepositoryFactory: (_) => fixture.tasks,
      focusRepositoryFactory: (_) => fixture.focus,
      nationalFocusRepositoryFactory: (_) => fixture.tree,
      chainSignalsRepositoryFactory: (_) => fixture.signals,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDestination(WidgetTester tester, String label) =>
    openDestination(tester, label);

Future<void> _openFocusChain(WidgetTester tester) =>
    openDestination(tester, '专注链');

Finder _chainScrollable(WidgetTester tester) => find.descendant(
  of: find.byKey(chainList),
  matching: find.byType(Scrollable),
);

double _maxScrollExtent(WidgetTester tester) {
  final state = tester.state<ScrollableState>(_chainScrollable(tester));
  return state.position.maxScrollExtent;
}

Future<void> _disposeWidget(WidgetTester tester) async {
  // ignore: avoid_print
  print('[focus-chain-test] dispose:start');
  await tester.pumpWidget(const SizedBox.shrink());
  // ignore: avoid_print
  print('[focus-chain-test] dispose:unmounted');
  await tester.pump(const Duration(milliseconds: 100));
  // ignore: avoid_print
  print('[focus-chain-test] dispose:done');
}

void _printBounds(WidgetTester tester, String viewport) {
  const keys = {
    'history': historyEntry,
    'table': chainTable,
    'signals': signalsSurface,
    'allowance': allowanceEntry,
    'note': focusChainNoteKey,
    'start': taskPickerEntry,
  };
  final inventory = <String, Object?>{
    'viewport': viewport,
    'maxScrollExtent': _maxScrollExtent(tester),
    'blocks': {
      for (final entry in keys.entries)
        entry.key: _rectJson(tester.getRect(find.byKey(entry.value))),
    },
  };
  // ignore: avoid_print
  print('[focus-chain-bounds] ${jsonEncode(inventory)}');
}

Map<String, double> _rectJson(Rect rect) => {
  'left': rect.left,
  'top': rect.top,
  'right': rect.right,
  'bottom': rect.bottom,
  'width': rect.width,
  'height': rect.height,
};

class _Fixture {
  _Fixture({
    required this.database,
    required this.auth,
    required this.tasks,
    required this.focus,
    required this.tree,
    required this.signals,
  });

  final PactaDatabase database;
  final FakeAuthRepository auth;
  final LocalTaskRepository tasks;
  final LocalFocusRepository focus;
  final LocalNationalFocusRepository tree;
  final ChainSignalsRepository signals;

  static Future<_Fixture> create() async {
    const userId = 'focus-first-screen';
    final database = PactaDatabase(NativeDatabase.memory());
    final tasks = LocalTaskRepository(database: database, userId: userId);
    var now = DateTime(2026, 11, 15, 9);
    final focus = LocalFocusRepository(
      database: database,
      userId: userId,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: userId,
    );
    final signals = ChainSignalsRepository(database: database, userId: userId);
    await signals.save(
      const ChainSignalTexts(
        focusMarker: '戴上耳机，坐到书桌前',
        appointmentTriggerSignal: '合上手机，倒一杯水',
      ),
    );
    await focus.createPrecedentRule(text: orderRule);
    await focus.createPrecedentRule(text: materialRule);
    final goal = await tasks.createGoal(
      const GoalDraft(
        title: '把重要的事情向前推进',
        classification: TaskClassification.regular,
      ),
    );
    final task = await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '阅读一章，留下三个要点',
        classification: TaskClassification.regular,
        estimatedMinutes: 30,
      ),
    );
    await tasks.createTask(
      goal.id,
      const TaskDraft(
        title: '梳理明天的计划',
        classification: TaskClassification.regular,
        estimatedMinutes: 15,
      ),
    );
    // 精锐链的连胜由一条已达成的精锐任务提供；种子完成后删除该任务，
    // 首屏的任务计数与普通任务保持原样。分类创建后双向锁定，不能在同一
    // 任务上交替跑两条链。
    final eliteGoal = await tasks.createGoal(
      const GoalDraft(title: '精锐链种子', classification: TaskClassification.elite),
    );
    final eliteTask = await tasks.createTask(
      eliteGoal.id,
      const TaskDraft(title: '沉浸写作', classification: TaskClassification.elite),
    );
    for (var round = 0; round < 3; round++) {
      await focus.startSession(
        taskId: eliteTask.id,
        mode: FocusChainMode.elite,
        duration: const Duration(minutes: 25),
      );
      now = now.add(const Duration(minutes: 25));
      await focus.settleDueSessions();
    }
    await tasks.deleteTask(eliteTask.id);
    for (var round = 0; round < 3; round++) {
      await focus.startSession(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
      );
      now = now.add(const Duration(minutes: 25));
      await focus.settleDueSessions();
    }
    return _Fixture(
      database: database,
      auth: FakeAuthRepository()..signedInUser = userId,
      tasks: tasks,
      focus: focus,
      tree: tree,
      signals: signals,
    );
  }

  Future<void> dispose() async {
    // The widget tree is already unmounted by the test; closing the database
    // releases its drift stream queries.
    await database.close();
  }
}
