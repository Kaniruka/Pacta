part of 'plan_page.dart';

extension _PlanPageGoals on _PlanPageState {
  List<Widget> _buildGoals(
    BuildContext context,
    TaskRepository taskRepository,
    List<Goal> goals,
    String displayTimeZoneId,
    Map<String, int>? focusProgressSecondsByTask,
  ) {
    final userId = ref.watch(authUserIdProvider) ?? '';
    final pinned = [
      for (final goal in goals)
        if (goal.isPinned) goal,
    ];
    final others = [
      for (final goal in goals)
        if (!goal.isPinned) goal,
    ];
    // 「长按拖动排序」只属于第一个真正可排序的分区：单项列表拖不动，
    // 同一屏也只在第一处提示一次，不重复到相邻分区。
    final reorderHintStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final showPinnedReorderHint = pinned.length > 1;
    final showOthersReorderHint = !showPinnedReorderHint && others.length > 1;
    return [
      if (widget.startupAlerts != null) widget.startupAlerts!,
      Row(
        children: [
          Expanded(
            child: Text(
              '目标与任务',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          FilledButton.icon(
            onPressed: () => _createGoal(context, taskRepository),
            icon: const Icon(Icons.add),
            label: const Text('新建目标'),
          ),
        ],
      ),
      if (goals.isEmpty) ...[
        // 标题行与空态卡之间留一档：否则卡片顶边与「新建目标」按钮 0dp 贴合。
        const SizedBox(height: PactaSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(PactaSpacing.xl),
            child: Column(
              children: [
                const Icon(
                  Icons.inbox_outlined,
                  size: PactaIconSizes.heroLarge,
                ),
                const SizedBox(height: PactaSpacing.md),
                Text('还没有目标', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: PactaSpacing.sm),
                const Text('新建目标后在这里管理任务；可置顶关键目标方便查找。'),
              ],
            ),
          ),
        ),
      ],
      if (pinned.isNotEmpty) ...[
        // 分区标题统一为谷歌蓝 PactaSectionHeader：左侧归零与目标卡片同一条
        // 左缘，16dp 顶距 + 8dp 底距由组件自己承担，不再另加 SizedBox。
        PactaSectionHeader(
          title: '置顶目标',
          trailing: showPinnedReorderHint
              ? Text('长按拖动排序', style: reorderHintStyle)
              : null,
          padding: const EdgeInsets.fromLTRB(
            0,
            PactaSpacing.lg,
            0,
            PactaSpacing.sm,
          ),
        ),
        // 置顶与其他目标各用一份独立列表：跨分组拖动没有意义，
        // 分组内排序又分别落到 local_goals.sort_order 的同一列。
        PactaHoldReorderList(
          itemCount: pinned.length,
          onReorder: (oldIndex, newIndex) => _reorderGoals(
            taskRepository,
            pinned,
            oldIndex,
            newIndex,
            pinned: true,
          ),
          onHoldMenu: (index) => unawaited(
            _openGoalActions(context, taskRepository, pinned[index], userId),
          ),
          // 12dp 行距由列表提供：拖拽代理只包 GoalCard 本体，高亮描边与
          // 阴影因此贴合卡片 20dp 圆角，不会把间距一起框进去。
          itemSpacing: PactaSpacing.md,
          itemBuilder: (context, index) => KeyedSubtree(
            key: ValueKey('pinned-goal-${pinned[index].id}'),
            child: _goalCard(
              context,
              taskRepository,
              pinned[index],
              userId: userId,
              focusProgressSecondsByTask: focusProgressSecondsByTask,
            ),
          ),
        ),
      ],
      if (others.isNotEmpty) ...[
        PactaSectionHeader(
          title: pinned.isEmpty ? '全部目标' : '其他目标',
          trailing: showOthersReorderHint
              ? Text('长按拖动排序', style: reorderHintStyle)
              : null,
          padding: const EdgeInsets.fromLTRB(
            0,
            PactaSpacing.lg,
            0,
            PactaSpacing.sm,
          ),
        ),
        PactaHoldReorderList(
          itemCount: others.length,
          onReorder: (oldIndex, newIndex) => _reorderGoals(
            taskRepository,
            others,
            oldIndex,
            newIndex,
            pinned: false,
          ),
          onHoldMenu: (index) => unawaited(
            _openGoalActions(context, taskRepository, others[index], userId),
          ),
          itemSpacing: PactaSpacing.md,
          itemBuilder: (context, index) => KeyedSubtree(
            key: ValueKey('goal-${others[index].id}'),
            child: _goalCard(
              context,
              taskRepository,
              others[index],
              userId: userId,
              focusProgressSecondsByTask: focusProgressSecondsByTask,
            ),
          ),
        ),
      ],
    ];
  }

  Widget _goalCard(
    BuildContext context,
    TaskRepository taskRepository,
    Goal goal, {
    required String userId,
    required Map<String, int>? focusProgressSecondsByTask,
  }) {
    return GoalCard(
      key: ValueKey(goal.id),
      repository: taskRepository,
      goal: goal,
      hideCompletedTasks: _hideCompletedFor(goal, userId),
      onToggleHideCompleted: () =>
          unawaited(_toggleHideCompleted(goal, userId)),
      onHoldTask: (task) =>
          unawaited(_openTaskActions(context, taskRepository, task)),
      focusProgressSecondsByTask: focusProgressSecondsByTask,
    );
  }

  String _hideKey(String userId, String goalId) => '$userId::$goalId';

  /// 读取该目标的隐藏偏好；首帧先按默认的"显示"渲染，读到后再重建。
  bool _hideCompletedFor(Goal goal, String userId) {
    final key = _hideKey(userId, goal.id);
    final cached = _hideCompletedByGoal[key];
    if (cached != null) return cached;
    if (_hideCompletedLoading.add(key)) {
      unawaited(_loadHideCompleted(key, goal.id, userId));
    }
    return false;
  }

  Future<void> _loadHideCompleted(
    String key,
    String goalId,
    String userId,
  ) async {
    final hide = await widget.goalViewPreferences.hideCompletedTasks(
      userId: userId,
      goalId: goalId,
    );
    if (!mounted || _hideCompletedByGoal.containsKey(key)) return;
    updateState(() => _hideCompletedByGoal[key] = hide);
  }

  Future<void> _toggleHideCompleted(Goal goal, String userId) async {
    final key = _hideKey(userId, goal.id);
    final next = !(_hideCompletedByGoal[key] ?? false);
    await widget.goalViewPreferences.setHideCompletedTasks(
      userId: userId,
      goalId: goal.id,
      hide: next,
    );
    if (!mounted) return;
    updateState(() => _hideCompletedByGoal[key] = next);
  }

  /// 目标手势之一：按住原地不动 → 操作面板；按住上下移动由列表接管排序。
  Future<void> _openGoalActions(
    BuildContext context,
    TaskRepository repository,
    Goal goal,
    String userId,
  ) async {
    final completedCount = goal.tasks.where((task) => task.isComplete).length;
    final hidden = _hideCompletedFor(goal, userId);
    final subtitle = goal.tasks.isEmpty
        ? '暂无任务，未完成'
        : '${goal.tasks.length} 项任务，${goal.isComplete ? '已完成' : '进行中'}';
    await showPactaActionSheet(
      context,
      title: goal.title,
      subtitle: subtitle,
      actions: [
        // 「添加任务」不再是卡片底部的大按钮：它是目标菜单的首项，空目标
        // 另有可点的空态引导行，两者都走同一条新建流程。
        PactaActionItem(
          id: 'add-task',
          label: '添加任务',
          icon: Icons.add_task,
          onTap: () => unawaited(_createTask(context, repository, goal)),
        ),
        PactaActionItem(
          id: 'edit-goal',
          label: '编辑目标',
          icon: Icons.edit_outlined,
          onTap: () => unawaited(_editGoal(context, repository, goal)),
        ),
        PactaActionItem(
          id: 'toggle-goal-pin',
          label: goal.isPinned ? '取消置顶' : '置顶目标',
          icon: goal.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
          onTap: () => unawaited(
            repository.setGoalPinned(goal.id, isPinned: !goal.isPinned),
          ),
        ),
        if (completedCount > 0)
          PactaActionItem(
            id: 'toggle-hide-completed',
            label: hidden ? '显示已完成任务' : '隐藏已完成任务',
            icon: hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            onTap: () => unawaited(_toggleHideCompleted(goal, userId)),
          ),
        PactaActionItem(
          id: 'delete-goal',
          label: '删除目标',
          icon: Icons.delete_outline,
          destructive: true,
          onTap: () => unawaited(confirmDeleteGoal(context, repository, goal)),
        ),
      ],
    );
  }

  /// 任务手势之一：按住原地不动 → 操作面板（拖拽排序由内层列表接管）。
  Future<void> _openTaskActions(
    BuildContext context,
    TaskRepository repository,
    Task task,
  ) async {
    await showPactaActionSheet(
      context,
      title: task.title,
      subtitle: task.isComplete ? '已完成' : '未完成',
      actions: [
        if (!task.isComplete)
          PactaActionItem(
            id: 'start-focus',
            label: '开始专注',
            icon: Icons.play_arrow_rounded,
            onTap: () => unawaited(
              startFocusForTask(
                context: context,
                ref: ref,
                repository: repository,
                task: task,
              ),
            ),
          ),
        PactaActionItem(
          id: 'toggle-task-completion',
          label: task.isComplete ? '标记未完成' : '标记完成',
          icon: task.isComplete
              ? Icons.undo_outlined
              : Icons.check_circle_outline,
          onTap: () => unawaited(
            repository.setTaskCompletion(task.id, isComplete: !task.isComplete),
          ),
        ),
        PactaActionItem(
          id: 'edit-task',
          label: '编辑任务',
          icon: Icons.edit_outlined,
          onTap: () => unawaited(_editTask(context, repository, task)),
        ),
        PactaActionItem(
          id: 'delete-task',
          label: '删除任务',
          icon: Icons.delete_outline,
          destructive: true,
          onTap: () => unawaited(confirmDeleteTask(context, repository, task)),
        ),
      ],
    );
  }

  Future<void> _createTask(
    BuildContext context,
    TaskRepository repository,
    Goal goal,
  ) async {
    final draft = await showTaskDialog(context, goal: goal);
    if (draft == null) return;
    await repository.createTask(goal.id, draft);
  }

  Future<void> _editGoal(
    BuildContext context,
    TaskRepository repository,
    Goal goal,
  ) async {
    final draft = await showGoalDialog(context, initial: goal);
    if (draft == null) return;
    await repository.updateGoal(goal.id, draft);
  }

  Future<void> _editTask(
    BuildContext context,
    TaskRepository repository,
    Task task,
  ) async {
    final draft = await showTaskDialog(context, task: task);
    if (draft == null) return;
    await repository.updateTask(task.id, draft);
  }

  /// onReorder 的 newIndex 已是 post-removal 下标：先移除再插入，不再修正。
  Future<void> _reorderGoals(
    TaskRepository repository,
    List<Goal> group,
    int oldIndex,
    int newIndex, {
    required bool pinned,
  }) async {
    final ids = [for (final goal in group) goal.id];
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    if (pinned) {
      await repository.reorderPinnedGoals(ids);
    } else {
      await repository.reorderUnpinnedGoals(ids);
    }
  }
}
