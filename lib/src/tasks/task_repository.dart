import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../sync/cloud_auto_upload_signal.dart';
import '../update/business_write_gate.dart';
import 'goal_task_order_store.dart';
import 'task_database.dart';
import 'task_models.dart';

export 'goal_task_order_store.dart' show GoalTaskOrderStore;

abstract interface class TaskRepository {
  Stream<List<Goal>> watchGoals({bool includeDeleted = false});
  Future<List<Goal>> getGoals({bool includeDeleted = false});
  Future<Goal> createGoal(GoalDraft draft);
  Future<Goal> updateGoal(String goalId, GoalDraft draft);
  Future<void> deleteGoal(String goalId);

  /// Pins or unpins one goal. Pinning appends to the end of the manual order.
  Future<void> setGoalPinned(String goalId, {required bool isPinned});

  /// Persists the manual order of every currently pinned goal.
  Future<void> reorderPinnedGoals(List<String> orderedGoalIds);

  /// Persists the manual order of every currently unpinned goal.
  Future<void> reorderUnpinnedGoals(List<String> orderedGoalIds);

  /// Persists the manual order of the unfinished tasks inside one goal.
  ///
  /// The order is a device preference (it never enters the business snapshot);
  /// [orderedTaskIds] must cover exactly the goal's unfinished tasks.
  Future<void> reorderTasks(String goalId, List<String> orderedTaskIds);
  Future<Task> createTask(String goalId, TaskDraft draft);
  Future<Task> updateTask(String taskId, TaskDraft draft);
  Future<void> setTaskCompletion(String taskId, {required bool isComplete});

  /// Removes one task as a tombstone; owned schedules and focus records stay.
  Future<void> deleteTask(String taskId);
  Future<void> dispose();
}

class LocalTaskRepository implements TaskRepository {
  LocalTaskRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
    this.taskOrderStore = const GoalTaskOrderStore(),
    this.autoUploadSignal,
    this.writeGate,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now;

  final PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;

  /// 用户完成计划/任务写入后报告自动上传意图；后台或替身写入不报告。
  final CloudAutoUploadSignal? autoUploadSignal;

  /// 强制更新锁定期间冻结业务写入的共享闸门。
  final BusinessWriteGate? writeGate;

  /// 未完成任务的手动顺序；默认使用本机偏好存储，测试可注入替身。
  final GoalTaskOrderStore taskOrderStore;
  final DateTime Function() _now;
  final _changes = StreamController<void>.broadcast();
  final _uuid = const Uuid();

  @override
  Stream<List<Goal>> watchGoals({bool includeDeleted = false}) async* {
    yield await getGoals(includeDeleted: includeDeleted);
    await for (final _ in _changes.stream) {
      yield await getGoals(includeDeleted: includeDeleted);
    }
  }

  @override
  Future<List<Goal>> getGoals({bool includeDeleted = false}) async {
    final goalRows =
        await (database.select(database.localGoals)
              ..where((goal) => goal.userId.equals(userId))
              ..orderBy([(goal) => OrderingTerm(expression: goal.updatedAt)]))
            .get();
    final taskRows =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..orderBy([(task) => OrderingTerm(expression: task.updatedAt)]))
            .get();
    final tasksByGoal = <String, List<Task>>{};
    for (final row in taskRows) {
      if (!includeDeleted && row.deletedAt != null) continue;
      tasksByGoal.putIfAbsent(row.goalId, () => []).add(_taskFromRow(row));
    }
    for (final tasks in tasksByGoal.values) {
      tasks.sort(compareTasksByStatusAndUpdate);
    }
    // 手动顺序是设备偏好：只影响本机读取的呈现，不写入任务行与快照。
    final visibleGoalIds = <String>[
      for (final row in goalRows)
        if (includeDeleted || row.deletedAt == null) row.id,
    ];
    final taskOrders = await Future.wait([
      for (final goalId in visibleGoalIds)
        taskOrderStore.load(userId: userId, goalId: goalId),
    ]);
    final ordersByGoal = <String, List<String>>{
      for (var index = 0; index < visibleGoalIds.length; index++)
        visibleGoalIds[index]: taskOrders[index],
    };
    final goals = <Goal>[];
    for (final row in goalRows) {
      if (!includeDeleted && row.deletedAt != null) continue;
      final applied = applyManualTaskOrder(
        tasksByGoal[row.id] ?? const [],
        ordersByGoal[row.id] ?? const [],
      );
      goals.add(
        _goalFromRow(
          row,
          tasks: applied.tasks,
          // 只有真正命中至少一项未完成任务时才算"手动顺序生效"；旧顺序里
          // 的任务全部完成/删除后，新建任务必须回退到既有截止时间排序。
          hasManualTaskOrder: applied.hasManualOrder,
        ),
      );
    }
    goals.sort(compareGoalsByPinAndOrder);
    return goals;
  }

  @override
  Future<Goal> createGoal(GoalDraft draft) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final title = _requiredTitle(draft.title, '目标');
    final timestamp = _nextTimestamp();
    final goal = Goal(
      id: _uuid.v4(),
      title: title,
      description: normalizeDescription(draft.description),
      classification: draft.classification,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    await _saveGoal(goal);
    _markPlanChanged();
    await _publish();
    return goal;
  }

  @override
  Future<Goal> updateGoal(String goalId, GoalDraft draft) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findGoal(goalId);
    final updated = existing.copyWith(
      title: _requiredTitle(draft.title, '目标'),
      description: normalizeDescription(draft.description),
      classification: draft.classification,
      updatedAt: _nextTimestamp(existing.updatedAt),
    );
    await _saveGoal(updated);
    _markPlanChanged();
    await _publish();
    return (await getGoals()).firstWhere((goal) => goal.id == goalId);
  }

  @override
  Future<void> deleteGoal(String goalId) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findGoalIncludingDeleted(goalId);
    if (existing.isDeleted) return;

    final deletedAt = _nextTimestamp(existing.updatedAt);
    await database.transaction(() async {
      final taskRows =
          await (database.select(database.localTasks)
                ..where((task) => task.userId.equals(userId))
                ..where((task) => task.goalId.equals(goalId)))
              .get();
      for (final row in taskRows) {
        if (row.deletedAt != null) continue;
        final updatedAt = _nextTimestamp(row.updatedAt);
        await (database.update(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.id.equals(row.id)))
            .write(
              LocalTasksCompanion(
                deletedAt: Value(deletedAt),
                updatedAt: Value(updatedAt),
              ),
            );
      }
      await (database.update(database.localGoals)
            ..where((goal) => goal.userId.equals(userId))
            ..where((goal) => goal.id.equals(goalId)))
          .write(
            LocalGoalsCompanion(
              deletedAt: Value(deletedAt),
              updatedAt: Value(deletedAt),
            ),
          );
    });
    _markPlanChanged();
    await _publish();
  }

  @override
  Future<void> setGoalPinned(String goalId, {required bool isPinned}) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findGoal(goalId);
    if (existing.isPinned == isPinned) return;
    final goals = await getGoals();
    final pinned = [
      for (final goal in goals)
        if (goal.isPinned && goal.id != goalId) goal,
    ];
    final nextOrder = pinned.isEmpty
        ? 0
        : pinned
                  .map((goal) => goal.sortOrder ?? 1 << 30)
                  .reduce((left, right) => left > right ? left : right) +
              1;
    final updatedAt = _nextTimestamp(existing.updatedAt);
    await (database.update(database.localGoals)
          ..where((goal) => goal.userId.equals(userId))
          ..where((goal) => goal.id.equals(goalId)))
        .write(
          LocalGoalsCompanion(
            isPinned: Value(isPinned),
            sortOrder: Value(isPinned ? nextOrder : null),
            updatedAt: Value(updatedAt),
          ),
        );
    _markPlanChanged();
    await _publish();
  }

  @override
  Future<void> reorderPinnedGoals(List<String> orderedGoalIds) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final pinned = [
      for (final goal in await getGoals())
        if (goal.isPinned) goal,
    ];
    final pinnedIds = {for (final goal in pinned) goal.id};
    if (orderedGoalIds.length != pinnedIds.length ||
        orderedGoalIds.toSet().length != orderedGoalIds.length ||
        !pinnedIds.containsAll(orderedGoalIds)) {
      throw ArgumentError('排序必须且只能覆盖当前全部置顶目标。');
    }
    await database.transaction(() async {
      for (var index = 0; index < orderedGoalIds.length; index++) {
        await (database.update(database.localGoals)
              ..where((goal) => goal.userId.equals(userId))
              ..where((goal) => goal.id.equals(orderedGoalIds[index])))
            .write(LocalGoalsCompanion(sortOrder: Value(index)));
      }
    });
    await _publish();
  }

  @override
  Future<void> reorderUnpinnedGoals(List<String> orderedGoalIds) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final unpinnedIds = <String>{
      for (final goal in await getGoals())
        if (!goal.isPinned) goal.id,
    };
    if (orderedGoalIds.length != unpinnedIds.length ||
        orderedGoalIds.toSet().length != orderedGoalIds.length ||
        !unpinnedIds.containsAll(orderedGoalIds)) {
      throw ArgumentError('排序必须且只能覆盖当前全部未置顶目标。');
    }
    await database.transaction(() async {
      for (var index = 0; index < orderedGoalIds.length; index++) {
        await (database.update(database.localGoals)
              ..where((goal) => goal.userId.equals(userId))
              ..where((goal) => goal.id.equals(orderedGoalIds[index])))
            .write(LocalGoalsCompanion(sortOrder: Value(index)));
      }
    });
    await _publish();
  }

  @override
  Future<void> reorderTasks(String goalId, List<String> orderedTaskIds) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    // _findGoal 同时校验归属：跨用户或已删除的目标不会被写入顺序。
    final goal = await _findGoal(goalId);
    final rows =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.goalId.equals(goal.id))
              ..where((task) => task.deletedAt.isNull()))
            .get();
    final unfinishedIds = <String>{
      for (final row in rows)
        if (!row.isComplete) row.id,
    };
    if (orderedTaskIds.toSet().length != orderedTaskIds.length ||
        orderedTaskIds.length != unfinishedIds.length ||
        !unfinishedIds.containsAll(orderedTaskIds)) {
      throw ArgumentError('排序必须且只能覆盖该目标当前全部未完成任务。');
    }
    await taskOrderStore.save(
      userId: userId,
      goalId: goal.id,
      taskIds: orderedTaskIds,
    );
    await _publish();
  }

  @override
  Future<Task> createTask(String goalId, TaskDraft draft) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final goal = await _findGoal(goalId);
    final timestamp = _nextTimestamp();
    final task = Task(
      id: _uuid.v4(),
      goalId: goalId,
      title: _requiredTitle(draft.title, '任务'),
      description: normalizeDescription(draft.description),
      classification: draft.classification ?? goal.classification,
      estimatedMinutes: _validEstimatedMinutes(draft.estimatedMinutes),
      deadline: draft.deadline,
      isComplete: false,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    await _saveTask(task);
    _markPlanChanged();
    await _publish();
    return task;
  }

  @override
  Future<Task> updateTask(String taskId, TaskDraft draft) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findTask(taskId);
    final requested = draft.classification;
    // 创建后分类双向锁定：精锐不能变普通，普通也不能变精锐。
    if (requested != null && requested != existing.classification) {
      throw StateError('任务创建后不能再更改分类。');
    }
    final updated = existing.copyWith(
      title: _requiredTitle(draft.title, '任务'),
      description: normalizeDescription(draft.description),
      classification: existing.classification,
      estimatedMinutes: _validEstimatedMinutes(draft.estimatedMinutes),
      deadline: draft.deadline,
      updatedAt: _nextTimestamp(existing.updatedAt),
    );
    await _saveTask(updated);
    _markPlanChanged();
    await _publish();
    return updated;
  }

  @override
  Future<void> setTaskCompletion(
    String taskId, {
    required bool isComplete,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findTask(taskId);
    await _saveTask(
      existing.copyWith(
        isComplete: isComplete,
        updatedAt: _nextTimestamp(existing.updatedAt),
      ),
    );
    _markPlanChanged();
    await _publish();
  }

  @override
  Future<void> deleteTask(String taskId) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final existing = await _findTaskIncludingDeleted(taskId);
    if (existing.isDeleted) return;
    // 墓碑保留任务身份：已有日程、专注与暂停继续引用原任务名称，
    // 不隐式删除任何已拥有的安排，也不伪造新目标。
    final deletedAt = _nextTimestamp(existing.updatedAt);
    await _saveTask(
      existing.copyWith(deletedAt: deletedAt, updatedAt: deletedAt),
    );
    _markPlanChanged();
    await _publish();
  }

  @override
  Future<void> dispose() => _changes.close();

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

class UnavailableTaskRepository implements TaskRepository {
  const UnavailableTaskRepository();

  @override
  Stream<List<Goal>> watchGoals({bool includeDeleted = false}) =>
      Stream.value(const []);

  @override
  Future<List<Goal>> getGoals({bool includeDeleted = false}) async => const [];

  @override
  Future<Goal> createGoal(GoalDraft draft) => _unavailable();

  @override
  Future<Goal> updateGoal(String goalId, GoalDraft draft) => _unavailable();

  @override
  Future<void> deleteGoal(String goalId) => _unavailable();

  @override
  Future<void> setGoalPinned(String goalId, {required bool isPinned}) =>
      _unavailable();

  @override
  Future<void> reorderPinnedGoals(List<String> orderedGoalIds) =>
      _unavailable();

  @override
  Future<void> reorderUnpinnedGoals(List<String> orderedGoalIds) =>
      _unavailable();

  @override
  Future<void> reorderTasks(String goalId, List<String> orderedTaskIds) =>
      _unavailable();

  @override
  Future<Task> createTask(String goalId, TaskDraft draft) => _unavailable();

  @override
  Future<Task> updateTask(String taskId, TaskDraft draft) => _unavailable();

  @override
  Future<void> setTaskCompletion(String taskId, {required bool isComplete}) =>
      _unavailable();

  @override
  Future<void> deleteTask(String taskId) => _unavailable();

  @override
  Future<void> dispose() async {}

  Future<T> _unavailable<T>() async {
    throw StateError('当前用户的任务存储尚未配置。');
  }
}
