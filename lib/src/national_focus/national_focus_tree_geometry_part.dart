part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeGeometry on _NationalFocusTreePageState {
  /// 画布几何缓存：分支宽/高在结构、详简视图或字号变化前保持不变。
  ///
  /// `_branchWidth`/`_branchHeight` 是递归的，而且每个节点又要为自己的子行
  /// 再算一遍子节点宽度；每次 setState 都重算是 O(n²) 的拖拽开销。这里用
  /// 结构实例（`_structure()` 已经按内容去重）+ 详简 + 字号标尺作键，
  /// 命中时直接读表。
  void _ensureLayout(
    List<NationalFocusTreeNodeRef> roots,
    NationalFocusTreeStructure structure,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    if (identical(structure, _layoutStructure) &&
        _layoutDetailed == _detailed &&
        _layoutTextScale == textScale) {
      return;
    }
    final widths = <String, double>{};
    final heights = <String, double>{};
    // 自底向上记忆化：递归分支也走同一张表，`_branchWidthOf` 才能对每个
    // 后代节点命中；否则只有根被算过，子分支宽度全读成 0。
    double widthOf(NationalFocusTreeNodeRef node) {
      final cached = widths[node.id];
      if (cached != null) return cached;
      final ownWidth = node.isCard
          ? _treeNodeWidth
          : _groupFrameWidthFor(node.group!.id, structure);
      final children = structure.childrenOf(node);
      final width = children.isEmpty
          ? ownWidth + 16
          : math.max(
              ownWidth,
              children.fold<double>(0, (sum, child) => sum + widthOf(child)),
            );
      widths[node.id] = width;
      return width;
    }

    double heightOf(NationalFocusTreeNodeRef node) {
      final cached = heights[node.id];
      if (cached != null) return cached;
      final own = node.isCard
          ? _nodeHeight
          : _groupHeight(node.group!.id, structure);
      final children = structure.childrenOf(node);
      final height = children.isEmpty
          ? own
          : own + _branchGap + children.map(heightOf).reduce(math.max);
      heights[node.id] = height;
      return height;
    }

    var forestWidth = 0.0;
    var forestHeight = 0.0;
    for (final root in roots) {
      forestWidth += widthOf(root);
      forestHeight = math.max(forestHeight, heightOf(root));
    }
    _branchWidths = widths;
    _forestWidth = forestWidth;
    _forestHeightValue = forestHeight;
    _layoutStructure = structure;
    _layoutDetailed = _detailed;
    _layoutTextScale = textScale;
  }

  double _branchWidthOf(NationalFocusTreeNodeRef node) =>
      _branchWidths[node.id] ?? 0;
  String? _cascadeSourceLabelOf(
    NationalFocusCard card,
    NationalFocusTreeStructure structure,
  ) {
    final groupId = card.cascadeSourceGroupId;
    if (groupId != null) {
      return '国策组「${structure.groupsById[groupId]?.name ?? '上游国策组'}」';
    }
    final sourceCardId = card.cascadeSourceCardId;
    if (sourceCardId == null) return null;
    return structure.cardsById[sourceCardId]?.name ?? '父节点';
  }

  bool _nodeIsExtinguished(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) {
    if (node.isCard) {
      return node.card!.state == NationalFocusCardState.extinguished;
    }
    return structure.metricsOf(node.id).isExtinguished;
  }

  bool _nodeIsPending(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) {
    if (node.isCard) {
      return node.card!.state ==
          NationalFocusCardState.pendingTodayConfirmation;
    }
    return structure.metricsOf(node.id).derivedState ==
        NationalFocusCardState.pendingTodayConfirmation;
  }

  int _groupColumns(int memberCount) => _detailed
      ? (memberCount >= 2 ? 2 : 1)
      : (memberCount >= 3 ? 3 : math.max(1, memberCount));

  double get _groupMemberWidth => _detailed ? _detailedNodeWidth : 92.0;

  double get _groupMemberHeight => _detailed
      ? _nodeHeight
      : 76.0 * MediaQuery.textScalerOf(context).scale(1);

  /// 组框高度：组头 + 按详简列数排布后的成员行总高度，与容器读同一组常量。
  double _groupHeight(String groupId, NationalFocusTreeStructure structure) {
    final members = structure.membersOf(groupId);
    final frame = nationalFocusGroupFrameHeight(context, compact: !_detailed);
    if (members.isEmpty) return frame;
    final cols = _groupColumns(members.length);
    final rows = (members.length + cols - 1) ~/ cols;
    return frame +
        rows * _groupMemberHeight +
        (rows - 1) * nationalFocusGroupMemberGap;
  }

  double get _treeNodeWidth => _detailed ? _detailedNodeWidth : 148;

  /// 详细视图的初始可读下限：以默认字号 0.85× 的可读性为基准，按当前
  /// 文本缩放换算为等价画布比例（2.0× 字号时为 0.425×，卡片字号仍相当于
  /// 默认字号的 0.85×）。字号不大于默认值时不做额外放大。
  double get _detailedMinimumFitScale {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return 0.85 / math.max(1.0, textScale);
  }

  /// 简洁视图的初始可读下限：简洁节点更小（名称 titleSmall／bodySmall），
  /// 全览拟合在宽森林下会缩成不可读的缩略图，这里同样按文本缩放换算。
  double get _compactMinimumFitScale {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return 0.8 / math.max(1.0, textScale);
  }

  double get _branchGap => 36;

  /// 节点高度：详细视图固定单行标题 + 单行胶囊 + 最多三行规则。
  ///
  /// 1x 恒为 128dp；2x 为 204dp，既放得下最坏组合，又把底部留白压在紧凑范围内。
  double get _nodeHeight {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return _detailed ? _detailedNodeHeightFor(scale) : 100.0 * scale;
  }

  double _groupFrameWidthFor(
    String groupId,
    NationalFocusTreeStructure structure,
  ) {
    final members = structure.membersOf(groupId);
    final cols = _groupColumns(members.length);
    final pad = _detailed
        ? nationalFocusGroupPadding
        : nationalFocusGroupCompactPadding;
    final raw =
        cols * _groupMemberWidth +
        math.max(0, cols - 1) * nationalFocusGroupMemberGap +
        pad * 2 +
        4;
    return math.max(raw, _detailed ? 256.0 : 172.0);
  }

  /// 分支里是否有任何点亮/待确认的卡片：决定能否放进熄灭父节点下。
  bool _branchContainsActiveCard(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) =>
      structure
          .branchCardsOf(node.isCard ? node.id : '')
          .any((card) => card.state != NationalFocusCardState.extinguished) ||
      (structure
              .membersOf(node.id)
              .any(
                (card) => card.state != NationalFocusCardState.extinguished,
              ) &&
          !node.isCard);

  /// 分支里是否有任何已点亮的卡片：决定能否放进待确认父节点下。
  bool _branchContainsLitCard(
    NationalFocusTreeNodeRef node,
    NationalFocusTreeStructure structure,
  ) =>
      structure
          .branchCardsOf(node.isCard ? node.id : '')
          .any((card) => card.state == NationalFocusCardState.lit) ||
      (structure
              .membersOf(node.id)
              .any((card) => card.state == NationalFocusCardState.lit) &&
          !node.isCard);
}
