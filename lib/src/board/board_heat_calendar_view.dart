import 'package:flutter/material.dart';

import '../focus/effective_duration_text.dart';
import '../focus/focus_models.dart';
import '../national_focus/national_focus_models.dart';
import '../plan/plan_calendar_view.dart' show schedulesOnDay;
import '../schedules/schedule_models.dart';
import '../theme/pacta_calendar_colors.dart';
import '../theme/pacta_icon_sizes.dart';
import '../ui/pacta_calendar_day_cell.dart';
import '../ui/pacta_calendar_markers.dart';
import '../ui/pacta_date_format.dart';
import 'board_calendar_controller.dart';

/// 专注热力月历：5 档热力、切月、日期点选与安排/失败指示轨。
class BoardHeatCalendarView extends StatelessWidget {
  const BoardHeatCalendarView({
    super.key,
    required this.calendar,
    required this.schedulesEnabled,
    required this.onShowMonth,
    required this.onRetryProjection,
    required this.onSelectDay,
  });

  static const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

  final BoardCalendarState calendar;
  final bool schedulesEnabled;
  final void Function(int year, int month) onShowMonth;
  final VoidCallback onRetryProjection;
  final ValueChanged<DateTime> onSelectDay;

  DateTime? get _month => calendar.month;
  FocusMonthMetrics? get _metrics => calendar.metrics;
  Object? get _error => calendar.error;
  bool get _loading => calendar.loading;
  List<Schedule> get _schedules => calendar.schedules;
  bool get _schedulesLoading => calendar.schedulesLoading;
  Object? get _schedulesError => calendar.schedulesError;
  String? get _effectiveZoneId => calendar.displayTimeZoneId;
  DateTime get _todayInZone => calendar.todayInZone;
  int? get _selectedDay => calendar.selectedDay;

  int _defaultDayFor(DateTime month, FocusMonthMetrics? metrics) =>
      calendar.defaultDayFor(month, metrics);

  List<NationalFocusFailure> _failuresOn(DateTime day) =>
      calendar.failuresOn(day);

  List<Schedule> _schedulesOn(DateTime date, String zoneId) => schedulesOnDay(
    _schedules,
    DateTime(date.year, date.month, date.day),
    zoneId,
  );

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
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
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
        const SizedBox(height: 4),
        if (month == null || _loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  size: PactaIconSizes.compact,
                  color: scheme.error,
                ),
                const SizedBox(width: 10),
                const Expanded(child: Text('暂时不能读取专注投影。')),
                const SizedBox(width: 8),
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
    // 安排点只在拿到确定结果时画：加载中或失败都不猜“有没有安排”。
    final zoneId = _effectiveZoneId;
    final scheduledDays = <int>{};
    if (schedulesEnabled &&
        zoneId != null &&
        !_schedulesLoading &&
        _schedulesError == null) {
      for (var day = 1; day <= dayCount; day++) {
        final date = DateTime.utc(month.year, month.month, day);
        if (_schedulesOn(date, zoneId).isNotEmpty) scheduledDays.add(day);
      }
    }
    return Padding(
      // 网格左右只留 8dp：360dp 手机下卡片内宽 312dp，七列每列 44.5dp，
      // 全部落在卡片内且没有内部横向滚动条。
      padding: const EdgeInsets.symmetric(horizontal: 8),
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
          const SizedBox(height: 4),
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
                      hasSchedules: scheduledDays.contains(
                        row * 7 + column - leading + 1,
                      ),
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
    required bool hasSchedules,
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
    // 第四层语义：统一指示轨只表示“这天有安排 / 这天有国策失败”，与热力
    // 底色、选中/今天描边、'今' 微字互不遮挡。右上角不再放任何孤立标记，
    // 全部收进日期数字下方的 8dp 轨道。
    final scheduleDot = hasSchedules
        ? ExcludeSemantics(
            child: Container(
              key: ValueKey('board-focus-schedule-dot-$day'),
              width: PactaCalendarMarkers.scheduleDotSize,
              height: PactaCalendarMarkers.scheduleDotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: foreground.withValues(alpha: 0.72),
              ),
            ),
          )
        : null;
    final failureIndicator = failures.isEmpty
        ? null
        : _failureIndicator(
            context,
            day: day,
            colors: colors,
            heatLevel: heatLevel,
          );
    final bottomDot = scheduleDot == null && failureIndicator == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?scheduleDot,
              if (scheduleDot != null && failureIndicator != null)
                const SizedBox(width: 3),
              ?failureIndicator,
            ],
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
            // 热力月历的固定形态：'今' 居中置顶、底部恒定 8dp 指示轨，
            // 右上角不再挂任何标记。
            centerTodayLabel: true,
            reserveBottomSlot: true,
            topRightMarker: null,
            bottomDot: bottomDot,
            semanticLabel:
                '${month.month}月$day日，'
                '${seconds > 0 ? '有效专注 ${formatEffectiveDuration(seconds)}' : '无有效专注'}'
                '${failures.isEmpty ? '' : '，有 ${failures.length} 条国策失败记录'}'
                '${hasSchedules ? '，有安排' : ''}'
                '${isToday ? '，今天' : ''}',
          ),
        );
      },
    );
  }

  /// 国策失败的底部细短杠：横向 10dp × 3dp 圆角，与安排微点同轨并排。
  ///
  /// 深绿底（heat ≥ 2）上细杠几乎与底色同亮度，因此外包一层同系半透托底
  /// 把标记与底色隔开。托底只用填充色、**绝不设 border**：日格的
  /// “只允许一层等大外框”守卫依赖装饰层不带描边，加边框会立刻变成双层框。
  Widget _failureIndicator(
    BuildContext context, {
    required int day,
    required PactaCalendarColors colors,
    required int heatLevel,
  }) {
    final bar = ExcludeSemantics(
      child: Container(
        key: ValueKey('board-focus-failure-dot-$day'),
        width: PactaCalendarMarkers.failureBarWidth,
        height: PactaCalendarMarkers.failureBarHeight,
        decoration: BoxDecoration(
          color: colors.failureDotColor,
          borderRadius: BorderRadius.circular(
            PactaCalendarMarkers.failureBarRadius,
          ),
        ),
      ),
    );
    if (heatLevel < 2) return bar;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final haloColor =
        (theme.brightness == Brightness.dark
                ? scheme.surfaceContainerLow
                : scheme.surfaceContainerLowest)
            .withValues(alpha: 0.92);
    return Container(
      key: ValueKey('board-focus-failure-halo-$day'),
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: haloColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: bar,
    );
  }
}
