part of 'national_focus_failure_pages.dart';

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
