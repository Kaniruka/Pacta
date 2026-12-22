import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';

void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;
  var now = DateTime.utc(2026, 9, 25, 19, 59);

  setUp(() {
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'exception-user',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<NationalFocusCard> createPlacedCard({
    required String name,
    required String action,
    String? exceptionNotes,
  }) async {
    final card = await repository.createCard(
      NationalFocusCardDraft(
        name: name,
        action: action,
        exceptionNotes: exceptionNotes,
      ),
    );
    await repository.placeCard(cardId: card.id, parentId: null);
    return card;
  }

  Future<void> settleUi(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NationalFocusTreePage(repository: repository, now: () => now),
        ),
      ),
    );
    await settleUi(tester);
  }

  Future<void> openNode(WidgetTester tester, NationalFocusCard card) async {
    final node = find.byKey(ValueKey('national-focus-node-${card.id}'));
    await tester.ensureVisible(node);
    await tester.tap(node);
    await tester.pumpAndSettle();
  }

  Future<void> moveToPending() async {
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
  }

  testWidgets('全部确认先批量确认无例外节点，再逐项展示规则与例外', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final plain = await createPlacedCard(name: '批量卡', action: '打开今日计划');
    final withNotes = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(plain.id);
    await repository.lightCard(withNotes.id);
    await moveToPending();
    await pumpPage(tester);

    expect(find.text('今日有 2 个国策节点待确认'), findsOneWidget);
    await tester.tap(find.text('今日有 2 个国策节点待确认'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsOneWidget);
    expect(find.text('阅读十分钟'), findsOneWidget);
    expect(find.text('出差时顺延'), findsOneWidget);
    expect(find.text('这是最后一个例外节点'), findsOneWidget);
    expect(
      (await repository.getCard(plain.id)).state,
      NationalFocusCardState.lit,
    );

    await tester.tap(find.text('确认'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    expect(
      (await repository.getCard(withNotes.id)).state,
      NationalFocusCardState.lit,
    );
    expect(
      find.byKey(const ValueKey('national-focus-confirm-banner')),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('关闭逐项确认面板后例外节点仍待确认', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 1 个国策节点待确认'));
    await settleUi(tester);
    expect(find.text('确认今日继续有效？'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.pendingTodayConfirmation,
    );
    expect(find.text('今日有 1 个国策节点待确认'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('全部为待确认例外卡时批量不改变状态', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final first = await createPlacedCard(
      name: '先创建的例外卡',
      action: '第一条规则',
      exceptionNotes: '第一个例外',
    );
    now = now.add(const Duration(seconds: 2));
    final second = await createPlacedCard(
      name: '后创建的例外卡',
      action: '第二条规则',
      exceptionNotes: '第二个例外',
    );
    await repository.lightCard(first.id);
    await repository.lightCard(second.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 2 个国策节点待确认'));
    await settleUi(tester);
    expect(find.text('第一条规则'), findsOneWidget);
    expect(find.text('还有 2 个例外节点待逐项确认'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    for (final card in [first, second]) {
      expect(
        (await repository.getCard(card.id)).state,
        NationalFocusCardState.pendingTodayConfirmation,
      );
    }
    expect(find.text('今日有 2 个国策节点待确认'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('单点待确认例外节点在弹层只看当前规则并直接确认', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await openNode(tester, card);
    expect(find.text('阅读十分钟'), findsOneWidget);
    // The node sheet keeps one reading layer: the rule in force and actions.
    expect(find.text('例外与判例'), findsNothing);
    expect(find.text('出差时顺延'), findsNothing);
    await tester.tap(find.text('确认'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.lit,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('逐项熄灭父节点后级联的子节点不再进入确认面板', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final parent = await createPlacedCard(
      name: '父例外卡',
      action: '父规则',
      exceptionNotes: '父例外',
    );
    now = now.add(const Duration(seconds: 2));
    final child = await repository.createCard(
      const NationalFocusCardDraft(
        name: '子例外卡',
        action: '子规则',
        exceptionNotes: '子例外',
      ),
    );
    await repository.placeCard(cardId: child.id, parentId: parent.id);
    await repository.lightCard(parent.id);
    await repository.lightCard(child.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 2 个国策节点待确认'));
    await settleUi(tester);
    expect(find.text('父规则'), findsOneWidget);
    await tester.tap(find.text('熄灭'));
    await settleUi(tester);
    expect(find.text('熄灭这个节点？'), findsOneWidget);
    await tester.tap(find.text('暂不填写'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    expect(
      (await repository.getCard(parent.id)).state,
      NationalFocusCardState.extinguished,
    );
    expect(
      (await repository.getCard(child.id)).state,
      NationalFocusCardState.extinguished,
    );
    expect(
      find.byKey(const ValueKey('national-focus-confirm-banner')),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('关闭熄灭原因框不算已处理，例外节点保持待确认', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 1 个国策节点待确认'));
    await settleUi(tester);
    await tester.tap(find.text('熄灭'));
    await settleUi(tester);
    expect(find.text('熄灭这个节点？'), findsOneWidget);
    expect(find.text('出差时顺延'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    expect(
      (await repository.getCard(card.id)).state,
      NationalFocusCardState.pendingTodayConfirmation,
    );
    expect(find.text('今日有 1 个国策节点待确认'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('已点亮节点熄灭原因框跨日后不熄灭新一天待确认节点', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(name: '已点亮卡', action: '阅读十分钟');
    await repository.lightCard(card.id);
    await pumpPage(tester);

    await openNode(tester, card);
    await tester.tap(find.text('熄灭'));
    await settleUi(tester);
    expect(find.text('熄灭这个节点？'), findsOneWidget);

    now = DateTime.utc(2026, 9, 25, 20);
    await tester.tap(find.text('暂不填写'));
    await settleUi(tester);

    expect(find.text('熄灭这个节点？'), findsNothing);
    final settled = await repository.getCard(card.id);
    expect(settled.state, NationalFocusCardState.pendingTodayConfirmation);
    expect(settled.successfulDays, 1);
    expect(await repository.getFailures(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('熄灭原因框跨过检查点后不提交旧熄灭', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 1 个国策节点待确认'));
    await settleUi(tester);
    await tester.tap(find.text('熄灭'));
    await settleUi(tester);
    expect(find.text('熄灭这个节点？'), findsOneWidget);

    now = DateTime.utc(2026, 9, 26, 20);
    await tester.tap(find.text('暂不填写'));
    await settleUi(tester);

    expect(find.text('熄灭这个节点？'), findsNothing);
    final settled = await repository.getCard(card.id);
    expect(settled.state, NationalFocusCardState.extinguished);
    expect(await repository.getFailures(), hasLength(1));
    expect((await repository.getFailures()).single.failureReason, '未完成今日确认');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets('逐项确认跨过检查点后不重新点亮已失败节点', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 1 个国策节点待确认'));
    await settleUi(tester);
    expect(find.text('确认今日继续有效？'), findsOneWidget);

    // The window the panel was opened in has closed.
    now = DateTime.utc(2026, 9, 26, 20);
    await tester.tap(find.text('确认'));
    await settleUi(tester);

    expect(find.text('确认今日继续有效？'), findsNothing);
    final settled = await repository.getCard(card.id);
    expect(settled.state, NationalFocusCardState.extinguished);
    expect(settled.successfulDays, 1);
    expect(await repository.getFailures(), hasLength(1));
    expect(find.textContaining('确认窗口已跨过检查点'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('单点待确认跨过检查点后保持结算状态', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '例外卡',
      action: '阅读十分钟',
      exceptionNotes: '出差时顺延',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await openNode(tester, card);
    now = DateTime.utc(2026, 9, 26, 20);
    await tester.tap(find.text('确认'));
    await settleUi(tester);

    final settled = await repository.getCard(card.id);
    expect(settled.state, NationalFocusCardState.extinguished);
    expect(await repository.getFailures(), hasLength(1));
    expect(find.textContaining('确认窗口已跨过检查点'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('跨国策组遍历待确认例外父节点：先确认父节点再逐项确认组下游例外节点', (tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final parent = await createPlacedCard(
      name: '例外父卡',
      action: '父规则',
      exceptionNotes: '父例外',
    );
    final member = await createPlacedCard(name: '组成员', action: '成员规则');
    final group = await repository.createGroup(
      draft: NationalFocusGroupDraft(name: '中继组', allowedFailures: 0),
      memberCardIds: [member.id],
      parentCardId: parent.id,
    );
    now = now.add(const Duration(seconds: 2));
    final downstream = await repository.createCard(
      const NationalFocusCardDraft(
        name: '组下游例外卡',
        action: '下游例外规则',
        exceptionNotes: '下游例外',
      ),
    );
    await repository.placeCard(cardId: downstream.id, parentGroupId: group.id);
    await repository.lightCard(parent.id);
    await repository.lightCard(member.id);
    await repository.lightCard(downstream.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 3 个国策节点待确认'));
    await settleUi(tester);
    // 先呈现祖先父规则，而不是跨过父节点直接弹出下游例外卡。
    expect(find.text('父规则'), findsOneWidget);
    expect(find.text('下游例外规则'), findsNothing);

    await tester.tap(find.text('确认'));
    await settleUi(tester);
    expect(
      (await repository.getCard(parent.id)).state,
      NationalFocusCardState.lit,
    );

    // 确认父卡后，组下游例外卡仍被待确认的组成员/组挡住，等待成员确认。
    expect(find.text('下游例外规则'), findsNothing);
    expect(
      (await repository.getCard(downstream.id)).state,
      NationalFocusCardState.pendingTodayConfirmation,
    );

    // 确认无例外的组成员后，再点「全部确认」即可逐项确认下游例外卡。
    await tester.tap(find.text('今日有 2 个国策节点待确认'));
    await settleUi(tester);
    expect(
      (await repository.getCard(member.id)).state,
      NationalFocusCardState.lit,
    );
    expect(find.text('下游例外规则'), findsOneWidget);
    await tester.tap(find.text('确认'));
    await settleUi(tester);
    expect(
      (await repository.getCard(downstream.id)).state,
      NationalFocusCardState.lit,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('例外确认面板窄屏按钮同一行、长判例出现滚动提示且滑到底消失', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
    final card = await createPlacedCard(
      name: '长判例例外卡',
      action: '每晚打开 Pacta 确认今天仍然继续执行这一条国策规则，确认后当日才算有效，否则会在下一个检查点熄灭。',
      exceptionNotes:
          '1. 当晚未玩游戏或戴头显，可以在次日早上补确认。\n'
          '2. 因出差、停电或设备故障导致无法打开 Pacta 时，先记录原因，回来后按例外补记。\n'
          '3. 因 Pacta 开发或云端升级导致没法确认，记「不适用」，并在失败记录里写明升级版本与时间。\n'
          '4. 连续多次使用例外时需要补充判例说明，避免把例外当成日常跳过。\n'
          '5. 其他未列出的情况按国策组规则处理。',
    );
    await repository.lightCard(card.id);
    await moveToPending();
    await pumpPage(tester);

    await tester.tap(find.text('今日有 1 个国策节点待确认'));
    await settleUi(tester);

    final sheet = find.byKey(const ValueKey('national-focus-exception-sheet'));
    expect(sheet, findsOneWidget);
    final extinguish = tester.getRect(
      find.byKey(const ValueKey('national-focus-exception-extinguish')),
    );
    final close = tester.getRect(
      find.byKey(const ValueKey('national-focus-exception-close')),
    );
    final confirm = tester.getRect(
      find.byKey(const ValueKey('national-focus-exception-confirm')),
    );
    expect((extinguish.top - close.top).abs(), lessThan(1));
    expect((close.top - confirm.top).abs(), lessThan(1));
    expect(extinguish.left, lessThan(close.left));
    expect(close.left, lessThan(confirm.left));
    expect(confirm.right, lessThanOrEqualTo(320));

    final hintOpacity = find.descendant(
      of: sheet,
      matching: find.byType(AnimatedOpacity),
    );
    expect(hintOpacity, findsOneWidget);
    expect(
      tester.widget<AnimatedOpacity>(hintOpacity).opacity,
      1,
      reason: '判例超出视口时应显示下滑查看提示',
    );

    await tester.drag(
      find.descendant(of: sheet, matching: find.byType(SingleChildScrollView)),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedOpacity>(hintOpacity).opacity,
      0,
      reason: '滚动到底后应隐藏下滑提示',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
