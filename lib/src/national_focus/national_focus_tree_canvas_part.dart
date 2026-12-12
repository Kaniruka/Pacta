part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeCanvasSection on _NationalFocusTreePageState {
  /// 全幅画布铺到悬浮胶囊下方：底部安全区由外壳 `extendBody` 注入，这里不再
  /// 让出，只有左右与顶部安全区保留。
  Widget buildCanvas(BuildContext context) => SafeArea(
    bottom: false,
    child: StreamBuilder<_NationalFocusTreeSnapshot>(
      stream: _treeSnapshotStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return NationalFocusTreeMessage(
            icon: Icons.error_outline,
            title: '无法读取国策树',
            message: formatUserError(snapshot.error!),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final treeSnapshot = snapshot.data!;
        final cards = treeSnapshot.cards;
        final structure = treeSnapshot.structure;
        final pendingCount = cards
            .where(
              (card) =>
                  card.state == NationalFocusCardState.pendingTodayConfirmation,
            )
            .length;
        // 顶层节点同时包含独立卡片与国策组：组是一等容器节点，与卡片共享
        // 同一套连接线与布局公式，不再是一条画在卡片下面才出现的特例。
        final roots = structure.roots;
        final placementRef = _placementCard == null
            ? null
            : NationalFocusTreeNodeRef.card(_placementCard!);
        final blockedParentIds = placementRef == null
            ? <String>{}
            : (structure.descendantIds(placementRef)..add(placementRef.id));
        final placementContainsActiveCard =
            placementRef != null &&
            _branchContainsActiveCard(placementRef, structure);
        final placementContainsLitCard =
            placementRef != null &&
            _branchContainsLitCard(placementRef, structure);

        // 页头、工具栏、提示横幅、空态与画布共用同一条纵轴：横向边距只能
        // 来自这一个 gutter 真源，页面里不再散落硬编码的 20dp。
        final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
        if (roots.isNotEmpty) _ensureLayout(roots, structure);

        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                key: const PageStorageKey<String>('national-focus-tree'),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // 画布保留全宽，页头与其它目的地共用 960 内容列：
                        // 宽屏切换目的地时标题左边距不跳。
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: PactaSpacing.maxContentWidth,
                            ),
                            child: _TreePageHeader(
                              onCreateCard: _placementCard == null
                                  ? _createCard
                                  : null,
                              onCreateGroup: _placementCard == null
                                  ? _createGroup
                                  : null,
                              pendingCount: pendingCount,
                              confirming: _confirming,
                              onConfirm: _placementCard == null
                                  ? _confirmToday
                                  : null,
                              onLibrary: _placementCard == null
                                  ? () => _openLibrary()
                                  : null,
                              onOpenFailureRecords: _openFailureRecords,
                              onOpenAiAnalysis: _placementCard == null
                                  ? widget.onOpenAiAnalysis
                                  : null,
                              detailed: _detailed,
                              onViewSelected:
                                  _placementCard == null && !_viewBusy
                                  ? _saveView
                                  : null,
                              // 每日结算摘要并进工具栏同一行：不再在页头与
                              // 画布之间孤悬一段 20dp 左边距的独立文本。
                              checkpointSummary: _checkpointSummary,
                            ),
                          ),
                        ),
                        if (_viewBusy)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                            child: const Text('正在更新视图…'),
                          ),
                        if (_viewReadFailed || _viewSaveFailed)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: PactaInlineError(
                                    _viewReadFailed
                                        ? '视图偏好读取失败，暂用简洁视图。'
                                        : '视图偏好未保存，请重试。',
                                  ),
                                ),
                                TextButton(
                                  onPressed: _viewBusy
                                      ? null
                                      : _viewReadFailed
                                      ? _loadView
                                      : () => _saveView(_detailed),
                                  child: Text(
                                    _viewReadFailed ? '重试读取' : '重试保存',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_placementCard case final card?)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
                            child: _PlacementBanner(
                              card: card,
                              onCancel: _cancelPlacement,
                            ),
                          ),
                        if (_error != null)
                          Padding(
                            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
                            child: PactaInlineError(_error!),
                          ),
                      ],
                    ),
                  ),
                  if (_placementCard != null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
                      sliver: SliverToBoxAdapter(
                        child: _TopLevelPosition(
                          isSelecting: _placementCard != null,
                          onTap: _placementCard == null
                              ? null
                              : () => _placeAt(null),
                        ),
                      ),
                    ),
                  if (roots.isEmpty && _placementCard == null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 20),
                      sliver: SliverToBoxAdapter(
                        child: NationalFocusTreeMessage(
                          icon: Icons.account_tree_outlined,
                          title: '还没有国策',
                          message: '先在卡片库创建国策卡，再回到这里选择顶层或父节点。',
                          action: FilledButton.icon(
                            onPressed: _openLibrary,
                            icon: const Icon(
                              Icons.library_books_outlined,
                              size: PactaIconSizes.sm,
                            ),
                            label: const Text('打开卡片库'),
                          ),
                        ),
                      ),
                    )
                  else if (roots.isNotEmpty)
                    // 实时树填满页头与提示横幅下方的全部剩余视口：
                    // 小/中树不再在卡片中下部截断后留下整条背景空带。
                    // 高度由 SliverConstraints 直接算出（不用
                    // SliverFillRemaining 的 intrinsic 路径，避免 LayoutBuilder
                    // 与 intrinsic 冲突）；内容超高时由页面滚动承接，历史
                    // 只读冻结树仍保持 fitViewportToContent 的紧凑展示。
                    SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final remaining =
                            constraints.viewportMainAxisExtent -
                            constraints.precedingScrollExtent;
                        final canvasHeight = math.max(
                          nationalFocusTreeCanvasMinHeight,
                          remaining - 8 - 16,
                        );
                        return SliverPadding(
                          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 16),
                          sliver: SliverToBoxAdapter(
                            child: SizedBox(
                              height: canvasHeight,
                              child: NationalFocusTreeCanvas(
                                treeWidth: _forestWidth,
                                treeHeight: _forestHeightValue,
                                // 简洁与详细视图都先给可读取景：初始比例
                                // 不低于默认字号 0.8× / 0.85× 的等价可读
                                // 下限，全览交给「适应屏幕」。
                                minimumFitScale: _detailed
                                    ? _detailedMinimumFitScale
                                    : _compactMinimumFitScale,
                                fillViewport: true,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (
                                      var index = 0;
                                      index < roots.length;
                                      index++
                                    )
                                      _buildBranch(
                                        node: roots[index],
                                        path: '${index + 1}',
                                        structure: structure,
                                        blockedParentIds: blockedParentIds,
                                        placementContainsActiveCard:
                                            placementContainsActiveCard,
                                        placementContainsLitCard:
                                            placementContainsLitCard,
                                        hasExtinguishedAncestor: false,
                                        hasPendingAncestor: false,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 20),
                      sliver: SliverToBoxAdapter(
                        child: NationalFocusTreeMessage(
                          icon: Icons.touch_app_outlined,
                          title: '选择树中的父节点',
                          message: '树中暂时没有可选父节点；你可以把这张卡放到顶层。',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _buildBranch({
    required NationalFocusTreeNodeRef node,
    required String path,
    required NationalFocusTreeStructure structure,
    required Set<String> blockedParentIds,
    required bool placementContainsActiveCard,
    required bool placementContainsLitCard,
    required bool hasExtinguishedAncestor,
    required bool hasPendingAncestor,
  }) {
    final children = structure.childrenOf(node);
    final selecting = _placementCard != null;
    final targetBranchIsExtinguished =
        hasExtinguishedAncestor || _nodeIsExtinguished(node, structure);
    final targetBranchIsPending =
        hasPendingAncestor || _nodeIsPending(node, structure);
    final isBlocked =
        blockedParentIds.contains(node.id) ||
        (placementContainsActiveCard && targetBranchIsExtinguished) ||
        (placementContainsLitCard && targetBranchIsPending);
    final ancestorBlockReason = hasExtinguishedAncestor
        ? NationalFocusAncestorBlockReason.extinguished
        : (hasPendingAncestor
              ? NationalFocusAncestorBlockReason.pendingTodayConfirmation
              : null);
    final Widget nodeWidget;
    if (node.isCard) {
      final card = node.card!;
      nodeWidget = _NationalFocusTreeNode(
        card: card,
        path: path,
        detailed: _detailed,
        selecting: selecting,
        blocked: isBlocked,
        onSelect: selecting && !isBlocked ? () => _placeAt(card.id) : null,
        onOpen: selecting
            ? null
            : () => _openNodeActions(
                card: card,
                ancestorBlockReason: ancestorBlockReason,
                cascadeSourceLabel: _cascadeSourceLabelOf(card, structure),
              ),
      );
    } else {
      final group = node.group!;
      nodeWidget = NationalFocusGroupContainer(
        key: ValueKey('national-focus-group-${group.id}'),
        group: group,
        metrics: structure.metricsOf(group.id),
        compact: !_detailed,
        selecting: selecting,
        blocked: isBlocked,
        onHeaderTap: selecting
            ? (isBlocked ? null : () => _placeAtGroup(group.id))
            : () => _openGroupActions(group),
        onMenuPressed: selecting ? null : () => _openGroupActions(group),
        child: _buildGroupMembers(group, structure),
      );
    }
    final nodeWidth = node.isCard
        ? _treeNodeWidth
        : _groupFrameWidthFor(node.group!.id, structure);
    final height = node.isCard
        ? _nodeHeight
        : _groupHeight(node.group!.id, structure);
    // 分支宽度 = max(自身宽度, 子分支总宽)：组框比成员宽，子节点行必须
    // 在组框下方居中，连接线也要跟着居中，否则竖线会歪在组框一侧。
    // 子分支宽度来自本次快照的几何缓存，不再逐节点重走递归。
    final childWidths = [for (final child in children) _branchWidthOf(child)];
    final childrenWidth = childWidths.fold<double>(0, (sum, w) => sum + w);
    final width = math.max(
      nodeWidth + (children.isEmpty ? 16 : 0),
      childrenWidth,
    );
    final childLeftInset = (width - childrenWidth) / 2;
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Center(
            child: SizedBox(
              width: nodeWidth,
              height: node.isCard ? height : null,
              child: KeyedSubtree(
                key: ValueKey('national-focus-node-${node.id}'),
                child: nodeWidget,
              ),
            ),
          ),
          if (children.isNotEmpty) ...[
            Builder(
              builder: (context) => CustomPaint(
                size: Size(width, _branchGap),
                painter: NationalFocusBranchConnectorPainter(
                  childWidths: childWidths,
                  childLeftInset: childLeftInset,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  strokeWidth: math.max(
                    2,
                    1.25 / NationalFocusTreeCanvasScale.of(context),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < children.length; index++)
                  _buildBranch(
                    node: children[index],
                    path: '$path.${index + 1}',
                    structure: structure,
                    blockedParentIds: blockedParentIds,
                    placementContainsActiveCard: placementContainsActiveCard,
                    placementContainsLitCard: placementContainsLitCard,
                    hasExtinguishedAncestor: targetBranchIsExtinguished,
                    hasPendingAncestor: targetBranchIsPending,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 组框内的成员行：成员始终是独立可点节点，组只提供容器底色。
  Widget _buildGroupMembers(
    NationalFocusGroup group,
    NationalFocusTreeStructure structure,
  ) {
    final members = structure.membersOf(group.id);
    if (members.isEmpty) {
      return Text('这个国策组还没有成员。', style: Theme.of(context).textTheme.bodySmall);
    }
    final selecting = _placementCard != null;
    return Wrap(
      spacing: nationalFocusGroupMemberGap,
      runSpacing: nationalFocusGroupMemberGap,
      children: [
        for (final member in members)
          SizedBox(
            width: _groupMemberWidth,
            height: _groupMemberHeight,
            child: KeyedSubtree(
              key: ValueKey('national-focus-node-${member.id}'),
              child: _NationalFocusTreeNode(
                card: member,
                path: member.name,
                detailed: _detailed,
                compactInGroup: !_detailed,
                // 组成员不能作为父节点：组才是可选的容器，成员只是原子节点。
                selecting: selecting,
                blocked: selecting,
                onSelect: null,
                onOpen: selecting
                    ? null
                    : () => _openNodeActions(
                        card: member,
                        ancestorBlockReason: structure.ancestorBlockReason(
                          NationalFocusTreeNodeRef.card(member),
                        ),
                        cascadeSourceLabel: _cascadeSourceLabelOf(
                          member,
                          structure,
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
