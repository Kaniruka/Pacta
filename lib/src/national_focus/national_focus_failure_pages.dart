import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../focus/focus_time_zones.dart';
import '../profile/account_time_zone.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_status_colors.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_disclosure_section.dart';
import '../ui/pacta_error_text.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'national_focus_group_widgets.dart';
import 'national_focus_icons.dart';
import 'national_focus_models.dart';
import 'national_focus_repository.dart';
import 'national_focus_shared_widgets.dart';

class _FailureExplanationDialog extends StatefulWidget {
  const _FailureExplanationDialog({required this.initialExplanation});

  final String? initialExplanation;

  @override
  State<_FailureExplanationDialog> createState() =>
      _FailureExplanationDialogState();
}

class _FailureExplanationDialogState extends State<_FailureExplanationDialog> {
  late String _explanation = widget.initialExplanation ?? '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('补充失败记录说明'),
    content: TextFormField(
      initialValue: _explanation,
      autofocus: true,
      maxLength: 500,
      minLines: 2,
      maxLines: 5,
      onChanged: (value) => _explanation = value,
      decoration: const InputDecoration(
        labelText: '说明（可选）',
        hintText: '可以补充背景，也可以留空清除已有说明',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(''),
        child: const Text('清除说明'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_explanation),
        child: const Text('保存'),
      ),
    ],
  );
}

class NationalFocusFailureHistoryPage extends StatefulWidget {
  const NationalFocusFailureHistoryPage({
    super.key,
    required this.repository,
    required this.displayTimeZoneId,
    this.accountCheckpointTimeZoneId,
    this.nextCheckpointAt,
  });

  final NationalFocusRepository repository;
  final String displayTimeZoneId;

  /// 结算用的账号时区；为空时按 [displayTimeZoneId] 推出（再回落到北京时间）。
  final String? accountCheckpointTimeZoneId;

  /// 本批之后的检查点。页面不再复述检查点规则，这个值仍由调用方传入，
  /// 供看板与树页复用同一个瞬时点。
  final DateTime? nextCheckpointAt;

  @override
  State<NationalFocusFailureHistoryPage> createState() =>
      _NationalFocusFailureHistoryPageState();
}

class _NationalFocusFailureHistoryPageState
    extends State<NationalFocusFailureHistoryPage> {
  late Future<List<NationalFocusFailure>> _failures;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _failures = widget.repository.getFailures();
  }

  Future<void> _editExplanation(NationalFocusFailure failure) async {
    final explanation = await showDialog<String>(
      context: context,
      builder: (_) => _FailureExplanationDialog(
        initialExplanation: failure.sharedExplanation,
      ),
    );
    if (explanation == null || !mounted) return;
    try {
      await widget.repository.updateFailureExplanation(
        batchId: failure.batchId,
        explanation: explanation,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(formatUserError(error))));
      }
    }
  }

  /// 标记整组失败记录为已回顾。不需要填写说明，也不改写失败结果；
  /// 重复触发同一组时仓储层是幂等的。
  Future<void> _markReviewed(NationalFocusFailure failure) async {
    try {
      await widget.repository.markFailureReviewed(batchId: failure.batchId);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(formatUserError(error))));
      }
    }
  }

  Future<void> _openFailureTree(NationalFocusFailure failure) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusFailureTreePage(
          failure: failure,
          checkpointLabel: _formatCheckpoint(failure.checkpointAt),
        ),
      ),
    );
  }

  String get _effectiveDisplayZoneId =>
      widget.displayTimeZoneId == AccountTimeZones.fallbackId
      ? (widget.accountCheckpointTimeZoneId ??
            AccountTimeZones.defaultNationalFocusTimeZoneId)
      : widget.displayTimeZoneId;

  String _formatCheckpoint(DateTime checkpoint) {
    final zoneId = _effectiveDisplayZoneId;
    final local = FocusTimeZones.contains(zoneId)
        ? timezone.TZDateTime.from(checkpoint, FocusTimeZones.location(zoneId))
        : checkpoint.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) =>
      PactaSurfaces.wrapIfMissing(context, Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('国策失败记录')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: FutureBuilder<List<NationalFocusFailure>>(
              future: _failures,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text(formatUserError(snapshot.error!)));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final grouped = <String, List<NationalFocusFailure>>{};
                for (final failure in snapshot.data!) {
                  grouped.putIfAbsent(failure.batchId, () => []).add(failure);
                }
                final batches = grouped.values.toList(growable: false);
                final unreviewed = batches
                    .where((batch) => batch.any((item) => !item.isReviewed))
                    .length;
                final summaryRow = Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(
                    batches.isEmpty
                        ? '还没有记录'
                        : '未回顾 $unreviewed / 共 ${batches.length} 批',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
                if (batches.isEmpty) {
                  return ListView(
                    padding: PactaSpacing.pageInsets(
                      context,
                      top: PactaSpacing.xs,
                      bottom: PactaSpacing.lg,
                    ),
                    children: [
                      summaryRow,
                      const SizedBox(height: PactaSpacing.xl),
                      const NationalFocusTreeMessage(
                        icon: Icons.event_available,
                        title: '还没有国策失败记录',
                        message: '检查点结算后仍待确认的节点会在这里成批出现。',
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: PactaSpacing.pageInsets(
                    context,
                    top: PactaSpacing.xs,
                    bottom: PactaSpacing.lg,
                  ),
                  itemCount: batches.length + 1,
                  separatorBuilder: (_, index) =>
                      SizedBox(height: index == 0 ? 0 : PactaSpacing.md),
                  itemBuilder: (context, index) {
                    if (index == 0) return summaryRow;
                    final batch = batches[index - 1];
                    return _FailureBatchCard(
                      key: ValueKey(
                        'national-focus-batch-state-${batch.first.batchId}',
                      ),
                      failures: batch,
                      checkpointLabel: _formatCheckpoint(
                        batch.first.checkpointAt,
                      ),
                      onOpenTree: () => _openFailureTree(batch.first),
                      onEditExplanation: () => _editExplanation(batch.first),
                      onMarkReviewed: () => _markReviewed(batch.first),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

const _maxCollapsedFailureNodes = 3;

/// 高对比失败批次卡：时间戳标题 + 右上角更多菜单 + 状态徽标 + 细线分割的节点行。
///
/// 节点行不用裸 ListTile：左侧是当时的卡片图标井，右侧按需展示节点名与独立原因，
/// 行间只留一条柔化发丝线。超过 3 个节点时默认收起其余节点并提供内联展开切换；
/// 共同说明仅在确实填写过时出现；底部动作条始终单行左右平衡。
class _FailureBatchCard extends StatefulWidget {
  const _FailureBatchCard({
    super.key,
    required this.failures,
    required this.checkpointLabel,
    required this.onOpenTree,
    required this.onEditExplanation,
    required this.onMarkReviewed,
  });

  final List<NationalFocusFailure> failures;
  final String checkpointLabel;
  final VoidCallback onOpenTree;
  final VoidCallback onEditExplanation;
  final VoidCallback onMarkReviewed;

  @override
  State<_FailureBatchCard> createState() => _FailureBatchCardState();
}

class _FailureBatchCardState extends State<_FailureBatchCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final failures = widget.failures;
    final representative = failures.first;
    final isReviewed = failures.every((failure) => failure.isReviewed);
    final reasons = <String>{representative.cause.label};
    for (final failure in failures) {
      final reason = failure.failureReason?.trim();
      if (reason != null && reason.isNotEmpty) reasons.add(reason);
    }
    final explanation = representative.sharedExplanation?.trim();
    final hasExplanation = explanation != null && explanation.isNotEmpty;
    final hasOverflow = failures.length > _maxCollapsedFailureNodes;
    final visibleFailures = (_expanded || !hasOverflow)
        ? failures
        : failures.take(_maxCollapsedFailureNodes).toList(growable: false);
    final remainingCount = failures.length - _maxCollapsedFailureNodes;
    return Card(
      key: ValueKey('national-focus-failure-batch-${representative.batchId}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    '${widget.checkpointLabel}（${failures.length} 个节点）',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: PactaFonts.semibold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                PactaPopupMenuButton<String>(
                  key: ValueKey(
                    'national-focus-failure-batch-menu-${representative.batchId}',
                  ),
                  tooltip: '更多',
                  icon: const Icon(Icons.more_vert, size: PactaIconSizes.md),
                  onSelected: (value) {
                    if (value == 'explanation') widget.onEditExplanation();
                  },
                  items: [
                    PactaMenuItem(
                      value: 'explanation',
                      label: hasExplanation ? '编辑共同说明' : '补充说明',
                    ),
                  ],
                ),
              ],
            ),
            // 胶囊从属于这张批次卡的标题，节点列表是独立内容块。间距做成
            // 上小下大（8 → 16），胶囊就不会因为贴近图标井而被误读成第一条
            // 节点的标签。
            const SizedBox(height: PactaSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final reason in reasons)
                  PactaStatusBadge(
                    label: reason,
                    tone: reason == representative.cause.label
                        ? PactaStatusBadgeTone.error
                        : PactaStatusBadgeTone.neutral,
                  ),
                PactaStatusBadge(
                  label: isReviewed ? '已回顾' : '未回顾',
                  icon: isReviewed
                      ? Icons.check_circle_outline
                      : Icons.schedule,
                  tone: isReviewed
                      ? PactaStatusBadgeTone.neutral
                      : PactaStatusBadgeTone.warning,
                ),
              ],
            ),
            const SizedBox(height: PactaSpacing.md),
            for (final failure in visibleFailures)
              // 同级节点之间只留白、不画线：一条发丝线在这里既抢注意力，
              // 又和「内容区 / 操作区」那条真正的边界线撞权重。
              _FailureNodeRow(
                failure: failure,
                batchCauseLabel: representative.cause.label,
                hasSharedExplanation: hasExplanation,
              ),
            if (hasOverflow) ...[
              _FailureHairline(color: colors.outlineVariant),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: ValueKey(
                    'national-focus-failure-batch-toggle-${representative.batchId}',
                  ),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: PactaIconSizes.sm,
                  ),
                  label: Text(_expanded ? '收起' : '展开其余 $remainingCount 个节点'),
                ),
              ),
            ],
            if (hasExplanation) ...[
              const SizedBox(height: PactaSpacing.sm),
              NationalFocusInfoCallout(message: explanation),
            ],
            const SizedBox(height: PactaSpacing.sm),
            _FailureHairline(color: colors.outlineVariant),
            const SizedBox(height: PactaSpacing.xs),
            Row(
              // 左右分组的两个动作：次要的「查看当时树」在左、主要的「标记
              // 已回顾」在右，中间空白由 spaceBetween 产生。两个按钮都不包
              // Flexible——包上之后它们只拿到剩余空间的均分值（中间还夹着
              // 一个 Spacer 时更窄），4–5 个汉字的常规按钮会被压成两行。
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  key: const ValueKey('national-focus-failure-open-tree'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: widget.onOpenTree,
                  icon: const Icon(
                    Icons.account_tree_outlined,
                    size: PactaIconSizes.sm,
                  ),
                  label: const Text('查看当时树'),
                ),
                if (!isReviewed)
                  FilledButton.tonalIcon(
                    key: const ValueKey('national-focus-mark-reviewed'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: widget.onMarkReviewed,
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: PactaIconSizes.sm,
                    ),
                    label: const Text('标记已回顾'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 批次卡内的分界线：只在「内容区」与「操作区」之间出现一次。
///
/// 同级节点之间不再画线，因此这条线是这张卡里唯一的水平分隔，可以用足
/// 不透明度——它承担的是区域边界，而不是列表装饰。
class _FailureHairline extends StatelessWidget {
  const _FailureHairline({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: PactaSpacing.xs),
    child: DecoratedBox(
      decoration: BoxDecoration(color: color),
      child: const SizedBox(height: 1, width: double.infinity),
    ),
  );
}

/// 失败卡片的组归因名称：仅当这张卡是因国策组超出容错而连带熄灭时才有。
String? _failureGroupName(
  NationalFocusFailure failure,
  NationalFocusCardSnapshot? snapshot,
) {
  final groupId = snapshot?.cascadeSourceGroupId;
  if (groupId == null) return null;
  for (final group in failure.treeGroups) {
    if (group.id == groupId) return group.name;
  }
  return '上游国策组';
}

String? _nodeFailureSubtitle({
  required NationalFocusFailure failure,
  required String batchCauseLabel,
  required bool hasSharedExplanation,
}) {
  final rawReason = failure.failureReason?.trim();
  if (rawReason != null && rawReason.isNotEmpty) {
    if (rawReason == batchCauseLabel || rawReason == failure.cause.label) {
      return null;
    }
    return failure.cause.label == batchCauseLabel
        ? rawReason
        : '${failure.cause.label}：$rawReason';
  }
  if (failure.cause == NationalFocusFailureCause.activeExtinguish &&
      !hasSharedExplanation) {
    return '原因未填写';
  }
  if (failure.cause.label != batchCauseLabel) {
    return failure.cause.label;
  }
  return null;
}

/// 单个失败节点：当时图标井 + 节点名 + 按需原因，两行紧凑排布。
class _FailureNodeRow extends StatelessWidget {
  const _FailureNodeRow({
    required this.failure,
    required this.batchCauseLabel,
    required this.hasSharedExplanation,
  });

  final NationalFocusFailure failure;
  final String batchCauseLabel;
  final bool hasSharedExplanation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final snapshot = failure.treeSnapshot
        .where((card) => card.id == failure.cardId)
        .firstOrNull;
    final groupName = _failureGroupName(failure, snapshot);
    final subtitle = _nodeFailureSubtitle(
      failure: failure,
      batchCauseLabel: batchCauseLabel,
      hasSharedExplanation: hasSharedExplanation,
    );
    return Padding(
      // 三五个字的节点名不需要 48dp 行高；12dp 上下留白把它收到紧凑的
      // 两行节奏里，列表因此不再散成一大片。
      padding: const EdgeInsets.symmetric(vertical: PactaSpacing.xs / 2),
      child: Row(
        children: [
          NationalFocusCardIconWell(
            iconKey: snapshot?.iconKey,
            // 20dp 而不是 32dp：一个图标井只是名称前的定位点，不是内容主体。
            diameter: PactaIconSizes.compact,
          ),
          const SizedBox(width: PactaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot?.name ?? '已移除的国策卡',
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: PactaSpacing.xxs),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (groupName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: PactaSpacing.xxs),
                    child: Text(
                      '受国策组「$groupName」连带熄灭',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only browser for the tree snapshot frozen when a failure batch closed.
///
/// It receives the frozen snapshot value and never a repository, so browsing it
/// cannot restore, rewrite, or recompute the current tree with today's rules.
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
      appBar: AppBar(
        title: const Text('当时树（只读）'),
        // 只读页的全部静态说明收进顶栏这一枚 ⓘ：正文只留这份快照的数据，
        // 不再用一段免责文字占住首屏。
        actions: const [_FailureTreeInfoButton()],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: PactaSpacing.pageInsets(context, top: PactaSpacing.sm),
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

/// 只读历史树的唯一说明入口：顶栏 ⓘ，点按与悬停都弹同一条说明。
class _FailureTreeInfoButton extends StatefulWidget {
  const _FailureTreeInfoButton();

  @override
  State<_FailureTreeInfoButton> createState() => _FailureTreeInfoButtonState();
}

class _FailureTreeInfoButtonState extends State<_FailureTreeInfoButton> {
  final _tooltipKey = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: PactaSpacing.sm),
    child: Semantics(
      label: '当时树说明',
      button: true,
      child: Tooltip(
        key: _tooltipKey,
        triggerMode: TooltipTriggerMode.tap,
        message:
            '点按节点查看当时状态与冻结要求；快照固定在检查点，此页只读，'
            '不能恢复、改写或用当前规则重算当时节点。',
        child: IconButton(
          key: const ValueKey('national-focus-failure-tree-info'),
          onPressed: () => _tooltipKey.currentState?.ensureTooltipVisible(),
          icon: const Icon(Icons.info_outline, size: PactaIconSizes.md),
        ),
      ),
    ),
  );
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
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                const SizedBox(height: 3),
                Text(
                  card.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${_historyStateLabel(card.state)}，连续 ${card.currentConsecutiveDays} 天',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  card.effectiveAction,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (isIndependentFailure || isCascaded) ...[
                  const SizedBox(height: 4),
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
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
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
