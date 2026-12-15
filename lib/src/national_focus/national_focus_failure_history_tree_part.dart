part of 'national_focus_failure_pages.dart';

class _HistoryNode {
  const _HistoryNode.card(NationalFocusCardSnapshot this.card) : group = null;

  const _HistoryNode.group(NationalFocusGroup this.group) : card = null;

  final NationalFocusCardSnapshot? card;
  final NationalFocusGroup? group;

  bool get isCard => card != null;

  String get id => card?.id ?? group!.id;

  // 同 NationalFocusTreeNodeRef：卡片父指针为空时不能落到 group! 上。
  String? get parentCardId {
    final card = this.card;
    return card != null ? card.parentId : group!.parentCardId;
  }

  String? get parentGroupId {
    final card = this.card;
    return card != null ? card.parentGroupId : group!.parentGroupId;
  }

  DateTime get createdAt => card?.createdAt ?? group!.createdAt;
}

/// Groups one frozen snapshot into a browsable forest without changing it.
///
/// Only isInTree nodes participate in the tree; cards that were in the
/// library at the checkpoint are kept aside. Group containers are frozen too:
/// they wrap their `groupId` members exactly as they did at the checkpoint.
/// A corrupt parent cycle is broken by promoting the node to a root instead of
/// recursing forever.
class _HistoryTreeIndex {
  _HistoryTreeIndex(
    List<NationalFocusCardSnapshot> snapshot, {
    List<NationalFocusGroup> groups = const [],
  }) : byId = {for (final card in snapshot) card.id: card},
       groupsById = {for (final group in groups) group.id: group} {
    for (final card in snapshot) {
      if (!card.isInTree) {
        library.add(card);
        continue;
      }
      final groupId = card.groupId;
      if (groupId != null && groupsById.containsKey(groupId)) {
        membersByGroup.putIfAbsent(groupId, () => []).add(card);
        continue;
      }
      final parentGroupId = card.parentGroupId;
      if (parentGroupId != null &&
          groupsById.containsKey(parentGroupId) &&
          !_hasAncestorId(targetId: card.id, startGroupId: parentGroupId)) {
        childCardsByGroup.putIfAbsent(parentGroupId, () => []).add(card);
        continue;
      }
      final parentId = card.parentId;
      final parent = parentId == null ? null : byId[parentId];
      final resolvedParentId =
          parent != null && parent.isInTree && !_wouldCycle(card, parent)
          ? parentId
          : null;
      childrenByParent.putIfAbsent(resolvedParentId, () => []).add(card);
    }
    for (final group in groups) {
      final parentCardId = group.parentCardId;
      if (parentCardId != null &&
          byId[parentCardId]?.isInTree == true &&
          !_wouldCycleGroup(group, parentCardId: parentCardId)) {
        childGroupsByCard.putIfAbsent(parentCardId, () => []).add(group);
        continue;
      }
      final parentGroupId = group.parentGroupId;
      if (parentGroupId != null &&
          groupsById.containsKey(parentGroupId) &&
          !_wouldCycleGroup(group, parentGroupId: parentGroupId)) {
        childGroupsByGroup.putIfAbsent(parentGroupId, () => []).add(group);
        continue;
      }
      childGroupsByRoot.add(group);
    }
    roots = [
      for (final card in childrenByParent[null] ?? const [])
        _HistoryNode.card(card),
      for (final group in childGroupsByRoot) _HistoryNode.group(group),
    ]..sort(_compareNodes);
  }

  final Map<String, NationalFocusCardSnapshot> byId;
  final Map<String, NationalFocusGroup> groupsById;
  final Map<String?, List<NationalFocusCardSnapshot>> childrenByParent = {};
  final Map<String, List<NationalFocusCardSnapshot>> membersByGroup = {};
  final Map<String, List<NationalFocusCardSnapshot>> childCardsByGroup = {};
  final Map<String, List<NationalFocusGroup>> childGroupsByCard = {};
  final Map<String, List<NationalFocusGroup>> childGroupsByGroup = {};
  final List<NationalFocusGroup> childGroupsByRoot = [];
  final List<NationalFocusCardSnapshot> library = [];
  late final List<_HistoryNode> roots;

  bool _wouldCycle(
    NationalFocusCardSnapshot card,
    NationalFocusCardSnapshot parent,
  ) => _hasAncestorId(targetId: card.id, startCardId: parent.id);

  bool _wouldCycleGroup(
    NationalFocusGroup group, {
    String? parentCardId,
    String? parentGroupId,
  }) => _hasAncestorId(
    targetId: group.id,
    startCardId: parentCardId,
    startGroupId: parentGroupId,
  );

  bool _hasAncestorId({
    required String targetId,
    String? startCardId,
    String? startGroupId,
  }) {
    String? cardId = startCardId;
    String? groupId = startGroupId;
    final visited = <String>{};
    while (cardId != null || groupId != null) {
      if (cardId != null) {
        if (cardId == targetId) return true;
        if (!visited.add('card:$cardId')) return false;
        final card = byId[cardId];
        if (card == null || !card.isInTree) return false;
        cardId = card.parentId;
        groupId = cardId == null ? (card.parentGroupId ?? card.groupId) : null;
      } else if (groupId != null) {
        if (groupId == targetId) return true;
        if (!visited.add('group:$groupId')) return false;
        final parentGroup = groupsById[groupId];
        if (parentGroup == null) return false;
        cardId = parentGroup.parentCardId;
        groupId = cardId == null ? parentGroup.parentGroupId : null;
      }
    }
    return false;
  }

  List<NationalFocusCardSnapshot> membersOf(String groupId) =>
      membersByGroup[groupId] ?? const [];

  /// 组框外挂在组下面的节点：组内成员不在此列，它们在组框内部。
  List<_HistoryNode> childrenOfNode(_HistoryNode node) {
    final refs = <_HistoryNode>[];
    if (node.isCard) {
      for (final card in childrenByParent[node.id] ?? const []) {
        refs.add(_HistoryNode.card(card));
      }
      for (final group in childGroupsByCard[node.id] ?? const []) {
        refs.add(_HistoryNode.group(group));
      }
    } else {
      for (final card in childCardsByGroup[node.id] ?? const []) {
        refs.add(_HistoryNode.card(card));
      }
      for (final group in childGroupsByGroup[node.id] ?? const []) {
        refs.add(_HistoryNode.group(group));
      }
    }
    refs.sort(_compareNodes);
    return refs;
  }

  List<NationalFocusCardSnapshot> childrenOf(String cardId) =>
      childrenByParent[cardId] ?? const [];

  String nameOf(String cardId) => byId[cardId]?.name ?? '父节点';

  String groupNameOf(String groupId) => groupsById[groupId]?.name ?? '上游国策组';

  NationalFocusGroupDerivedMetrics metricsOf(String groupId) {
    final group = groupsById[groupId];
    if (group == null) {
      return const NationalFocusGroupDerivedMetrics(
        memberCount: 0,
        litCount: 0,
        pendingCount: 0,
        extinguishedCount: 0,
        effectiveAllowedFailures: 0,
        minRequiredCount: 0,
      );
    }
    return group.deriveMetrics([
      for (final member in membersOf(groupId))
        NationalFocusCard(
          id: member.id,
          name: member.name,
          triggerCondition: member.triggerCondition,
          action: member.action,
          isInTree: member.isInTree,
          state: member.state,
          groupId: groupId,
          createdAt: member.createdAt,
          updatedAt: member.updatedAt,
        ),
    ]);
  }

  int get depth => _depth(roots, <String>{});

  int _depth(List<_HistoryNode> nodes, Set<String> visited) {
    var best = 0;
    for (final node in nodes) {
      if (visited.contains(node.id)) continue;
      final next = {...visited, node.id};
      final children = childrenOfNode(node);
      final childDepth = _depth(children, next);
      final memberDepth = node.isCard
          ? 0
          : 1 +
                _depth([
                  for (final member in membersOf(node.id))
                    _HistoryNode.card(member),
                ], next);
      best = math.max(best, 1 + math.max(childDepth, memberDepth));
    }
    return best;
  }

  double branchWidth(
    _HistoryNode node,
    double nodeWidth,
    TextScaler textScaler,
  ) => _branchWidth(node, nodeWidth, textScaler, <String>{});

  /// 冻结组框的宽度：与实时树详细视图同款 1–2 列网格，保留容错胶囊不折行的余量。
  double ownWidthOf(
    _HistoryNode node,
    double nodeWidth,
    TextScaler textScaler,
  ) => node.isCard
      ? nodeWidth
      : _historyGroupWidth(this, node.group!.id, textScaler);

  double _branchWidth(
    _HistoryNode node,
    double nodeWidth,
    TextScaler textScaler,
    Set<String> visited,
  ) {
    final children = childrenOfNode(node);
    final ownWidth = ownWidthOf(node, nodeWidth, textScaler);
    if (visited.contains(node.id) || children.isEmpty) return ownWidth + 16;
    final next = {...visited, node.id};
    final childrenWidth = children.fold<double>(
      0,
      (width, child) =>
          width + _branchWidth(child, nodeWidth, textScaler, next),
    );
    return math.max(ownWidth + 16, childrenWidth);
  }

  int _compareNodes(_HistoryNode left, _HistoryNode right) {
    final byCreated = left.createdAt.compareTo(right.createdAt);
    return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
  }
}

class _HistoricalFocusNode extends StatelessWidget {
  const _HistoricalFocusNode({
    required this.card,
    required this.path,
    required this.onOpen,
  });

  final NationalFocusCardSnapshot card;
  final String path;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // 画布本身是 surfaceContainerLow：历史节点必须换成卡片底色再加一圈
    // 细边框，否则整张卡融进画布，节点边界和可点区域都读不出来。
    final cardSurface = PactaSurfaces.cardFor(Theme.of(context).brightness);
    // 冻结快照里的 iconKey 决定节点图标；待今日确认仍用沙漏表达未确认。
    final statusIcon = switch (card.state) {
      NationalFocusCardState.pendingTodayConfirmation => Icons.hourglass_top,
      _ => nationalFocusIconData(card.iconKey),
    };
    final iconBackground = switch (card.state) {
      NationalFocusCardState.lit => PactaStatusColors.of(
        context,
      ).successContainer,
      NationalFocusCardState.pendingTodayConfirmation =>
        colors.tertiaryContainer,
      NationalFocusCardState.extinguished => colors.surfaceContainerHighest,
    };
    final iconColor = switch (card.state) {
      NationalFocusCardState.lit => PactaStatusColors.of(
        context,
      ).onSuccessContainer,
      NationalFocusCardState.pendingTodayConfirmation =>
        colors.onTertiaryContainer,
      NationalFocusCardState.extinguished => colors.onSurfaceVariant,
    };
    final isIndependentFailure = card.failureSourceCardId == card.id;
    final isCascaded =
        !isIndependentFailure &&
        (card.cascadeSourceCardId != null ||
            card.cascadeSourceGroupId != null ||
            card.failureSourceCardId != null);
    return Semantics(
      button: true,
      label:
          '历史节点 $path，${card.name}，${_historyStateLabel(card.state)}，'
          '连续 ${card.currentConsecutiveDays} 天，打开冻结要求',
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(PactaSpacing.cardRadius),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PactaSpacing.sm,
              vertical: PactaSpacing.xs,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: iconBackground,
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Icon(
                    statusIcon,
                    size: PactaIconSizes.md,
                    color: iconColor,
                  ),
                ),
                const SizedBox(height: PactaSpacing.xxs),
                Text(
                  card.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: PactaSpacing.xxs),
                Text(
                  '${_historyStateLabel(card.state)}，连续 ${card.currentConsecutiveDays} 天',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  card.effectiveAction,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (isIndependentFailure || isCascaded) ...[
                  const SizedBox(height: PactaSpacing.xs),
                  PactaStatusBadge(
                    label: isIndependentFailure ? '独立失败' : '连带熄灭',
                    tone: isIndependentFailure
                        ? PactaStatusBadgeTone.error
                        : PactaStatusBadgeTone.warning,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoricalLibrarySection extends StatelessWidget {
  const _HistoricalLibrarySection({required this.cards, required this.onOpen});

  final List<NationalFocusCardSnapshot> cards;
  final ValueChanged<NationalFocusCardSnapshot> onOpen;

  @override
  Widget build(BuildContext context) => Card(
    child: PactaDisclosureSection(
      title: Text('当时在卡片库（${cards.length}）'),
      subtitle: const Text('这些节点在检查点不在树中，按当时快照只读展示。'),
      children: [
        for (final card in cards)
          ListTile(
            leading: NationalFocusCardIconWell(
              iconKey: card.iconKey,
              diameter: PactaIconSizes.lg,
            ),
            title: Text('卡片库内：${card.name}'),
            subtitle: Text(
              '${_historyStateLabel(card.state)}：${card.effectiveAction}',
            ),
            onTap: () => onOpen(card),
          ),
      ],
    ),
  );
}
