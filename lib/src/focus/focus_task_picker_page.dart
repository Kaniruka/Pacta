import 'dart:async';

import 'package:flutter/material.dart' hide FocusNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../theme/pacta_theme.dart';
import '../ui/pacta_grouped_list.dart';
import '../ui/pacta_horizontal_pager.dart';
import 'chain_signals_card.dart';
import 'effective_duration_text.dart';
import 'focus_flow_helpers.dart';
import 'focus_models.dart';
import 'focus_setup_dialog.dart';
import 'focus_start_selection.dart';

class FocusTaskPickerPage extends ConsumerStatefulWidget {
  const FocusTaskPickerPage({
    super.key,
    this.initialMode = FocusChainMode.regular,
    this.streaks,
  });

  final FocusChainMode initialMode;

  /// 父级已读到的当前连续；为空时本页自行读取，读不到按 0 显示。
  final Map<FocusChainMode, int>? streaks;

  @override
  ConsumerState<FocusTaskPickerPage> createState() =>
      _FocusTaskPickerPageState();
}

class _FocusTaskPickerPageState extends ConsumerState<FocusTaskPickerPage> {
  /// 三档筛选与 PageView 页序一一对应：全部 / 精锐 / 普通。
  static const _filters = <TaskClassification?>[
    null,
    TaskClassification.elite,
    TaskClassification.regular,
  ];

  static const _pageTransition = Duration(milliseconds: 240);

  TaskClassification? _filter;
  bool _openingSetup = false;
  late final PageController _pageController;

  /// 「全部」页里被收起的目标：新到一帧流数据不会重置用户的选择。
  final Set<String> _collapsedGoalIds = <String>{};

  /// 顶部分段上的当前连续；读不到记录时按 0 显示，不伪造连胜。
  Map<FocusChainMode, int> _streaks = const {};

  /// 程序化切页的目标与进行标记：跨两页时 `onPageChanged` 会先报中间页，
  /// 不能让它把胶囊高亮改回中间那一档。
  TaskClassification? _animatingToFilter;
  bool _animatingFilter = false;

  /// 同一仓储只订阅一次：翻页触发的 setState 不会重建流。
  TaskRepository? _goalsRepository;
  Stream<List<Goal>>? _goalsStream;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    final provided = widget.streaks;
    if (provided != null) {
      _streaks = provided;
    } else {
      unawaited(_loadStreaks());
    }
  }

  /// 读取三链当前连续；失败只退回 0，不阻塞任务列表。
  Future<void> _loadStreaks() async {
    Map<FocusChainMode, int> streaks;
    try {
      streaks = focusStreakByMode(
        await ref.read(focusRepositoryProvider).getChainRecords(),
      );
    } catch (_) {
      streaks = focusStreakByMode(const []);
    }
    if (!mounted) return;
    setState(() => _streaks = streaks);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Stream<List<Goal>> _watchGoals(TaskRepository repository) {
    if (!identical(_goalsRepository, repository)) {
      _goalsRepository = repository;
      _goalsStream = repository.watchGoals();
    }
    return _goalsStream!;
  }

  @override
  Widget build(BuildContext context) {
    final gutter = PactaSpacing.gutterFor(MediaQuery.sizeOf(context).width);
    final goalsStream = _watchGoals(ref.watch(taskRepositoryProvider));
    return Scaffold(
      appBar: AppBar(title: const Text('选择任务')),
      // 分页作用域铺满整窗：左右留白处也能横拖、滚轮与快捷键切页。
      body: PactaHorizontalPagerScope(
        pageCount: _filters.length,
        currentPage: _filters.indexOf(
          _animatingFilter ? _animatingToFilter : _filter,
        ),
        onStepPage: _stepFilter,
        child: Column(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PactaSpacing.maxContentWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    PactaSpacing.sm,
                    gutter,
                    PactaSpacing.sm,
                  ),
                  // 分段标签在 360dp 与两倍字号下都要留出 `#N`：整体等比收缩，
                  // 不换行、不溢出，也不牺牲分段各自的 48dp 命中高度。
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SegmentedButton<TaskClassification?>(
                      key: const ValueKey('focus-task-picker-filter'),
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        visualDensity: VisualDensity.standard,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: PactaSpacing.md,
                          vertical: PactaSpacing.xs,
                        ),
                      ),
                      segments: [
                        const ButtonSegment<TaskClassification?>(
                          value: null,
                          label: Text('全部'),
                        ),
                        ButtonSegment<TaskClassification?>(
                          value: TaskClassification.elite,
                          label: _streakSegmentLabel(
                            '精锐',
                            FocusChainMode.elite,
                            selected: _filter == TaskClassification.elite,
                          ),
                        ),
                        ButtonSegment<TaskClassification?>(
                          value: TaskClassification.regular,
                          label: _streakSegmentLabel(
                            '普通',
                            FocusChainMode.regular,
                            selected: _filter == TaskClassification.regular,
                          ),
                        ),
                      ],
                      selected: {_filter},
                      onSelectionChanged: (values) =>
                          _selectFilter(values.single),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Goal>>(
                // 流在翻页前后保持同一实例：三页共用一次读取，切页不会
                // 先闪一帧空列表再重新加载。
                stream: goalsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return PactaPagerWheelCatcher(
                      child: Center(child: Text('任务读取失败，请返回后重试。')),
                    );
                  }
                  if (!snapshot.hasData) {
                    return PactaPagerWheelCatcher(
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final goals = snapshot.data!;
                  return ScrollConfiguration(
                    // 桌面按住鼠标横拖也能翻页；触控板与触控笔同权。
                    behavior: const PactaScrollBehavior(),
                    child: PageView(
                      key: const ValueKey('focus-task-picker-pager'),
                      controller: _pageController,
                      // 吸附改由 PactaPageScrollPhysics 承担：宽屏慢拖也翻页。
                      pageSnapping: false,
                      physics: const PactaPageScrollPhysics(),
                      onPageChanged: _selectFilterPage,
                      children: [
                        for (final (index, filter) in _filters.indexed)
                          PactaPagerWheelCatcher(
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: PactaSpacing.maxContentWidth,
                                ),
                                child: _taskPage(
                                  goals: goals,
                                  filter: filter,
                                  index: index,
                                  gutter: gutter,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _taskPage({
    required List<Goal> goals,
    required TaskClassification? filter,
    required int index,
    required double gutter,
  }) {
    final entries = [
      for (final goal in goals)
        if (!goal.isDeleted)
          for (final task in goal.tasks)
            if (!task.isDeleted &&
                !task.isComplete &&
                _matchesFilter(task, filter))
              (goal: goal, task: task),
    ];
    if (entries.isEmpty) {
      return const Center(child: Text('当前筛选下没有可开始的任务。'));
    }
    // 「全部」按目标分组：仓库顺序就是用户的置顶与手动排序，分组不重排；
    // 「精锐」「普通」两页维持扁平列表，分类筛选下再分组只会多一层噪音。
    final grouped = filter == null;
    final rows = grouped
        ? _groupedRows(entries)
        : <Widget>[
            for (final entry in entries) _taskCard(entry.goal, entry.task),
          ];
    return ListView.separated(
      // 每页独立保存滚动位置：从精锐滑回全部不会跳回顶部。
      key: PageStorageKey<String>('focus-task-picker-list-$index'),
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, PactaSpacing.xl),
      itemCount: rows.length,
      // 主题把 Card 的外边距设为 0，连续卡片会紧贴；
      // 任务卡之间补一档 8dp，滚动时仍能区分相邻任务。
      separatorBuilder: (context, index) =>
          SizedBox(height: grouped ? PactaSpacing.md : PactaSpacing.sm),
      itemBuilder: (context, index) => rows[index],
    );
  }

  /// 分组页的行：每个目标一段——折叠头 + （展开时的）组内任务卡。
  ///
  /// 跳过没有未完成任务的目标：空组只会把可开始的任务推离首屏。
  List<Widget> _groupedRows(List<({Goal goal, Task task})> entries) {
    final byGoal = <String, List<Task>>{};
    final goals = <Goal>[];
    for (final entry in entries) {
      final tasks = byGoal.putIfAbsent(entry.goal.id, () {
        goals.add(entry.goal);
        return <Task>[];
      });
      tasks.add(entry.task);
    }
    return [
      for (final goal in goals)
        _goalGroup(
          goal: goal,
          tasks: byGoal[goal.id]!,
          collapsed: _collapsedGoalIds.contains(goal.id),
        ),
    ];
  }

  /// 一组目标：可点的折叠头（目标名 + 置顶标 + 未完成数量 + 展开箭头）。
  ///
  /// 整组落在一张 M3 [Card] 上，而不是直接摊在 Scaffold 画布上：折叠头是
  /// 一个 [InkWell]，画布上的裸 InkWell 没有容器色，按下高亮会洇到页面底
  /// 布上，和旁边真正的卡片形成两种不同的点击反馈；包进 Card 后圆角裁剪与
  /// 容器色由主题统一给出，按下高亮只在这张卡的范围内出现。
  Widget _goalGroup({
    required Goal goal,
    required List<Task> tasks,
    required bool collapsed,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      key: ValueKey('focus-task-group-${goal.id}'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: !collapsed,
            child: InkWell(
              key: ValueKey('focus-task-group-toggle-${goal.id}'),
              onTap: () => _toggleGoalGroup(goal.id),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PactaSpacing.sm,
                    vertical: PactaSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      if (goal.isPinned) ...[
                        Icon(
                          Icons.push_pin,
                          size: PactaIconSizes.micro,
                          color: colors.primary,
                        ),
                        const SizedBox(width: PactaSpacing.xxs),
                      ],
                      Expanded(
                        child: Text(
                          goal.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: PactaSpacing.xs),
                      PactaStatusBadge(
                        label: '${tasks.length} 项',
                        tone: PactaStatusBadgeTone.neutral,
                      ),
                      const SizedBox(width: PactaSpacing.xxs),
                      Icon(
                        collapsed ? Icons.expand_more : Icons.expand_less,
                        size: PactaIconSizes.compact,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!collapsed)
            for (final (index, task) in tasks.indexed)
              _groupedTaskTile(goal, task, firstItem: index == 0),
        ],
      ),
    );
  }

  /// 组内的一行任务：同一张卡里的 [ListTile]，自带圆角点击区。
  ///
  /// 不套第二层 Card：组已经是一张卡，成员再各套一张会在视觉上把「同一组」
  /// 拆成一堆并列的独立卡片。
  Widget _groupedTaskTile(Goal goal, Task task, {required bool firstItem}) =>
      ListTile(
        key: ValueKey('focus-task-card-${task.id}'),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        leading: TaskTypeWell(classification: task.classification),
        title: Text(task.title),
        subtitle: Text(_taskSubtitle(goal, task, withGoalName: false)),
        onTap: () => _showSetup(task),
        // 整行已经可点开始；行尾只留低强调图标，不再重复一颗实心按钮。
        trailing: Icon(
          Icons.play_arrow,
          size: PactaIconSizes.compact,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );

  void _toggleGoalGroup(String goalId) => setState(() {
    if (!_collapsedGoalIds.remove(goalId)) _collapsedGoalIds.add(goalId);
  });

  Widget _taskCard(Goal goal, Task task, {bool withGoalName = true}) => Card(
    key: ValueKey('focus-task-card-${task.id}'),
    child: ListTile(
      leading: TaskTypeWell(classification: task.classification),
      title: Text(task.title),
      subtitle: Text(_taskSubtitle(goal, task, withGoalName: withGoalName)),
      onTap: () => _showSetup(task),
      trailing: Icon(
        Icons.play_arrow,
        size: PactaIconSizes.compact,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  /// 分段标签：链名 + `#N` 连续胶囊，数字取当前连续（0 也照写）。
  ///
  /// 链名保持纯文本：既有按「精锐 / 普通」定位的交互与读屏仍能命中；
  /// 数字放进胶囊，缩放交给外层 FittedBox。只有选中段保留主色胶囊，
  /// 未选中段退到中性，避免 `#7` 压过选中态。
  Widget _streakSegmentLabel(
    String name,
    FocusChainMode mode, {
    required bool selected,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(name, maxLines: 1, softWrap: false),
      const SizedBox(width: PactaSpacing.xs),
      FocusStreakBadge(
        current: _streaks[mode] ?? 0,
        emphasized: selected,
        // 与分段按钮正文同字阶：胶囊默认的 labelSmall 比「精锐 / 普通」小
        // 一档，混排时 `#7` 看起来像降级附注而不是同一组信息。
        textStyle: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: PactaFonts.semibold),
      ),
    ],
  );

  /// 卡片副标题：只留图标没有表达的事实——目标名、预计时长与已专注进度。
  ///
  /// 分类由左侧 [TaskTypeWell] 的图标承担，不再重复写「精锐 / 普通」；
  /// 没有预计时长时也不写「预计时长：未设置」这种零信息占位。分组页里
  /// 目标名已经写在折叠头上，副标题不再重复一遍前缀。
  String _taskSubtitle(Goal goal, Task task, {bool withGoalName = true}) {
    final estimate = task.estimatedMinutes;
    final progress = formatCompactFocusDuration(task.focusProgressSeconds);
    final prefix = withGoalName ? '${goal.title}，' : '';
    if (estimate == null) {
      return task.focusProgressSeconds > 0
          ? '$prefix已专注 $progress'
          : '$prefix尚未专注';
    }
    return '$prefix已专注 $progress / '
        '${formatCompactEstimateMinutes(estimate)}';
  }

  void _selectFilter(TaskClassification? filter) {
    final index = _filters.indexOf(filter);
    if (index < 0) return;
    if (_filter != filter) setState(() => _filter = filter);
    if (!_pageController.hasClients) return;
    _animatingToFilter = filter;
    _animatingFilter = true;
    unawaited(
      _pageController
          .animateToPage(
            index,
            duration: _pageTransition,
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (_animatingToFilter != filter) return;
            _animatingToFilter = null;
            _animatingFilter = false;
          }),
    );
  }

  void _selectFilterPage(int index) {
    // 程序化切页跨两页时会经过中间页；中途页不能覆写用户的胶囊选择。
    if (_animatingFilter) return;
    final filter = _filters[index];
    if (_filter == filter) return;
    setState(() => _filter = filter);
  }

  /// 滚轮/快捷键的一步切页：三档筛选按页序钳位，两端不循环。
  void _stepFilter(int step) {
    final active = _animatingFilter ? _animatingToFilter : _filter;
    final int current = _filters.indexOf(active);
    if (current < 0) return;
    final int next = (current + step).clamp(0, _filters.length - 1);
    if (next == current) return;
    _selectFilter(_filters[next]);
  }

  bool _matchesFilter(Task task, TaskClassification? filter) {
    return switch (filter) {
      null => true,
      TaskClassification.elite =>
        task.classification == TaskClassification.elite ||
            task.classification == TaskClassification.both,
      TaskClassification.regular =>
        task.classification == TaskClassification.regular ||
            task.classification == TaskClassification.both,
      TaskClassification.both => true,
    };
  }

  Future<void> _showSetup(Task task) async {
    if (_openingSetup) return;
    _openingSetup = true;
    try {
      final repository = ref.read(focusRepositoryProvider);
      final activeSession = await repository.getActiveSession();
      final activeAppointment = activeSession == null
          ? await repository.getActiveAppointment()
          : null;
      if (!mounted) return;
      final recovered = activeSession ?? activeAppointment;
      final result =
          recovered ??
          await showDialog<Object>(
            context: context,
            builder: (_) => FocusSetupDialog(
              task: task,
              initialMode: initialFocusModeFor(
                task.classification,
                widget.initialMode,
              ),
              // 本页已读到的当前连续直接交给弹窗：选择器首帧就是真数字，
              // 不必等弹窗自己再查一次。
              streaks: _streaks,
            ),
          );
      if (!mounted || result == null) return;
      // 新建的会话／预约就是这张卡本身：标题一并回传，专注链不再为拿一个
      // 标题重查整个任务树——那段查询与随后的二次推进正是开始后 2–3 秒
      // 延迟的主要来源，倒计时会因此一进页面就少两秒。
      final selection = FocusStartSelection.fromObject(
        result,
        taskTitle: recovered == null ? taskDisplayTitle(task) : null,
      );
      if (selection == null) return;
      Navigator.of(context).pop(selection);
    } catch (error) {
      if (mounted) showFocusError(context, error);
    } finally {
      _openingSetup = false;
    }
  }
}

/// 任务卡左侧的柔色圆底图标井：精锐 / 普通 / 双模式各一档图标与底色。
class TaskTypeWell extends StatelessWidget {
  const TaskTypeWell({super.key, required this.classification});

  final TaskClassification classification;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (
      IconData icon,
      Color background,
      Color foreground,
    ) = switch (classification) {
      TaskClassification.elite => (
        Icons.shield_outlined,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      TaskClassification.regular => (
        Icons.all_inclusive,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      TaskClassification.both => (
        Icons.swap_horiz,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
    };
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: PactaIconSizes.compact, color: foreground),
    );
  }
}
