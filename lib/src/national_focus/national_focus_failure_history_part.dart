part of 'national_focus_failure_pages.dart';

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
    this.deviceOffsetOverride,
  });

  final NationalFocusRepository repository;
  final String displayTimeZoneId;

  /// 结算用的账号时区；为空时按 [displayTimeZoneId] 推出（再回落到北京时间）。
  final String? accountCheckpointTimeZoneId;

  /// 本批之后的检查点。页面不再复述检查点规则，这个值仍由调用方传入，
  /// 供看板与树页复用同一个瞬时点。
  final DateTime? nextCheckpointAt;

  /// 测试用设备时区偏移覆盖；生产环境为 null，沿用本机时区偏移。
  final Duration? deviceOffsetOverride;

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

  /// 应用内整批删除失败记录：二次确认后只清理失败历史，不回滚结算事实。
  Future<void> _deleteBatch(NationalFocusFailure failure, int nodeCount) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除整批失败记录？'),
        content: Text(
          '这一批 $nodeCount 个节点的失败记录与当时树快照会永久删除，'
          '热力日历上的失败标记也会移除。'
          '已经结算的连续天数、成功日与点亮状态不会回滚；'
          '只被这一批引用的已删除卡片将彻底移除。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const ValueKey('national-focus-failure-delete-batch-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除整批'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.deleteFailureBatch(batchId: failure.batchId);
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已删除这批失败记录。')));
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

  String _formatCheckpoint(DateTime checkpoint) => formatPactaDateTimeInZone(
    checkpoint,
    timeZoneId: _effectiveDisplayZoneId,
  );

  /// 账号结算点与本机墙钟的对照；偏移一致时无需另起一行。
  ///
  /// 助手按「严格晚于参考时刻的下一个 04:00」计算，因此把参考时刻放在调用方
  /// 已算好的 [NationalFocusFailureHistoryPage.nextCheckpointAt] 前 1 秒，
  /// 就能复用同一个检查点；没有传入时再从当前时刻推算。
  String? _checkpointComparisonLine() {
    final nextCheckpoint = widget.nextCheckpointAt?.toUtc();
    final referenceUtc = nextCheckpoint == null
        ? DateTime.now().toUtc()
        : nextCheckpoint.subtract(const Duration(seconds: 1));
    return AccountTimeZones.formatCheckpointDeviceDifference(
      accountTimeZoneId:
          widget.accountCheckpointTimeZoneId ?? _effectiveDisplayZoneId,
      referenceUtc: referenceUtc,
      deviceOffsetOverride: widget.deviceOffsetOverride,
    );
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
                final comparisonLine = _checkpointComparisonLine();
                final summaryHeader = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    summaryRow,
                    if (comparisonLine != null)
                      Padding(
                        key: const ValueKey(
                          'national-focus-failure-checkpoint-comparison',
                        ),
                        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                        child: Text(
                          comparisonLine,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                );
                if (batches.isEmpty) {
                  return ListView(
                    padding: PactaSpacing.pageInsets(
                      context,
                      top: PactaSpacing.xs,
                      bottom: PactaSpacing.lg,
                    ),
                    children: [
                      summaryHeader,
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
                    if (index == 0) return summaryHeader;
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
                      onDeleteBatch: () =>
                          _deleteBatch(batch.first, batch.length),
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
    required this.onDeleteBatch,
  });

  final List<NationalFocusFailure> failures;
  final String checkpointLabel;
  final VoidCallback onOpenTree;
  final VoidCallback onEditExplanation;
  final VoidCallback onMarkReviewed;

  /// 应用内整批删除；MCP 只读接口不提供该动作。
  final VoidCallback onDeleteBatch;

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
                    if (value == 'delete') widget.onDeleteBatch();
                  },
                  items: [
                    PactaMenuItem(
                      value: 'explanation',
                      label: hasExplanation ? '编辑共同说明' : '补充说明',
                    ),
                    const PactaMenuItem(
                      value: 'delete',
                      label: '删除整批失败记录',
                      destructive: true,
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
              PactaInfoCallout(message: explanation),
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

/// Read-only browser for the tree snapshot frozen when a failure batch closed.
///
/// It receives the frozen snapshot value and never a repository, so browsing it
/// cannot restore, rewrite, or recompute the current tree with today's rules.
