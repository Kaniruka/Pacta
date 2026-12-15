import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_focus_heat_legend.dart';
import 'board_calendar_controller.dart';
import 'board_day_detail_view.dart';
import 'board_heat_calendar_view.dart';
import 'board_top_slot_panel.dart';

/// 看板「专注与国策」融合卡片。
///
/// 一张卡同时回答四件事，全部来自既有的只读投影（不新增表、不改
/// Cloud Snapshot）：
/// 1. 顶槽：随日历选中日切换的国策状态（[NationalFocusRepository.watchTreeCards]
///    + 周期检查点结算），点击进入国策树；
/// 2. 单栏时顶槽是一枚紧凑分段胶囊：国策状态 ⇄ 置顶目标（N）。置顶目标
///    不再作为独立超高区块压在月历上方，热力月历因此仍高居首屏；
/// 3. 专注热力月历（[FocusRepository.watchMonthMetrics]，5 档绿色），
///    可切月、点选任意日；
/// 4. 日期详情：当天有效专注时长 + 只读安排。今天取实时计数、未来日期明确
///    标为“未到结算”、历史日期只认真正的失败记录，没有记录时严格显示
///    “未知”，绝不把未知推断成“全部确认/已点亮”。
///
/// 账号时区守卫由 [BoardCalendarController] 持有：时区未解析时不发起任何
/// 月投影查询、也不画兜底 UTC 的数字，只显示就地加载态。
///
/// 只读安排融合：控制器传入安排仓储时，卡片按同一账号时区边界订阅展示
/// 月份的安排，在日格底部画安排小点、在日期详情下方列出当天安排。它
/// 只读——不勾选、不新增、不改时间；管理动作仍只在计划页。
class FocusNationalCalendarCard extends StatefulWidget {
  const FocusNationalCalendarCard({
    super.key,
    required this.controller,
    required this.onOpenNationalFocus,
    required this.onRetryProjection,
    this.showPinnedSlot = true,
    this.allowPinnedGoalActions = true,
    this.onOpenPlan,
    this.onOpenPlanDay,
  });

  /// Five-stream board projection: owns streams, months and checkpoint refresh.
  final BoardCalendarController controller;

  final VoidCallback onOpenNationalFocus;

  /// 只读重试：由看板重新订阅整块投影，不写任何数据。
  final VoidCallback onRetryProjection;

  /// 单栏顶槽展示置顶目标；宽屏双栏由看板左栏自己渲染，这里传 false。
  final bool showPinnedSlot;

  /// 置顶视图是否提供重排与操作入口；只读用法传 false。
  final bool allowPinnedGoalActions;

  /// 置顶视图底部的「查看全部 N 个 →」出口（计划页）。
  final VoidCallback? onOpenPlan;

  /// 「有效专注 / 当日安排」下钻：点安排面板直达计划日历的那一天。
  final ValueChanged<DateTime>? onOpenPlanDay;

  @override
  State<FocusNationalCalendarCard> createState() =>
      _FocusNationalCalendarCardState();
}

class _FocusNationalCalendarCardState extends State<FocusNationalCalendarCard> {
  /// 日期详情的锚点：点选日期后只有它不在视口内时才滚动过去。
  final GlobalKey _dayDetailKey = GlobalKey();

  /// 日历点选信号：顶槽页签据此切回国策状态。
  final ValueNotifier<int> _daySelectionTaps = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_calendarChanged);
  }

  @override
  void didUpdateWidget(covariant FocusNationalCalendarCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_calendarChanged);
      widget.controller.addListener(_calendarChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_calendarChanged);
    _daySelectionTaps.dispose();
    super.dispose();
  }

  void _calendarChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleDaySelected(DateTime date) {
    widget.controller.selectDay(date.day);
    _daySelectionTaps.value += 1;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _revealDayDetailIfHidden(),
    );
  }

  /// 点选日期后把「日期详情」滚进视口，但只在它确实不可见时执行。
  ///
  /// 融合卡在窄屏可超过一屏，详情本来就在折叠线以下；不滚动会让用户以为
  /// 点选没有反应。反过来，详情已经完整可见时不动页面，避免无意义跳动。
  void _revealDayDetailIfHidden() {
    if (!mounted) return;
    final anchor = _dayDetailKey.currentContext;
    if (anchor == null) return;
    final anchorBox = anchor.findRenderObject();
    final scrollable = Scrollable.maybeOf(anchor);
    if (anchorBox is! RenderBox || scrollable == null) return;
    final viewport = RenderAbstractViewport.of(anchorBox);
    final position = scrollable.position;
    // 详情顶部对齐视口顶部所需滚动偏移；与当前偏移、视口高度比较即可判断
    // 它是否完整可见，不依赖任何全局坐标或外层留白。
    final reveal = viewport.getOffsetToReveal(anchorBox, 0.0).offset;
    final fullyVisible =
        reveal >= position.pixels &&
        reveal - position.pixels + anchorBox.size.height <=
            position.viewportDimension;
    if (fullyVisible) return;
    position.ensureVisible(
      anchorBox,
      // 让详情标题落在视口约一半偏下的位置：月历与所选日期仍在视野里，
      // 用户能同时看到「点了哪一天」与「那一天的详情」，而不是整页跳走。
      alignment: 0.55,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = PactaSurfaces.of(context);
    final calendar = widget.controller.state;
    return Card(
      key: const ValueKey('board-focus-national-card'),
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 年月只在热力月历的切换器里出现一次：卡片头不再重复一枚月份
          // 按钮，也不再提供独立的「完整月历」二级页。
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.lg,
              PactaSpacing.lg,
              PactaSpacing.lg,
              PactaSpacing.md,
            ),
            child: Text('专注与国策', style: theme.textTheme.titleMedium),
          ),
          if (calendar.accountFailed)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PactaSpacing.lg,
                0,
                PactaSpacing.lg,
                PactaSpacing.md,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    size: PactaIconSizes.sm,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: PactaSpacing.sm),
                  const Expanded(child: Text('暂时不能确认账号时区，以下按 UTC 显示。')),
                ],
              ),
            ),
          // 顶槽：动态选中日国策状态；单栏有置顶目标时先出现一枚紧凑胶囊
          // 切换栏。置顶目标因此不再压出一个独立超高区块，热力月历仍在上
          // 面一屏可见。左右 16dp，与标题同一版心。
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
            child: BoardTopSlotPanel(
              calendar: calendar,
              daySelectionTaps: _daySelectionTaps,
              taskRepository:
                  widget.showPinnedSlot && widget.allowPinnedGoalActions
                  ? widget.controller.taskRepository
                  : null,
              showPinnedSlot: widget.showPinnedSlot,
              onOpenNationalFocus: widget.onOpenNationalFocus,
              onRetryProjection: widget.onRetryProjection,
              onOpenPlan: widget.onOpenPlan,
            ),
          ),
          const SizedBox(height: PactaSpacing.lg),
          // 热力月历：标题行 16dp、七列网格只留 8dp。360dp 手机下卡片
          // 内宽 = 360 - 32(list) - 16 = 312dp，每列 44.5dp，第 7 列
          // 100% 落在卡片内，没有内部横向滚动条。
          BoardHeatCalendarView(
            calendar: calendar,
            onShowMonth: widget.controller.showMonth,
            onRetryProjection: widget.onRetryProjection,
            onSelectDay: _handleDaySelected,
          ),
          const SizedBox(height: PactaSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
            child: const PactaFocusHeatLegend(),
          ),
          const SizedBox(height: PactaSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PactaSpacing.lg),
            child: Divider(height: 1, thickness: 1, color: surfaces.hairline),
          ),
          const SizedBox(height: PactaSpacing.lg),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PactaSpacing.lg,
              0,
              PactaSpacing.lg,
              PactaSpacing.lg,
            ),
            child: BoardDayDetailView(
              calendar: calendar,
              anchorKey: _dayDetailKey,
              schedulesEnabled: widget.controller.scheduleRepository != null,
              onRetryProjection: widget.onRetryProjection,
              onRetrySchedules: widget.controller.retrySchedules,
              onOpenPlanDay: widget.onOpenPlanDay,
            ),
          ),
        ],
      ),
    );
  }
}
