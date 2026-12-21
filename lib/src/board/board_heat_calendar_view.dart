import 'package:flutter/material.dart';

import '../focus/effective_duration_text.dart';
import '../focus/focus_models.dart';
import '../national_focus/national_focus_models.dart';
import '../theme/pacta_calendar_colors.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_calendar_day_cell.dart';
import '../ui/pacta_calendar_micro_dot.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_expressive_loading_indicator.dart';
import 'board_calendar_controller.dart';

/// 专注热力月历：5 档热力、切月、日期点选与国策点亮/失败指示轨。
class BoardHeatCalendarView extends StatelessWidget {
  const BoardHeatCalendarView({
    super.key,
    required this.calendar,
    required this.onShowMonth,
    required this.onRetryProjection,
    required this.onSelectDay,
  });

  static const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

  final BoardCalendarState calendar;
  final void Function(int year, int month) onShowMonth;
  final VoidCallback onRetryProjection;
  final ValueChanged<DateTime> onSelectDay;

  DateTime? get _month => calendar.month;
  FocusMonthMetrics? get _metrics => calendar.metrics;
  Object? get _error => calendar.error;
  bool get _loading => calendar.loading;
  DateTime get _todayInZone => calendar.todayInZone;
  int? get _selectedDay => calendar.selectedDay;

  int _defaultDayFor(DateTime month, FocusMonthMetrics? metrics) =>
      calendar.defaultDayFor(month, metrics);

  List<NationalFocusFailure> _failuresOn(DateTime day) =>
      calendar.failuresOn(day);

  List<NationalFocusLightingLog> _lightingsOn(DateTime day) =>
      calendar.lightingsOn(day);

  void _showMonth(int year, int month) => onShowMonth(year, month);

  @override
  Widget build(BuildContext context) => _buildHeatCalendar(context, _month);

  // ---------------------------------------------------------------------
  // 专注热力月历
  // ---------------------------------------------------------------------

  Widget _buildHeatCalendar(BuildContext context, DateTime? month) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PactaSpacing.sm,
            runSpacing: PactaSpacing.sm,
            children: [
              Text('专注热力月历', style: theme.textTheme.titleSmall),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const ValueKey('board-focus-previous-month'),
                    tooltip: '上个月',
                    onPressed: month == null
                        ? null
                        : () => _showMonth(month.year, month.month - 1),
                    icon: const Icon(
                      Icons.chevron_left,
                      size: PactaIconSizes.md,
                    ),
                  ),
                  // 完整年月，与 PlanCalendarView 的「2026年11月」一致；
                  // 窄屏或 2 倍字号下由外层 Wrap 换行、文本自身省略，绝不
                  // 把卡片撑破。
                  Flexible(
                    child: Text(
                      month == null
                          ? '月份待确认'
                          : formatPactaChineseYearMonth(month),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('board-focus-next-month'),
                    tooltip: '下个月',
                    onPressed: month == null
                        ? null
                        : () => _showMonth(month.year, month.month + 1),
                    icon: const Icon(
                      Icons.chevron_right,
                      size: PactaIconSizes.md,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: PactaSpacing.xs),
        if (month == null || _loading)
          const PactaSectionLoadingIndicator(
            padding: EdgeInsets.symmetric(
              vertical: PactaSpacing.lg,
              horizontal: PactaSpacing.lg,
            ),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: PactaSpacing.md,
              horizontal: PactaSpacing.lg,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  size: PactaIconSizes.compact,
                  color: scheme.error,
                ),
                const SizedBox(width: PactaSpacing.sm),
                const Expanded(child: Text('暂时不能读取专注投影。')),
                const SizedBox(width: PactaSpacing.sm),
                OutlinedButton(
                  key: const ValueKey('board-focus-heat-retry'),
                  onPressed: onRetryProjection,
                  child: const Text('重试'),
                ),
              ],
            ),
          )
        else if (_metrics case final metrics?)
          _buildGrid(context, month, metrics),
      ],
    );
  }

  Widget _buildGrid(
    BuildContext context,
    DateTime month,
    FocusMonthMetrics metrics,
  ) {
    final firstWeekday = DateTime.utc(month.year, month.month).weekday;
    final dayCount = DateTime.utc(month.year, month.month + 1, 0).day;
    final leading = firstWeekday - DateTime.monday;
    final cellCount = leading + dayCount;
    final rowCount = (cellCount + 6) ~/ 7;
    final secondsByDay = <int, int>{
      for (final day in metrics.days) day.date.day: day.activeSeconds,
    };
    final today = _todayInZone;
    final selectedDay = _selectedDay ?? _defaultDayFor(month, metrics);
    return Padding(
      // 网格左右只留 8dp：360dp 手机下卡片内宽 312dp，七列每列 44.5dp，
      // 全部落在卡片内且没有内部横向滚动条。
      padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final label in _weekdayLabels)
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: PactaSpacing.xs),
          for (var row = 0; row < rowCount; row++)
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: _buildDayCell(
                      context,
                      month: month,
                      day: row * 7 + column - leading + 1,
                      dayCount: dayCount,
                      secondsByDay: secondsByDay,
                      today: today,
                      selectedDay: selectedDay,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDayCell(
    BuildContext context, {
    required DateTime month,
    required int day,
    required int dayCount,
    required Map<int, int> secondsByDay,
    required DateTime today,
    required int selectedDay,
  }) {
    if (day < 1 || day > dayCount) return const SizedBox(height: 48);
    final colors = PactaCalendarColors.of(context);
    final seconds = secondsByDay[day] ?? 0;
    final heatLevel = PactaCalendarColors.heatLevelForSeconds(seconds);
    final (background, foreground) = colors.heatColorsForLevel(heatLevel);
    final date = DateTime.utc(month.year, month.month, day);
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final failures = _failuresOn(date);
    final lightings = _lightingsOn(date);
    // 统一 5.5dp 底部指示轨：金点=当天有手动点亮/复亮，珊瑚红点=当天有国策
    // 失败。数据热力月历不再画安排点，也不画任何格内“今”字：今天只由中性
    // 描边、默认选中与日期详情里的“（今日）”表达。
    final lightingDot = lightings.isEmpty
        ? null
        : PactaCalendarMicroDot(
            key: ValueKey('board-focus-lighting-dot-$day'),
            style: PactaCalendarMicroDotStyle.lighting,
            color: colors.lightingDotForLevel(heatLevel),
            haloColor: heatLevel >= 2 ? _haloColor(context) : null,
          );
    final failureDot = failures.isEmpty
        ? null
        : PactaCalendarMicroDot(
            key: ValueKey('board-focus-failure-dot-$day'),
            style: PactaCalendarMicroDotStyle.failure,
            color: colors.failureDotColor,
            haloColor: heatLevel >= 2 ? _haloColor(context) : null,
          );
    final bottomDot = lightingDot == null && failureDot == null
        ? null
        : ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?lightingDot,
                if (lightingDot != null && failureDot != null)
                  const SizedBox(width: 3),
                ?failureDot,
              ],
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        // 312dp 版心七等分后每列 44.5dp：≥46dp 才让出 2dp 视觉间隙，
        // 更窄时收到 1dp，命中区仍完整落在卡片内。
        final gap = constraints.maxWidth >= 46 ? 2.0 : 1.0;
        return Padding(
          padding: EdgeInsets.all(gap),
          child: PactaCalendarDayBox(
            cellKey: ValueKey('board-focus-day-$day'),
            dayNumber: '$day',
            selected: selectedDay == day,
            today: isToday,
            backgroundColor: background,
            foregroundColor: foreground,
            minHeight: 52,
            borderRadius: 12,
            // Q8 #2：正停在「置顶目标」页签时点任意日期格，立即切回
            // 「国策状态」，让用户马上看到所选日期的结论；这也算一次手动
            // 选择，后续流刷新不再改写页签。融合卡较长，日期详情常在折叠
            // 线以下：点选后若它不在视口内，平滑滚动过去，避免「点了没反应」
            // 的错觉（只在不可见时滚，已可见时不动页面）。
            onTap: () => onSelectDay(date),
            reserveBottomSlot: true,
            bottomDot: bottomDot,
            semanticLabel:
                '${month.month}月$day日，'
                '${seconds > 0 ? '有效专注 ${formatEffectiveDuration(seconds)}' : '无有效专注'}'
                '${lightings.isEmpty ? '' : '，新点亮 ${lightings.length} 张国策'}'
                '${failures.isEmpty ? '' : '，有 ${failures.length} 条国策失败记录'}'
                '${isToday ? '，今天' : ''}',
          ),
        );
      },
    );
  }

  /// 深绿底上的对比托底：只填充、绝不描边，日格仍只有一层等大外框。
  Color _haloColor(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return (theme.brightness == Brightness.dark
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerLowest)
        .withValues(alpha: 0.92);
  }
}
