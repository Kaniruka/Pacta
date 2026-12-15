import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../focus/effective_duration_text.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../theme/pacta_fonts.dart';
import '../theme/pacta_icon_sizes.dart';
import '../theme/pacta_motion.dart';
import '../theme/pacta_spacing.dart';
import '../theme/pacta_surfaces.dart';
import '../ui/pacta_check_circle.dart';
import '../ui/pacta_date_format.dart';
import '../ui/pacta_hold_action_reorder.dart';
import '../ui/pacta_modal_sheet.dart';
import 'start_task_focus.dart';
import 'task_dialogs.dart';

/// 未完成任务行的圆角：拖拽代理、按住水波纹与空态起手行共用同一个 12dp。
const double _taskRowRadius = PactaSpacing.menuItemRadius;

/// 任务行拖拽代理的实底：与卡片自身底色同值，且强制完全不透明。
///
/// 任务行本身没有 [Card]：没有实底时，拖拽动画刚产生 elevation 的那几帧
/// 阴影会从透明区域透出来，在目标卡上留下孤立暗块。
Color _taskProxyBaseColor(BuildContext context) {
  final theme = Theme.of(context);
  final base = theme.cardTheme.color ?? PactaSurfaces.cardFor(theme.brightness);
  return base.withValues(alpha: 1);
}

/// 浮起后的代理底色：卡片实底上叠一档 surfaceContainerHigh 的抬升色调，
/// 并强制 alpha = 1：动画全程都是不透明填充，不会有透明穿透。
Color _taskProxyLiftColor(BuildContext context, Color base) {
  final tint = Theme.of(context).colorScheme.surfaceContainerHigh;
  return Color.alphaBlend(
    tint.withValues(alpha: 0.42),
    base,
  ).withValues(alpha: 1);
}

class GoalCard extends StatefulWidget {
  const GoalCard({
    super.key,
    required this.repository,
    required this.goal,
    required this.focusProgressSecondsByTask,
    this.hideCompletedTasks = false,
    this.onToggleHideCompleted,
    this.onHoldTask,
  });

  final TaskRepository repository;
  final Goal goal;

  /// 该目标是否隐藏已完成任务；按（用户, 目标）独立保存在设备偏好里。
  final bool hideCompletedTasks;

  /// 全部任务已完成并被隐藏时的内联恢复入口；常规切换在目标长按菜单里。
  final VoidCallback? onToggleHideCompleted;

  /// 任务行原地长按：由计划页弹出任务操作面板。
  final ValueChanged<Task>? onHoldTask;
  final Map<String, int>? focusProgressSecondsByTask;

  @override
  State<GoalCard> createState() => GoalCardState();
}

class GoalCardState extends State<GoalCard> {
  var _tasksExpanded = true;

  Widget _taskTile(Task task) => TaskTile(
    repository: widget.repository,
    task: widget.focusProgressSecondsByTask == null
        ? task
        : task.copyWith(
            focusProgressSeconds:
                widget.focusProgressSecondsByTask![task.id] ?? 0,
          ),
  );

  /// 已完成任务不参与排序，但仍要能原地长按弹菜单：用禁用的监听器把
  /// 指针认领掉，外层目标菜单才不会同时弹出。
  Widget _completedTaskRow(Task task) {
    final onHoldTask = widget.onHoldTask;
    return PactaHoldReorderListener(
      key: ValueKey('completed-task-${task.id}'),
      index: 0,
      enabled: false,
      onHoldMenu: onHoldTask == null ? null : (_) => onHoldTask(task),
      child: _taskTile(task),
    );
  }

  Future<void> _reorderOpenTasks(
    List<Task> openTasks,
    int oldIndex,
    int newIndex,
  ) async {
    final ids = [for (final task in openTasks) task.id];
    final moved = ids.removeAt(oldIndex);
    // PactaHoldReorderList 已给出 post-removal 下标，不再做 newIndex -= 1。
    ids.insert(newIndex, moved);
    await widget.repository.reorderTasks(widget.goal.id, ids);
  }

  Future<void> _addTask() async {
    final draft = await showTaskDialog(context, goal: widget.goal);
    if (draft == null) return;
    await widget.repository.createTask(widget.goal.id, draft);
  }

  /// 0 任务且展开时的轻量起手行：点一下就是新建任务。
  ///
  /// 「添加任务」按钮已移入目标长按菜单首项，空目标仍保留一键起手体验；
  /// 文案与图标都用主色，保证在卡片底色上达到 AA 对比度。
  Widget _emptyTasksHint(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: const ValueKey('goal-empty-task-hint'),
      onTap: _addTask,
      borderRadius: BorderRadius.circular(_taskRowRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(
              Icons.add_circle_outline,
              size: PactaIconSizes.compact,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: PactaSpacing.sm),
            Flexible(
              child: Text(
                '暂无任务，点击添加',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: PactaFonts.medium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final theme = Theme.of(context);
    // 任务行是透明的：拖拽代理必须自带与卡片同值的实底，阴影才不会穿透。
    final proxyBaseColor = _taskProxyBaseColor(context);
    final completedCount = goal.tasks.where((task) => task.isComplete).length;
    final openTasks = [
      for (final task in goal.tasks)
        if (!task.isComplete) task,
    ];
    final completedTasks = [
      for (final task in goal.tasks)
        if (task.isComplete) task,
    ];
    final summary = StringBuffer(
      goal.tasks.isEmpty
          ? '暂无任务，未完成'
          : '${goal.tasks.length} 项任务，${goal.isComplete ? '已完成' : '进行中'}',
    );
    if (widget.hideCompletedTasks && completedCount > 0) {
      summary.write('，已隐藏 $completedCount 项已完成');
    }
    final allCompletedHidden =
        widget.hideCompletedTasks && goal.tasks.isNotEmpty && openTasks.isEmpty;
    // 是否有可展开的内容：决定头部下边距，收起态上下边距因此严格对称。
    final hasExpandedContent =
        goal.tasks.isEmpty ||
        allCompletedHidden ||
        openTasks.isNotEmpty ||
        (!widget.hideCompletedTasks && completedTasks.isNotEmpty);
    final header = Semantics(
      key: ValueKey('goal-header-${goal.id}'),
      container: true,
      expanded: _tasksExpanded,
      button: true,
      value: _tasksExpanded ? '已展开' : '已折叠',
      child: Tooltip(
        message: _tasksExpanded ? '收起任务' : '展开任务',
        child: InkWell(
          onTap: () => setState(() => _tasksExpanded = !_tasksExpanded),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            // 头部内边距本身承担全部节奏：左右 16dp 与卡片基准线对齐；
            // 收起态上下 16dp 严格对称；展开态底边收到 12dp，这 12dp 就是
            // 头部末行到首条任务的全部间隔，不随标题行数变化。
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                PactaSpacing.lg,
                PactaSpacing.lg,
                PactaSpacing.lg,
                (_tasksExpanded && hasExpandedContent)
                    ? PactaSpacing.md
                    : PactaSpacing.lg,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (goal.isPinned)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: PactaSpacing.xxs,
                                  right: PactaSpacing.xs,
                                ),
                                child: Icon(
                                  Icons.push_pin,
                                  size: PactaIconSizes.sm,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            Flexible(
                              child: Text(
                                goal.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        if (goal.description.isNotEmpty)
                          Text(
                            goal.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        Text(
                          summary.toString(),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: PactaSpacing.md),
                  // 唯一常驻的头部动作：展开/折叠。管理动作全部收进长按菜单，
                  // 窄屏不再出现两排图标把标题挤成两行。图标本体只有 24dp，
                  // 必然矮于右侧两行文字块，不会反向撑高头部。
                  ExcludeSemantics(
                    // 单枚向下箭头旋转 180° 表示展开，不再在两种字形间硬切；
                    // 动画与展开区高度变化共用 220ms 同一曲线。
                    child: AnimatedRotation(
                      key: const ValueKey('goal-expand-toggle'),
                      turns: _tasksExpanded ? 0.5 : 0,
                      duration: PactaMotion.expandDuration,
                      curve: PactaMotion.curve,
                      child: Icon(Icons.expand_more, size: PactaIconSizes.md),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Card(
      // 卡片自身的边距交给 PactaHoldReorderList(itemSpacing: 12)：拖拽代理
      // 只包卡片本体，高亮描边与阴影才能严丝合缝贴住 20dp 圆角。
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          // 展开区高度走 220ms 动画；收起时保留 0 高占位，卡片不会在
          // 条件分支切换的同一帧跳变。
          AnimatedSize(
            duration: PactaMotion.expandDuration,
            curve: PactaMotion.curve,
            alignment: Alignment.topCenter,
            child: _tasksExpanded && hasExpandedContent
                // 头部底边已经是精确的 12dp，展开区不再补顶距：首条任务
                // 顶边到头部末行文字底边因此恒为 PactaSpacing.md。
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PactaSpacing.lg,
                      0,
                      PactaSpacing.lg,
                      PactaSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (goal.tasks.isEmpty) _emptyTasksHint(context),
                        // 全部任务都已完成并被隐藏时，绝不能显示成"暂无任务"：
                        // 明确说明数量，并给出一步恢复展示的入口。
                        if (allCompletedHidden)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('全部 ${goal.tasks.length} 项任务已完成并隐藏'),
                              if (widget.onToggleHideCompleted != null)
                                TextButton(
                                  key: const ValueKey('show-completed-inline'),
                                  onPressed: widget.onToggleHideCompleted,
                                  child: const Text('显示已完成'),
                                ),
                            ],
                          ),
                        if (openTasks.isNotEmpty)
                          PactaHoldReorderList(
                            itemCount: openTasks.length,
                            onReorder: (oldIndex, newIndex) =>
                                _reorderOpenTasks(
                                  openTasks,
                                  oldIndex,
                                  newIndex,
                                ),
                            onHoldMenu: widget.onHoldTask == null
                                ? null
                                : (index) =>
                                      widget.onHoldTask!(openTasks[index]),
                            // 行距由 TaskTile 自身决定：间距加在列表里会让
                            // 首条任务比后续任务多一段顶部空隙。
                            itemSpacing: 0,
                            // 任务行没有 Card：代理内层用与卡片同值的实底
                            // 铺满 12dp 圆角本体。外层 Material 仍是
                            // transparent，间距区不会被框进高亮
                            // （见 pacta_hold_action_reorder）。
                            proxyBorderRadius: _taskRowRadius,
                            proxyBaseColor: proxyBaseColor,
                            proxyBackgroundColor: _taskProxyLiftColor(
                              context,
                              proxyBaseColor,
                            ),
                            itemBuilder: (context, index) => KeyedSubtree(
                              key: ValueKey('task-${openTasks[index].id}'),
                              child: _taskTile(openTasks[index]),
                            ),
                          ),
                        if (!widget.hideCompletedTasks)
                          for (final task in completedTasks)
                            _completedTaskRow(task),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class TaskTile extends ConsumerWidget {
  const TaskTile({super.key, required this.repository, required this.task});

  final TaskRepository repository;
  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deadline = task.deadline == null
        ? null
        : '截止 ${formatPactaDateTime(task.deadline!.toLocal())}';
    final hasMeta =
        task.estimatedMinutes != null ||
        task.focusProgressSeconds > 0 ||
        deadline != null;
    final hasDescription = task.description.isNotEmpty;
    final hasSubtitle = hasMeta || hasDescription;
    return ListTile(
      isThreeLine: hasMeta && hasDescription,
      contentPadding: EdgeInsets.zero,
      // 按住水波纹与高亮从按下首帧起就按 12dp 圆角裁切：与拖拽代理同一边界，
      // 行高与 contentPadding 完全不受影响。
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(_taskRowRadius)),
      ),
      titleAlignment: hasSubtitle
          ? ListTileTitleAlignment.top
          : ListTileTitleAlignment.center,
      leading: PactaCheckCircle(
        value: task.isComplete,
        semanticLabel: completionActionLabel(
          task.title,
          isCompleted: task.isComplete,
        ),
        onChanged: (value) =>
            repository.setTaskCompletion(task.id, isComplete: value),
      ),
      title: Text(
        task.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        // 完成态只改字形：字号/字距仍从主题字阶派生，不另起一套裸 TextStyle。
        style: task.isComplete
            ? Theme.of(context).textTheme.bodyLarge?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      subtitle: !hasMeta && !hasDescription
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasMeta)
                  Wrap(
                    spacing: PactaSpacing.sm,
                    runSpacing: PactaSpacing.xxs,
                    children: [
                      if (task.estimatedMinutes != null)
                        Text('${task.estimatedMinutes} 分钟'),
                      if (task.focusProgressSeconds > 0)
                        Text(
                          '已专注 ${formatEffectiveDuration(task.focusProgressSeconds)}',
                        ),
                      if (deadline != null) Text(deadline),
                    ],
                  ),
                if (hasDescription)
                  Text(
                    task.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
      // 行内只保留未完成任务的唯一起点：删除等管理动作全部移到长按菜单，
      // 已完成任务右侧不再留任何图标。
      trailing: task.isComplete
          ? null
          : IconButton(
              tooltip: '开始专注',
              onPressed: () => startFocusForTask(
                context: context,
                ref: ref,
                repository: repository,
                task: task,
              ),
              icon: const Icon(Icons.play_arrow_rounded),
            ),
      onTap: () async {
        final draft = await showTaskDialog(context, task: task);
        if (draft != null) await repository.updateTask(task.id, draft);
      },
    );
  }
}

/// 删除目标的确认框：长按菜单与既有入口共用同一段文案与墓碑语义。
Future<void> confirmDeleteGoal(
  BuildContext context,
  TaskRepository repository,
  Goal goal,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('删除目标和任务？'),
      content: Text(
        '“${goal.title}”及其全部任务将从工作清单移除，且不能恢复。'
        '已有预约、专注和暂停会继续有效，历史会保留原任务名称并标记为已删除。',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: pactaDestructiveFilledButtonStyle(context),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  if (confirmed == true) await repository.deleteGoal(goal.id);
}

Future<void> confirmDeleteTask(
  BuildContext context,
  TaskRepository repository,
  Task task,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('删除任务？'),
      content: Text(
        '“${task.title}”将从目标中移除，且不能恢复。'
        '已安排到这条任务的日程仍然保留，历史会保留原任务名称并标记为已删除。',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: pactaDestructiveFilledButtonStyle(context),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  if (confirmed == true) await repository.deleteTask(task.id);
}
