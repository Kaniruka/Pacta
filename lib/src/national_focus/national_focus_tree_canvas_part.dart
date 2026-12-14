part of 'national_focus_tree_page.dart';

extension _NationalFocusTreeCanvasSection on _NationalFocusTreePageState {
  /// 全幅画布：从视口左上角铺到右下角（含状态栏与悬浮胶囊之后），画布
  /// 本身不再包页头、工具栏、结算横幅或滚动视图。悬浮控件是唯一叠加层。
  Widget buildCanvas(BuildContext context) {
    final notifier = PracticeCanvasChrome.maybeImmersiveOf(context);
    if (notifier == null) {
      return _buildCanvasBody(context, immersive: _immersive, embedded: false);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, immersive, _) =>
          _buildCanvasBody(context, immersive: immersive, embedded: true),
    );
  }

  Widget _buildCanvasBody(
    BuildContext context, {
    required bool immersive,
    required bool embedded,
  }) => StreamBuilder<_NationalFocusTreeSnapshot>(
    stream: _treeSnapshotStream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: NationalFocusTreeMessage(
            icon: Icons.error_outline,
            title: '无法读取国策树',
            message: formatUserError(snapshot.error!),
          ),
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

      final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
      final mobile =
          MediaQuery.sizeOf(context).width <
          PactaSpacing.navigationRailBreakpoint;
      if (roots.isNotEmpty) _ensureLayout(roots, structure);

      final placementCard = _placementCard;
      final media = MediaQuery.of(context);
      final headerRowHeight = PactaPageHeader.resolveRowHeight(context);
      final topInset = media.padding.top + PactaSpacing.lg;
      final notices = _buildCanvasNotices(context);
      final hasNoticesBelowHeader =
          placementCard != null ||
          notices.isNotEmpty ||
          (!immersive && widget.startupAlerts != null);
      final showConfirm = !immersive && pendingCount > 0;
      final headerBottom =
          topInset + headerRowHeight + PactaPageHeader.bottomGap;
      // 画布取景只占顶栏、确认行、底栏与工具胶囊之外的真实空白区。
      final safeCanvasInsets = immersive
          ? EdgeInsets.fromLTRB(
              gutter,
              PactaSpacing.lg,
              gutter,
              media.viewPadding.bottom + PactaSpacing.lg,
            )
          : EdgeInsets.fromLTRB(
              gutter,
              headerBottom +
                  (showConfirm
                      ? _canvasControlMinSize + PactaSpacing.sm * 2
                      : 0),
              mobile
                  ? gutter
                  : gutter + _canvasControlMinSize + PactaSpacing.sm,
              mobile
                  ? PactaSpacing.bottomBarInset(context) + 44 + PactaSpacing.md
                  : PactaSpacing.xl,
            );
      return Stack(
        fit: StackFit.expand,
        children: [
          NationalFocusTreeCanvas(
            key: _canvasKey,
            treeWidth: _forestWidth,
            treeHeight: _forestHeightValue,
            fillViewport: true,
            immersive: immersive,
            safeCanvasInsets: safeCanvasInsets,
            child: roots.isEmpty
                ? const SizedBox.shrink()
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var index = 0; index < roots.length; index++)
                        _buildBranch(
                          node: roots[index],
                          path: '${index + 1}',
                          structure: structure,
                          blockedParentIds: blockedParentIds,
                          placementContainsActiveCard:
                              placementContainsActiveCard,
                          placementContainsLitCard: placementContainsLitCard,
                          hasExtinguishedAncestor: false,
                          hasPendingAncestor: false,
                        ),
                    ],
                  ),
          ),
          if (roots.isEmpty && placementCard == null)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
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
              ),
            ),
          if (roots.isEmpty && placementCard != null)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  child: const NationalFocusTreeMessage(
                    icon: Icons.touch_app_outlined,
                    title: '选择树中的父节点',
                    message: '树中暂时没有可选父节点；你可以把这张卡放到顶层。',
                  ),
                ),
              ),
            ),
          if (!immersive)
            if (mobile)
              Positioned(
                left: 0,
                right: 0,
                bottom: PactaSpacing.bottomBarInset(context) + PactaSpacing.md,
                child: Center(
                  child: _CanvasToolDock(
                    mobile: true,
                    detailed: _detailed,
                    viewEnabled: placementCard == null && !_viewBusy,
                    createEnabled: placementCard == null,
                    immersiveEnabled: placementCard == null,
                    onToggleView: _saveView,
                    onCreateCard: _createCard,
                    onCreateGroup: _createGroup,
                    onLibrary: placementCard == null ? _openLibrary : null,
                    onFit: () => _canvasKey.currentState?.fitViewport(),
                    onOpenFailureRecords: _openFailureRecords,
                    onImmersive: () => _setImmersive(true),
                  ),
                ),
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(right: gutter),
                  child: _CanvasToolDock(
                    mobile: false,
                    detailed: _detailed,
                    viewEnabled: placementCard == null && !_viewBusy,
                    createEnabled: placementCard == null,
                    immersiveEnabled: placementCard == null,
                    onToggleView: _saveView,
                    onCreateCard: _createCard,
                    onCreateGroup: _createGroup,
                    onLibrary: placementCard == null ? _openLibrary : null,
                    onFit: () => _canvasKey.currentState?.fitViewport(),
                    onOpenFailureRecords: _openFailureRecords,
                    onImmersive: () => _setImmersive(true),
                  ),
                ),
              ),
          if (immersive && !embedded)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: EdgeInsets.only(right: gutter),
                child: _CanvasImmersiveRestore(
                  onRestore: () => _setImmersive(false),
                ),
              ),
            ),
          if (showConfirm || hasNoticesBelowHeader)
            Positioned(
              top: headerBottom,
              left: gutter,
              right: gutter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showConfirm)
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        height: _canvasControlMinSize,
                        child: _CanvasConfirmPill(
                          pendingCount: pendingCount,
                          confirming: _confirming,
                          enabled: placementCard == null,
                          onConfirm: _confirmToday,
                        ),
                      ),
                    ),
                  if (showConfirm && hasNoticesBelowHeader)
                    const SizedBox(height: PactaSpacing.sm),
                  if (!immersive && widget.startupAlerts != null)
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: math.min(
                            560,
                            MediaQuery.sizeOf(context).width - gutter * 2,
                          ),
                        ),
                        child: widget.startupAlerts!,
                      ),
                    ),
                  if (placementCard != null)
                    _CanvasPlacementBanner(
                      cardName: placementCard.name,
                      onPlaceTop: () => _placeAt(null),
                      onCancel: _cancelPlacement,
                    ),
                  for (final notice in notices)
                    Padding(
                      padding: const EdgeInsets.only(top: PactaSpacing.sm),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.min(
                              560,
                              MediaQuery.sizeOf(context).width - gutter * 2,
                            ),
                          ),
                          child: _CanvasNotice(child: notice),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  /// 视图偏好与事务错误的轻量提示；沉浸画布只隐藏常规控件，错误仍要可见。
  List<Widget> _buildCanvasNotices(BuildContext context) => [
    if (_viewBusy) const Text('正在更新视图…'),
    if (_viewReadFailed || _viewSaveFailed)
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: PactaInlineError(
              _viewReadFailed ? '视图偏好读取失败，暂用简洁视图。' : '视图偏好未保存，请重试。',
            ),
          ),
          TextButton(
            onPressed: _viewBusy
                ? null
                : _viewReadFailed
                ? _loadView
                : () => _saveView(_detailed),
            child: Text(_viewReadFailed ? '重试读取' : '重试保存'),
          ),
        ],
      ),
    if (_error != null) PactaInlineError(_error!),
  ];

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
