import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';

/// Issue #115 / Ticket 01：国策组（N-of-M 容错容器）。
///
/// 覆盖 Q1 拓扑、Q3 容错、Q4 派生三态与级联边界、Q7 生命周期、
/// Q8 自顶向下确认、Q9 归因与 Q10 加入未点亮成员。
void main() {
  late PactaDatabase database;
  late LocalNationalFocusRepository repository;
  var now = DateTime.utc(2026, 9, 25, 19, 59);

  setUp(() {
    now = DateTime.utc(2026, 9, 25, 19, 59);
    database = PactaDatabase(NativeDatabase.memory());
    repository = LocalNationalFocusRepository(
      database: database,
      userId: 'group-user',
      cloudSyncEnabled: false,
      now: () => now,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  Future<NationalFocusCard> newCard(String name) => repository.createCard(
    NationalFocusCardDraft(name: name, action: '执行 $name'),
  );

  Future<NationalFocusCard> placedCard(String name, {String? parentId}) async {
    final card = await newCard(name);
    await repository.placeCard(cardId: card.id, parentId: parentId);
    return card;
  }

  NationalFocusGroupDraft groupDraft({
    String name = '晨间习惯',
    String? iconKey,
    int allowedFailures = 1,
  }) => NationalFocusGroupDraft(
    name: name,
    iconKey: iconKey,
    allowedFailures: allowedFailures,
  );

  Future<NationalFocusGroup> createGroup(
    List<NationalFocusCard> members, {
    int allowedFailures = 1,
    String? parentId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
    String name = '晨间习惯',
  }) => repository.createGroup(
    draft: groupDraft(name: name, allowedFailures: allowedFailures),
    memberCardIds: [for (final card in members) card.id],
    parentCardId: parentId,
    lightUnlitMembers: lightUnlitMembers,
    confirmDownstreamCascade: confirmDownstreamCascade,
  );

  Future<void> lightAll(Iterable<NationalFocusCard> cards) async {
    for (final card in cards) {
      await repository.lightCard(card.id);
    }
  }

  Future<void> moveToPending() async {
    now = DateTime.utc(2026, 9, 25, 20);
    await repository.settleDueCheckpoints();
  }

  Future<void> moveToNextCheckpoint() async {
    now = DateTime.utc(2026, 9, 26, 20);
    await repository.settleDueCheckpoints();
  }

  group('Q1/Q3 创建与派生指标', () {
    test('创建组要求至少一名成员，成员成为单层原子节点并清空父指针', () async {
      final parent = await placedCard('父节点');
      final first = await placedCard('第一项');
      final second = await placedCard('第二项', parentId: parent.id);

      await expectLater(
        repository.createGroup(draft: groupDraft(), memberCardIds: const []),
        throwsArgumentError,
      );
      await expectLater(createGroup([first, first]), throwsArgumentError);

      final group = await createGroup([first, second], parentId: parent.id);
      expect(group.parentCardId, parent.id);
      expect(group.parentGroupId, isNull);
      expect(group.allowedFailures, 1);
      expect(group.iconKey, isNull);

      final tree = {
        for (final card in await repository.getTreeCards()) card.id: card,
      };
      for (final card in [first, second]) {
        final member = tree[card.id]!;
        expect(member.groupId, group.id);
        expect(member.parentId, isNull);
        expect(member.parentGroupId, isNull);
        expect(member.isInTree, isTrue);
        expect(member.state, NationalFocusCardState.extinguished);
      }
      expect((await repository.getTreeGroups()).single.id, group.id);
      expect((await repository.getGroup(group.id)).name, '晨间习惯');
    });

    test('组成员即使在顶层组里也不算树的顶层节点', () async {
      final standaloneRoot = await placedCard('独立根节点');
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      // 组建在顶层：成员的两个父指针都为空，最容易被误判成根节点。
      final group = await createGroup([first, second]);

      final tree = {
        for (final card in await repository.getTreeCards()) card.id: card,
      };
      expect(tree[standaloneRoot.id]!.isTopLevel, isTrue);
      expect(
        (await repository.getTreeGroups()).single.isTopLevel,
        isTrue,
        reason: '组本身在顶层。',
      );

      for (final card in [first, second]) {
        final member = tree[card.id]!;
        expect(member.groupId, group.id);
        expect(member.parentId, isNull);
        expect(member.parentGroupId, isNull);
        expect(member.isTopLevel, isFalse, reason: '组成员属于组容器，不能画成根节点。');
      }

      // 成员移出组后回到组原来的父（顶层），这时才成为真正的顶层节点。
      await repository.removeCardFromGroup(cardId: first.id);
      final promoted = await repository.getCard(first.id);
      expect(promoted.groupId, isNull);
      expect(promoted.isTopLevel, isTrue);
    });

    test('容错项数收敛到 0..M-1，派生三态覆盖 lit/pending/extinguished', () {
      NationalFocusCard member(String id, NationalFocusCardState state) =>
          NationalFocusCard(
            id: id,
            name: id,
            triggerCondition: '',
            action: '动作 $id',
            isInTree: true,
            state: state,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            groupId: 'g',
          );

      final group = NationalFocusGroup(
        id: 'g',
        name: '组',
        parentCardId: null,
        parentGroupId: null,
        allowedFailures: 5,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final members = [
        member('a', NationalFocusCardState.lit),
        member('b', NationalFocusCardState.lit),
        member('c', NationalFocusCardState.extinguished),
      ];
      final metrics = group.deriveMetrics(members);
      expect(metrics.memberCount, 3);
      expect(metrics.litCount, 2);
      expect(metrics.pendingCount, 0);
      expect(metrics.extinguishedCount, 1);
      // 容错收敛到 M-1=2，最少需要 1 项点亮。
      expect(metrics.effectiveAllowedFailures, 2);
      expect(metrics.minRequiredCount, 1);
      expect(metrics.derivedState, NationalFocusCardState.lit);

      final pendingGroup = group.copyWith(allowedFailures: 0);
      final pendingMetrics = pendingGroup.deriveMetrics([
        member('a', NationalFocusCardState.pendingTodayConfirmation),
        member('b', NationalFocusCardState.extinguished),
      ]);
      expect(pendingMetrics.minRequiredCount, 2);
      expect(pendingMetrics.derivedState, NationalFocusCardState.extinguished);

      final tolerantMetrics = group.deriveMetrics([
        member('a', NationalFocusCardState.pendingTodayConfirmation),
        member('b', NationalFocusCardState.lit),
        member('c', NationalFocusCardState.extinguished),
      ]);
      expect(tolerantMetrics.derivedState, NationalFocusCardState.lit);
      expect(tolerantMetrics.allowsLighting, isTrue);

      final pendingOnly = group.copyWith(allowedFailures: 0).deriveMetrics([
        member('a', NationalFocusCardState.pendingTodayConfirmation),
        member('b', NationalFocusCardState.pendingTodayConfirmation),
      ]);
      expect(
        pendingOnly.derivedState,
        NationalFocusCardState.pendingTodayConfirmation,
      );
      expect(pendingOnly.allowsLighting, isFalse);

      final extinguished = group.copyWith(allowedFailures: 0).deriveMetrics([
        member('a', NationalFocusCardState.extinguished),
        member('b', NationalFocusCardState.extinguished),
      ]);
      expect(extinguished.derivedState, NationalFocusCardState.extinguished);
      expect(extinguished.isExtinguished, isTrue);
      expect(extinguished.allowsLighting, isFalse);
    });

    test('copyWith 能清空图标与父指针', () {
      final group = NationalFocusGroup(
        id: 'g',
        name: '组',
        iconKey: 'lucide:layers',
        parentCardId: 'card',
        parentGroupId: null,
        allowedFailures: 1,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final cleared = group.copyWith(clearIconKey: true, clearParent: true);
      expect(cleared.iconKey, isNull);
      expect(cleared.parentCardId, isNull);
      expect(cleared.parentGroupId, isNull);
      expect(cleared.name, '组');
    });

    test('草稿去空白并要求名称非空、容错不为负', () {
      expect(NationalFocusGroupDraft(name: '  习惯  ').name, '习惯');
      expect(
        NationalFocusGroupDraft(name: '习惯', iconKey: '  ').iconKey,
        isNull,
      );
      expect(
        NationalFocusGroupDraft(
          name: '习惯',
          allowedFailures: -3,
        ).allowedFailures,
        0,
      );
      expect(
        () => NationalFocusGroupDraft(name: '   ').validated(),
        throwsArgumentError,
      );
    });
  });

  group('Q1/Q7 成员来源与拒绝规则', () {
    test('已经有下游子节点的卡片不能直接入组，改用升级为国策组', () async {
      final parent = await placedCard('有子节点的卡');
      final child = await placedCard('子节点', parentId: parent.id);

      await expectLater(
        createGroup([parent]),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('升级为国策组'),
          ),
        ),
      );

      final group = await repository.upgradeCardToGroup(
        cardId: parent.id,
        draft: groupDraft(name: '升级出来的组'),
      );
      expect(group.parentCardId, isNull);
      expect(group.allowedFailures, 0);

      final tree = {
        for (final card in await repository.getTreeCards()) card.id: card,
      };
      expect(tree[parent.id]!.groupId, group.id);
      expect(tree[parent.id]!.parentId, isNull);
      expect(tree[child.id]!.parentGroupId, group.id);
      expect(tree[child.id]!.parentId, isNull);
      // 升级不清状态与统计。
      expect(tree[parent.id]!.state, NationalFocusCardState.extinguished);
    });

    test('升级在卡片原有的父下建组，并把子组一起改挂到新组', () async {
      final root = await placedCard('根');
      final middle = await placedCard('中段', parentId: root.id);
      final grandChild = await placedCard('孙节点', parentId: middle.id);
      final nested = await createGroup([grandChild], parentId: middle.id);

      final upgraded = await repository.upgradeCardToGroup(
        cardId: middle.id,
        draft: groupDraft(name: '中段组'),
      );
      expect(upgraded.parentCardId, root.id);

      final groups = await repository.getTreeGroups();
      final nestedAfter = groups.singleWhere((group) => group.id == nested.id);
      expect(nestedAfter.parentGroupId, upgraded.id);
      expect(nestedAfter.parentCardId, isNull);
      expect((await repository.getGroup(upgraded.id)).parentCardId, root.id);
    });

    test('父卡片与父组互斥，父不能是组内成员', () async {
      final member = await placedCard('成员');
      final outer = await createGroup([member]);
      final outsider = await placedCard('外部卡');

      await expectLater(
        repository.createGroup(
          draft: groupDraft(),
          memberCardIds: [outsider.id],
          parentCardId: outsider.id,
          parentGroupId: outer.id,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.createGroup(
          draft: groupDraft(),
          memberCardIds: [outsider.id],
          parentCardId: member.id,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.placeCard(
          cardId: outsider.id,
          parentId: outsider.id,
          parentGroupId: outer.id,
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.placeCard(cardId: outsider.id, parentId: member.id),
        throwsStateError,
      );
    });

    test('组内成员改挂位置需要先移出组', () async {
      final member = await placedCard('成员');
      final group = await createGroup([member]);
      final target = await placedCard('目标');

      await expectLater(
        repository.placeCard(cardId: member.id, parentId: target.id),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('移出组'),
          ),
        ),
      );
      final unchanged = await repository.getCard(member.id);
      expect(unchanged.groupId, group.id);
      expect(unchanged.parentId, isNull);
    });

    test('父组可以是另一个组，卡片可以挂到组下', () async {
      final first = await placedCard('第一项');
      final outer = await createGroup([first], name: '外层组');
      final second = await placedCard('第二项');
      final inner = await repository.createGroup(
        draft: groupDraft(name: '内层组'),
        memberCardIds: [second.id],
        parentGroupId: outer.id,
      );
      expect(inner.parentGroupId, outer.id);

      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: outer.id,
      );
      final placed = await repository.getCard(downstream.id);
      expect(placed.parentGroupId, outer.id);
      expect(placed.parentId, isNull);
    });
  });

  group('Q4 点亮的祖先约束', () {
    test('祖先组熄灭时成员不能点亮，组恢复后可以逐个点亮', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second], allowedFailures: 0);
      await lightAll([first, second]);

      await repository.extinguishCard(cardId: first.id);
      expect(
        (await repository.getCard(second.id)).state,
        NationalFocusCardState.lit,
      );
      await expectLater(
        repository.extinguishCard(cardId: second.id),
        completes,
      );
      // 两项都熄灭 > 容错 0，组整体熄灭；兄弟之间没有互相熄灭的痕迹。
      for (final card in [first, second]) {
        final after = await repository.getCard(card.id);
        expect(after.cascadeSourceGroupId, isNull);
        expect(after.cascadeSourceCardId, isNull);
      }
      expect((await repository.getGroup(group.id)).allowedFailures, 0);
    });

    test('祖先待确认与祖先熄灭均阻挡手动点亮或确认，成员所属国策组除外', () async {
      final parent = await placedCard('父卡');
      final child = await placedCard('子卡', parentId: parent.id);
      await repository.lightCard(parent.id);
      await moveToPending();
      expect(
        (await repository.getCard(parent.id)).state,
        NationalFocusCardState.pendingTodayConfirmation,
      );

      // 父卡待确认时不能直接点亮或确认子卡，必须先确认父卡。
      await expectLater(repository.lightCard(child.id), throwsStateError);
      await repository.lightCard(parent.id);
      await repository.lightCard(child.id);
      expect(
        (await repository.getCard(child.id)).state,
        NationalFocusCardState.lit,
      );

      // 祖先国策组待确认时同样阻挡组外下游；成员自身所属组不在祖先链上，
      // 逐个点亮成员让组恢复到 lit 后即可点亮下游。
      final root = await placedCard('根卡');
      final m1 = await placedCard('成员一');
      final m2 = await placedCard('成员二');
      final group = await repository.createGroup(
        draft: groupDraft(allowedFailures: 0),
        memberCardIds: [m1.id, m2.id],
        parentCardId: root.id,
      );
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([root, m1, m2, downstream]);
      await moveToNextCheckpoint();

      // 上游根卡待确认时，组成员与组下游都不能点亮或确认。
      await expectLater(repository.lightCard(m1.id), throwsStateError);
      await expectLater(repository.lightCard(downstream.id), throwsStateError);

      await repository.lightCard(root.id);
      await repository.lightCard(m1.id);
      // 组仍为 pendingTodayConfirmation（m2 待确认且容错为 0），组下游仍被阻挡。
      await expectLater(repository.lightCard(downstream.id), throwsStateError);

      await repository.lightCard(m2.id);
      await repository.lightCard(downstream.id);
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.lit,
      );
    });
  });

  group('Q4/Q9 组成员熄灭只级联下游', () {
    test('组超出容错只连带熄灭组外下游，组内兄弟保持点亮', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final third = await placedCard('第三项');
      final group = await createGroup([
        first,
        second,
        third,
      ], allowedFailures: 1);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      final deep = await placedCard('组下游的孙节点', parentId: downstream.id);

      await lightAll([first, second, third]);
      await repository.lightCard(downstream.id);
      await repository.lightCard(deep.id);

      await repository.extinguishCard(cardId: first.id);
      // 熄灭 1 项，容错 1 项，仍在容错内。
      expect(
        (await repository.getCard(second.id)).state,
        NationalFocusCardState.lit,
      );
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.lit,
      );

      await repository.extinguishCard(cardId: second.id);
      // 熄灭 2 项 > 容错 1 项：只熄灭下游，兄弟 third 保持点亮。
      expect(
        (await repository.getCard(third.id)).state,
        NationalFocusCardState.lit,
      );
      final cascaded = await repository.getCard(downstream.id);
      expect(cascaded.state, NationalFocusCardState.extinguished);
      expect(cascaded.cascadeSourceGroupId, group.id);
      expect(cascaded.cascadeSourceCardId, isNull);
      expect(cascaded.cascadePriorState, NationalFocusCardState.lit);
      expect(
        (await repository.getCard(deep.id)).cascadeSourceGroupId,
        group.id,
      );
    });

    test('上游卡片熄灭会穿透国策组，把成员与下游一起带走', () async {
      final root = await placedCard('根卡');
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await repository.createGroup(
        draft: groupDraft(),
        memberCardIds: [first.id, second.id],
        parentCardId: root.id,
      );
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );

      await lightAll([root, first, second, downstream]);

      await repository.extinguishCard(cardId: root.id);
      for (final card in [first, second, downstream]) {
        final after = await repository.getCard(card.id);
        expect(after.state, NationalFocusCardState.extinguished);
        expect(after.cascadeSourceCardId, root.id);
        expect(after.cascadeSourceGroupId, isNull);
        expect(after.cascadePriorState, NationalFocusCardState.lit);
      }
    });
  });

  group('Q3/Q7 更新、加卡与减卡', () {
    test('改容错下调会要求确认后才级联熄灭下游', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final third = await placedCard('第三项');
      final group = await createGroup([
        first,
        second,
        third,
      ], allowedFailures: 1);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, downstream]);
      // 两项点亮 + 一项熄灭：容错 1 项时组仍然达标。
      expect((await repository.getGroup(group.id)).allowedFailures, 1);

      await expectLater(
        repository.updateGroup(
          groupId: group.id,
          draft: groupDraft(allowedFailures: 0),
        ),
        throwsA(isA<NationalFocusCascadeConfirmationRequired>()),
      );
      expect((await repository.getGroup(group.id)).allowedFailures, 1);
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.lit,
      );

      await repository.updateGroup(
        groupId: group.id,
        draft: groupDraft(allowedFailures: 0),
        confirmDownstreamCascade: true,
      );
      expect((await repository.getGroup(group.id)).allowedFailures, 0);
      // 只有组外下游被连带熄灭，组内兄弟保持点亮。
      final cascaded = await repository.getCard(downstream.id);
      expect(cascaded.state, NationalFocusCardState.extinguished);
      expect(cascaded.cascadeSourceGroupId, group.id);
      for (final card in [first, second]) {
        expect(
          (await repository.getCard(card.id)).state,
          NationalFocusCardState.lit,
        );
      }
    });

    test('下调容错不会触碰组内兄弟，只级联下游', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final third = await placedCard('第三项');
      final group = await createGroup([
        first,
        second,
        third,
      ], allowedFailures: 2);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, third, downstream]);

      await expectLater(
        repository.updateGroup(
          groupId: group.id,
          draft: groupDraft(name: '改名后的组', allowedFailures: 0),
        ),
        completes,
      );
      // 三项全亮，容错 0 仍然达标，下游不受影响。
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.lit,
      );
      expect((await repository.getGroup(group.id)).name, '改名后的组');
      expect((await repository.getGroup(group.id)).allowedFailures, 0);
    });

    test('加入熄灭成员会按确认要求级联组外下游', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second], allowedFailures: 0);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, downstream]);

      final extra = await placedCard('第三项');
      await expectLater(
        repository.addCardToGroup(cardId: extra.id, groupId: group.id),
        throwsA(isA<NationalFocusCascadeConfirmationRequired>()),
      );

      await repository.addCardToGroup(
        cardId: extra.id,
        groupId: group.id,
        confirmDownstreamCascade: true,
      );
      expect((await repository.getCard(extra.id)).groupId, group.id);
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.extinguished,
      );
      expect(
        (await repository.getCard(downstream.id)).cascadeSourceGroupId,
        group.id,
      );
      // 组内兄弟仍保持点亮。
      expect(
        (await repository.getCard(first.id)).state,
        NationalFocusCardState.lit,
      );
    });

    test('加入并立即点亮时清空失败原因与级联字段', () async {
      final first = await placedCard('第一项');
      final group = await createGroup([first], allowedFailures: 1);
      await repository.lightCard(first.id);

      final libraryCard = await newCard('库里熄灭卡');
      await repository.lightCard(first.id);
      await repository.addCardToGroup(
        cardId: libraryCard.id,
        groupId: group.id,
        lightImmediately: true,
      );
      final lit = await repository.getCard(libraryCard.id);
      expect(lit.state, NationalFocusCardState.lit);
      expect(lit.failureReason, isNull);
      expect(lit.cascadeSourceCardId, isNull);
      expect(lit.cascadeSourceGroupId, isNull);
      expect(lit.maintenanceCycleStarted, isTrue);
    });

    test('待确认祖先阻挡挂入已点亮分支或组，以及立即点亮新成员', () async {
      final pendingCard = await placedCard('待确认父卡');
      final pendingMember = await placedCard('待确认组成员');
      final pendingGroup = await createGroup([pendingMember]);
      await lightAll([pendingCard, pendingMember]);
      await moveToPending();

      final litCard = await placedCard('已点亮卡');
      await repository.lightCard(litCard.id);
      await expectLater(
        repository.placeCard(cardId: litCard.id, parentId: pendingCard.id),
        throwsStateError,
      );
      await expectLater(
        repository.placeCard(
          cardId: litCard.id,
          parentGroupId: pendingGroup.id,
        ),
        throwsStateError,
      );

      // 待确认卡片挂到待确认父节点下仍允许（仍待今日确认）。
      final pendingMovable = await placedCard('待确认子卡');
      await repository.lightCard(pendingMovable.id);
      await repository.moveCardToLibrary(pendingMovable.id);
      await expectLater(
        repository.placeCard(
          cardId: pendingMovable.id,
          parentId: pendingCard.id,
        ),
        completes,
      );

      // 建组／加成员时若上级待确认，不能选择立即点亮或带入已点亮成员。
      final extinguishedCard = await newCard('库里熄灭卡');
      await expectLater(
        repository.createGroup(
          draft: groupDraft(name: '待确认父下建组'),
          memberCardIds: [extinguishedCard.id],
          parentCardId: pendingCard.id,
          lightUnlitMembers: true,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.createGroup(
          draft: groupDraft(name: '待确认父下已点亮组'),
          memberCardIds: [litCard.id],
          parentCardId: pendingCard.id,
        ),
        throwsStateError,
      );

      final childGroup = await repository.createGroup(
        draft: groupDraft(name: '待确认父下的组'),
        memberCardIds: [extinguishedCard.id],
        parentCardId: pendingCard.id,
      );
      final anotherExtinguished = await newCard('另一张熄灭卡');
      await expectLater(
        repository.addCardToGroup(
          cardId: anotherExtinguished.id,
          groupId: childGroup.id,
          lightImmediately: true,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.addCardToGroup(cardId: litCard.id, groupId: childGroup.id),
        throwsStateError,
      );

      // 不能把已点亮组重挂到待确认父节点下。
      final litGroupMember = await placedCard('点亮组成员');
      await repository.lightCard(litGroupMember.id);
      final litGroup = await createGroup([litGroupMember], name: '已点亮组');
      await expectLater(
        repository.updateGroup(
          groupId: litGroup.id,
          draft: groupDraft(name: '已点亮组'),
          parentCardId: pendingCard.id,
        ),
        throwsStateError,
      );

      // 熄灭组可以改挂到待确认父节点下，且不会误触发额外级联。
      await expectLater(
        repository.updateGroup(
          groupId: childGroup.id,
          draft: groupDraft(name: '待确认父下的组'),
          parentGroupId: pendingGroup.id,
        ),
        completes,
      );
    });

    test('加入成员会把容错收敛回 M-1', () async {
      final first = await placedCard('第一项');
      final group = await createGroup([first], allowedFailures: 3);
      // 单成员时容错被收敛到 0。
      expect((await repository.getGroup(group.id)).allowedFailures, 0);

      final second = await placedCard('第二项');
      await repository.addCardToGroup(cardId: second.id, groupId: group.id);
      expect((await repository.getGroup(group.id)).allowedFailures, 0);

      final third = await placedCard('第三项');
      await expectLater(
        repository.addCardToGroup(cardId: third.id, groupId: group.id),
        completes,
      );
      expect((await repository.getGroup(group.id)).allowedFailures, 0);
    });

    test('移除成员自动收敛容错；会导致组熄灭时阻塞', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final third = await placedCard('第三项');
      final group = await createGroup([
        first,
        second,
        third,
      ], allowedFailures: 2);
      await lightAll([first, second]);
      expect((await repository.getGroup(group.id)).allowedFailures, 2);

      await repository.removeCardFromGroup(cardId: first.id);
      expect((await repository.getGroup(group.id)).allowedFailures, 1);
      final removed = await repository.getCard(first.id);
      expect(removed.groupId, isNull);
      expect(removed.isInTree, isTrue);
      expect(removed.parentId, isNull);
      expect(removed.state, NationalFocusCardState.lit);

      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await repository.lightCard(downstream.id);
      // 只剩 second（lit）与 third（extinguished），再移除 second 会让组熄灭。
      await expectLater(
        repository.removeCardFromGroup(cardId: second.id),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('连带熄灭下游节点'),
          ),
        ),
      );
      expect((await repository.getCard(second.id)).groupId, group.id);
    });

    test('移除成员到卡片库沿用卡片库的状态规则', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second], allowedFailures: 1);
      await lightAll([first, second]);

      await repository.removeCardFromGroup(
        cardId: first.id,
        moveToLibrary: true,
      );
      final moved = await repository.getCard(first.id);
      expect(moved.groupId, isNull);
      expect(moved.isInTree, isFalse);
      // 点亮中的卡移入卡片库变成待今日确认，与既有移库规则一致。
      expect(moved.state, NationalFocusCardState.pendingTodayConfirmation);
      expect((await repository.getGroup(group.id)).allowedFailures, 0);
    });
  });

  group('Q7 解散、最后一个成员与整支移库', () {
    test('移除最后一个成员解散组，成员与下游上移到组原来的父', () async {
      final root = await placedCard('根卡');
      final member = await placedCard('唯一成员');
      final group = await createGroup([member], parentId: root.id);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      final childGroupMember = await placedCard('子组成员');
      final childGroup = await repository.createGroup(
        draft: groupDraft(name: '子组'),
        memberCardIds: [childGroupMember.id],
        parentGroupId: group.id,
      );
      await lightAll([root, member, downstream, childGroupMember]);

      await repository.removeCardFromGroup(cardId: member.id);
      expect(await repository.getTreeGroups(), hasLength(1));

      final promoted = await repository.getCard(member.id);
      expect(promoted.groupId, isNull);
      expect(promoted.parentId, root.id);
      expect(promoted.parentGroupId, isNull);
      expect(promoted.state, NationalFocusCardState.lit);

      final downstreamAfter = await repository.getCard(downstream.id);
      expect(downstreamAfter.parentId, root.id);
      expect(downstreamAfter.parentGroupId, isNull);
      expect(downstreamAfter.state, NationalFocusCardState.lit);

      final childGroupAfter = await repository.getGroup(childGroup.id);
      expect(childGroupAfter.parentCardId, root.id);
      expect(childGroupAfter.parentGroupId, isNull);
    });

    test('移除最后一个成员到卡片库时下游仍上移', () async {
      final member = await placedCard('唯一成员');
      final group = await createGroup([member]);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );

      await repository.removeCardFromGroup(
        cardId: member.id,
        moveToLibrary: true,
      );
      expect(await repository.getTreeGroups(), isEmpty);
      final moved = await repository.getCard(member.id);
      expect(moved.isInTree, isFalse);
      expect(moved.groupId, isNull);
      final downstreamAfter = await repository.getCard(downstream.id);
      expect(downstreamAfter.parentId, isNull);
      expect(downstreamAfter.parentGroupId, isNull);
    });

    test('解散组无损上移成员与下游并保留点亮状态', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second], allowedFailures: 1);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, downstream]);
      await moveToPending();
      await repository.confirmToday();

      await repository.disbandGroup(group.id);
      expect(await repository.getTreeGroups(), isEmpty);
      for (final card in [first, second, downstream]) {
        final after = await repository.getCard(card.id);
        expect(after.groupId, isNull);
        expect(after.parentId, isNull);
        expect(after.parentGroupId, isNull);
        expect(after.state, NationalFocusCardState.lit);
        expect(after.successfulDays, 1);
      }
    });

    test('整支移入卡片库会带走成员与整支下游并删除下游组', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second]);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      final deep = await placedCard('下游孙节点', parentId: downstream.id);
      final childMember = await placedCard('子组成员');
      final childGroup = await repository.createGroup(
        draft: groupDraft(name: '子组'),
        memberCardIds: [childMember.id],
        parentCardId: downstream.id,
      );
      await lightAll([first, second, downstream, deep, childMember]);

      await repository.moveGroupBranchToLibrary(group.id);
      expect(await repository.getTreeGroups(), isEmpty);
      expect(await repository.getTreeCards(), isEmpty);
      final library = {
        for (final card in await repository.getLibraryCards()) card.id: card,
      };
      for (final card in [first, second, downstream, deep, childMember]) {
        expect(library.containsKey(card.id), isTrue);
        expect(library[card.id]!.groupId, isNull);
        expect(library[card.id]!.parentId, isNull);
        expect(library[card.id]!.parentGroupId, isNull);
      }
      expect(
        library[first.id]!.state,
        NationalFocusCardState.pendingTodayConfirmation,
      );
      await expectLater(repository.getGroup(childGroup.id), throwsStateError);
    });
  });

  group('Q8 自顶向下确认', () {
    test('先确认组内成员再确认组下游，顺序自上而下', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second], allowedFailures: 1);
      now = now.add(const Duration(seconds: 5));
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, downstream]);
      await moveToPending();

      expect(await repository.confirmToday(), 3);
      for (final card in [first, second, downstream]) {
        final after = await repository.getCard(card.id);
        expect(after.state, NationalFocusCardState.lit);
        expect(after.successfulDays, 1);
      }
    });

    test('组熄灭时跳过组下游，组内成员照常确认', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup([first, second], allowedFailures: 0);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, downstream]);
      await moveToPending();

      // 人工熄灭一项，让组在下游确认前就熄灭。
      await repository.extinguishCard(cardId: first.id);
      final confirmed = await repository.confirmToday();
      expect(confirmed, 1);
      expect(
        (await repository.getCard(second.id)).state,
        NationalFocusCardState.lit,
      );
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.extinguished,
      );
    });

    test('带例外父节点或组被批量确认跳过时，下游保持待确认；确认后再批量解锁', () async {
      final exceptionParent = await repository.createCard(
        const NationalFocusCardDraft(
          name: '例外父卡',
          action: '父行动',
          exceptionNotes: '出差顺延',
        ),
      );
      await repository.placeCard(cardId: exceptionParent.id, parentId: null);
      final plainChild = await placedCard(
        '无例外子卡',
        parentId: exceptionParent.id,
      );

      final plainMember = await placedCard('无例外成员');
      final exceptionMember = await repository.createCard(
        const NationalFocusCardDraft(
          name: '例外成员',
          action: '成员行动',
          exceptionNotes: '特殊情况跳过',
        ),
      );
      await repository.placeCard(cardId: exceptionMember.id, parentId: null);
      final group = await createGroup([
        plainMember,
        exceptionMember,
      ], allowedFailures: 0);
      final groupDownstream = await placedCard('组下游卡');
      await repository.placeCard(
        cardId: groupDownstream.id,
        parentGroupId: group.id,
      );

      await lightAll([
        exceptionParent,
        plainChild,
        plainMember,
        exceptionMember,
        groupDownstream,
      ]);
      await moveToPending();

      // 只有无例外的组内成员可以先确认；exceptionParent 与 exceptionMember 被跳过，
      // 导致 plainChild 与 groupDownstream 的祖先仍在待确认态，保持待确认。
      expect(await repository.confirmToday(), 1);
      expect(
        (await repository.getCard(plainMember.id)).state,
        NationalFocusCardState.lit,
      );
      expect(
        (await repository.getCard(plainChild.id)).state,
        NationalFocusCardState.pendingTodayConfirmation,
      );
      expect(
        (await repository.getCard(groupDownstream.id)).state,
        NationalFocusCardState.pendingTodayConfirmation,
      );

      // 逐项确认父卡与例外成员后，再次批量确认即可解锁两支下游。
      await repository.lightCard(exceptionParent.id);
      await repository.lightCard(exceptionMember.id);
      expect(await repository.confirmToday(), 2);
      expect(
        (await repository.getCard(plainChild.id)).state,
        NationalFocusCardState.lit,
      );
      expect(
        (await repository.getCard(groupDownstream.id)).state,
        NationalFocusCardState.lit,
      );
    });
  });

  group('Q4/Q9 04:00 结算', () {
    test('组内存活成员照常累计成功日，兄弟失败不牵连其余点亮成员', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final third = await placedCard('第三项');
      await createGroup([first, second, third], allowedFailures: 1);
      await lightAll([first, second, third]);
      await moveToPending();
      // 只逐项确认前两项，third 停在待确认位置。
      await repository.lightCard(first.id);
      await repository.lightCard(second.id);
      await moveToNextCheckpoint();

      final failed = await repository.getCard(third.id);
      expect(failed.state, NationalFocusCardState.extinguished);
      expect(failed.currentConsecutiveDays, 0);
      expect(failed.successfulDays, 1);

      for (final card in [first, second]) {
        final survived = await repository.getCard(card.id);
        expect(survived.state, NationalFocusCardState.pendingTodayConfirmation);
        expect(survived.successfulDays, 2);
        expect(survived.currentConsecutiveDays, 2);
      }
      // 三项中熄灭一项 <= 容错 1，组仍达标，下游不受影响。
      final failures = await repository.getFailures();
      expect(failures.map((failure) => failure.cardId).toSet(), {third.id});
      expect(
        failures.single.cause,
        NationalFocusFailureCause.missedConfirmation,
      );
      expect(failures.single.treeGroups, isNotEmpty);
      expect(failures.single.treeGroups.single.allowedFailures, 1);
    });

    test('超出容错的结算把下游按组归因连带熄灭并冻结组级联快照', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final third = await placedCard('第三项');
      final group = await createGroup([
        first,
        second,
        third,
      ], allowedFailures: 1);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([first, second, third, downstream]);
      await moveToPending();
      // 确认 first、second 与组下游（此时组为 lit），third 停在待确认；
      // 再主动熄灭 first（组退回待确认但仍未超容错，下游保持 lit）。
      await repository.lightCard(first.id);
      await repository.lightCard(second.id);
      await repository.lightCard(downstream.id);
      await repository.extinguishCard(cardId: first.id);
      expect(
        (await repository.getCard(downstream.id)).state,
        NationalFocusCardState.lit,
      );

      // 04:00 检查点：third 漏确认导致组内 2 项熄灭 > 容错 1，下游按组归因连带熄灭。
      await moveToNextCheckpoint();

      expect(
        (await repository.getCard(third.id)).state,
        NationalFocusCardState.extinguished,
      );
      final cascaded = await repository.getCard(downstream.id);
      expect(cascaded.state, NationalFocusCardState.extinguished);
      expect(cascaded.cascadeSourceGroupId, group.id);
      expect(cascaded.cascadeSourceCardId, isNull);
      expect(cascaded.cascadePriorState, NationalFocusCardState.lit);
      // 下游受组连带熄灭，不累计当天成功日。
      expect(cascaded.successfulDays, 1);
      expect(cascaded.currentConsecutiveDays, 0);
      // 兄弟 second 仍在点亮周期里。
      final survived = await repository.getCard(second.id);
      expect(survived.state, NationalFocusCardState.pendingTodayConfirmation);
      expect(survived.successfulDays, 2);

      // 失败记录只包含 first 与 third，不含被连带熄灭的 downstream。
      final failures = await repository.getFailures();
      expect(failures.map((f) => f.cardId).toSet(), {first.id, third.id});
      final downstreamSnapshot = failures.first.treeSnapshot.singleWhere(
        (card) => card.id == downstream.id,
      );
      expect(downstreamSnapshot.cascadeSourceGroupId, group.id);
      expect(downstreamSnapshot.cascadeSourceCardId, isNull);
      expect(downstreamSnapshot.cascadePriorState, NationalFocusCardState.lit);
      expect(downstreamSnapshot.failureSourceCardId, isNotNull);
    });

    test('上游卡片失败穿透国策组与子组，按卡片归因且不误记独立失败', () async {
      final root = await placedCard('根卡');
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await repository.createGroup(
        draft: groupDraft(),
        memberCardIds: [first.id, second.id],
        parentCardId: root.id,
      );
      final innerMember = await placedCard('子组成员');
      final innerGroup = await repository.createGroup(
        draft: groupDraft(name: '子组'),
        memberCardIds: [innerMember.id],
        parentGroupId: group.id,
      );
      final downstream = await placedCard('深层下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: innerGroup.id,
      );
      await lightAll([root, first, second, innerMember, downstream]);

      await repository.extinguishCard(cardId: root.id, failureReason: '根卡主动熄灭');
      await moveToPending();

      for (final card in [first, second, innerMember, downstream]) {
        final after = await repository.getCard(card.id);
        expect(after.state, NationalFocusCardState.extinguished);
        expect(after.cascadeSourceCardId, root.id);
        expect(after.cascadeSourceGroupId, isNull);
        expect(after.successfulDays, 0);
      }
      final failures = await repository.getFailures();
      expect(failures.map((failure) => failure.cardId).toSet(), {root.id});
      final snapshot = failures.single.treeSnapshot;
      for (final card in [first, second, innerMember, downstream]) {
        final cardSnap = snapshot.singleWhere((item) => item.id == card.id);
        expect(cardSnap.cascadeSourceCardId, root.id);
        expect(cardSnap.cascadeSourceGroupId, isNull);
        expect(cardSnap.failureSourceCardId, root.id);
      }
      expect((await repository.getGroup(group.id)).id, group.id);
    });

    test('组先主动级联下游再结算时，下游不误记为独立失败且孤立下游能正确独立失败', () async {
      final m1 = await placedCard('成员一');
      final m2 = await placedCard('成员二');
      final m3 = await placedCard('成员三');
      final group = await createGroup([m1, m2, m3], allowedFailures: 1);
      final downstream = await placedCard('组下游');
      await repository.placeCard(
        cardId: downstream.id,
        parentGroupId: group.id,
      );
      await lightAll([m1, m2, m3, downstream]);

      // 熄灭两项超出容错 1：downstream 被组级联熄灭（cascadeSourceGroupId = group.id）。
      await repository.extinguishCard(cardId: m1.id, failureReason: '熄灭一');
      await repository.extinguishCard(cardId: m2.id, failureReason: '熄灭二');
      expect(
        (await repository.getCard(downstream.id)).cascadeSourceGroupId,
        group.id,
      );

      // 情况 A：组在检查点仍超容错，downstream 不得被误记为 activeExtinguish。
      await moveToPending();
      var failures = await repository.getFailures();
      expect(failures.map((f) => f.cardId).toSet(), {m1.id, m2.id});
      final downstreamSnap = failures.first.treeSnapshot.singleWhere(
        (c) => c.id == downstream.id,
      );
      expect(downstreamSnap.cascadeSourceGroupId, group.id);
      expect(downstreamSnap.cascadeSourceCardId, isNull);
      expect(downstreamSnap.failureSourceCardId, isNotNull);

      // 情况 B：另建一组先超容错级联下游，再在检查点前恢复一名成员让组恢复 lit，
      // 仍停留在熄灭态的下游变成孤立级联，应在检查点记为独立 activeExtinguish。
      final g2m1 = await placedCard('二组一');
      final g2m2 = await placedCard('二组二');
      final g2m3 = await placedCard('二组三');
      final g2 = await createGroup(
        [g2m1, g2m2, g2m3],
        allowedFailures: 1,
        name: '二组',
      );
      final g2Downstream = await placedCard('二组下游');
      await repository.placeCard(cardId: g2Downstream.id, parentGroupId: g2.id);
      await lightAll([g2m1, g2m2, g2m3, g2Downstream]);
      await repository.extinguishCard(cardId: g2m1.id, failureReason: '二组熄灭一');
      await repository.extinguishCard(cardId: g2m2.id, failureReason: '二组熄灭二');
      await repository.lightCard(g2m2.id);

      await moveToNextCheckpoint();
      failures = await repository.getFailures();
      final g2Failures = failures
          .where((f) => f.cardId == g2m1.id || f.cardId == g2Downstream.id)
          .toList();
      expect(g2Failures.map((f) => f.cardId).toSet(), {
        g2m1.id,
        g2Downstream.id,
      });
      expect(
        g2Failures.singleWhere((f) => f.cardId == g2Downstream.id).cause,
        NationalFocusFailureCause.activeExtinguish,
      );
    });

    test('失败快照严格使用 v5 对象结构并冻结组结构', () async {
      final first = await placedCard('第一项');
      final second = await placedCard('第二项');
      final group = await createGroup(
        [first, second],
        allowedFailures: 1,
        name: '晨间组',
      );
      await lightAll([first, second]);
      await moveToPending();
      await moveToNextCheckpoint();

      final failures = await repository.getFailures();
      expect(failures, hasLength(2));
      final failure = failures.first;
      expect(failure.treeGroups, hasLength(1));
      expect(failure.treeGroups.single.id, group.id);
      expect(failure.treeGroups.single.name, '晨间组');
      expect(failure.treeSnapshot, hasLength(2));
      expect(
        failure.treeSnapshot.every((card) => card.groupId == group.id),
        isTrue,
      );

      final raw = await (database.select(
        database.localNationalFocusFailures,
      )..where((row) => row.id.equals(failure.id))).getSingle();
      final decoded = raw.treeSnapshot;
      expect(decoded.startsWith('{'), isTrue);
      expect(decoded.contains('"cards"'), isTrue);
      expect(decoded.contains('"groups"'), isTrue);
    });
  });

  group('Q1 组存在性、作用域与持久化', () {
    test('不同账号看不到对方的组', () async {
      final member = await placedCard('成员');
      final group = await createGroup([member]);
      final other = LocalNationalFocusRepository(
        database: database,
        userId: 'other-user',
        cloudSyncEnabled: false,
        now: () => now,
      );
      addTearDown(other.dispose);

      expect(await other.getTreeGroups(), isEmpty);
      await expectLater(other.getGroup(group.id), throwsStateError);
      expect((await repository.getTreeGroups()).single.id, group.id);
    });

    test('重建仓储后组结构与成员归属保持一致', () async {
      final member = await placedCard('成员');
      final group = await createGroup(
        [member],
        name: '持久组',
        allowedFailures: 0,
      );
      await repository.dispose();
      repository = LocalNationalFocusRepository(
        database: database,
        userId: 'group-user',
        cloudSyncEnabled: false,
        now: () => now,
      );

      final restored = await repository.getGroup(group.id);
      expect(restored.name, '持久组');
      expect(restored.allowedFailures, 0);
      expect((await repository.getCard(member.id)).groupId, group.id);
      expect((await repository.watchTreeGroups().first).single.id, group.id);
    });
  });
}
