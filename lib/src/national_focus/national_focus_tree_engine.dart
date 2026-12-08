import 'dart:math' as math;

import 'national_focus_models.dart';

export 'national_focus_cascade_planner.dart';

/// Pure in-process representation of one card node inside the National Focus
/// tree graph (decoupled from Drift rows).
class NationalFocusTreeCardNode {
  const NationalFocusTreeCardNode({
    required this.id,
    required this.isInTree,
    required this.state,
    required this.createdAt,
    this.deletedAt,
    this.parentId,
    this.groupId,
    this.parentGroupId,
    this.maintenanceCycleStarted = false,
    this.failureReason,
    this.cascadeSourceCardId,
    this.cascadeSourceGroupId,
    this.cascadePriorState,
  });

  final String id;
  final bool isInTree;
  final DateTime? deletedAt;
  final String? parentId;
  final String? groupId;
  final String? parentGroupId;
  final NationalFocusCardState state;
  final DateTime createdAt;
  final bool maintenanceCycleStarted;
  final String? failureReason;
  final String? cascadeSourceCardId;
  final String? cascadeSourceGroupId;
  final NationalFocusCardState? cascadePriorState;
}

/// Pure in-process representation of one group node inside the National Focus
/// tree graph (decoupled from Drift rows).
class NationalFocusTreeGroupNode {
  const NationalFocusTreeGroupNode({
    required this.id,
    required this.allowedFailures,
    required this.createdAt,
    this.parentCardId,
    this.parentGroupId,
  });

  final String id;
  final String? parentCardId;
  final String? parentGroupId;
  final int allowedFailures;
  final DateTime createdAt;
}

/// 树上节点的统一引用：卡片或国策组。
class NationalFocusTreeRef {
  const NationalFocusTreeRef.card(NationalFocusTreeCardNode this.card)
    : group = null,
      isCard = true;

  const NationalFocusTreeRef.group(NationalFocusTreeGroupNode this.group)
    : card = null,
      isCard = false;

  final NationalFocusTreeCardNode? card;
  final NationalFocusTreeGroupNode? group;
  final bool isCard;

  String get id => isCard ? card!.id : group!.id;

  String? get parentCardId => isCard ? card!.parentId : group!.parentCardId;

  String? get parentGroupId =>
      isCard ? card!.parentGroupId : group!.parentGroupId;
}

/// 祖先链遍历结果：chain 由近到远，broken 表示链条断裂（节点已不在树上）。
class NationalFocusAncestorWalk {
  const NationalFocusAncestorWalk({required this.chain, required this.broken});

  final List<NationalFocusTreeRef> chain;
  final bool broken;
}

/// 向下遍历的结果：下游卡片与下游组。
class NationalFocusDownstream {
  const NationalFocusDownstream({required this.cards, required this.groups});

  final List<NationalFocusTreeCardNode> cards;
  final List<NationalFocusTreeGroupNode> groups;
}

/// Pure in-process graph index for National Focus cards, groups, ancestor
/// walks, downstream traversals, topological ordering, and N-of-M group
/// state derivation.
class NationalFocusTreeIndex {
  NationalFocusTreeIndex({
    required List<NationalFocusTreeCardNode> cards,
    required List<NationalFocusTreeGroupNode> groups,
  }) : cardsById = {for (final card in cards) card.id: card},
       groupsById = {for (final group in groups) group.id: group} {
    for (final card in cards) {
      if (card.deletedAt != null) continue;
      final groupId = card.groupId;
      if (groupId != null) {
        membersByGroup.putIfAbsent(groupId, () => []).add(card);
      } else if (card.parentId != null) {
        childCardsByCard.putIfAbsent(card.parentId!, () => []).add(card);
      } else if (card.parentGroupId != null) {
        childCardsByGroup.putIfAbsent(card.parentGroupId!, () => []).add(card);
      }
    }
    for (final group in groups) {
      final parentCardId = group.parentCardId;
      if (parentCardId != null) {
        childGroupsByCard.putIfAbsent(parentCardId, () => []).add(group);
      } else if (group.parentGroupId != null) {
        childGroupsByGroup
            .putIfAbsent(group.parentGroupId!, () => [])
            .add(group);
      }
    }
  }

  final Map<String, NationalFocusTreeCardNode> cardsById;
  final Map<String, NationalFocusTreeGroupNode> groupsById;

  /// 结算期间的状态覆盖：写库前先在内存里推进整棵树，再一次性落盘。
  final Map<String, NationalFocusCardState> stateOverrides = {};
  final Map<String, List<NationalFocusTreeCardNode>> membersByGroup = {};
  final Map<String, List<NationalFocusTreeCardNode>> childCardsByCard = {};
  final Map<String, List<NationalFocusTreeCardNode>> childCardsByGroup = {};
  final Map<String, List<NationalFocusTreeGroupNode>> childGroupsByCard = {};
  final Map<String, List<NationalFocusTreeGroupNode>> childGroupsByGroup = {};

  /// 用假想的父指针计算组的祖先链（重挂前的循环与熄灭判定）。
  NationalFocusAncestorWalk ancestorsOfGroupAt({
    required String groupId,
    required String? parentCardId,
    required String? parentGroupId,
  }) {
    final chain = <NationalFocusTreeRef>[];
    final visited = <String>{groupId};
    String? nextCardId = parentCardId;
    String? nextGroupId = parentGroupId;
    while (nextCardId != null || nextGroupId != null) {
      final cardId = nextCardId;
      if (cardId != null) {
        if (!visited.add(cardId)) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final card = cardsById[cardId];
        if (card == null) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(NationalFocusTreeRef.card(card));
        nextCardId = card.parentId;
        nextGroupId = card.parentGroupId;
      } else {
        final groupKey = nextGroupId!;
        if (!visited.add(groupKey)) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final group = groupsById[groupKey];
        if (group == null) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(NationalFocusTreeRef.group(group));
        nextCardId = group.parentCardId;
        nextGroupId = group.parentGroupId;
      }
    }
    return NationalFocusAncestorWalk(chain: chain, broken: false);
  }

  /// 从 [ref] 的直接父开始向上一路取引用；组成员跳过自身所属组，从组的父继续上行。
  NationalFocusAncestorWalk ancestorsOf(NationalFocusTreeRef ref) {
    final chain = <NationalFocusTreeRef>[];
    final visited = <String>{ref.id};
    String? parentCardId;
    String? parentGroupId;
    final refCard = ref.card;
    if (refCard != null && refCard.groupId != null) {
      final ownGroup = groupsById[refCard.groupId!];
      if (ownGroup == null) {
        return NationalFocusAncestorWalk(chain: chain, broken: true);
      }
      visited.add(ownGroup.id);
      parentCardId = ownGroup.parentCardId;
      parentGroupId = ownGroup.parentGroupId;
    } else {
      parentCardId = ref.parentCardId;
      parentGroupId = ref.parentGroupId;
    }
    while (parentCardId != null || parentGroupId != null) {
      final cardId = parentCardId;
      if (cardId != null) {
        if (!visited.add(cardId)) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final card = cardsById[cardId];
        if (card == null) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(NationalFocusTreeRef.card(card));
        parentCardId = card.parentId;
        parentGroupId = card.parentGroupId;
      } else {
        final groupId = parentGroupId!;
        if (!visited.add(groupId)) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        final group = groupsById[groupId];
        if (group == null) {
          return NationalFocusAncestorWalk(chain: chain, broken: true);
        }
        chain.add(NationalFocusTreeRef.group(group));
        parentCardId = group.parentCardId;
        parentGroupId = group.parentGroupId;
      }
    }
    return NationalFocusAncestorWalk(chain: chain, broken: false);
  }

  /// 卡片当前状态（含结算期内的内存推进）。
  NationalFocusCardState stateOf(NationalFocusTreeCardNode card) =>
      stateOverrides[card.id] ?? card.state;

  /// 祖先链上的卡片（由近到远，穿透国策组）。
  List<NationalFocusTreeCardNode> ancestorCardsOf(
    NationalFocusTreeCardNode card,
  ) => [
    for (final ref in ancestorsOf(NationalFocusTreeRef.card(card)).chain)
      if (ref.card != null) ref.card!,
  ];

  /// 祖先链是否阻挡手动点亮／确认及其具体原因；全为已点亮时返回 `null`。
  NationalFocusAncestorBlockReason? ancestorBlockReason(
    List<NationalFocusTreeRef> chain,
  ) {
    var hasPending = false;
    for (final ref in chain) {
      final card = ref.card;
      final state = card != null
          ? stateOf(card)
          : metricsFor(ref.id).derivedState;
      if (state == NationalFocusCardState.extinguished) {
        return NationalFocusAncestorBlockReason.extinguished;
      }
      if (state == NationalFocusCardState.pendingTodayConfirmation) {
        hasPending = true;
      }
    }
    return hasPending
        ? NationalFocusAncestorBlockReason.pendingTodayConfirmation
        : null;
  }

  /// 祖先链上是否存在熄灭或待今日确认的卡片或国策组。
  bool isBlockedByAncestor(List<NationalFocusTreeRef> chain) =>
      ancestorBlockReason(chain) != null;

  /// 批量确认时这张卡是否被上游挡住：祖先卡片或祖先国策组熄灭即挡住。
  bool isBlockedForConfirmation(NationalFocusTreeCardNode card) {
    final ancestors = ancestorsOf(NationalFocusTreeRef.card(card));
    if (ancestors.broken) return true;
    return isBlockedByAncestor(ancestors.chain);
  }

  /// [ref] 本身或它的祖先链上是否出现节点 [nodeId]（卡片或组）。
  bool pathContains(NationalFocusTreeRef ref, String nodeId) {
    if (ref.id == nodeId) return true;
    final walk = ancestorsOf(ref);
    if (walk.broken) return true;
    return walk.chain.any((ancestor) => ancestor.id == nodeId);
  }

  bool hasDirectChildren(String cardId) =>
      (childCardsByCard[cardId] ?? const []).isNotEmpty ||
      (childGroupsByCard[cardId] ?? const []).isNotEmpty;

  bool hasActiveDownstreamCards(String groupId) =>
      downstreamCardsOfGroup(groupId).any(
        (card) =>
            card.state == NationalFocusCardState.lit ||
            card.state == NationalFocusCardState.pendingTodayConfirmation,
      );

  NationalFocusTreeRef? resolveParent({
    required String? parentCardId,
    required String? parentGroupId,
  }) {
    if (parentCardId == null && parentGroupId == null) return null;
    if (parentCardId != null) {
      final parent = cardsById[parentCardId];
      if (parent == null || !parent.isInTree) {
        throw StateError('所选父节点不存在或不在当前用户的树中。');
      }
      if (parent.groupId != null) {
        throw StateError('国策组成员不能作为父节点；请改用所属国策组。');
      }
      return NationalFocusTreeRef.card(parent);
    }
    final group = groupsById[parentGroupId!];
    if (group == null) {
      throw StateError('所选父国策组不存在或不在当前用户的树中。');
    }
    return NationalFocusTreeRef.group(group);
  }

  /// 卡片名下整支下游：私有子卡、挂在卡片下的子组及其下游。
  List<NationalFocusTreeCardNode> descendantCardsOf(
    String cardId, {
    bool includeGroupMembers = false,
  }) => _walkTree(
    start: NationalFocusTreeRef.card(cardsById[cardId]!),
    includeGroupMembers: includeGroupMembers,
  ).cards;

  /// 卡片名下所有下游国策组（不含成员所在的组本身）。
  List<NationalFocusTreeGroupNode> descendantGroupsOfCard(String cardId) =>
      _walkTree(
        start: NationalFocusTreeRef.card(cardsById[cardId]!),
        includeGroupMembers: false,
      ).groups;

  /// 组的下游卡片：挂在组下的卡片、下游组下的卡片，以及它们的整支子树。
  List<NationalFocusTreeCardNode> downstreamCardsOfGroup(String groupId) =>
      _walkTree(
        start: NationalFocusTreeRef.group(groupsById[groupId]!),
        includeGroupMembers: false,
      ).cards;

  List<NationalFocusTreeGroupNode> downstreamGroupsOfGroup(String groupId) =>
      _walkTree(
        start: NationalFocusTreeRef.group(groupsById[groupId]!),
        includeGroupMembers: false,
      ).groups;

  /// 组下面整支分支：下游卡片、下游组，以及沿途每个子组的成员。
  NationalFocusDownstream downstreamBranchOfGroup(String groupId) => _walkTree(
    start: NationalFocusTreeRef.group(groupsById[groupId]!),
    includeGroupMembers: true,
  );

  NationalFocusDownstream _walkTree({
    required NationalFocusTreeRef start,
    required bool includeGroupMembers,
  }) {
    final cards = <NationalFocusTreeCardNode>[];
    final groups = <NationalFocusTreeGroupNode>[];
    final seenCards = <String>{start.id};
    final seenGroups = <String>{};
    final pendingCards = <String>[];
    final pendingGroups = <String>[];

    if (start.isCard) {
      pendingCards.add(start.id);
    } else {
      seenGroups.add(start.id);
      pendingGroups.add(start.id);
    }

    void visitCard(NationalFocusTreeCardNode card) {
      if (!seenCards.add(card.id)) return;
      cards.add(card);
      pendingCards.add(card.id);
    }

    void visitGroup(NationalFocusTreeGroupNode group) {
      if (!seenGroups.add(group.id)) return;
      groups.add(group);
      pendingGroups.add(group.id);
    }

    while (pendingCards.isNotEmpty || pendingGroups.isNotEmpty) {
      if (pendingCards.isNotEmpty) {
        final current = pendingCards.removeLast();
        for (final child in childCardsByCard[current] ?? const []) {
          visitCard(child);
        }
        for (final group in childGroupsByCard[current] ?? const []) {
          visitGroup(group);
        }
      } else {
        final current = pendingGroups.removeLast();
        if (includeGroupMembers || current != start.id) {
          for (final member in membersByGroup[current] ?? const []) {
            visitCard(member);
          }
        }
        for (final child in childCardsByGroup[current] ?? const []) {
          visitCard(child);
        }
        for (final group in childGroupsByGroup[current] ?? const []) {
          visitGroup(group);
        }
      }
    }
    return NationalFocusDownstream(cards: cards, groups: groups);
  }

  /// 树内卡片按父先子后的顺序排列；国策组作为一层容器参与排序。
  List<NationalFocusTreeCardNode> treeCardsInTopologicalOrder() {
    final ordered = <NationalFocusTreeCardNode>[];
    final seenCards = <String>{};
    final seenGroups = <String>{};
    final roots = <NationalFocusTreeRef>[
      for (final card in cardsById.values)
        if (card.isInTree &&
            card.deletedAt == null &&
            card.groupId == null &&
            card.parentId == null &&
            card.parentGroupId == null)
          NationalFocusTreeRef.card(card),
      for (final group in groupsById.values)
        if (group.parentCardId == null && group.parentGroupId == null)
          NationalFocusTreeRef.group(group),
    ]..sort(_compareRefs);

    final stack = <NationalFocusTreeRef>[...roots.reversed];
    while (stack.isNotEmpty) {
      final current = stack.removeLast();
      if (current.isCard) {
        if (!seenCards.add(current.id)) continue;
        ordered.add(current.card!);
        stack.addAll(_childrenOfCard(current.id).reversed);
      } else {
        if (!seenGroups.add(current.id)) continue;
        stack.addAll(_childrenOfGroup(current.id).reversed);
      }
    }
    return ordered;
  }

  List<NationalFocusTreeRef> _childrenOfCard(String cardId) =>
      <NationalFocusTreeRef>[
        for (final card in childCardsByCard[cardId] ?? const [])
          NationalFocusTreeRef.card(card),
        for (final group in childGroupsByCard[cardId] ?? const [])
          NationalFocusTreeRef.group(group),
      ]..sort(_compareRefs);

  List<NationalFocusTreeRef> _childrenOfGroup(String groupId) {
    final members = <NationalFocusTreeRef>[
      for (final member in membersByGroup[groupId] ?? const [])
        NationalFocusTreeRef.card(member),
    ]..sort(_compareRefs);
    final downstream = <NationalFocusTreeRef>[
      for (final card in childCardsByGroup[groupId] ?? const [])
        NationalFocusTreeRef.card(card),
      for (final group in childGroupsByGroup[groupId] ?? const [])
        NationalFocusTreeRef.group(group),
    ]..sort(_compareRefs);
    return [...members, ...downstream];
  }

  int _compareRefs(NationalFocusTreeRef left, NationalFocusTreeRef right) {
    final leftCreated = left.card?.createdAt ?? left.group!.createdAt;
    final rightCreated = right.card?.createdAt ?? right.group!.createdAt;
    final byCreated = leftCreated.compareTo(rightCreated);
    return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
  }

  NationalFocusGroupDerivedMetrics metricsFor(
    String groupId, {
    int? allowedFailuresOverride,
    Map<String, NationalFocusCardState> extraMemberStates = const {},
    Set<String> excludeCardIds = const {},
  }) {
    final storedAllowedFailures =
        allowedFailuresOverride ?? groupsById[groupId]?.allowedFailures ?? 0;
    var memberCount = 0;
    var litCount = 0;
    var pendingCount = 0;
    var extinguishedCount = 0;
    void count(NationalFocusCardState state) {
      memberCount++;
      switch (state) {
        case NationalFocusCardState.lit:
          litCount++;
        case NationalFocusCardState.pendingTodayConfirmation:
          pendingCount++;
        case NationalFocusCardState.extinguished:
          extinguishedCount++;
      }
    }

    for (final member in membersByGroup[groupId] ?? const []) {
      if (excludeCardIds.contains(member.id)) continue;
      count(extraMemberStates[member.id] ?? stateOf(member));
    }
    for (final entry in extraMemberStates.entries) {
      if (excludeCardIds.contains(entry.key)) continue;
      if (cardsById[entry.key]?.groupId == groupId) continue;
      count(entry.value);
    }
    final effectiveAllowedFailures = math.min(
      math.max(0, storedAllowedFailures),
      math.max(0, memberCount - 1),
    );
    return NationalFocusGroupDerivedMetrics(
      memberCount: memberCount,
      litCount: litCount,
      pendingCount: pendingCount,
      extinguishedCount: extinguishedCount,
      effectiveAllowedFailures: effectiveAllowedFailures,
      minRequiredCount: memberCount == 0
          ? 0
          : math.max(1, memberCount - effectiveAllowedFailures),
    );
  }
}

/// Whether leaving the tree requires a card to re-confirm instead of staying lit.
bool needsRelightingOnLeavingTree(NationalFocusTreeCardNode card) =>
    card.state == NationalFocusCardState.lit ||
    card.state == NationalFocusCardState.pendingTodayConfirmation ||
    card.cascadePriorState == NationalFocusCardState.lit ||
    card.cascadePriorState == NationalFocusCardState.pendingTodayConfirmation;
