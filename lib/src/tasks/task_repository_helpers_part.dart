part of 'task_repository.dart';

extension _LocalTaskRepositoryHelpers on LocalTaskRepository {
  Future<void> _saveGoal(Goal goal) async {
    await database
        .into(database.localGoals)
        .insertOnConflictUpdate(
          LocalGoalsCompanion.insert(
            userId: userId,
            id: goal.id,
            title: goal.title,
            description: Value(goal.description),
            classification: goal.classification.storageValue,
            createdAt: goal.createdAt,
            updatedAt: goal.updatedAt,
            deletedAt: Value(goal.deletedAt),
            isPinned: Value(goal.isPinned),
            sortOrder: Value(goal.sortOrder),
          ),
        );
  }

  Future<void> _saveTask(Task task) async {
    await database
        .into(database.localTasks)
        .insertOnConflictUpdate(
          LocalTasksCompanion.insert(
            userId: userId,
            id: task.id,
            goalId: task.goalId,
            title: task.title,
            description: Value(task.description),
            classification: task.classification.storageValue,
            estimatedMinutes: Value(task.estimatedMinutes),
            deadline: Value(task.deadline),
            isComplete: Value(task.isComplete),
            focusProgressSeconds: Value(task.focusProgressSeconds),
            createdAt: task.createdAt,
            updatedAt: task.updatedAt,
            deletedAt: Value(task.deletedAt),
          ),
        );
  }

  Future<Goal> _findGoal(String goalId) async {
    final row =
        await (database.select(database.localGoals)
              ..where((goal) => goal.userId.equals(userId))
              ..where((goal) => goal.id.equals(goalId)))
            .getSingleOrNull();
    if (row == null || row.deletedAt != null) {
      throw StateError('目标不存在或已删除。');
    }
    return _goalFromRow(row);
  }

  Future<Goal> _findGoalIncludingDeleted(String goalId) async {
    final row =
        await (database.select(database.localGoals)
              ..where((goal) => goal.userId.equals(userId))
              ..where((goal) => goal.id.equals(goalId)))
            .getSingleOrNull();
    if (row == null) throw StateError('目标不存在或已不属于当前用户。');
    return _goalFromRow(row);
  }

  Future<Task> _findTask(String taskId) async {
    final row =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.id.equals(taskId)))
            .getSingleOrNull();
    if (row == null || row.deletedAt != null) {
      throw StateError('任务不存在或已删除。');
    }
    return _taskFromRow(row);
  }

  Future<Task> _findTaskIncludingDeleted(String taskId) async {
    final row =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.id.equals(taskId)))
            .getSingleOrNull();
    if (row == null) throw StateError('任务不存在或已不属于当前用户。');
    return _taskFromRow(row);
  }

  Future<void> _publish() async {
    if (!_changes.hasListener) return;
    _changes.add(null);
  }

  void _markPlanChanged() =>
      autoUploadSignal?.call(CloudAutoUploadScope.planScheduleNotes);

  Goal _goalFromRow(
    LocalGoal row, {
    List<Task> tasks = const [],
    bool hasManualTaskOrder = false,
  }) => Goal(
    id: row.id,
    title: row.title,
    description: row.description,
    classification: TaskClassification.fromStorage(row.classification),
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
    isPinned: row.isPinned,
    sortOrder: row.sortOrder,
    tasks: tasks,
    hasManualTaskOrder: hasManualTaskOrder,
  );

  Task _taskFromRow(LocalTask row) => Task(
    id: row.id,
    goalId: row.goalId,
    title: row.title,
    description: row.description,
    classification: TaskClassification.fromStorage(row.classification),
    estimatedMinutes: row.estimatedMinutes,
    deadline: row.deadline,
    isComplete: row.isComplete,
    focusProgressSeconds: row.focusProgressSeconds,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );

  String _requiredTitle(String title, String kind) {
    final normalized = title.trim();
    if (normalized.isEmpty) throw ArgumentError('$kind名称不能为空。');
    return normalized;
  }

  int? _validEstimatedMinutes(int? minutes) {
    if (minutes != null && minutes <= 0) {
      throw ArgumentError('预计时长必须大于 0 分钟。');
    }
    return minutes;
  }

  DateTime _nextTimestamp([DateTime? previous]) {
    final candidate = _now().toUtc();
    final second = DateTime.fromMillisecondsSinceEpoch(
      candidate.millisecondsSinceEpoch - candidate.millisecond,
      isUtc: true,
    );
    if (previous == null) return second;
    final previousUtc = previous.toUtc();
    return second.isAfter(previousUtc)
        ? second
        : previousUtc.add(const Duration(seconds: 1));
  }
}
