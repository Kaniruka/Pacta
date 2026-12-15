import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide FocusNode;

import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_grouped_list.dart';
import 'focus_chain_history.dart';
import 'focus_history_entry_cards.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

/// 纵向链式时间轴：段头 + 连接线 + 圆形序号徽章。
class FocusHistoryTimeline extends StatelessWidget {
  const FocusHistoryTimeline({
    super.key,
    required this.repository,
    required this.chain,
    required this.timeline,
    required this.nodes,
    required this.taskTitles,
    required this.displayTimeZoneId,
    required this.dataNotice,
    required this.onNodeNoteUpdated,
    required this.onSessionUpdated,
  });

  final FocusRepository repository;
  final FocusChainType chain;
  final FocusChainTimeline timeline;
  final List<FocusNode> nodes;
  final Map<String, String> taskTitles;
  final String? displayTimeZoneId;
  final String? dataNotice;
  final VoidCallback onNodeNoteUpdated;

  /// 一条已结算记录被事后改判时需要重读的数据（节点已删除、时间轴已变）。
  final VoidCallback onSessionUpdated;

  @override
  Widget build(BuildContext context) {
    if (timeline.isEmpty) return _emptyState(context);
    final nodesBySession = <String, FocusNode>{
      for (final node in nodes) node.sessionId: node,
    };
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    final cards = FocusHistoryEntryCards(
      repository: repository,
      taskTitles: taskTitles,
      displayTimeZoneId: displayTimeZoneId,
      onNodeNoteUpdated: onNodeNoteUpdated,
      onSessionUpdated: onSessionUpdated,
    );
    return ListView(
      key: const ValueKey('focus-history-timeline'),
      padding: EdgeInsets.fromLTRB(
        gutter,
        PactaSpacing.md,
        gutter,
        PactaSpacing.scrollBottomPadding(context),
      ),
      children: [
        if (dataNotice case final notice?) _notice(context, notice),
        _summary(context),
        if (timeline.awaitingClockReview.isNotEmpty) ...[
          const SizedBox(height: PactaSpacing.lg),
          _sectionHeader(context, '待核对的专注', '不计入链号，也不打断连胜'),
          const SizedBox(height: PactaSpacing.sm),
          for (final entry in timeline.awaitingClockReview) ...[
            cards.clockReviewCard(context, entry),
            const SizedBox(height: PactaSpacing.sm),
          ],
        ],
        for (final (index, run) in timeline.runs.indexed) ...[
          const SizedBox(height: PactaSpacing.lg),
          _runSection(
            context,
            run: run,
            isNewest: index == 0,
            nodesBySession: nodesBySession,
            cards: cards,
          ),
        ],
        if (timeline.leadingBreaks.isNotEmpty) ...[
          const SizedBox(height: PactaSpacing.lg),
          _sectionHeader(context, '更早的断链记录', '第一次连胜之前的失败'),
          const SizedBox(height: PactaSpacing.sm),
          for (final entry in timeline.leadingBreaks) ...[
            cards.breakCard(context, entry),
            const SizedBox(height: PactaSpacing.sm),
          ],
        ],
      ],
    );
  }

  Widget _emptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final message = switch (chain) {
      FocusChainType.elite || FocusChainType.regular => '完成或结束专注后，记录会显示在这里。',
      FocusChainType.appointment => '完成或结束预约准备后，记录会显示在这里。',
    };
    return Center(
      key: const ValueKey('focus-history-empty'),
      child: SingleChildScrollView(
        padding: PactaSpacing.pageInsets(context, top: PactaSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.timeline,
              size: PactaIconSizes.hero,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: PactaSpacing.md),
            Text(
              '${chain.label}还没有连胜记录。',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: PactaSpacing.xs),
            Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _notice(BuildContext context, String notice) => Padding(
    padding: const EdgeInsets.only(bottom: PactaSpacing.sm),
    child: Text(
      notice,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );

  /// 段数摘要：当前连续、最高连胜与段数一次读全。
  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final valueStyle = theme.textTheme.titleMedium?.copyWith(
      fontFeatures: const [ui.FontFeature.tabularFigures()],
      fontWeight: PactaFonts.semibold,
    );
    Widget metric(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: PactaSpacing.xxs),
          Text(value, style: valueStyle),
        ],
      ),
    );
    return PactaGroupedList(
      key: const ValueKey('focus-history-summary'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PactaSpacing.lg,
            vertical: PactaSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric('当前连续', '${timeline.currentStreak} 次'),
              metric('最高连胜', '${timeline.bestStreak} 次'),
              metric('连胜段数', '${timeline.runCount} 段'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String title, String caption) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: PactaFonts.semibold,
          ),
        ),
        const SizedBox(width: PactaSpacing.sm),
        Expanded(
          child: Text(
            caption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  /// 一段连胜：段头写明连续长度，段内节点与断链共用一条连接线。
  ///
  /// 连接线不再是一条从段顶贯通到段底的竖线：每一行只画自己的上半 / 下半
  /// 两截，首行不画上半、末行不画下半，行与行之间用 8dp 桥接行补齐。于是
  /// 线永远起止于徽章圆心，最后一条气泡下方不会再拖出一截无名竖线。
  Widget _runSection(
    BuildContext context, {
    required FocusChainStreakRun run,
    required bool isNewest,
    required Map<String, FocusNode> nodesBySession,
    required FocusHistoryEntryCards cards,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final header = isNewest && !run.isBroken
        ? '当前连续 ${run.length} 次'
        : '连续 ${run.length} 次';
    // 倒链：每段从上到下都是最新在前——先收尾断链，再 #N -> #1 倒序。
    // 打开历史页第一眼就是最新记录，不必滚到段尾才看到刚发生的事。
    final rows = <({FocusChainHistoryEntry entry, Widget badge, Widget card})>[
      for (final entry in run.closingBreaks.reversed)
        (
          entry: entry,
          badge: _breakBadge(context),
          card: cards.breakCard(context, entry),
        ),
      for (final entry in run.entries.reversed)
        (
          entry: entry,
          badge: _streakBadge(context, entry.streakIndex!),
          card: cards.completedCard(context, entry, nodesBySession[entry.id]),
        ),
    ];
    return Column(
      key: ValueKey(
        'focus-history-run-${run.length}-${run.startedAt.millisecondsSinceEpoch}',
      ),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              header,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: PactaFonts.semibold,
              ),
            ),
            const SizedBox(width: PactaSpacing.sm),
            Expanded(
              child: Text(
                '${formatPactaMonthDayTime(run.startedAt, timeZoneId: displayTimeZoneId)} – '
                '${formatPactaMonthDayTime(run.endedAt, timeZoneId: displayTimeZoneId)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
        const SizedBox(height: PactaSpacing.sm),
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) _timelineBridge(context),
          _timelineRow(
            context,
            entry: row.entry,
            badge: row.badge,
            card: row.card,
            isFirst: index == 0,
            isLast: index == rows.length - 1,
          ),
        ],
      ],
    );
  }

  /// 行间桥：一截 8dp 高的竖线，把上一行底部与下一行顶部接起来。
  ///
  /// 桥接行与卡片间距同高，所以相邻卡片的间距仍是严格的 8dp；右侧留白，
  /// 不会多出一条通栏背景或第二个命中区。
  Widget _timelineBridge(BuildContext context) {
    final surfaces = PactaSurfaces.of(context);
    return SizedBox(
      height: PactaSpacing.sm,
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Center(
              child: SizedBox(
                width: 2,
                height: PactaSpacing.sm,
                child: ColoredBox(color: surfaces.hairline),
              ),
            ),
          ),
          const SizedBox(width: PactaSpacing.sm),
        ],
      ),
    );
  }

  /// 一截轨道竖线：不可见时留空，可见时铺满所在的上下半格。
  Widget _timelineLine(BuildContext context, {required bool visible}) {
    if (!visible) return const SizedBox.shrink();
    final surfaces = PactaSurfaces.of(context);
    return Center(
      child: SizedBox(
        width: 2,
        height: double.infinity,
        child: ColoredBox(color: surfaces.hairline),
      ),
    );
  }

  /// 一行节点：左侧 32dp 轨道内是上下两截连接线 + 居中徽章，右侧是卡片。
  ///
  /// 徽章在整行里严格垂直居中，因此它与右侧 [Card] 的中心永远在同一条
  /// 水平线上；首行不画上半截、末行不画下半截，线只在相邻徽章之间出现。
  Widget _timelineRow(
    BuildContext context, {
    required FocusChainHistoryEntry entry,
    required Widget badge,
    required Widget card,
    required bool isFirst,
    required bool isLast,
  }) => IntrinsicHeight(
    child: Row(
      key: ValueKey('focus-history-row-${entry.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 32,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                children: [
                  Expanded(child: _timelineLine(context, visible: !isFirst)),
                  Expanded(child: _timelineLine(context, visible: !isLast)),
                ],
              ),
              badge,
            ],
          ),
        ),
        const SizedBox(width: PactaSpacing.sm),
        Expanded(child: card),
      ],
    ),
  );

  Widget _streakBadge(BuildContext context, int index) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.xs),
          child: Text(
            '#$index',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.onPrimaryContainer,
              fontWeight: PactaFonts.semibold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _breakBadge(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.errorContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.link_off,
        size: PactaIconSizes.micro,
        color: colors.onErrorContainer,
      ),
    );
  }
}
