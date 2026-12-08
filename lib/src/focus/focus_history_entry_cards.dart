import 'dart:async';

import 'package:flutter/material.dart' hide FocusNode;

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_popup_menu_button.dart';
import 'effective_duration_text.dart';
import 'focus_chain_history.dart';
import 'focus_flow_helpers.dart';
import 'focus_models.dart';
import 'focus_repository.dart';
import 'focus_session_pages.dart';

/// Builds the history cards for one chain page.
class FocusHistoryEntryCards {
  FocusHistoryEntryCards({
    required this.repository,
    required this.taskTitles,
    required this.displayTimeZoneId,
    required this.onNodeNoteUpdated,
    required this.onSessionUpdated,
  });

  final FocusRepository repository;
  final Map<String, String> taskTitles;
  final String? displayTimeZoneId;
  final VoidCallback onNodeNoteUpdated;
  final VoidCallback onSessionUpdated;

  /// 专注历史卡片外壳：上下严格同为 `md`，使单行、多行卡片与右侧按钮共用一套对称垂直留白。
  Widget _historyTimelineCard({
    required Key cardKey,
    Key? textColumnKey,
    required List<Widget> content,
    Widget? trailing,
  }) => Card(
    key: cardKey,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        PactaSpacing.lg,
        PactaSpacing.md,
        PactaSpacing.xs,
        PactaSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            // 主轴收紧到内容高度：Row 的 center 才能把这段文字块真正垂直
            // 居中，单行卡片与两行卡片的上下留白才会严格对称。
            child: Column(
              key: textColumnKey,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: content,
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );

  Widget completedCard(
    BuildContext context,
    FocusChainHistoryEntry entry,
    FocusNode? node,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = switch (entry.chain) {
      FocusChainType.appointment => '预约成功',
      FocusChainType.elite ||
      FocusChainType.regular => entry.basisText == null ? '正常完成' : '获准提前完成',
    };
    final occurred = formatPactaDateTimeInZone(
      entry.occurredAt,
      timeZoneId: displayTimeZoneId,
    );
    final meta =
        '$status，$occurred，'
        '${formatEffectiveDuration(entry.effectiveSeconds)}';
    return _historyTimelineCard(
      cardKey: ValueKey('focus-history-node-${entry.id}'),
      textColumnKey: const ValueKey('focus-history-card-text'),
      content: [
        Text(
          taskTitles[entry.taskId] ?? '原任务',
          style: theme.textTheme.titleSmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PactaSpacing.xxs),
        Text(
          meta,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (entry.basisText case final basis?) ...[
          const SizedBox(height: PactaSpacing.xxs),
          Text(
            '依据：$basis',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
      trailing: _completedCardActions(context, entry, node),
    );
  }

  /// 已完成卡片的尾部动作。
  ///
  /// 精锐链与普通链把「编辑节点备注」和危险的「判定为失败」收进同一个
  /// 菜单：右侧只留一个 48×48dp 命中区，窄屏与两倍字号下标题不会被两个
  /// 图标挤成两行。预约链没有事后改判的语义，保持原来的单颗备注按钮。
  Widget? _completedCardActions(
    BuildContext context,
    FocusChainHistoryEntry entry,
    FocusNode? node,
  ) {
    if (entry.chain == FocusChainType.appointment) {
      return node == null
          ? null
          : IconButton(
              key: ValueKey('focus-history-node-note-${entry.id}'),
              tooltip: '编辑节点备注',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(
                Icons.sticky_note_2_outlined,
                size: PactaIconSizes.compact,
              ),
              onPressed: () => _editNodeNote(context, node),
            );
    }
    // 菜单按钮内建 48×48dp 最小命中区。
    return PactaPopupMenuButton<String>(
      key: ValueKey('focus-history-node-menu-${entry.id}'),
      tooltip: '更多操作',
      icon: const Icon(Icons.more_vert, size: PactaIconSizes.compact),
      onSelected: (value) {
        switch (value) {
          case 'note':
            if (node != null) unawaited(_editNodeNote(context, node));
          case 'fail':
            unawaited(_markSessionFailed(context, entry));
        }
      },
      items: [
        if (node != null) const PactaMenuItem(value: 'note', label: '编辑节点备注'),
        const PactaMenuItem(value: 'fail', label: '判定为失败', destructive: true),
      ],
    );
  }

  /// 断链节点：失败徽标、原因与有效时长，并说明下一次从 #1 重新起算。
  Widget breakCard(BuildContext context, FocusChainHistoryEntry entry) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final durationLabel = entry.chain == FocusChainType.appointment
        ? '准备时长'
        : '有效专注';
    final editable = entry.chain != FocusChainType.appointment;
    return _historyTimelineCard(
      cardKey: ValueKey('focus-history-break-${entry.id}'),
      textColumnKey: const ValueKey('focus-history-card-text'),
      content: [
        Wrap(
          spacing: PactaSpacing.sm,
          runSpacing: PactaSpacing.xxs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const PactaStatusBadge(
              label: '断链',
              icon: Icons.link_off,
              tone: PactaStatusBadgeTone.error,
            ),
            Text(
              formatPactaDateTimeInZone(
                entry.occurredAt,
                timeZoneId: displayTimeZoneId,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: PactaSpacing.xs),
        Text(
          '${taskTitles[entry.taskId] ?? '原任务'}，'
          '原因：${entry.failureReason ?? '未填写'}',
          style: theme.textTheme.bodyMedium,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PactaSpacing.xxs),
        Text(
          '$durationLabel '
          '${formatEffectiveDuration(entry.effectiveSeconds)}'
          '，之后重新从 #1 起算',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
      trailing: !editable
          ? null
          : IconButton(
              key: ValueKey('focus-history-break-reason-${entry.id}'),
              tooltip: '编辑失败原因',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(
                Icons.edit_note_outlined,
                size: PactaIconSizes.compact,
              ),
              onPressed: () => _editFailureReason(context, entry),
            ),
    );
  }

  Widget clockReviewCard(BuildContext context, FocusChainHistoryEntry entry) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _historyTimelineCard(
      cardKey: ValueKey('focus-history-clock-review-${entry.id}'),
      content: [
        Text(
          taskTitles[entry.taskId] ?? '原任务',
          style: theme.textTheme.titleSmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PactaSpacing.xxs),
        Text(
          '${formatPactaDateTimeInZone(entry.occurredAt, timeZoneId: displayTimeZoneId)}，'
          '${formatEffectiveDuration(entry.effectiveSeconds)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
      trailing: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: PactaSpacing.sm),
          PactaStatusBadge(
            label: '时钟待核对',
            icon: Icons.schedule,
            tone: PactaStatusBadgeTone.warning,
          ),
        ],
      ),
    );
  }

  Future<void> _editNodeNote(BuildContext context, FocusNode node) async {
    final note = await showTextEditor(
      context,
      title: '编辑节点备注',
      label: '备注（可选）',
      initial: node.note ?? '',
    );
    if (note == null) return;
    // 停用账号、备注超长或离线都会在写入时抛：降级成可读提示，不让异步
    // 异常从按钮的 onPressed 里逃出去。
    try {
      await repository.updateNodeNote(nodeId: node.id, note: note);
    } catch (error) {
      if (!context.mounted) return;
      showFocusError(context, error);
      return;
    }
    if (!context.mounted) return;
    onNodeNoteUpdated();
  }

  Future<void> _editFailureReason(
    BuildContext context,
    FocusChainHistoryEntry entry,
  ) async {
    final reason = await showTextEditor(
      context,
      title: '编辑失败原因',
      label: '失败原因',
      initial: entry.failureReason ?? '',
      required: true,
    );
    if (reason == null) return;
    // 同 _editNodeNote：写入失败只提示，不把异常丢给上层事件循环。
    try {
      await repository.updateFailureReason(
        sessionId: entry.id,
        failureReason: reason,
      );
    } catch (error) {
      if (!context.mounted) return;
      showFocusError(context, error);
    }
  }

  /// 把一条已完成记录单向改判为失败。
  ///
  /// 仓储负责回收专注节点并按完整历史重算链记录；这里只负责提示代价、
  /// 提交与刷新时间轴。写入失败只弹脱敏提示，异常不从按钮里逃出去。
  Future<void> _markSessionFailed(
    BuildContext context,
    FocusChainHistoryEntry entry,
  ) async {
    final reason = await showFocusFailureReasonDialog(
      context,
      description: markFailedConsequenceHint,
    );
    if (reason == null || !context.mounted) return;
    try {
      await repository.markSessionFailed(
        sessionId: entry.id,
        failureReason: reason,
      );
    } catch (error) {
      if (!context.mounted) return;
      showFocusError(context, error);
      return;
    }
    if (!context.mounted) return;
    onSessionUpdated();
  }
}
