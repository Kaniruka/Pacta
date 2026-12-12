import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_failure_pages.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_shared_widgets.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/time/account_time_zone.dart';
import 'package:pacta/src/ui/pacta_callouts.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';

/// Ticket 11：回顾入口与看板提示。
///
/// 记录页给出「未回顾 → 已回顾」的标记动作，标记不要求填写说明；
/// 完整回顾仍走 10 号的冻结树二级页，不新开第三条路径。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;

  var now = DateTime.utc(2026, 9, 25, 19, 59);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'user-a',
      now: () => now,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          null,
        );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<String> createFailedBatch(
    LocalNationalFocusRepository target, {
    int nodes = 2,
  }) async {
    for (var index = 0; index < nodes; index++) {
      final card = await target.createCard(
        NationalFocusCardDraft(
          name: '触发 $index',
          triggerCondition: '触发 $index',
          action: '行动 $index',
        ),
      );
      await target.placeCard(cardId: card.id, parentId: null);
      await target.lightCard(card.id);
    }
    now = DateTime.utc(2026, 9, 25, 20);
    await target.settleDueCheckpoints();
    now = DateTime.utc(2026, 9, 26, 20);
    await target.settleDueCheckpoints();
    final failures = await target.getFailures();
    expect(failures, isNotEmpty);
    return failures.first.batchId;
  }

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('标记已回顾不需要说明，且同一入口仍可查看当时树', (tester) async {
    await createFailedBatch(repository);
    await tester.pumpWidget(
      MaterialApp(
        home: NationalFocusFailureHistoryPage(
          repository: repository,
          displayTimeZoneId: 'UTC',
        ),
      ),
    );
    await pumpPage(tester);

    await tester.tap(find.textContaining('2 个节点'));
    await tester.pumpAndSettle();
    expect(find.textContaining('未回顾'), findsWidgets);
    expect(find.text('标记已回顾'), findsOneWidget);

    await tester.tap(find.text('标记已回顾'));
    await tester.pumpAndSettle();

    expect(find.text('标记已回顾'), findsNothing);
    expect(find.textContaining('已回顾'), findsWidgets);
    final failures = await repository.getFailures();
    expect(failures.every((failure) => failure.isReviewed), isTrue);
    expect(
      failures.every((failure) => failure.sharedExplanation == null),
      isTrue,
      reason: '不填写说明也能标为已回顾。',
    );

    await tester.tap(find.text('查看当时树'));
    await tester.pumpAndSettle();
    expect(find.text('当时树（只读）'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('跨时区时汇总行下并列账号结算与设备墙钟，偏移一致不显示', (tester) async {
    await createFailedBatch(repository);

    Widget page({
      required String accountZone,
      required DateTime nextCheckpoint,
    }) => MaterialApp(
      key: UniqueKey(),
      home: NationalFocusFailureHistoryPage(
        // 显示时区仍是中性的 UTC 回退值，账号结算点单独取用检查点时区。
        displayTimeZoneId: AccountTimeZones.fallbackId,
        repository: repository,
        accountCheckpointTimeZoneId: accountZone,
        nextCheckpointAt: nextCheckpoint,
        deviceOffsetOverride: const Duration(hours: 8),
      ),
    );

    // 洛杉矶 2026-09-27 04:00（PDT）＝ UTC 11:00，设备东八区墙钟为 19:00。
    await tester.pumpWidget(
      page(
        accountZone: 'America/Los_Angeles',
        nextCheckpoint: DateTime.utc(2026, 9, 27, 11),
      ),
    );
    await pumpPage(tester);
    expect(
      find.byKey(
        const ValueKey('national-focus-failure-checkpoint-comparison'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('每日结算'), findsOneWidget);
    expect(find.text('每日结算：账号时区 04:00（当前设备时间 19:00）'), findsOneWidget);
    // 批次时间戳同步按账号检查点时区换算成洛杉矶当地 13:00。
    expect(find.textContaining('2026-09-26 13:00'), findsOneWidget);

    // 账号时区与设备偏移一致时保留原中性汇总行，不另起结算说明。
    await tester.pumpWidget(
      page(
        accountZone: 'Asia/Shanghai',
        nextCheckpoint: DateTime.utc(2026, 9, 26, 20),
      ),
    );
    await pumpPage(tester);
    expect(
      find.byKey(
        const ValueKey('national-focus-failure-checkpoint-comparison'),
      ),
      findsNothing,
    );
    expect(find.textContaining('每日结算'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('失败记录页无检查点说明，批次卡用图标井与高对比结构', (tester) async {
    final batchId = await createFailedBatch(repository);
    Widget page() => MaterialApp(
      key: UniqueKey(),
      home: NationalFocusFailureHistoryPage(
        repository: repository,
        displayTimeZoneId: 'UTC',
      ),
    );
    await tester.pumpWidget(page());
    await pumpPage(tester);

    // 检查点说明折叠卡与重复的「失败记录」蓝字标题均已下线，页内只留中性汇总行与批次卡。
    expect(find.text('检查点说明'), findsNothing);
    expect(find.textContaining('下次检查点'), findsNothing);
    expect(find.text('失败记录'), findsNothing);
    expect(find.byType(PactaSectionHeader), findsNothing);
    expect(find.textContaining('未回顾 1 / 共 1 批'), findsOneWidget);
    expect(find.textContaining('2 个节点'), findsOneWidget);
    expect(find.byType(NationalFocusCardIconWell), findsNWidgets(2));
    // 节点行不再重复顶部的红徽标「未完成今日确认」：整张批次卡内只出现一次（在徽标中）。
    expect(find.text('未完成今日确认'), findsOneWidget);
    // 「未回顾 / 已回顾」胶囊紧跟在原因胶囊同排 Wrap 内，且位于批次标题下方。
    final titleRect = tester.getRect(find.textContaining('2 个节点'));
    final causeBadge = find.descendant(
      of: find.byType(Wrap).first,
      matching: find.text('未完成今日确认'),
    );
    final reviewBadge = find.descendant(
      of: find.byType(Wrap).first,
      matching: find.text('未回顾'),
    );
    expect(causeBadge, findsOneWidget);
    expect(reviewBadge, findsOneWidget);
    final causeRect = tester.getRect(causeBadge);
    final reviewRect = tester.getRect(reviewBadge);
    expect(
      (causeRect.center.dy - reviewRect.center.dy).abs(),
      lessThanOrEqualTo(4.0),
    );
    expect(reviewRect.top, greaterThanOrEqualTo(titleRect.bottom));
    // 没有共同说明时不出现提示槽。
    expect(find.byType(PactaInfoCallout), findsNothing);

    await repository.updateFailureExplanation(
      batchId: batchId,
      explanation: '共同说明：当天加班',
    );
    await tester.pumpWidget(page());
    await pumpPage(tester);
    expect(find.byType(PactaInfoCallout), findsOneWidget);
    expect(find.text('共同说明：当天加班'), findsOneWidget);
    expect(find.text('检查点说明'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('看板提示未回顾失败，标记已回顾后提示消失', (tester) async {
    const user = 'support';
    final tasks = LocalTaskRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    addTearDown(tree.dispose);
    final batchId = await createFailedBatch(tree);

    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = user,
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
        nationalFocusRepositoryFactory: (_) => tree,
      ),
    );
    await tester.pumpAndSettle();
    await pumpPage(tester);

    expect(find.text('1 组国策失败待回顾'), findsOneWidget);

    await tree.markFailureReviewed(batchId: batchId);
    await tester.pumpAndSettle();
    await pumpPage(tester);

    expect(find.text('1 组国策失败待回顾'), findsNothing);
    expect(
      (await tree.getFailures()).every((failure) => failure.isReviewed),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('看板提示直接打开失败记录页，返回后保持同一记录上下文', (tester) async {
    const user = 'support';
    final tasks = LocalTaskRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: user,
      now: () => now,
    );
    addTearDown(tree.dispose);
    await createFailedBatch(tree);

    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = user,
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
        nationalFocusRepositoryFactory: (_) => tree,
      ),
    );
    await tester.pumpAndSettle();
    await pumpPage(tester);

    final hint = find.text('1 组国策失败待回顾');
    expect(hint, findsOneWidget);
    await tester.tap(hint);
    await tester.pumpAndSettle();
    await pumpPage(tester);

    // 直达记录页，而不是只把主导航切到国策树。
    expect(find.byType(NationalFocusFailureHistoryPage), findsOneWidget);
    expect(find.text('国策失败记录'), findsOneWidget);
    expect(find.byType(BoardPage), findsNothing);

    // 沿用 10 号的冻结树二级页。
    await tester.tap(find.textContaining('2 个节点'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('查看当时树'));
    await tester.pumpAndSettle();
    expect(find.text('当时树（只读）'), findsOneWidget);

    // 返回后仍是同一条记录上下文，可直接标记回顾。
    await tester.tap(
      find.byKey(const ValueKey('national-focus-failure-tree-back')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NationalFocusFailureHistoryPage), findsOneWidget);
    expect(find.textContaining('2 个节点'), findsOneWidget);
    expect(find.text('标记已回顾'), findsOneWidget);

    await tester.tap(find.text('标记已回顾'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已回顾'), findsWidgets);
    expect(
      (await tree.getFailures()).every((failure) => failure.isReviewed),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('主动熄灭无共同说明时显示原因未填写，有共同说明或独立原因时按需展示', (tester) async {
    final noReasonCard = await repository.createCard(
      const NationalFocusCardDraft(
        name: '早起卡',
        triggerCondition: '闹钟响',
        action: '立刻起床',
      ),
    );
    final customReasonCard = await repository.createCard(
      const NationalFocusCardDraft(
        name: '夜跑卡',
        triggerCondition: '晚饭后',
        action: '跑步三公里',
      ),
    );
    await repository.placeCard(cardId: noReasonCard.id, parentId: null);
    await repository.placeCard(cardId: customReasonCard.id, parentId: null);
    await repository.lightCard(noReasonCard.id);
    await repository.lightCard(customReasonCard.id);
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
    await repository.extinguishCard(cardId: noReasonCard.id);
    await repository.extinguishCard(
      cardId: customReasonCard.id,
      failureReason: '下雨取消',
    );
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();
    final batchId = (await repository.getFailures())
        .firstWhere((failure) => failure.cardId == noReasonCard.id)
        .batchId;

    Widget page() => MaterialApp(
      key: UniqueKey(),
      home: NationalFocusFailureHistoryPage(
        repository: repository,
        displayTimeZoneId: 'UTC',
      ),
    );
    await tester.pumpWidget(page());
    await pumpPage(tester);

    expect(find.textContaining('原因未填写'), findsOneWidget);
    expect(find.textContaining('下雨取消'), findsWidgets);

    await repository.updateFailureExplanation(
      batchId: batchId,
      explanation: '当天集体调整作息',
    );
    await tester.pumpWidget(page());
    await pumpPage(tester);
    expect(find.textContaining('原因未填写'), findsNothing);
    expect(find.text('当天集体调整作息'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('360dp 下批次卡底部双键同排平衡，补充说明收进右上角更多菜单', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final batchId = await createFailedBatch(repository);
    await tester.pumpWidget(
      MaterialApp(
        home: NationalFocusFailureHistoryPage(
          repository: repository,
          displayTimeZoneId: 'UTC',
        ),
      ),
    );
    await pumpPage(tester);

    expect(find.text('补充说明'), findsNothing);
    final openTree = find.text('查看当时树');
    final markReviewed = find.byKey(
      const ValueKey('national-focus-mark-reviewed'),
    );
    expect(openTree, findsOneWidget);
    expect(markReviewed, findsOneWidget);
    expect(tester.widget<Widget>(markReviewed), isA<FilledButton>());

    final treeRect = tester.getRect(openTree);
    final reviewRect = tester.getRect(markReviewed);
    expect(
      (treeRect.center.dy - reviewRect.center.dy).abs(),
      lessThanOrEqualTo(4.0),
      reason: '360dp 下查看当时树与标记已回顾应落在同一行',
    );
    expect(reviewRect.left, greaterThan(treeRect.right));

    final menuButton = find.byKey(
      ValueKey('national-focus-failure-batch-menu-$batchId'),
    );
    expect(menuButton, findsOneWidget);
    final cardRect = tester.getRect(
      find.byKey(ValueKey('national-focus-failure-batch-$batchId')),
    );
    final menuRect = tester.getRect(menuButton);
    expect(menuRect.top, lessThan(cardRect.top + 60));
    expect(menuRect.right, greaterThan(cardRect.right - 60));

    await tester.tap(menuButton);
    await tester.pumpAndSettle();
    expect(find.text('补充说明'), findsOneWidget);
    await tester.tap(find.text('补充说明'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '周三临时开会');
    await tester.tap(find.text('保存'));
    await pumpPage(tester);
    expect(find.text('周三临时开会'), findsOneWidget);

    await tester.tap(menuButton);
    await tester.pumpAndSettle();
    expect(find.text('编辑共同说明'), findsOneWidget);
    // Dismiss popup menu by tapping outside.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(markReviewed);
    await pumpPage(tester);
    expect(markReviewed, findsNothing);
    expect(openTree, findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('超过 3 个失败节点默认折叠其余节点并支持展开收起', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await createFailedBatch(repository, nodes: 5);
    await tester.pumpWidget(
      MaterialApp(
        home: NationalFocusFailureHistoryPage(
          repository: repository,
          displayTimeZoneId: 'UTC',
        ),
      ),
    );
    await pumpPage(tester);

    expect(find.byType(NationalFocusCardIconWell), findsNWidgets(3));
    expect(find.text('展开其余 2 个节点'), findsOneWidget);
    expect(find.text('查看当时树'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('national-focus-mark-reviewed')),
      findsOneWidget,
    );
    expect(tester.getRect(find.text('查看当时树')).bottom, lessThanOrEqualTo(800));

    await tester.tap(find.text('展开其余 2 个节点'));
    await tester.pumpAndSettle();
    expect(find.byType(NationalFocusCardIconWell), findsNWidgets(5));
    expect(find.text('收起'), findsOneWidget);

    await tester.tap(find.text('收起'));
    await tester.pumpAndSettle();
    expect(find.byType(NationalFocusCardIconWell), findsNWidgets(3));
    expect(find.text('展开其余 2 个节点'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('删除整批失败记录需二次确认：取消保留，确认后只清理失败历史', (tester) async {
    final batchId = await createFailedBatch(repository);
    final failuresBefore = await repository.getFailures();
    final cardBefore = await repository.getCard(failuresBefore.first.cardId);
    await tester.pumpWidget(
      MaterialApp(
        home: NationalFocusFailureHistoryPage(
          repository: repository,
          displayTimeZoneId: 'UTC',
        ),
      ),
    );
    await pumpPage(tester);
    expect(find.textContaining('2 个节点'), findsOneWidget);

    Future<void> openDeleteAction() async {
      await tester.tap(
        find.byKey(ValueKey('national-focus-failure-batch-menu-$batchId')),
      );
      await tester.pumpAndSettle();
      final deleteAction = find.text('删除整批失败记录');
      expect(deleteAction, findsOneWidget);
      final item = tester.widget<MenuItemButton>(
        find.ancestor(of: deleteAction, matching: find.byType(MenuItemButton)),
      );
      expect(
        item.style?.foregroundColor?.resolve(<WidgetState>{}),
        Theme.of(tester.element(deleteAction)).colorScheme.error,
        reason: '整批删除是危险项，走菜单错误色',
      );
      await tester.tap(deleteAction);
      await tester.pumpAndSettle();
    }

    await openDeleteAction();
    expect(find.text('删除整批失败记录？'), findsOneWidget);
    expect(find.textContaining('不会回滚'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await repository.getFailures(), hasLength(2));
    expect(find.textContaining('2 个节点'), findsOneWidget);

    await openDeleteAction();
    await tester.tap(
      find.byKey(const ValueKey('national-focus-failure-delete-batch-confirm')),
    );
    await pumpPage(tester);
    expect(await repository.getFailures(), isEmpty);
    expect(find.text('还没有记录'), findsOneWidget);
    expect(find.text('还没有国策失败记录'), findsOneWidget);

    // 只清理失败历史：已结算的连续、成功日与点亮状态一律保留。
    final cardAfter = await repository.getCard(cardBefore.id);
    expect(cardAfter.state, cardBefore.state);
    expect(cardAfter.successfulDays, cardBefore.successfulDays);
    expect(cardAfter.currentConsecutiveDays, cardBefore.currentConsecutiveDays);
    expect(cardAfter.bestConsecutiveDays, cardBefore.bestConsecutiveDays);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
