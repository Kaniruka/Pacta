import 'package:flutter/material.dart';

import '../focus/effective_duration_text.dart';
import '../focus/focus_chain_page.dart' show FocusHistoryPage;
import '../focus/focus_models.dart';
import '../plan/plan_calendar_view.dart' show scheduleTimeLabel, schedulesOnDay;
import '../schedules/schedule_models.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_check_circle.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_grouped_list.dart';
import 'board_calendar_controller.dart';

/// 日期详情：当天有效专注时长 + 只读安排。
///
/// 顶部动态国策状态卡已承担国策结论，这里只回答「这一天的时长与安排」；
/// 安排管理动作仍只在计划页。
class BoardDayDetailView extends StatelessWidget {
  const BoardDayDetailView({
    super.key,
    required this.calendar,
    required this.anchorKey,
    required this.schedulesEnabled,
    required this.onRetryProjection,
    required this.onRetrySchedules,
    this.onOpenPlanDay,
  });

  final BoardCalendarState calendar;

  /// 「日期详情」标题的滚动锚点。
  final Key anchorKey;

  final bool schedulesEnabled;
  final VoidCallback onRetryProjection;
  final VoidCallback onRetrySchedules;
  final ValueChanged<DateTime>? onOpenPlanDay;

  FocusMonthMetrics? get _metrics => calendar.metrics;
  Object? get _error => calendar.error;
  bool get _loading => calendar.loading;
  int? get _selectedDay => calendar.selectedDay;
  DateTime get _todayInZone => calendar.todayInZone;
  String? get _effectiveZoneId => calendar.displayTimeZoneId;
  List<Schedule> get _schedules => calendar.schedules;
  Object? get _schedulesError => calendar.schedulesError;
  bool get _schedulesLoading => calendar.schedulesLoading;

  int _defaultDayFor(DateTime month, FocusMonthMetrics? metrics) =>
      calendar.defaultDayFor(month, metrics);

  // ---------------------------------------------------------------------
  // 日期详情
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final month = calendar.month;

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final metrics = _metrics;
    // 完整月历二级页已删除：日期详情只回答「这一天的专注时长与安排」，
    // 国策结论统一由卡片顶部的动态选中日状态卡给出，这里不再复述。
    // 失败必须先于加载判定：_restartMonth 出错时把 _metrics 置空且
    // _loading=false，若这里先看 metrics 就会把失败永久说成「正在读取」。
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDayDetailHeader(context),
          const SizedBox(height: PactaSpacing.xs),
          Row(
            children: [
              Icon(
                Icons.error_outline,
                size: PactaIconSizes.compact,
                color: scheme.error,
              ),
              const SizedBox(width: 10),
              const Expanded(child: Text('暂时不能读取这一天的专注记录。')),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const ValueKey('board-focus-day-detail-retry'),
                onPressed: onRetryProjection,
                child: const Text('重试'),
              ),
            ],
          ),
        ],
      );
    }
    if (month == null || _loading || metrics == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDayDetailHeader(context),
          const SizedBox(height: PactaSpacing.xs),
          Text(
            '正在读取专注投影…',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }

    final day = _selectedDay ?? _defaultDayFor(month, metrics);
    final date = DateTime.utc(month.year, month.month, day);
    final today = _todayInZone;
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final daySeconds = metrics.activeSecondsOn(date);
    // 点亮/待确认/熄灭、失败行、历史未知与未来未结算全部只在顶部动态
    // 状态卡里出现一次；日期详情不再重复「国策记录」区块。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 「日期详情」用谷歌蓝分组标题，日期作为右侧副文本；标题与日期
        // 各自换行，窄屏 2.0x 字号下也不会溢出或截断。
        _buildDayDetailHeader(
          context,
          dateLabel:
              '${formatPactaChineseMonthDay(date)}${isToday ? '（今日）' : ''}',
        ),
        // 有效专注单独装进柔和 tonal 容器：标签与时长各自成行，不再和
        // 日期副文本、安排标题挤成一团裸文字。
        _buildDurationPanel(context, seconds: daySeconds),
        ..._buildScheduleSection(context, date: date, isToday: isToday),
      ],
    );
  }

  /// 日期详情分区标题：中性 [PactaSectionHeader] + 右侧日期副文本。
  ///
  /// 有日期时标题由 [PactaSectionHeader] 的 Expanded 承接剩余宽度，日期最多
  /// 两行软换行：320dp + 2.0x 字号下日期先换行而不是被省略号截断，标题本身
  /// 也不会把整行撑破。加载与失败分支没有可确认的日期，因此只渲染标题。
  Widget _buildDayDetailHeader(BuildContext context, {String? dateLabel}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = dateLabel;
    return Padding(
      // 锚点包在标题上：滚动定位只认「日期详情」这一行，不把声明的 Key
      // 挂到共享的 PactaSectionHeader 实例本身。
      key: anchorKey,
      padding: const EdgeInsets.only(bottom: PactaSpacing.sm),
      child: PactaSectionHeader(
        title: '日期详情',
        // 融合卡内部的静态分区标题与同卡「专注与国策」「专注热力月历」
        // 保持同一层级：用中性 onSurface，不与顶栏蓝色「打开计划」动作
        // 争夺表意。独立页面级分组标题仍默认主蓝。
        titleColor: scheme.onSurface,
        // 外层已经给了 16dp 版心与段前距：这里左侧归零，标题与下方两块
        // tonal 容器共用同一条左缘；下方 8dp 是标题到内容的呼吸。
        padding: EdgeInsets.zero,
        trailing: label == null
            ? null
            : Text(
                label,
                maxLines: 2,
                softWrap: true,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }

  /// 柔和 tonal 容器：「有效专注」与「安排」两块内容共用同一种底与圆角。
  ///
  /// 底色固定取 `surfaceContainerLow`，12dp 圆角配 12dp 内边距：亮色下是
  /// 浅蓝灰、暗色下沉于卡片表面，两块内容因此各自成组，而不是一段长文本。
  /// 传 [onTap] 时整块成为真实按钮（Material + InkWell），右侧统一给
  /// `chevron_right` 能指；颜色不收参数，token 只在这里出现一次。
  Widget _tonalPanel(
    BuildContext context, {
    Key? key,
    required Widget child,
    VoidCallback? onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(PactaSpacing.md);
    return Material(
      key: key,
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

  /// 有效专注：标签与时长各自成行，整块点按直达专注历史。
  Widget _buildDurationPanel(BuildContext context, {required int seconds}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return _tonalPanel(
      context,
      key: const ValueKey('board-focus-day-duration-panel'),
      onTap: () => _openFocusHistory(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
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
                  formatEffectiveDuration(seconds),
                  key: const ValueKey('board-focus-day-duration'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: PactaFonts.semibold,
                    color: seconds > 0
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: PactaSpacing.sm),
          Icon(
            Icons.chevron_right,
            size: PactaIconSizes.compact,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  void _openFocusHistory(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FocusHistoryPage()));
  }

  /// 紧凑只读「安排」区块：只列标题、完成状态与账号时区里的实际时刻。
  ///
  /// 没有传入仓储、或账号时区还没解析时不渲染任何东西——不给“暂时没有”
  /// 这种无法站住的结论。管理动作（勾选、增删改）仍只在计划页。
  List<Widget> _buildScheduleSection(
    BuildContext context, {
    required DateTime date,
    required bool isToday,
  }) {
    final zoneId = _effectiveZoneId;
    if (!schedulesEnabled || zoneId == null) return const [];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scheduleTitle = isToday ? '今日安排' : '当日安排';
    final failed = _schedulesError != null;
    final daySchedules = _schedulesLoading || failed
        ? const <Schedule>[]
        : _schedulesOn(date, zoneId);
    return [
      const SizedBox(height: PactaSpacing.md),
      // 安排整块放进独立的柔和 tonal 容器：标题在上、列表/加载/失败在下，
      // 中间固定 8dp 呼吸，加载与失败分支也各占一行，绝不与上方挤成一段。
      _tonalPanel(
        context,
        key: const ValueKey('board-focus-schedule-panel'),
        // 整块「当日安排」就是计划日历的下钻入口：直达所选日期，
        // 不在看板内展开任何可编辑控件。
        onTap: onOpenPlanDay == null ? null : () => onOpenPlanDay!(date),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _schedulesLoading || failed
                        ? scheduleTitle
                        : '$scheduleTitle（${daySchedules.length} 项）',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                if (onOpenPlanDay != null)
                  Icon(
                    Icons.chevron_right,
                    size: PactaIconSizes.compact,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
            // 加载、失败与有内容的分支各自保留标题到正文的 8dp 呼吸；0 项
            // 时只留标题，不再复述空态正文，也不留额外间距。
            if (_schedulesLoading) ...[
              const SizedBox(height: PactaSpacing.sm),
              Text(
                '正在读取安排…',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ] else if (failed) ...[
              const SizedBox(height: PactaSpacing.sm),
              Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    size: PactaIconSizes.sm,
                    color: scheme.error,
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  const Expanded(child: Text('暂时不能读取安排。')),
                  const SizedBox(width: PactaSpacing.sm),
                  OutlinedButton(
                    key: const ValueKey('board-focus-schedule-retry'),
                    onPressed: onRetrySchedules,
                    child: const Text('重试'),
                  ),
                ],
              ),
            ] else if (daySchedules.isNotEmpty) ...[
              const SizedBox(height: PactaSpacing.sm),
              for (final schedule in daySchedules)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: PactaSpacing.xxs,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      children: [
                        // 严格只读：compact 指示不接受 onChanged，不可勾选。
                        PactaCheckCircle(
                          value: schedule.isCompleted,
                          onChanged: null,
                          compact: true,
                          semanticLabel: schedule.isCompleted ? '已完成' : '未完成',
                        ),
                        const SizedBox(width: PactaSpacing.sm),
                        Expanded(
                          child: Text(
                            schedule.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: schedule.isCompleted
                                ? theme.textTheme.bodyMedium?.copyWith(
                                    decoration: TextDecoration.lineThrough,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: PactaSpacing.sm),
                        // 时刻最多占整行 60%：2.0x 字号下先让时刻收窄并省略，
                        // 首行永远留给标题，整行不会横向溢出。
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.6,
                          ),
                          child: Text(
                            scheduleTimeLabel(schedule, zoneId),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    ];
  }

  /// 某一天（卡片内部用 UTC 日期值表示）在这份只读安排里的行。
  ///
  /// `schedulesOnDay` 按本地墙钟日期比较自然日，这里只做表示法转换，
  /// 取到的日子与日格上的日期完全一致。
  List<Schedule> _schedulesOn(DateTime date, String zoneId) => schedulesOnDay(
    _schedules,
    DateTime(date.year, date.month, date.day),
    zoneId,
  );
}
