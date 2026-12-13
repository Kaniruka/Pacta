import 'package:flutter/material.dart';

import '../board/board_calendar_controller.dart';
import '../focus/effective_duration_text.dart';
import '../focus/focus_chain_page.dart' show FocusHistoryPage;
import '../national_focus/national_focus_failure_pages.dart';
import '../national_focus/national_focus_models.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_grouped_list.dart';

/// 数据页的所选日回溯：有效专注、当日新点亮国策与国策失败。
///
/// 全部只读：专注块下钻到专注历史，失败块下钻到冻结的失败树；点亮记录只
/// 展示写入时的账号时区公民日，绝不把历史缺失推断成“没有点亮”。
class DataDayRetrospective extends StatelessWidget {
  const DataDayRetrospective({
    super.key,
    required this.calendar,
    required this.cards,
    this.anchorKey,
  });

  final BoardCalendarState calendar;

  /// 树内 + 卡片库的卡片，用于把点亮日志的 cardId 翻成可读名称。
  final List<NationalFocusCard> cards;
  final Key? anchorKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final month = calendar.month;
    final metrics = calendar.metrics;
    final zoneId = calendar.displayTimeZoneId;
    if (month == null ||
        zoneId == null ||
        (metrics == null && calendar.loading)) {
      return _Panel(
        anchorKey: anchorKey,
        child: Text(
          '正在读取这一天的记录…',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    if (metrics == null) {
      return _Panel(anchorKey: anchorKey, child: const Text('暂时不能读取这一天的专注记录。'));
    }
    final date = calendar.selectedDate;
    final isToday = BoardCalendarState.sameDay(date, calendar.todayInZone);
    final daySeconds = metrics.activeSecondsOn(date);
    final lightings = calendar.lightingsOn(date);
    final failures = calendar.failuresOn(date);
    final dateLabel =
        '${formatPactaChineseMonthDay(date)}${isToday ? '（今日）' : ''}';
    return _Panel(
      anchorKey: anchorKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PactaSectionHeader(
            title: '单日回溯',
            padding: EdgeInsets.zero,
            titleColor: scheme.onSurface,
            trailing: Text(
              dateLabel,
              maxLines: 2,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: PactaSpacing.sm),
          _TonalPanel(
            key: const ValueKey('data-day-duration-panel'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const FocusHistoryPage()),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '有效专注',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: PactaSpacing.xxs),
                      Text(
                        formatEffectiveDuration(daySeconds),
                        key: const ValueKey('data-day-duration'),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: PactaFonts.semibold,
                          color: daySeconds > 0
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: PactaIconSizes.compact,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          if (lightings.isNotEmpty) ...[
            const SizedBox(height: PactaSpacing.sm),
            _LightingBlock(logs: lightings, cards: cards, timeZoneId: zoneId),
          ],
          if (failures.isNotEmpty) ...[
            const SizedBox(height: PactaSpacing.sm),
            _FailureBlock(
              failures: failures,
              cards: cards,
              displayTimeZoneId: zoneId,
            ),
          ],
        ],
      ),
    );
  }
}

class _LightingBlock extends StatelessWidget {
  const _LightingBlock({
    required this.logs,
    required this.cards,
    required this.timeZoneId,
  });

  final List<NationalFocusLightingLog> logs;
  final List<NationalFocusCard> cards;
  final String timeZoneId;

  String _cardName(String cardId) {
    for (final card in cards) {
      if (card.id == cardId) return card.name;
    }
    return '已删除的国策卡';
  }

  String _timeLabel(DateTime litAt) =>
      formatPactaTimeInZone(litAt, timeZoneId: timeZoneId);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: const ValueKey('data-day-lighting'),
      padding: const EdgeInsets.all(PactaSpacing.md),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.lightbulb_outline,
                size: PactaIconSizes.sm,
                color: scheme.onTertiaryContainer,
              ),
              const SizedBox(width: PactaSpacing.sm),
              Text(
                '当日新点亮国策',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onTertiaryContainer,
                ),
              ),
            ],
          ),
          for (final log in logs)
            Padding(
              padding: const EdgeInsets.only(top: PactaSpacing.xxs),
              child: Text(
                '${_timeLabel(log.litAt)} ${_cardName(log.cardId)}',
                key: ValueKey('data-day-lighting-${log.id}'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onTertiaryContainer,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FailureBlock extends StatefulWidget {
  const _FailureBlock({
    required this.failures,
    required this.cards,
    required this.displayTimeZoneId,
  });

  final List<NationalFocusFailure> failures;
  final List<NationalFocusCard> cards;
  final String displayTimeZoneId;

  @override
  State<_FailureBlock> createState() => _FailureBlockState();
}

class _FailureBlockState extends State<_FailureBlock> {
  bool _expanded = false;

  String _cardName(NationalFocusFailure failure) {
    for (final snapshotCard in failure.treeSnapshot) {
      if (snapshotCard.id == failure.cardId) return snapshotCard.name;
    }
    for (final card in widget.cards) {
      if (card.id == failure.cardId) return card.name;
    }
    return '已删除的国策卡';
  }

  void _openFrozenTree(BuildContext context, NationalFocusFailure failure) {
    final checkpointLabel = formatPactaDateTimeInZone(
      failure.checkpointAt,
      timeZoneId: widget.displayTimeZoneId,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NationalFocusFailureTreePage(
          failure: failure,
          checkpointLabel: checkpointLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final failures = widget.failures;
    final visible = _expanded || failures.length <= 2
        ? failures
        : failures.take(2).toList(growable: false);
    final hiddenCount = failures.length - visible.length;

    return Container(
      key: const ValueKey('data-day-failure'),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(PactaSpacing.menuItemRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.md,
              PactaSpacing.md,
              PactaSpacing.md,
              PactaSpacing.xs,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: PactaIconSizes.sm,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: PactaSpacing.sm),
                Expanded(
                  child: Text(
                    '国策失败（${failures.length} 条）',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onErrorContainer,
                      fontWeight: PactaFonts.medium,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final failure in visible)
            InkWell(
              key: ValueKey('data-day-failure-item-${failure.id}'),
              onTap: () => _openFrozenTree(context, failure),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PactaSpacing.md,
                  vertical: PactaSpacing.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _cardName(failure),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onErrorContainer,
                            ),
                          ),
                          Text(
                            failure.failureReason?.trim().isNotEmpty == true
                                ? '${failure.cause.label}，${failure.failureReason}'
                                : failure.cause.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onErrorContainer.withValues(
                                alpha: 0.85,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: PactaIconSizes.compact,
                      color: scheme.onErrorContainer,
                    ),
                  ],
                ),
              ),
            ),
          if (failures.length > 2)
            InkWell(
              key: const ValueKey('data-day-failure-toggle'),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PactaSpacing.md,
                  vertical: PactaSpacing.sm,
                ),
                child: Text(
                  _expanded ? '收起' : '展开其余 $hiddenCount 条',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: PactaFonts.medium,
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: PactaSpacing.xs),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.anchorKey});

  final Widget child;
  final Key? anchorKey;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('data-day-retrospective'),
      margin: EdgeInsets.zero,
      child: Padding(
        key: anchorKey,
        padding: const EdgeInsets.all(PactaSpacing.lg),
        child: child,
      ),
    );
  }
}

class _TonalPanel extends StatelessWidget {
  const _TonalPanel({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(PactaSpacing.md);
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(PactaSpacing.md),
          child: child,
        ),
      ),
    );
  }
}
