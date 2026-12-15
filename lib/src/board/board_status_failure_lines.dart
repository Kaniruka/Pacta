import 'package:flutter/material.dart';

import '../national_focus/national_focus_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';

/// 失败节点明细：1–2 条直接展示；≥ 3 条先给前两条，再就地展开其余。
///
/// 看板面对的是「某一天」的历史记录，枚举里的「今日」只适用于今日语境，
/// 历史日期统一用「漏确认」这一过去时措辞。
List<Widget> boardFailureLines(
  BuildContext context,
  List<NationalFocusFailure> failures, {
  required bool isToday,
  required bool expanded,
}) {
  if (failures.isEmpty) return const [];
  final theme = Theme.of(context);
  final visible = expanded ? failures : failures.take(2);
  Widget line(NationalFocusFailure failure) => Padding(
    padding: const EdgeInsets.only(top: PactaSpacing.xs),
    child: Text(
      '${boardFailureCardName(failure)}'
      '（${boardFailureCauseLabel(failure.cause, isToday: isToday)}）',
      style: theme.textTheme.bodySmall,
    ),
  );

  // 列表永远连续：展开时第 3 条紧接第 2 条，中间不插按钮或留白。
  return [for (final failure in visible) line(failure)];
}

/// ≥ 3 条失败时的展开/收起入口，收进底行左侧，保持紧凑视觉高度。
Widget boardFailureToggle(
  BuildContext context, {
  required int total,
  required bool expanded,
  required VoidCallback onToggle,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final label = expanded ? '收起' : '展开其余 ${total - 2} 条';
  return Semantics(
    button: true,
    label: expanded ? '收起失败明细' : '展开其余 ${total - 2} 条失败明细',
    child: InkWell(
      key: const ValueKey('board-failure-details-toggle'),
      borderRadius: BorderRadius.circular(PactaSpacing.sm),
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PactaSpacing.xs,
          vertical: PactaSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: PactaIconSizes.sm,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    ),
  );
}

String boardFailureCauseLabel(
  NationalFocusFailureCause cause, {
  required bool isToday,
}) {
  if (cause == NationalFocusFailureCause.missedConfirmation && !isToday) {
    return '漏确认';
  }
  return cause.label;
}

/// 卡片底行：左侧展开/收起（≥3 条时），右侧国策树入口始终贴右缘。
Widget boardStatusFooter(
  BuildContext context, {
  required int failureCount,
  required bool expanded,
  required VoidCallback onToggle,
}) {
  final theme = Theme.of(context);
  return Row(
    key: const ValueKey('board-status-footer'),
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      if (failureCount >= 3)
        boardFailureToggle(
          context,
          total: failureCount,
          expanded: expanded,
          onToggle: onToggle,
        ),
      const Spacer(),
      Text(
        '查看国策树 →',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

String boardFailureCardName(NationalFocusFailure failure) {
  for (final snapshot in failure.treeSnapshot) {
    if (snapshot.id == failure.cardId) return snapshot.name;
  }
  // 卡片已被移除时快照里没有名字：不把内部 UUID 当成用户可见名称。
  return '已移除的国策卡';
}
