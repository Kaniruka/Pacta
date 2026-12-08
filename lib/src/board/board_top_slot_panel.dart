import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../national_focus/national_focus_models.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_spacing.dart';
import '../ui/pacta_hold_action_reorder.dart';
import '../ui/pacta_horizontal_pager.dart';
import 'board_calendar_controller.dart';
import 'board_national_focus_status_card.dart';
import 'board_pinned_goal_actions.dart';
import 'board_top_slot_pill.dart';
import 'national_focus_summary_card.dart';

/// 顶槽页签：动态选中日国策状态 / 置顶目标。
enum _TopSlotTab { status, pinned }

/// 顶槽：动态选中日国策状态 ⇄ 置顶目标。
///
/// 页签、横滑与失败明细展开都由这里持有；选中日变化时若正停在置顶页签，
/// 会立即切回国策状态。看板只提供投影快照与外部动作回调。
class BoardTopSlotPanel extends StatefulWidget {
  const BoardTopSlotPanel({
    super.key,
    required this.calendar,
    required this.daySelectionTaps,
    required this.taskRepository,
    required this.showPinnedSlot,
    required this.onOpenNationalFocus,
    required this.onRetryProjection,
    this.onOpenPlan,
  });

  final BoardCalendarState calendar;

  /// 日历日期被点选的递增信号：顶槽据此把页签切回国策状态。
  final ValueListenable<int> daySelectionTaps;

  /// 置顶目标动作仓储；null 表示当前上下文只读。
  final TaskRepository? taskRepository;

  final bool showPinnedSlot;
  final VoidCallback onOpenNationalFocus;
  final VoidCallback onRetryProjection;
  final VoidCallback? onOpenPlan;

  @override
  State<BoardTopSlotPanel> createState() => _BoardTopSlotPanelState();
}

class _BoardTopSlotPanelState extends State<BoardTopSlotPanel> {
  static const _pinnedSlotLimit = 2;
  static const _topSlotSwipeThreshold = 24.0;

  _TopSlotTab _topSlotTab = _TopSlotTab.status;
  bool _topSlotTabChosen = false;
  double _topSlotDragDistance = 0;
  bool _failureDetailsExpanded = false;

  List<NationalFocusCard>? get _cards => widget.calendar.cards;
  bool get _cardsFailed => widget.calendar.cardsFailed;

  bool get _showTopSlotSwitch => _pinnedGoals.isNotEmpty || _pinnedGoalsFailed;

  List<Goal> get _pinnedGoals =>
      widget.showPinnedSlot ? widget.calendar.pinnedGoals : const <Goal>[];

  bool get _pinnedGoalsFailed =>
      widget.showPinnedSlot && widget.calendar.goalsFailed;

  TaskRepository? get _goalRepository => widget.taskRepository;

  /// Q8 #1 默认页签：国策树有节点、今日待确认数为 0 且目标读取正常时，
  /// 优先展示置顶目标；其余情况默认国策状态。
  _TopSlotTab get _defaultTopSlotTab {
    if (!_showTopSlotSwitch) return _TopSlotTab.status;
    final cards = _cards;
    if (_cardsFailed || cards == null) return _TopSlotTab.status;
    final counts = NationalFocusStatusCounts.fromCards(cards);
    if (counts.isEmpty || counts.pendingCount != 0) return _TopSlotTab.status;
    return _TopSlotTab.pinned;
  }

  /// 用户手动选择后固定页签；否则每次数据刷新都按最新默认规则重算。
  _TopSlotTab get _effectiveTopSlotTab =>
      _topSlotTabChosen ? _topSlotTab : _defaultTopSlotTab;

  @override
  void initState() {
    super.initState();
    widget.daySelectionTaps.addListener(_onDaySelectionTap);
  }

  @override
  void didUpdateWidget(covariant BoardTopSlotPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.daySelectionTaps != widget.daySelectionTaps) {
      oldWidget.daySelectionTaps.removeListener(_onDaySelectionTap);
      widget.daySelectionTaps.addListener(_onDaySelectionTap);
    }
  }

  @override
  void dispose() {
    widget.daySelectionTaps.removeListener(_onDaySelectionTap);
    super.dispose();
  }

  /// Q8 #2：点选日历日期时若正停在置顶页签，立即切回国策状态。
  void _onDaySelectionTap() {
    if (_effectiveTopSlotTab != _TopSlotTab.pinned) return;
    setState(() {
      _topSlotTabChosen = true;
      _topSlotTab = _TopSlotTab.status;
    });
  }

  // ---------------------------------------------------------------------
  // 顶槽：动态选中日国策状态 ⇄ 置顶目标
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) => _buildTopSlot(context);

  Widget _buildTopSlot(BuildContext context) {
    final showSwitch = _showTopSlotSwitch;
    final content = showSwitch && _effectiveTopSlotTab == _TopSlotTab.pinned
        ? _buildPinnedSlot(context)
        : _buildSelectedDayNationalFocus(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showSwitch) ...[
          _buildTopSlotSwitch(context),
          const SizedBox(height: 8),
        ],
        if (showSwitch)
          // 顶槽左右滑动：国策状态 ⇄ 置顶目标。高度随内容自适应，不用固定
          // 高度的 PageView 裁切置顶卡；横向识别器只在超过 touch slop 的
          // 明确横拖时才赢竞技场，长按菜单与垂直拖拽排序保持原样。
          PactaHorizontalPagerScope(
            enabled: showSwitch,
            pageCount: 2,
            currentPage: _effectiveTopSlotTab == _TopSlotTab.status ? 0 : 1,
            onStepPage: _stepTopSlot,
            child: GestureDetector(
              key: const ValueKey('board-top-slot-swipe'),
              // 透明边距也要能直接横拖：deferToChild 会让卡片外的留白
              // 变成死区，桌面鼠标因此只能从内容上起手。
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => _topSlotDragDistance = 0,
              onHorizontalDragUpdate: (details) =>
                  _topSlotDragDistance += details.delta.dx,
              onHorizontalDragCancel: () => _topSlotDragDistance = 0,
              onHorizontalDragEnd: _endTopSlotSwipe,
              child: AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: content,
                ),
              ),
            ),
          )
        else
          content,
      ],
    );
  }

  /// 左滑去置顶目标、右滑回国策状态；与胶囊点击走同一条 [_selectTopSlot]。
  void _endTopSlotSwipe(DragEndDetails details) {
    final distance = _topSlotDragDistance;
    _topSlotDragDistance = 0;
    if (!_showTopSlotSwitch) return;
    if (distance <= -_topSlotSwipeThreshold) {
      _selectTopSlot(_TopSlotTab.pinned);
    } else if (distance >= _topSlotSwipeThreshold) {
      _selectTopSlot(_TopSlotTab.status);
    }
  }

  /// 紧凑分段胶囊：两枚标签始终并排，极端字号下由 Wrap 换行而不是溢出。
  Widget _buildTopSlotSwitch(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        BoardTopSlotPill(
          key: const ValueKey('board-top-slot-status'),
          label: '国策状态',
          selected: _effectiveTopSlotTab == _TopSlotTab.status,
          onTap: () => _selectTopSlot(_TopSlotTab.status),
        ),
        BoardTopSlotPill(
          key: const ValueKey('board-top-slot-pinned'),
          // 目标列表读取失败时不写条数：那是「不知道」，不是 0 个。
          label: _pinnedGoalsFailed ? '置顶目标' : '置顶目标（${_pinnedGoals.length}）',
          selected: _effectiveTopSlotTab == _TopSlotTab.pinned,
          onTap: () => _selectTopSlot(_TopSlotTab.pinned),
        ),
      ],
    );
  }

  void _selectTopSlot(_TopSlotTab tab) {
    setState(() {
      _topSlotTabChosen = true;
      _topSlotTab = tab;
    });
  }

  /// 滚轮/快捷键的一步切换：只在两枚胶囊同时存在时按页序钳位，不循环。
  void _stepTopSlot(int step) {
    if (!_showTopSlotSwitch) return;
    final int current = _effectiveTopSlotTab == _TopSlotTab.status ? 0 : 1;
    final int next = (current + step).clamp(0, 1);
    if (next == current) return;
    _selectTopSlot(next == 0 ? _TopSlotTab.status : _TopSlotTab.pinned);
  }

  Widget _buildSelectedDayNationalFocus(BuildContext context) =>
      BoardNationalFocusStatusCard(
        calendar: widget.calendar,
        failureDetailsExpanded: _failureDetailsExpanded,
        onToggleFailureDetails: () =>
            setState(() => _failureDetailsExpanded = !_failureDetailsExpanded),
        onOpenNationalFocus: widget.onOpenNationalFocus,
      );

  /// 顶槽置顶视图：最多两条，保留按住拖动排序与长按操作菜单。
  Widget _buildPinnedSlot(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final goals = _pinnedGoals;
    final visible = goals.take(_pinnedSlotLimit).toList(growable: false);
    final repository = _goalRepository;
    final children = <Widget>[
      if (_pinnedGoalsFailed)
        Row(
          children: [
            Icon(
              Icons.error_outline,
              size: PactaIconSizes.compact,
              color: scheme.error,
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('暂时不能读取目标列表。')),
            const SizedBox(width: 8),
            OutlinedButton(
              key: const ValueKey('board-top-slot-pinned-retry'),
              onPressed: widget.onRetryProjection,
              child: const Text('重试'),
            ),
          ],
        )
      else if (visible.isEmpty)
        Text(
          '还没有置顶目标。',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        )
      else if (repository == null)
        // 只读多置顶：CardThemeData 外边距为零，两张卡直接贴在一起会变成
        // 一整块；用与可拖拽列表同一档 8dp 间距分开。
        for (final (index, goal) in visible.indexed) ...[
          if (index > 0) const SizedBox(height: PactaSpacing.sm),
          _pinnedGoalTile(context, goal),
        ]
      else
        PactaHoldReorderList(
          itemCount: visible.length,
          itemSpacing: 8,
          proxyBorderRadius: PactaSpacing.cardRadius,
          onReorder: _reorderPinned,
          onHoldMenu: (index) => _openPinnedActions(context, visible[index]),
          itemBuilder: (context, index) =>
              _pinnedGoalTile(context, visible[index]),
        ),
      if (goals.length > _pinnedSlotLimit)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('board-top-slot-pinned-all'),
            onPressed: widget.onOpenPlan,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            child: Text('查看全部 ${goals.length} 个 →'),
          ),
        ),
    ];
    // 可拖拽列表会为每一项（含 index == 0）额外加 8dp 顶部透明间隔，
    // 目的是让拖拽代理与卡片等高、浮起时不超框。顶槽因此把上内边距收到
    // 2dp：首卡视觉顶距 = 2 + 8 = 10dp，与末卡底距 10dp、左右 10dp 严格
    // 对称。失败 / 空 / 只读三种分支没有这层 8dp 间隔，继续用 10dp。
    final usesReorderList =
        !_pinnedGoalsFailed && visible.isNotEmpty && repository != null;
    return Material(
      key: const ValueKey('board-top-slot-pinned-surface'),
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: usesReorderList
            ? const EdgeInsets.fromLTRB(10, 2, 10, 10)
            : const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }

  Widget _pinnedGoalTile(BuildContext context, Goal goal) {
    return Card(
      key: ValueKey('board-pinned-goal-${goal.id}'),
      margin: EdgeInsets.zero,
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.push_pin, size: PactaIconSizes.compact),
        title: Text(goal.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          goal.nextTask == null ? '暂无任务' : '下一项：${goal.nextTask!.title}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  /// 只重排可见的前两条，但写回的是全部置顶 ID：原第 3..N 个按原序接在
  /// 后面，绝不因为顶槽只显示两条就把后面的置顶目标挤掉。
  void _reorderPinned(int oldIndex, int newIndex) {
    final repository = _goalRepository;
    if (repository == null) return;
    final ids = [for (final goal in _pinnedGoals) goal.id];
    final head = ids.take(_pinnedSlotLimit).toList();
    if (head.length < 2 || oldIndex < 0 || oldIndex >= head.length) return;
    final moved = head.removeAt(oldIndex);
    final target = newIndex < 0
        ? 0
        : newIndex > head.length
        ? head.length
        : newIndex;
    head.insert(target, moved);
    unawaited(
      savePinnedGoalOrder(
        context: context,
        repository: repository,
        orderedGoalIds: <String>[...head, ...ids.skip(head.length)],
      ),
    );
  }

  void _openPinnedActions(BuildContext context, Goal goal) {
    final repository = _goalRepository;
    if (repository == null) return;
    openPinnedGoalActions(
      context,
      goal: goal,
      repository: repository,
      onOpenPlan: widget.onOpenPlan,
    );
  }
}
