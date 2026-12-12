part of 'national_focus_failure_pages.dart';

class NationalFocusFailureTreePage extends StatelessWidget {
  const NationalFocusFailureTreePage({
    super.key,
    required this.failure,
    required this.checkpointLabel,
  });

  final NationalFocusFailure failure;
  final String checkpointLabel;

  @override
  Widget build(BuildContext context) =>
      PactaSurfaces.wrapIfMissing(context, Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    final index = _HistoryTreeIndex(
      failure.treeSnapshot,
      groups: failure.treeGroups,
    );
    final textScaler = MediaQuery.textScalerOf(context);
    final nodeHeight = _historyNodeHeight(context);
    return Scaffold(
      // 二级冻结树是全幅画布页：不再用实心 AppBar 占住上缘，返回与说明
      // 收成两枚 46dp 悬浮圆钮，画面本身铺到屏幕边缘。
      body: SafeArea(
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView(
                  padding: PactaSpacing.pageInsets(
                    context,
                    // 顶部为悬浮圆钮与标题胶囊让出一条高度。
                    top: 64,
                    bottom: PactaSpacing.xl,
                  ),
                  children: [
                    Text(
                      '检查点时的完整树快照',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$checkpointLabel（${failure.cause.label}）',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    if (index.roots.isEmpty)
                      const NationalFocusTreeMessage(
                        icon: Icons.account_tree_outlined,
                        title: '当时树没有节点',
                        message: '这份快照里没有位于树中的节点。',
                      )
                    else
                      NationalFocusTreeCanvas(
                        treeWidth: _historyForestWidth(
                          index,
                          _historyNodeWidth,
                          textScaler,
                        ),
                        treeHeight: _historyForestHeight(
                          index,
                          nodeHeight,
                          textScaler,
                        ),
                        fitViewportToContent: true,
                        // 与实时树一致：多根森林横向并排，初始按整树适应视口展示，
                        // 再由用户按需捏合放大或拖动画布查看细节。
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (
                              var position = 0;
                              position < index.roots.length;
                              position++
                            )
                              _buildBranch(
                                context: context,
                                node: index.roots[position],
                                path: '${position + 1}',
                                index: index,
                                nodeHeight: nodeHeight,
                                textScaler: textScaler,
                              ),
                          ],
                        ),
                      ),
                    if (index.library.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _HistoricalLibrarySection(
                        cards: index.library,
                        onOpen: (card) => _openNode(context, card, index),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: PactaSpacing.xs,
              left: PactaSpacing.sm,
              child: _FailureTreeCircleButton(
                key: const ValueKey('national-focus-failure-tree-back'),
                tooltip: '返回',
                icon: Icons.arrow_back,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Positioned(
              top: PactaSpacing.sm,
              left: 64,
              right: 64,
              child: _CanvasTitlePill(
                text: '当时树（只读）',
                description: checkpointLabel,
              ),
            ),
            const Positioned(
              top: PactaSpacing.xs,
              right: PactaSpacing.sm,
              child: _FailureTreeInfoButton(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBranch({
    required BuildContext context,
    required _HistoryNode node,
    required String path,
    required _HistoryTreeIndex index,
    required double nodeHeight,
    required TextScaler textScaler,
  }) {
    final children = index.childrenOfNode(node);
    final width = index.branchWidth(node, _historyNodeWidth, textScaler);
    final Widget nodeWidget;
    if (node.isCard) {
      final card = node.card!;
      nodeWidget = KeyedSubtree(
        key: ValueKey('national-focus-history-node-${card.id}'),
        child: _HistoricalFocusNode(
          card: card,
          path: path,
          onOpen: () => _openNode(context, card, index),
        ),
      );
    } else {
      final group = node.group!;
      final members = index.membersOf(group.id);
      nodeWidget = NationalFocusGroupContainer(
        key: ValueKey('national-focus-history-group-${group.id}'),
        group: group,
        metrics: index.metricsOf(group.id),
        child: members.isEmpty
            ? Text('这个国策组还没有成员。', style: Theme.of(context).textTheme.bodySmall)
            : Wrap(
                spacing: nationalFocusGroupMemberGap,
                runSpacing: nationalFocusGroupMemberGap,
                children: [
                  for (final member in members)
                    SizedBox(
                      width: _historyNodeWidth,
                      height: nodeHeight,
                      child: KeyedSubtree(
                        key: ValueKey(
                          'national-focus-history-node-${member.id}',
                        ),
                        child: _HistoricalFocusNode(
                          card: member,
                          path: path,
                          onOpen: () => _openNode(context, member, index),
                        ),
                      ),
                    ),
                ],
              ),
      );
    }
    final ownHeight = node.isCard
        ? nodeHeight
        : _historyGroupHeight(index, node.group!.id, textScaler, nodeHeight);
    final childWidths = [
      for (final child in children)
        index.branchWidth(child, _historyNodeWidth, textScaler),
    ];
    final childrenWidth = childWidths.fold<double>(0, (sum, w) => sum + w);
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Center(
            child: SizedBox(
              width: index.ownWidthOf(node, _historyNodeWidth, textScaler),
              height: node.isCard ? ownHeight : null,
              child: nodeWidget,
            ),
          ),
          if (children.isNotEmpty) ...[
            Builder(
              builder: (context) => CustomPaint(
                size: Size(width, _historyBranchGap),
                painter: NationalFocusBranchConnectorPainter(
                  childWidths: childWidths,
                  childLeftInset: (width - childrenWidth) / 2,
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
                for (var position = 0; position < children.length; position++)
                  _buildBranch(
                    context: context,
                    node: children[position],
                    path: '$path.${position + 1}',
                    index: index,
                    nodeHeight: nodeHeight,
                    textScaler: textScaler,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openNode(
    BuildContext context,
    NationalFocusCardSnapshot card,
    _HistoryTreeIndex index,
  ) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                card.name,
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              NationalFocusFieldText(
                label: '当时状态',
                value: card.isInTree
                    ? _historyStateLabel(card.state)
                    : '${_historyStateLabel(card.state)}（当时在卡片库）',
              ),
              const SizedBox(height: 12),
              Text('冻结要求', style: Theme.of(sheetContext).textTheme.titleSmall),
              const SizedBox(height: 8),
              NationalFocusFieldText(
                label: '触发条件',
                value: card.effectiveTriggerCondition,
              ),
              const SizedBox(height: 12),
              NationalFocusFieldText(
                label: '国策规则',
                value: card.effectiveAction,
              ),
              if (card.scope != null) ...[
                const SizedBox(height: 12),
                NationalFocusFieldText(label: '范围', value: card.scope!),
              ],
              if (card.exceptionNotes != null) ...[
                const SizedBox(height: 12),
                NationalFocusFieldText(
                  label: '例外与判例',
                  value: card.exceptionNotes!,
                ),
              ],
              if (card.activeStrengtheningLevel != null) ...[
                const SizedBox(height: 12),
                NationalFocusFieldText(
                  label: '强化等级',
                  value: '等级 ${card.activeStrengtheningLevel}',
                ),
              ],
              const SizedBox(height: 12),
              NationalFocusFieldText(
                label: '记录',
                value:
                    '连续 ${card.currentConsecutiveDays} 天'
                    '，最高 ${card.bestConsecutiveDays} 天'
                    '，成功日 ${card.successfulDays} 天',
              ),
              for (final note in _failureNotes(card, index))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    note,
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  List<String> _failureNotes(
    NationalFocusCardSnapshot card,
    _HistoryTreeIndex index,
  ) {
    final notes = <String>[];
    final failureSourceId = card.failureSourceCardId;
    if (failureSourceId != null) {
      notes.add(
        failureSourceId == card.id
            ? '独立失败来源。'
            : '因「${index.nameOf(failureSourceId)}」连带熄灭。',
      );
    }
    final cascadeSourceId = card.cascadeSourceCardId;
    if (cascadeSourceId != null) {
      final priorState = card.cascadePriorState;
      notes.add(
        '因「${index.nameOf(cascadeSourceId)}」连带熄灭；'
        '熄灭前状态：${priorState == null ? '未知' : _historyStateLabel(priorState)}。',
      );
    }
    final cascadeSourceGroupId = card.cascadeSourceGroupId;
    if (cascadeSourceGroupId != null) {
      final priorState = card.cascadePriorState;
      notes.add(
        '受国策组「${index.groupNameOf(cascadeSourceGroupId)}」连带熄灭；'
        '熄灭前状态：${priorState == null ? '未知' : _historyStateLabel(priorState)}。',
      );
    }
    return notes;
  }
}

/// 二级画布页的唯一说明入口：悬浮圆钮，点按与悬停都弹同一条说明。
class _FailureTreeInfoButton extends StatefulWidget {
  const _FailureTreeInfoButton();

  @override
  State<_FailureTreeInfoButton> createState() => _FailureTreeInfoButtonState();
}

class _FailureTreeInfoButtonState extends State<_FailureTreeInfoButton> {
  final _tooltipKey = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) => Semantics(
    label: '当时树说明',
    button: true,
    child: Tooltip(
      key: _tooltipKey,
      triggerMode: TooltipTriggerMode.tap,
      message:
          '点按节点查看当时状态与冻结要求；快照固定在检查点，此页只读，'
          '不能恢复、改写或用当前规则重算当时节点。',
      child: _FailureTreeCircleButton(
        key: const ValueKey('national-focus-failure-tree-info'),
        tooltip: null,
        icon: Icons.info_outline,
        onPressed: () => _tooltipKey.currentState?.ensureTooltipVisible(),
      ),
    ),
  );
}

/// 全幅画布二级页的悬浮圆钮：46dp 视觉直径、48dp 命中区。
class _FailureTreeCircleButton extends StatelessWidget {
  const _FailureTreeCircleButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String? tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final button = IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints.tightFor(width: 46, height: 46),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(icon, size: PactaIconSizes.md, color: colors.onSurface),
    );
    return Material(
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      shape: CircleBorder(side: BorderSide(color: colors.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: button,
    );
  }
}

/// 顶栏悬浮标题胶囊：在无 AppBar 的只读画布上仍能一眼读到页面身份。
class _CanvasTitlePill extends StatelessWidget {
  const _CanvasTitlePill({required this.text, this.description});

  final String text;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              if (description != null)
                Text(
                  description!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const _historyNodeWidth = 228.0;
const _historyBranchGap = 36.0;

double _historyNodeHeight(BuildContext context) =>
    _historyNodeHeightFor(MediaQuery.textScalerOf(context));

double _historyNodeHeightFor(TextScaler textScaler) =>
    64 + 104 * math.max(1.0, textScaler.scale(1));

/// 历史视角对冻结状态的措辞：描述检查点时已经发生的状态，
/// 而不是沿用实时树里进行时的动作标签（点亮/确认/熄灭）。
String _historyStateLabel(NationalFocusCardState state) => switch (state) {
  NationalFocusCardState.lit => '已点亮',
  NationalFocusCardState.pendingTodayConfirmation => '待今日确认',
  NationalFocusCardState.extinguished => '已熄灭',
};

int _historyGroupColumns(int memberCount) => memberCount >= 2 ? 2 : 1;

double _historyGroupWidth(
  _HistoryTreeIndex index,
  String groupId,
  TextScaler textScaler,
) {
  final members = index.membersOf(groupId);
  final cols = _historyGroupColumns(members.length);
  final scale = math.max(1.0, textScaler.scale(1));
  final raw =
      cols * _historyNodeWidth +
      math.max(0, cols - 1) * nationalFocusGroupMemberGap +
      nationalFocusGroupPadding * 2 +
      4;
  return math.max(raw, 256.0 * scale);
}

/// 横向并排时整片森林的宽度：各根分支宽度之和。
double _historyForestWidth(
  _HistoryTreeIndex index,
  double nodeWidth,
  TextScaler textScaler,
) {
  var width = 0.0;
  for (final root in index.roots) {
    width += index.branchWidth(root, nodeWidth, textScaler);
  }
  return width;
}

/// 冻结组框的高度：与实时树同一套 1–2 列网格常量，组头高度按当前字号重算。
double _historyGroupHeight(
  _HistoryTreeIndex index,
  String groupId,
  TextScaler textScaler,
  double nodeHeight,
) {
  return nationalFocusGroupFrameHeightFor(textScaler) +
      _historyMembersHeight(index, groupId, nodeHeight, textScaler);
}

/// 横向并排时整片森林的高度：各根分支高度的最大值。
double _historyForestHeight(
  _HistoryTreeIndex index,
  double nodeHeight,
  TextScaler textScaler,
) {
  var height = 0.0;
  for (final root in index.roots) {
    height = math.max(
      height,
      _historyBranchHeight(index, root, nodeHeight, textScaler),
    );
  }
  return height;
}

double _historyBranchHeight(
  _HistoryTreeIndex index,
  _HistoryNode node,
  double nodeHeight,
  TextScaler textScaler,
) {
  final own = node.isCard
      ? nodeHeight
      : _historyGroupHeight(index, node.group!.id, textScaler, nodeHeight);
  final children = index.childrenOfNode(node);
  if (children.isEmpty) return own;
  final childHeight = children
      .map(
        (child) => _historyBranchHeight(index, child, nodeHeight, textScaler),
      )
      .reduce(math.max);
  return own + _historyBranchGap + childHeight;
}

double _historyMembersHeight(
  _HistoryTreeIndex index,
  String groupId,
  double nodeHeight,
  TextScaler textScaler,
) {
  final members = index.membersOf(groupId);
  if (members.isEmpty) return 20 * math.max(1.0, textScaler.scale(1));
  final cols = _historyGroupColumns(members.length);
  final rows = (members.length + cols - 1) ~/ cols;
  return rows * nodeHeight + (rows - 1) * nationalFocusGroupMemberGap;
}

/// 冻结快照里的一个树节点：卡片或国策组。
