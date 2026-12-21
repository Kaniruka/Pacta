import 'package:flutter/material.dart';

import '../national_focus/national_focus_models.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../time/account_time_zone.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import '../ui/pacta_grouped_list.dart';
import 'board_calendar_controller.dart';
import 'board_status_failure_lines.dart';
import 'national_focus_summary_card.dart';

/// 动态选中日国策状态卡：今天取实时计数，历史只认真实失败记录，未来明确
/// 未到结算；三者绝不互相推断。失败 1–2 条直接展示，≥ 3 条先展示前两条
/// 并提供就地展开；卡片底行只保留「查看国策树 →」。
class BoardNationalFocusStatusCard extends StatelessWidget {
  const BoardNationalFocusStatusCard({
    super.key,
    required this.calendar,
    required this.failureDetailsExpanded,
    required this.onToggleFailureDetails,
    required this.onOpenNationalFocus,
  });

  final BoardCalendarState calendar;
  final bool failureDetailsExpanded;
  final VoidCallback onToggleFailureDetails;
  final VoidCallback onOpenNationalFocus;

  /// 动态选中日国策状态：今天取实时计数，历史只认真实失败记录，未来明确
  /// 未到结算；三者绝不互相推断。失败 1–2 条直接展示，≥ 3 条先展示前两条
  /// 并提供就地展开；卡片底行只保留「查看国策树 →」。
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final date = calendar.selectedDate;
    final today = calendar.todayInZone;
    final isToday = BoardCalendarState.sameDay(date, today);
    final isFuture = date.isAfter(today);
    final failures = calendar.failuresOn(date);
    final cards = calendar.cards;
    final counts = cards == null
        ? null
        : NationalFocusStatusCounts.fromCards(cards);
    final title = isToday
        ? '今日国策状态'
        : isFuture
        ? '${formatPactaChineseMonthDay(date)}国策状态'
        : '${formatPactaChineseMonthDay(date)}国策记录';
    final showHistoryInfo = !isToday && !isFuture;
    // 胶囊只承担异常状态：读取失败、读取中、未知、未到结算、失败条数。
    // 正常今日态由下方点亮/待确认/熄灭计数说明一切，不再叠加「实时状态」
    // 成功胶囊重复同一件事。
    Widget? badge;
    if (isToday) {
      if (calendar.cardsFailed) {
        badge = const PactaStatusBadge(
          label: '读取失败',
          tone: PactaStatusBadgeTone.warning,
        );
      } else if (cards == null) {
        badge = const PactaStatusBadge(
          label: '读取中',
          tone: PactaStatusBadgeTone.neutral,
        );
      } else if (failures.isNotEmpty) {
        badge = _failureCountBadge(failures);
      }
    } else if (isFuture) {
      badge = const PactaStatusBadge(
        label: '未到结算',
        tone: PactaStatusBadgeTone.neutral,
      );
    } else if (failures.isEmpty) {
      badge = const PactaStatusBadge(
        label: '未知',
        tone: PactaStatusBadgeTone.neutral,
      );
    } else {
      badge = _failureCountBadge(failures);
    }

    final checkpointComparison = AccountTimeZones.formatCheckpointComparison(
      accountTimeZoneId:
          calendar.checkpointTimeZoneId ?? calendar.displayTimeZoneId,
      referenceUtc: calendar.now(),
    );
    final showCheckpointDiff = checkpointComparison.contains('当前设备时间');

    final body = <Widget>[];
    if (isToday) {
      if (calendar.cardsFailed) {
        body.add(Text('国策状态暂不可用。', style: theme.textTheme.bodyMedium));
      } else if (counts == null) {
        body.add(
          const PactaSectionLoadingIndicator(
            padding: EdgeInsets.symmetric(vertical: PactaSpacing.sm),
          ),
        );
      } else if (counts.isEmpty) {
        body.add(Text('国策树尚无节点', style: theme.textTheme.bodyMedium));
      } else {
        body.add(
          Wrap(
            spacing: PactaSpacing.sm,
            runSpacing: PactaSpacing.sm,
            children: [
              PactaStatusBadge(
                label: '点亮 ${counts.litCount}',
                tone: PactaStatusBadgeTone.success,
              ),
              PactaStatusBadge(
                label: '待确认 ${counts.pendingCount}',
                tone: PactaStatusBadgeTone.warning,
              ),
              PactaStatusBadge(
                label: '熄灭 ${counts.extinguishedCount}',
                tone: PactaStatusBadgeTone.neutral,
              ),
            ],
          ),
        );
      }
      if (showCheckpointDiff && !calendar.cardsFailed && counts != null) {
        body.add(const SizedBox(height: PactaSpacing.xs));
        body.add(_checkpointComparisonLine(context, checkpointComparison));
      }
      body.addAll(
        boardFailureLines(
          context,
          failures,
          isToday: true,
          expanded: failureDetailsExpanded,
        ),
      );
    } else if (isFuture) {
      body.add(Text('尚未到达结算时间', style: theme.textTheme.bodyMedium));
      if (showCheckpointDiff) {
        body.add(const SizedBox(height: PactaSpacing.xs));
        body.add(_checkpointComparisonLine(context, checkpointComparison));
      }
    } else {
      // 历史日期：没有真实失败记录就只能是「未知」，失败流读不到时也说
      // 读不到——绝不把「无记录」推断成「全部确认」。口径说明收进标题旁
      // 的 ⓘ Tooltip，正文只留用户当下需要的事实。
      if (calendar.failuresFailed) {
        body.add(
          Text(
            '暂时不能读取国策失败记录，历史日期一律标记为未知。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        );
      } else if (failures.isEmpty) {
        body.add(
          Text(
            '当天无失败记录，历史状态未知',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        );
      } else {
        body.addAll(
          boardFailureLines(
            context,
            failures,
            isToday: false,
            expanded: failureDetailsExpanded,
          ),
        );
      }
      if (showCheckpointDiff) {
        body.add(const SizedBox(height: PactaSpacing.xs));
        body.add(_checkpointComparisonLine(context, checkpointComparison));
      }
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('board-today-national-focus'),
          borderRadius: BorderRadius.circular(16),
          onTap: onOpenNationalFocus,
          child: Padding(
            // 上下内边距对称；高度由内容自然收紧，失败条目展开时由
            // AnimatedSize 平滑过渡，不再用固定最小高度撑出底部死白。
            padding: PactaSpacing.cardInsetsCompact,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  key: const ValueKey('board-status-header'),
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _buildStatusTitle(
                        context,
                        title,
                        showHistoryInfo: showHistoryInfo,
                      ),
                    ),
                    ?badge,
                  ],
                ),
                const SizedBox(height: PactaSpacing.sm),
                ...body,
                const SizedBox(height: PactaSpacing.sm),
                boardStatusFooter(
                  context,
                  failureCount: failures.length,
                  expanded: failureDetailsExpanded,
                  onToggle: onToggleFailureDetails,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PactaStatusBadge _failureCountBadge(List<NationalFocusFailure> failures) {
    final extinguishing = failures.any(
      (failure) => failure.cause == NationalFocusFailureCause.activeExtinguish,
    );
    return PactaStatusBadge(
      label: '${failures.length} 条失败',
      tone: extinguishing
          ? PactaStatusBadgeTone.error
          : PactaStatusBadgeTone.warning,
    );
  }

  Widget _checkpointComparisonLine(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  /// 历史日期口径说明：标题文字与紧凑 ⓘ 共用一个 Tooltip，整段可点可悬停；
  /// 命中区随标题内容自然高度，不再用 48×48 容器把标题行撑高。
  Widget _buildStatusTitle(
    BuildContext context,
    String title, {
    required bool showHistoryInfo,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = Text(title, style: theme.textTheme.titleSmall);
    if (!showHistoryInfo) return text;
    return Tooltip(
      key: const ValueKey('board-status-history-info'),
      message: '历史日期只认真实失败记录；每日按账号时区 04:00 结算。',
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        button: true,
        label: '历史日期口径说明',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: text),
            const SizedBox(width: PactaSpacing.xs),
            Icon(
              Icons.info_outline,
              size: PactaIconSizes.micro,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
