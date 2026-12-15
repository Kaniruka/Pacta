import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pacta/src/national_focus/national_focus_group_members_page.dart';
import 'package:pacta/src/national_focus/national_focus_icons.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_tree_page.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/theme/pacta_theme.dart';
import 'package:pacta/src/ui/pacta_sheet_option_tile.dart';

import '../support/national_focus_toolbar.dart';

/// Issue #115 / Ticket 03：国策组界面、失败树容器与机械护栏。
///
/// 覆盖：简洁/详细视图中的组容器、新建组、升级为国策组、加入已熄灭成员
/// 的两条路径（含级联确认）、移出成员被挡住与最后一个成员解散、解散组、
/// 整支移库、卡片组归因、历史失败树的冻结组，以及窄屏 2.0x 与宽屏双主题
/// 无溢出。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;
  var now = DateTime.utc(2026, 9, 25, 19, 59);

  setUp(() {
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'group-ui-user',
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  /// 国策树页带 1 分钟结算定时器：这里只做有界 pump，绝不用
  /// `pumpAndSettle`（周期定时器会让它永远等不到"静止"）。
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// 点按后推进若干帧（弹层入场、对话框、snackbar 都在这几帧里完成）。
  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// 每个用例结束时显式卸载：drift 的查询流在取消时会排一个零延迟定时器，
  /// 必须由一次 pump 消化掉，否则 teardown 会报 pending timer。
  /// 国策树页带 1 分钟结算定时器，且 drift 查询流在取消时会排一个零延迟
  /// 定时器：每个用例结束必须显式卸载并 pump 一次，否则 teardown 会报
  /// "A Timer is still pending"。所以这里统一用 treeTest 包一层。
  void treeTest(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
    });
  }

  Future<void> pumpTree(
    WidgetTester tester, {
    Size size = const Size(390, 900),
    Brightness brightness = Brightness.light,
    double textScale = 1,
    Duration? deviceOffsetOverride,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: pactaTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: NationalFocusTreePage(
            repository: repository,
            deviceOffsetOverride: deviceOffsetOverride,
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<NationalFocusCard> newCard(String name) => repository.createCard(
    NationalFocusCardDraft(name: name, action: '执行 $name'),
  );

  Future<NationalFocusCard> placedCard(String name, {String? parentId}) async {
    final card = await newCard(name);
    await repository.placeCard(cardId: card.id, parentId: parentId);
    return card;
  }

  Future<NationalFocusGroup> makeGroup(
    List<NationalFocusCard> members, {
    String name = '晨间习惯',
    int allowedFailures = 1,
    String? parentId,
    String? parentGroupId,
  }) => repository.createGroup(
    draft: NationalFocusGroupDraft(
      name: name,
      allowedFailures: allowedFailures,
    ),
    memberCardIds: [for (final card in members) card.id],
    parentCardId: parentId,
    parentGroupId: parentGroupId,
  );

  Future<void> lightAll(Iterable<NationalFocusCard> cards) async {
    for (final card in cards) {
      await repository.lightCard(card.id);
    }
  }

  /// 卡片库里的一张已熄灭卡片：先放进树点亮，再熄灭，最后整支移入卡片库。
  ///
  /// 目标状态只能这样拿到——点亮要求卡片在树中，而直接建卡是「待今日确认」。
  Future<NationalFocusCard> libraryExtinguishedCard(String name) async {
    final card = await newCard(name);
    await repository.placeCard(cardId: card.id, parentId: null);
    await repository.lightCard(card.id);
    await repository.extinguishCard(cardId: card.id);
    await repository.moveCardToLibrary(card.id);
    final stored = await repository.getCard(card.id);
    expect(stored.isInLibrary, isTrue);
    expect(stored.state, NationalFocusCardState.extinguished);
    return stored;
  }

  group('组容器渲染', () {
    treeTest('简洁视图把成员收进轻量组框，组头显示小圆标、名称与单枚进度徽标', (tester) async {
      final first = await placedCard('晨间阅读');
      final second = await placedCard('晨间拉伸');
      final group = await makeGroup([first, second], allowedFailures: 1);
      await lightAll([first, second]);

      await pumpTree(tester);

      final groupFinder = find.byKey(
        ValueKey('national-focus-group-${group.id}'),
      );
      expect(groupFinder, findsOneWidget);
      expect(find.text('晨间习惯'), findsWidgets);
      expect(
        find.descendant(
          of: groupFinder,
          matching: find.byKey(
            const ValueKey('national-focus-group-count-pill'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: groupFinder, matching: find.text('2/2')),
        findsOneWidget,
      );
      // 组内成员仍是独立可点节点。
      expect(
        find.byKey(ValueKey('national-focus-node-${first.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('national-focus-node-${second.id}')),
        findsOneWidget,
      );
      // 组头没有手动点亮按钮。
      expect(find.text('点亮国策组'), findsNothing);
    });

    treeTest('详细视图同样渲染组框且成员卡片保留详细结构', (tester) async {
      final first = await placedCard('晨间阅读');
      final second = await placedCard('晨间拉伸');
      // 容错 0 项时 minRequired = 2：1 点亮 + 1 待确认 → 组派生为待确认。
      // 待今日确认只能在跨检查点后出现，所以先点亮再推进一天。
      final group = await makeGroup([first, second], allowedFailures: 0);
      await lightAll([first, second]);
      now = DateTime.utc(2026, 9, 25, 20);
      await repository.settleDueCheckpoints();
      await repository.lightCard(first.id);

      await pumpTree(tester);
      await tapNationalFocusTool(
        tester,
        nationalFocusViewToggleKey,
        settle: () => settle(tester),
      );

      expect(
        find.byKey(ValueKey('national-focus-group-${group.id}')),
        findsOneWidget,
      );
      expect(find.text('1/2 点亮'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('national-focus-group-state-pill')),
        findsOneWidget,
      );
      expect(find.text('待确认'), findsWidgets);
    });

    treeTest('组超出容错时组头显示已熄灭而不是逐成员提示', (tester) async {
      final first = await placedCard('晨间阅读');
      final second = await placedCard('晨间拉伸');
      final group = await makeGroup([first, second], allowedFailures: 0);
      await repository.extinguishCard(cardId: first.id);

      await pumpTree(tester);
      await tapNationalFocusTool(
        tester,
        nationalFocusViewToggleKey,
        settle: () => settle(tester),
      );

      expect(find.text('已熄灭'), findsWidgets);
      expect(find.text('需全亮'), findsWidgets);
      expect(
        find.byKey(ValueKey('national-focus-group-${group.id}')),
        findsOneWidget,
      );
    });

    treeTest('组挂在卡片下时，组框渲染在该卡片的下游分支里', (tester) async {
      final parent = await placedCard('父节点');
      final memberA = await placedCard('成员 A');
      final memberB = await placedCard('成员 B');
      final group = await makeGroup([memberA, memberB], parentId: parent.id);

      await pumpTree(tester);

      expect(
        find.byKey(ValueKey('national-focus-node-${parent.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('national-focus-group-${group.id}')),
        findsOneWidget,
      );
    });
  });

  group('新建与升级', () {
    treeTest('工具栏新建国策组可选中成员并落库', (tester) async {
      final first = await placedCard('晨间阅读');
      final second = await placedCard('晨间拉伸');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-group-option')),
      );

      expect(find.text('新建国策组'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('national-focus-group-name-field')),
        '晨间组合',
      );
      await tester.pump();
      // 成员选择在二级弹层里完成。
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-members-field')),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-member-option-${first.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-member-option-${second.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-member-picker-confirm'),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('national-focus-group-submit')),
      );
      await settle(tester);

      final groups = await repository.getTreeGroups();
      expect(groups, hasLength(1));
      expect(groups.single.name, '晨间组合');
      expect(groups.single.allowedFailures, 1);
      expect(
        find.byKey(ValueKey('national-focus-group-${groups.single.id}')),
        findsOneWidget,
      );
    });

    treeTest('独立卡片可升级为国策组，卡片成为第一名成员', (tester) async {
      final parent = await placedCard('带下游的卡片');
      await placedCard('下游节点', parentId: parent.id);
      final sibling = await placedCard('同层成员');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${parent.id}')),
      );
      await tapAndSettle(tester, find.text('升级为国策组'));

      expect(
        find.byKey(const ValueKey('national-focus-upgrade-group-name')),
        findsOneWidget,
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-upgrade-group-submit')),
      );
      await settle(tester);

      final groups = await repository.getTreeGroups();
      expect(groups, hasLength(1));
      expect(groups.single.name, '带下游的卡片');
      final card = await repository.getCard(parent.id);
      expect(card.groupId, groups.single.id);
      expect(
        find.byKey(ValueKey('national-focus-group-${groups.single.id}')),
        findsOneWidget,
      );
      expect(sibling.groupId, isNull);
    });

    treeTest('组成员的面板隐藏不可用的结构操作，并保留所属组与移出入口', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second]);

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${first.id}')),
      );

      expect(
        find.byKey(const ValueKey('national-focus-member-group-chip')),
        findsOneWidget,
      );
      expect(find.textContaining('属于「${group.name}」'), findsWidgets);
      expect(find.text('查看所属国策组'), findsOneWidget);
      expect(find.text('移出当前国策组'), findsOneWidget);
      expect(find.text('移入卡片库'), findsOneWidget);
      expect(find.text('添加子节点'), findsNothing);
      expect(find.text('调整树中位置'), findsNothing);
      expect(find.text('升级为国策组'), findsNothing);
    });
  });

  group('成员增减与容错', () {
    treeTest('加入已熄灭卡片并立即点亮会直接变成已点亮成员', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second]);
      await lightAll([first, second]);
      final library = await libraryExtinguishedCard('库里熄灭的卡片');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-manage-members-action'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-action')),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-add-member-${library.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-light-now')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-submit')),
      );
      await settle(tester);

      final updated = await repository.getCard(library.id);
      expect(updated.groupId, group.id);
      expect(updated.state, NationalFocusCardState.lit);
      expect(find.text('3/3 点亮'), findsOneWidget);
    });

    treeTest('上级待确认时添加已熄灭成员保留熄灭态并提示原因', (tester) async {
      final root = await placedCard('根卡');
      final member = await placedCard('成员一');
      final group = await repository.createGroup(
        draft: NationalFocusGroupDraft(name: '晨间组', allowedFailures: 0),
        memberCardIds: [member.id],
        parentCardId: root.id,
      );
      await lightAll([root, member]);
      now = DateTime.utc(2026, 9, 25, 20);
      await repository.settleDueCheckpoints();
      final library = await libraryExtinguishedCard('库里熄灭卡');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-manage-members-action'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-action')),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-add-member-${library.id}')),
      );

      expect(
        find.byKey(const ValueKey('national-focus-group-add-member-light-now')),
        findsNothing,
      );
      expect(find.text('上级节点待今日确认期间不能点亮组成员，这些卡片会保留熄灭态加入。'), findsOneWidget);
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-submit')),
      );
      await settle(tester);

      final added = await repository.getCard(library.id);
      expect(added.groupId, group.id);
      expect(added.state, NationalFocusCardState.extinguished);
    });

    treeTest('加入但暂不点亮触发下游级联时弹出确认并可继续', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second], allowedFailures: 0);
      await lightAll([first, second]);
      final downstream = await placedCard('下游节点', parentId: null);
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await repository.lightCard(downstream.id);
      final library = await libraryExtinguishedCard('库里熄灭的卡片');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-manage-members-action'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-action')),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-add-member-${library.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-add-member-keep-unlit'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-add-member-submit')),
      );

      // 仓储抛出级联确认信号后，界面必须给出唯一确认出口。
      expect(find.text('会连带熄灭下游节点'), findsOneWidget);
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-cascade-confirm')),
      );
      await settle(tester);

      final updated = await repository.getCard(library.id);
      expect(updated.groupId, group.id);
      expect(updated.state, NationalFocusCardState.extinguished);
      final cascaded = await repository.getCard(downstream.id);
      expect(cascaded.state, NationalFocusCardState.extinguished);
      expect(cascaded.cascadeSourceGroupId, group.id);
    });

    treeTest('移出成员被点亮下游挡住时给出可执行错误说明', (tester) async {
      // 三名成员、容错 2 项：组靠第一名点亮的成员维持达标，另两名已熄灭。
      // 移走唯一亮着的成员后剩下两名全熄灭，容错收敛到 1 项，组必然熄灭；
      // 而组下还挂着已点亮的下游，仓储必须挡住这次移除。
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final third = await placedCard('成员三');
      final group = await makeGroup([first, second, third], allowedFailures: 2);
      await lightAll([first, second, third]);
      await repository.extinguishCard(cardId: second.id);
      await repository.extinguishCard(cardId: third.id);
      final downstream = await placedCard('下游节点');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await repository.lightCard(downstream.id);

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-manage-members-action'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-remove-member-${first.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-remove-member-stay')),
      );

      expect(find.text('这次改动没有生效'), findsOneWidget);
      expect(find.textContaining('会熄灭并连带熄灭下游节点'), findsOneWidget);
      expect(find.textContaining('可以先熄灭下游节点'), findsOneWidget);
      await tapAndSettle(tester, find.text('知道了'));

      // 结构未改动。
      final stillInGroup = await repository.getCard(first.id);
      expect(stillInGroup.groupId, group.id);
    });

    treeTest('移除最后一个成员时整组解散且成员上移', (tester) async {
      final only = await placedCard('唯一成员');
      final group = await makeGroup([only]);

      await pumpTree(tester);
      expect(
        find.byKey(ValueKey('national-focus-group-${group.id}')),
        findsOneWidget,
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-manage-members-action'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-remove-member-${only.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-remove-member-stay')),
      );
      await settle(tester);

      expect(await repository.getTreeGroups(), isEmpty);
      final card = await repository.getCard(only.id);
      expect(card.groupId, isNull);
      expect(card.isInTree, isTrue);
      expect(
        find.byKey(ValueKey('national-focus-node-${only.id}')),
        findsOneWidget,
      );
    });

    treeTest('解散国策组把成员无损上移到组原来的父节点', (tester) async {
      final parent = await placedCard('父卡片');
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second], parentId: parent.id);

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-disband-action')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-disband-confirm')),
      );
      await settle(tester);

      expect(await repository.getTreeGroups(), isEmpty);
      for (final card in [first, second]) {
        final reloaded = await repository.getCard(card.id);
        expect(reloaded.groupId, isNull);
        expect(reloaded.parentId, parent.id);
        expect(reloaded.state, card.state);
      }
    });

    treeTest('整支移入卡片库会带走组、成员与组外下游', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second]);
      final downstream = await placedCard('下游节点');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-move-branch-action')),
      );
      expect(find.text('整支移入卡片库？'), findsOneWidget);
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-move-branch-confirm')),
      );
      await settle(tester);

      expect(await repository.getTreeGroups(), isEmpty);
      expect(await repository.getTreeCards(), isEmpty);
      final library = await repository.getLibraryCards();
      expect(library.map((card) => card.id).toSet(), {
        first.id,
        second.id,
        downstream.id,
      });
    });
  });

  group('组归因', () {
    treeTest('卡片详情显示受国策组连带熄灭', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second], allowedFailures: 0);
      await lightAll([first, second]);
      final downstream = await placedCard('下游节点');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await repository.lightCard(downstream.id);
      // 让组超出容错：熄灭两名成员。
      await repository.extinguishCard(cardId: first.id);
      await repository.extinguishCard(cardId: second.id);
      final cascaded = await repository.getCard(downstream.id);
      expect(cascaded.cascadeSourceGroupId, group.id);

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${downstream.id}')),
      );
      await tapAndSettle(tester, find.text('查看详情'));

      expect(find.textContaining('受国策组「${group.name}」连带熄灭'), findsOneWidget);
    });
  });

  group('历史失败树的冻结组', () {
    NationalFocusCardSnapshot snapshot({
      required String id,
      required String name,
      String? groupId,
      String? parentGroupId,
      String? cascadeSourceGroupId,
      NationalFocusCardState state = NationalFocusCardState.extinguished,
    }) => NationalFocusCardSnapshot(
      id: id,
      name: name,
      triggerCondition: name,
      action: '执行 $name',
      isInTree: true,
      state: state,
      successfulDays: 0,
      currentConsecutiveDays: 0,
      bestConsecutiveDays: 0,
      maintenanceCycleStarted: true,
      createdAt: DateTime.utc(2026, 10, 1),
      updatedAt: DateTime.utc(2026, 11, 15),
      groupId: groupId,
      parentGroupId: parentGroupId,
      cascadeSourceGroupId: cascadeSourceGroupId,
    );

    treeTest('历史树渲染冻结组容器与组归因文案', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final group = NationalFocusGroup(
        id: 'group-1',
        name: '晨间习惯',
        parentCardId: null,
        parentGroupId: null,
        allowedFailures: 0,
        createdAt: DateTime.utc(2026, 10, 1),
        updatedAt: DateTime.utc(2026, 11, 15),
      );
      final failure = NationalFocusFailure(
        id: 'failure-1',
        batchId: 'batch-1',
        cardId: 'member-a',
        checkpointAt: DateTime.utc(2026, 11, 15, 4),
        cause: NationalFocusFailureCause.missedConfirmation,
        failureReason: '未完成今日确认',
        sharedExplanation: null,
        treeSnapshot: [
          snapshot(id: 'member-a', name: '晨间阅读', groupId: 'group-1'),
          snapshot(id: 'member-b', name: '晨间拉伸', groupId: 'group-1'),
          snapshot(
            id: 'downstream',
            name: '下游节点',
            parentGroupId: 'group-1',
            cascadeSourceGroupId: 'group-1',
          ),
        ],
        treeGroups: [group],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: pactaTheme(Brightness.light),
          home: NationalFocusFailureTreePage(
            failure: failure,
            checkpointLabel: '2026-11-15 12:00',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('national-focus-history-group-group-1')),
        findsOneWidget,
      );
      expect(find.text('晨间习惯'), findsWidgets);
      expect(find.text('0/2 点亮'), findsOneWidget);
      expect(find.text('需全亮'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('national-focus-history-node-member-a')),
        findsOneWidget,
      );

      await tapAndSettle(tester, find.text('下游节点'));
      expect(find.textContaining('受国策组「晨间习惯」连带熄灭'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('放置模式与文案护栏', () {
    treeTest('放置模式下可把卡片挂到国策组，组头承担选择入口', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second]);
      final movable = await placedCard('待放置卡片');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${movable.id}')),
      );
      await tapAndSettle(tester, find.text('调整树中位置'));

      // 放置横幅出现，组成员不能被选作父节点，组头才是入口。
      expect(find.textContaining('为「待放置卡片」选择位置'), findsOneWidget);
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-header-${group.id}')),
      );
      await settle(tester);

      final placed = await repository.getCard(movable.id);
      expect(placed.parentGroupId, group.id);
      expect(placed.parentId, isNull);
    });

    treeTest('组头文案不含中圆点拼接，只用独立胶囊与自然中文', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      await makeGroup([first, second], allowedFailures: 1);

      await pumpTree(tester);

      // 取下组头与组操作弹层里所有 Text 的内容，逐条断言没有「·」。
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data ?? '')
          .toList(growable: false);
      expect(texts, isNotEmpty);
      expect(
        texts.where((text) => text.contains('·')),
        isEmpty,
        reason: '组头与胶囊不得用中圆点拼接并列字段',
      );
    });
  });

  group('窄屏与宽屏、亮暗主题无溢出', () {
    for (final size in const [Size(360, 780), Size(1280, 800)]) {
      for (final brightness in Brightness.values) {
        treeTest('组树 $size $brightness 2.0x 无溢出', (tester) async {
          final first = await placedCard('晨间阅读并复盘昨天没有做完的三件事');
          final second = await placedCard('晨间拉伸');
          final third = await placedCard('晨间日记');
          final group = await makeGroup(
            [first, second, third],
            name: '晨间习惯组',
            allowedFailures: 1,
          );
          await lightAll([first]);

          await pumpTree(
            tester,
            size: size,
            brightness: brightness,
            textScale: 2,
          );

          expect(
            find.byKey(ValueKey('national-focus-group-${group.id}')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          // 组框落在视口内：画布的 Transform 会把内容缩放居中，画布自身
          // 的 RenderBox 是场景坐标，不能用它当边界，只能对屏幕宽高判定。
          final groupRect = tester.getRect(
            find.byKey(ValueKey('national-focus-group-${group.id}')),
          );
          expect(groupRect.left, greaterThanOrEqualTo(-1));
          expect(groupRect.right, lessThanOrEqualTo(size.width + 1));
        });
      }
    }

    treeTest('工具栏在 360 宽 2.0x 下不溢出且新建组入口可见', (tester) async {
      final first = await placedCard('成员一');
      await placedCard('成员二');
      await makeGroup([first]);

      await pumpTree(tester, size: const Size(360, 780), textScale: 2);

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('national-focus-create-menu')),
        findsOneWidget,
      );
      final gutter = PactaSpacing.gutterFor(360);
      expect(
        find.byKey(const ValueKey('national-focus-status-pill')),
        findsNothing,
      );
      final group = tester.getRect(
        find.byKey(
          ValueKey(
            'national-focus-group-${(await repository.getTreeGroups()).single.id}',
          ),
        ),
      );
      expect(group.left - gutter, greaterThanOrEqualTo(-1));
    });
  });

  group('国策组 UI 打磨回归', () {
    for (final size in const [Size(360, 780), Size(390, 844), Size(411, 891)]) {
      for (final brightness in Brightness.values) {
        treeTest('底部横排工具胶囊在 $size $brightness 下收窄为三入口短胶囊，其余入口收进更多菜单', (
          tester,
        ) async {
          await placedCard('占位卡片');
          await pumpTree(
            tester,
            size: size,
            brightness: brightness,
            deviceOffsetOverride: const Duration(hours: 8),
          );

          expect(
            find.byKey(const ValueKey('national-focus-status-pill')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('national-focus-checkpoint-summary')),
            findsNothing,
            reason: '每日结算时间属于潜规则，不在画布顶栏常驻展示',
          );

          final dockFinder = find.byKey(
            const ValueKey('national-focus-tool-dock'),
          );
          expect(dockFinder, findsOneWidget);
          final dockRect = tester.getRect(dockFinder);
          expect(dockRect.center.dx, closeTo(size.width / 2, 0.5));
          expect(
            dockRect.bottom,
            closeTo(size.height - PactaSpacing.md, 0.5),
            reason: '移动端工具胶囊悬浮在底缘上方',
          );
          expect(
            dockRect.width,
            lessThanOrEqualTo(200),
            reason: '工具胶囊收窄为轻盈短胶囊',
          );
          var previousRight = double.negativeInfinity;
          for (final key in const [
            'national-focus-more-menu',
            'national-focus-dock-fit',
            'national-focus-library-entry',
            'national-focus-create-menu',
          ]) {
            final rect = tester.getRect(find.byKey(ValueKey(key)));
            expect(
              rect.width,
              greaterThanOrEqualTo(44),
              reason: '$key 至少 44dp 宽',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(44),
              reason: '$key 至少 44dp 高',
            );
            expect(
              rect.center.dy,
              closeTo(dockRect.center.dy, 0.5),
              reason: '$key 与工具胶囊同一水平轴',
            );
            expect(
              rect.left,
              greaterThanOrEqualTo(previousRight - 0.5),
              reason: '$key 按固定顺序横向排列',
            );
            previousRight = rect.right;
          }
          for (final key in const [
            'national-focus-view-toggle',
            'national-focus-failures-entry',
            'national-focus-immersive-toggle',
          ]) {
            expect(
              find.byKey(ValueKey(key)),
              findsNothing,
              reason: '$key 收进更多菜单后才出现',
            );
          }
          await openNationalFocusMoreMenu(tester, settle: () => settle(tester));
          var previousBottom = double.negativeInfinity;
          for (final key in const [
            'national-focus-view-toggle',
            'national-focus-immersive-toggle',
            'national-focus-failures-entry',
          ]) {
            final rect = tester.getRect(find.byKey(ValueKey(key)));
            expect(
              rect.width,
              greaterThanOrEqualTo(44),
              reason: '$key 菜单项至少 44dp 宽',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(44),
              reason: '$key 菜单项至少 44dp 高',
            );
            expect(
              rect.top,
              greaterThanOrEqualTo(previousBottom - 0.5),
              reason: '$key 在菜单中纵向排列',
            );
            previousBottom = rect.bottom;
          }
          for (final label in const ['简约视图', '隐藏控件', '历史']) {
            expect(find.text(label), findsOneWidget);
          }
          await closeNationalFocusMoreMenu(
            tester,
            settle: () => settle(tester),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    treeTest('跨时区时也不在画布顶部展示每日结算状态胶囊', (tester) async {
      await placedCard('占位卡片');
      await pumpTree(
        tester,
        size: const Size(411, 891),
        brightness: Brightness.dark,
        deviceOffsetOverride: Duration.zero,
      );

      expect(
        find.byKey(const ValueKey('national-focus-checkpoint-summary')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('national-focus-status-pill')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    treeTest('移动端 + 菜单向上展开，完全不遮挡底部工具胶囊', (tester) async {
      await placedCard('占位卡片');

      await pumpTree(tester, size: const Size(360, 780));
      final dockRect = tester.getRect(
        find.byKey(const ValueKey('national-focus-tool-dock')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );

      final cardOption = find.byKey(
        const ValueKey('national-focus-create-card-option'),
      );
      final groupOption = find.byKey(
        const ValueKey('national-focus-create-group-option'),
      );
      expect(cardOption, findsOneWidget);
      expect(groupOption, findsOneWidget);
      final cardRect = tester.getRect(cardOption);
      final groupRect = tester.getRect(groupOption);
      final menuTop = cardRect.top < groupRect.top
          ? cardRect.top
          : groupRect.top;
      final menuBottom = cardRect.bottom > groupRect.bottom
          ? cardRect.bottom
          : groupRect.bottom;
      expect(menuTop, greaterThanOrEqualTo(0));
      expect(
        menuBottom,
        lessThanOrEqualTo(dockRect.top + 0.5),
        reason: '菜单完全展开在工具胶囊上方，绝不遮挡同排按钮',
      );
      // 菜单打开时底部四枚表层入口仍在原位且不被弹层覆盖。
      for (final key in const [
        'national-focus-more-menu',
        'national-focus-dock-fit',
        'national-focus-library-entry',
        'national-focus-create-menu',
      ]) {
        final rect = tester.getRect(find.byKey(ValueKey(key)));
        expect(rect.width, greaterThanOrEqualTo(44), reason: '$key 保持命中区');
      }
      expect(tester.takeException(), isNull);
    });

    treeTest('点击统一 + 入口可选择新建卡片并进入卡片编辑器', (tester) async {
      await placedCard('占位卡片');

      await pumpTree(tester);
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );

      expect(
        find.byKey(const ValueKey('national-focus-create-card-option')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('national-focus-create-group-option')),
        findsOneWidget,
      );

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-card-option')),
      );

      expect(find.byType(NationalFocusCardEditorPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    treeTest('新建国策组使用二级成员选择器并支持卡片库与国策树筛选回显', (tester) async {
      final libraryCard = await libraryExtinguishedCard('库内卡片');
      final treeCard = await placedCard('树上卡片');

      await pumpTree(tester, size: const Size(360, 780));
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-group-option')),
      );

      // 主弹窗保持紧凑居中对话框，不直接内嵌成员复选框列表。
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(CheckboxListTile),
        ),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(const ValueKey('national-focus-group-name-field')),
        '双来源组',
      );
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('national-focus-group-submit')),
            )
            .onPressed,
        isNull,
      );

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-members-field')),
      );
      expect(find.text('选择国策组成员'), findsOneWidget);
      expect(find.text('全部（2）'), findsOneWidget);
      expect(find.text('卡片库（1）'), findsOneWidget);
      expect(find.text('国策树（1）'), findsOneWidget);

      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-member-source-library'),
        ),
      );
      expect(
        find.byKey(
          ValueKey('national-focus-group-member-option-${libraryCard.id}'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          ValueKey('national-focus-group-member-option-${treeCard.id}'),
        ),
        findsNothing,
      );
      await tapAndSettle(
        tester,
        find.byKey(
          ValueKey('national-focus-group-member-option-${libraryCard.id}'),
        ),
      );

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-member-source-tree')),
      );
      expect(
        find.byKey(
          ValueKey('national-focus-group-member-option-${treeCard.id}'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          ValueKey('national-focus-group-member-option-${libraryCard.id}'),
        ),
        findsNothing,
      );
      await tapAndSettle(
        tester,
        find.byKey(
          ValueKey('national-focus-group-member-option-${treeCard.id}'),
        ),
      );

      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-member-picker-confirm'),
        ),
      );

      expect(find.textContaining('已选 2 张：'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('national-focus-group-submit')),
            )
            .onPressed,
        isNotNull,
      );

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-submit')),
      );
      final groups = await repository.getTreeGroups();
      expect(groups, hasLength(1));
      expect(groups.single.name, '双来源组');
      expect(
        (await repository.getCard(libraryCard.id)).groupId,
        groups.single.id,
      );
      expect((await repository.getCard(treeCard.id)).groupId, groups.single.id);
    });

    treeTest('容错说明完整换行不截断，且新建弹窗各表单控件高度一致', (tester) async {
      await placedCard('占位卡片');

      await pumpTree(tester, size: const Size(360, 780));
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-group-option')),
      );

      const helper = '0 表示需要全部成员点亮；最多允许成员数减一项熄灭。';
      expect(find.text(helper), findsOneWidget);
      final decorators = tester
          .widgetList<InputDecorator>(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(InputDecorator),
            ),
          )
          .toList();
      final toleranceDecorator = decorators.firstWhere(
        (d) => d.decoration.labelText == '容错项数',
      );
      expect(
        toleranceDecorator.decoration.helperMaxLines,
        greaterThanOrEqualTo(3),
      );

      // 无底部计数/说明行的控件（图标、父节点、成员）外框高度应一致。
      final iconHeight = tester
          .getSize(
            find.descendant(
              of: find.byKey(const ValueKey('national-focus-group-icon-field')),
              matching: find.byType(InputDecorator),
            ),
          )
          .height;
      final parentHeight = tester
          .getSize(
            find.descendant(
              of: find.byKey(
                const ValueKey('national-focus-group-parent-field'),
              ),
              matching: find.byType(InputDecorator),
            ),
          )
          .height;
      final membersHeight = tester
          .getSize(
            find.descendant(
              of: find.byKey(
                const ValueKey('national-focus-group-members-field'),
              ),
              matching: find.byType(InputDecorator),
            ),
          )
          .height;
      expect((parentHeight - iconHeight).abs(), lessThanOrEqualTo(4.0));
      expect((membersHeight - iconHeight).abs(), lessThanOrEqualTo(4.0));
      expect(tester.takeException(), isNull);
    });

    treeTest('升级为国策组先名称后图标、继承原图标并自动打开组详情抽屉', (tester) async {
      final customCard = await repository.createCard(
        const NationalFocusCardDraft(
          name: '深读卡片',
          action: '阅读 30 分钟',
          iconKey: 'lucide:book-open',
        ),
      );
      await repository.placeCard(cardId: customCard.id, parentId: null);
      final defaultCard = await placedCard('无图标卡片');

      await pumpTree(tester, size: const Size(360, 780));
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${defaultCard.id}')),
      );
      await tapAndSettle(tester, find.text('升级为国策组'));

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('national-focus-group-icon-field')),
          matching: find.text('默认'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Icon>(
              find
                  .descendant(
                    of: find.byKey(
                      const ValueKey('national-focus-group-icon-field'),
                    ),
                    matching: find.byType(Icon),
                  )
                  .first,
            )
            .icon,
        nationalFocusDefaultIcon,
      );
      await tapAndSettle(tester, find.text('取消'));

      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${customCard.id}')),
      );
      await tapAndSettle(tester, find.text('升级为国策组'));

      final nameRect = tester.getRect(
        find.byKey(const ValueKey('national-focus-upgrade-group-name')),
      );
      final iconRect = tester.getRect(
        find.byKey(const ValueKey('national-focus-group-icon-field')),
      );
      expect(nameRect.top, lessThan(iconRect.top));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('national-focus-group-icon-field')),
          matching: find.text('阅读'),
        ),
        findsOneWidget,
      );

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-upgrade-group-submit')),
      );

      // 升级成功后自动弹出新建国策组详情抽屉。
      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      expect(
        find.byKey(
          const ValueKey('national-focus-group-manage-members-action'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('深读卡片')),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    treeTest('组详情顶部胶囊精简且无孤行，仅在有待确认时显示待确认数量', (tester) async {
      final first = await placedCard('成员一');
      final second = await placedCard('成员二');
      final group = await makeGroup([first, second], allowedFailures: 0);
      await lightAll([first, second]);

      await pumpTree(tester, size: const Size(360, 780));
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );

      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      final statePill = find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('national-focus-group-state-pill')),
      );
      final countPill = find.descendant(
        of: sheet,
        matching: find.byKey(const ValueKey('national-focus-group-count-pill')),
      );
      final tolerancePill = find.descendant(
        of: sheet,
        matching: find.byKey(
          const ValueKey('national-focus-group-tolerance-pill'),
        ),
      );
      final pendingPill = find.descendant(
        of: sheet,
        matching: find.byKey(
          const ValueKey('national-focus-group-pending-pill'),
        ),
      );
      expect(statePill, findsOneWidget);
      expect(countPill, findsOneWidget);
      expect(tolerancePill, findsOneWidget);
      expect(pendingPill, findsNothing);
      expect(
        find.descendant(of: sheet, matching: find.textContaining('共 ')),
        findsNothing,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('待确认 0')),
        findsNothing,
      );
      expect(
        find.descendant(of: sheet, matching: find.textContaining('已熄灭 ')),
        findsNothing,
      );

      final stateRect = tester.getRect(statePill);
      final countRect = tester.getRect(countPill);
      final toleranceRect = tester.getRect(tolerancePill);
      expect(
        (countRect.center.dy - stateRect.center.dy).abs(),
        lessThanOrEqualTo(2.0),
      );
      expect(
        (toleranceRect.center.dy - stateRect.center.dy).abs(),
        lessThanOrEqualTo(2.0),
      );

      // 跨检查点后重亮一张卡，产生 1 张待确认成员时展示「待确认 1」。
      Navigator.of(tester.element(sheet)).pop();
      await settle(tester);
      now = DateTime.utc(2026, 9, 25, 20);
      await repository.settleDueCheckpoints();
      await repository.lightCard(first.id);
      await settle(tester);

      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      expect(pendingPill, findsOneWidget);
      expect(
        find.descendant(of: pendingPill, matching: find.text('待确认 1')),
        findsOneWidget,
      );
    });

    for (final brightness in Brightness.values) {
      treeTest('组详情 $brightness 下拆分成员管理页、修正暗色归档图标并区分高危操作', (tester) async {
        final first = await placedCard('成员甲');
        final second = await placedCard('成员乙');
        final group = await makeGroup([first, second]);
        await lightAll([first, second]);

        await pumpTree(
          tester,
          size: const Size(360, 780),
          brightness: brightness,
        );
        await tapAndSettle(
          tester,
          find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
        );

        final sheet = find.byType(BottomSheet);
        final colors = Theme.of(tester.element(sheet)).colorScheme;
        // Q1: 抽屉内不再平铺成员列表，改为紧凑的「管理成员」二级页入口。
        expect(
          find.descendant(
            of: sheet,
            matching: find.byKey(
              ValueKey('national-focus-group-member-row-${first.id}'),
            ),
          ),
          findsNothing,
        );
        expect(
          find.descendant(of: sheet, matching: find.text('2 名成员')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sheet, matching: find.byType(Divider)),
          findsNothing,
          reason: '紧凑四项抽屉不使用多余分割线',
        );

        final disband = find.byKey(
          const ValueKey('national-focus-group-disband-action'),
        );
        final disbandIcon = tester.widget<Icon>(
          find.descendant(of: disband, matching: find.byType(Icon)).first,
        );
        final disbandTitle = tester.widget<Text>(
          find.descendant(of: disband, matching: find.text('解散国策组')),
        );
        expect(disbandIcon.color, colors.error);
        expect(disbandTitle.style?.color, colors.error);

        // Q2: 非破坏性图标显式使用 onSurfaceVariant，且改为 LucideIcons.archive。
        final moveBranch = find.byKey(
          const ValueKey('national-focus-group-move-branch-action'),
        );
        final moveIcon = tester.widget<Icon>(
          find.descendant(of: moveBranch, matching: find.byType(Icon)).first,
        );
        expect(moveIcon.icon, LucideIcons.archive);
        expect(moveIcon.color, colors.onSurfaceVariant);

        for (final keyName in const [
          'national-focus-group-edit-action',
          'national-focus-group-manage-members-action',
          'national-focus-group-disband-action',
          'national-focus-group-move-branch-action',
        ]) {
          final tile = tester.widget<PactaSheetOptionTile>(
            find.descendant(
              of: find.byKey(ValueKey(keyName)),
              matching: find.byType(PactaSheetOptionTile),
            ),
          );
          expect(tile.subtitle, isNull, reason: '$keyName 保持单行清爽，不在菜单里堆解释');
        }

        // 进入二级「管理成员」页验证成员与「移出 / 添加成员」完整闭环。
        await tapAndSettle(
          tester,
          find.byKey(
            const ValueKey('national-focus-group-manage-members-action'),
          ),
        );
        expect(find.byType(NationalFocusGroupMembersPage), findsOneWidget);
        expect(find.text('成员（2）'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('national-focus-group-add-member-action')),
          findsOneWidget,
        );
        final removeButton = find.byKey(
          ValueKey('national-focus-group-remove-member-${first.id}'),
        );
        expect(tester.widget<TextButton>(removeButton), isNotNull);
        expect(
          find.descendant(of: removeButton, matching: find.text('移出')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    treeTest('上拉抽屉顶部避让状态栏限制最大高度，单卡菜单精简单行并统一移库图标', (tester) async {
      final memberA = await repository.createCard(
        const NationalFocusCardDraft(
          name: '长规则成员',
          action: '这是一段足够长的规则描述，用于验证即使卡片正文占满多行，上拉抽屉依然会与顶部状态栏保持清晰的遮罩间距并在内部滚动。',
        ),
      );
      await repository.placeCard(cardId: memberA.id, parentId: null);
      final memberB = await placedCard('成员B');
      final group = await makeGroup([memberA, memberB]);
      for (var i = 1; i <= 10; i++) {
        await libraryExtinguishedCard('候选卡 $i');
      }

      tester.view.padding = const FakeViewPadding(top: 40, bottom: 24);
      addTearDown(tester.view.resetPadding);
      await pumpTree(tester, size: const Size(390, 844));

      // 1) 卡片操作抽屉：顶部严格低于状态栏（>= 40 + 40dp），菜单单行且移库图标统一。
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-node-${memberA.id}')),
      );
      final nodeSheet = find.byType(BottomSheet);
      expect(nodeSheet, findsOneWidget);
      expect(tester.getRect(nodeSheet).top, greaterThanOrEqualTo(80));
      for (final label in const ['查看详情', '查看所属国策组', '移出当前国策组', '移入卡片库']) {
        final tile = tester.widget<PactaSheetOptionTile>(
          find.descendant(
            of: nodeSheet,
            matching: find.widgetWithText(PactaSheetOptionTile, label),
          ),
        );
        expect(tile.subtitle, isNull, reason: '卡片抽屉选项「$label」不带冗余副标题');
      }
      final moveCardTile = find.descendant(
        of: nodeSheet,
        matching: find.widgetWithText(PactaSheetOptionTile, '移入卡片库'),
      );
      final moveCardIcon = tester.widget<Icon>(
        find.descendant(of: moveCardTile, matching: find.byType(Icon)).first,
      );
      final sheetColors = Theme.of(tester.element(nodeSheet)).colorScheme;
      expect(moveCardIcon.icon, LucideIcons.archive);
      expect(moveCardIcon.color, sheetColors.onSurfaceVariant);

      // 2) 点进所属国策组抽屉：同样避开状态栏并限制高度。
      await tapAndSettle(tester, find.text('查看所属国策组'));
      final groupSheet = find.byType(BottomSheet);
      expect(groupSheet, findsOneWidget);
      expect(tester.getRect(groupSheet).top, greaterThanOrEqualTo(80));

      Navigator.of(tester.element(groupSheet)).pop();
      await settle(tester);

      // 3) 成员选择器（10 张库卡长列表）：同样限制高度、避开状态栏且空选态禁用确认。
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-group-option')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-members-field')),
      );
      final pickerSheet = find.byType(BottomSheet);
      expect(pickerSheet, findsOneWidget);
      expect(tester.getRect(pickerSheet).top, greaterThanOrEqualTo(80));

      final confirmButton = find.byKey(
        const ValueKey('national-focus-group-member-picker-confirm'),
      );
      expect(find.text('确认（已选 0 张）'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

      final firstCheckbox = find
          .descendant(
            of: pickerSheet,
            matching: find.byType(PactaSheetCheckbox),
          )
          .first;
      await tapAndSettle(tester, firstCheckbox);
      expect(find.text('确认（已选 1 张）'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirmButton).onPressed, isNotNull);

      await tapAndSettle(tester, firstCheckbox);
      expect(find.text('确认（已选 0 张）'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

      expect(group.name, '晨间习惯');
      expect(tester.takeException(), isNull);
    });

    treeTest('新建国策组父节点使用上拉弹窗单选并正确落库', (tester) async {
      final parentCard = await placedCard('前置卡片');
      final groupMember = await placedCard('现有组成员');
      final parentGroup = await makeGroup([groupMember], name: '前置组');
      final candidate = await libraryExtinguishedCard('库中候选');

      await pumpTree(tester, size: const Size(390, 844));
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-menu')),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-create-group-option')),
      );

      await tester.enterText(
        find.byKey(const ValueKey('national-focus-group-name-field')),
        '挂载子组',
      );
      await tester.pump();

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-parent-field')),
      );
      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text('选择父节点')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('顶层（根）')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('国策卡「${parentCard.name}」'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('国策组「${parentGroup.name}」'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<PactaSheetOptionTile>(
              find.ancestor(
                of: find.byKey(
                  const ValueKey('national-focus-group-parent-option-root'),
                ),
                matching: find.byType(PactaSheetOptionTile),
              ),
            )
            .selected,
        isTrue,
      );

      await tapAndSettle(
        tester,
        find.byKey(
          ValueKey(
            'national-focus-group-parent-option-group-${parentGroup.id}',
          ),
        ),
      );
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('national-focus-group-parent-field')),
          matching: find.text('国策组「${parentGroup.name}」'),
        ),
        findsOneWidget,
      );

      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-members-field')),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          ValueKey('national-focus-group-member-option-${candidate.id}'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(
          const ValueKey('national-focus-group-member-picker-confirm'),
        ),
      );
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-group-submit')),
      );

      final groups = await repository.getTreeGroups();
      final created = groups.firstWhere((g) => g.name == '挂载子组');
      expect(created.parentGroupId, parentGroup.id);
      expect(tester.takeException(), isNull);
    });

    treeTest('详细视图卡片等高 228x128 且三人国策组按两列排布，简洁视图横向紧凑成排', (tester) async {
      final shortCard = await repository.createCard(
        const NationalFocusCardDraft(name: '短规则卡', action: '10 分钟完成'),
      );
      await repository.placeCard(cardId: shortCard.id, parentId: null);
      final m1 = await placedCard('掩耳入夜');
      final m2 = await placedCard('晨间一警');
      final m3 = await repository.createCard(
        const NationalFocusCardDraft(
          name: '夜间复盘',
          action: '写下今天的三条重点观察与明天早上的第一件事，然后关闭所有通知进入睡眠流程。',
        ),
      );
      await repository.placeCard(cardId: m3.id, parentId: null);
      final group = await makeGroup([m1, m2, m3], name: '夜间收束');
      final downstream = await newCard('手机先下班');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );

      // 1) 简洁视图：三人国策组横向排成紧凑一行，高度 < 160dp，且下游子节点与组中心对齐。
      await pumpTree(tester, size: const Size(1280, 800));
      final simpleGroupRect = tester.getRect(
        find.byKey(ValueKey('national-focus-group-${group.id}')),
      );
      final simpleDownstreamRect = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${downstream.id}')),
      );
      final sm1 = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${m1.id}')),
      );
      final sm2 = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${m2.id}')),
      );
      final sm3 = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${m3.id}')),
      );
      expect((sm1.center.dy - sm2.center.dy).abs(), lessThanOrEqualTo(2.0));
      expect((sm1.center.dy - sm3.center.dy).abs(), lessThanOrEqualTo(2.0));
      expect(simpleGroupRect.height, lessThan(160));
      expect(
        (simpleDownstreamRect.center.dx - simpleGroupRect.center.dx).abs(),
        lessThanOrEqualTo(1.0),
        reason: '简洁视图宽组框下游单子节点居中对齐组底连线',
      );
      expect(tester.takeException(), isNull);

      // 2) 详细视图：短卡与长卡严格等高 228x128，三人组为 2+1 网格且总高 < 400dp，
      // 下游单子节点同样水平居中于双列组框中心（与底边连线衔接）。
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-view-toggle')),
      );

      final shortSize = tester.getSize(
        find.byKey(ValueKey('national-focus-card-${shortCard.id}')),
      );
      final longSize = tester.getSize(
        find.byKey(ValueKey('national-focus-card-${m3.id}')),
      );
      expect(shortSize.width, closeTo(228, 0.5));
      expect(shortSize.height, closeTo(128, 0.5));
      expect(longSize.width, closeTo(228, 0.5));
      expect(longSize.height, closeTo(128, 0.5));

      final detailedGroupRect = tester.getRect(
        find.byKey(ValueKey('national-focus-group-${group.id}')),
      );
      final detailedDownstreamRect = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${downstream.id}')),
      );
      expect(
        (detailedDownstreamRect.center.dx - detailedGroupRect.center.dx).abs(),
        lessThanOrEqualTo(1.0),
        reason: '详细视图双列宽组框下游单子节点居中对齐组底连线',
      );
      final rects =
          [
            tester.getRect(
              find.byKey(ValueKey('national-focus-node-${m1.id}')),
            ),
            tester.getRect(
              find.byKey(ValueKey('national-focus-node-${m2.id}')),
            ),
            tester.getRect(
              find.byKey(ValueKey('national-focus-node-${m3.id}')),
            ),
          ]..sort((a, b) {
            final dy = a.top.compareTo(b.top);
            return dy != 0 ? dy : a.left.compareTo(b.left);
          });
      expect(
        (rects[0].center.dy - rects[1].center.dy).abs(),
        lessThanOrEqualTo(2.0),
      );
      expect(rects[1].left, greaterThan(rects[0].right));
      expect(rects[2].top, greaterThan(rects[0].bottom));
      expect(detailedGroupRect.height, lessThan(400));
      expect(tester.takeException(), isNull);
    });

    treeTest('详细视图组框与同层卡顶对齐、无右上角三点按钮且四边内留白对称', (tester) async {
      final root = await placedCard('根国策');
      final sibling = await placedCard('晨光校准', parentId: root.id);
      final m1 = await placedCard('掩耳入夜');
      final m2 = await placedCard('晨间一警');
      final m3 = await placedCard('夜间复盘');
      final group = await makeGroup(
        [m1, m2, m3],
        name: '测试组',
        parentId: root.id,
      );

      await pumpTree(tester, size: const Size(1280, 900));
      await tapAndSettle(
        tester,
        find.byKey(const ValueKey('national-focus-view-toggle')),
      );

      final groupFinder = find.byKey(
        ValueKey('national-focus-group-${group.id}'),
      );
      final groupRect = tester.getRect(groupFinder);
      final siblingRect = tester.getRect(
        find.byKey(ValueKey('national-focus-node-${sibling.id}')),
      );
      final memberRects = [
        tester.getRect(find.byKey(ValueKey('national-focus-node-${m1.id}'))),
        tester.getRect(find.byKey(ValueKey('national-focus-node-${m2.id}'))),
        tester.getRect(find.byKey(ValueKey('national-focus-node-${m3.id}'))),
      ];
      final minMemberLeft = memberRects
          .map((rect) => rect.left)
          .reduce((a, b) => a < b ? a : b);
      final maxMemberBottom = memberRects
          .map((rect) => rect.bottom)
          .reduce((a, b) => a > b ? a : b);

      // 1A：同层国策组顶边与兄弟卡片顶边水平对齐。
      expect(
        (groupRect.top - siblingRect.top).abs(),
        lessThanOrEqualTo(0.5),
        reason: '同层组容器必须与同级卡片保持顶对齐',
      );

      // 2A：详细视图组头取消右上角 ⋮ 图标按钮，点击整段组头仍打开组操作。
      expect(
        find.descendant(
          of: groupFinder,
          matching: find.byIcon(Icons.more_vert),
        ),
        findsNothing,
      );

      // 3A：组框底部内留白与左侧内留白对称（均约 12dp），无额外空带。
      final leftPad = minMemberLeft - groupRect.left;
      final bottomPad = groupRect.bottom - maxMemberBottom;
      expect(leftPad, moreOrLessEquals(12, epsilon: 2.0));
      expect(
        (bottomPad - leftPad).abs(),
        lessThanOrEqualTo(2.0),
        reason: '组框底部内边距应与左右内边距一致，不再出现底部多余空带',
      );

      // 点击组头入口依然打开组操作抽屉。
      await tapAndSettle(
        tester,
        find.byKey(ValueKey('national-focus-group-menu-${group.id}')),
      );
      expect(find.text('编辑国策组'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
