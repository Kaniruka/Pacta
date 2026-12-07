import 'package:shared_preferences/shared_preferences.dart';

import 'preference_storage_fallback.dart';
import 'task_models.dart';

/// 每个目标未完成任务的手动顺序（设备偏好）。
///
/// 只落在本机 `SharedPreferences`：任务表与 Cloud Snapshot v3 载荷都不新增
/// 列，跨设备仍由既有整份快照同步目标与任务本身。
///
/// 纯 Dart 单测通常没有初始化 `WidgetsFlutterBinding`，此时
/// `SharedPreferences.getInstance()` 连方法通道都建立不起来。这里把这种
/// "偏好存储不可用" 视为正常的降级条件，退回进程内内存表，绝不让一次排序
/// 把既有单元测试或离线页面弄崩。
class GoalTaskOrderStore {
  const GoalTaskOrderStore({
    this.preferencesLoader = SharedPreferences.getInstance,
  });

  final Future<SharedPreferences> Function() preferencesLoader;

  /// 没有偏好存储时的兜底；键已包含用户与目标，跨用户不会串门。
  static final Map<String, List<String>> _memoryFallback =
      <String, List<String>>{};

  String keyFor(String userId, String goalId) =>
      'pacta.device.goal_task_order.v1.$userId.$goalId';

  Future<List<String>> load({
    required String userId,
    required String goalId,
  }) async {
    final key = keyFor(userId, goalId);
    final preferences = await _preferencesOrNull();
    if (preferences == null) {
      return List<String>.unmodifiable(
        _memoryFallback[key] ?? const <String>[],
      );
    }
    // 旧写入失败可能让内存缓存领先磁盘，读取前对齐一次。
    await preferences.reload();
    return List<String>.unmodifiable(
      preferences.getStringList(key) ?? const <String>[],
    );
  }

  Future<void> save({
    required String userId,
    required String goalId,
    required List<String> taskIds,
  }) async {
    final key = keyFor(userId, goalId);
    final preferences = await _preferencesOrNull();
    if (preferences == null) {
      _memoryFallback[key] = List<String>.of(taskIds);
      return;
    }
    if (!await preferences.setStringList(key, taskIds)) {
      throw StateError('任务顺序未保存，请重试。');
    }
  }

  Future<SharedPreferences?> _preferencesOrNull() =>
      loadSharedPreferencesOrNull(preferencesLoader);
}

/// 未完成在前、已完成在后；同组按最后更新时间，保持既有回退顺序。
int compareTasksByStatusAndUpdate(Task left, Task right) {
  if (left.isComplete != right.isComplete) {
    return left.isComplete ? 1 : -1;
  }
  return left.updatedAt.compareTo(right.updatedAt);
}

/// 应用已保存的手动顺序。
///
/// 已保存的未完成任务按保存顺序排在前面；保存之后才新增的未完成任务
/// （或从已完成恢复的任务）沿用更新时间顺序接在其后；已完成任务始终
/// 留在末尾。空顺序或全部失效时退回既有排序，不伪造顺序。
({List<Task> tasks, bool hasManualOrder}) applyManualTaskOrder(
  List<Task> base,
  List<String> order,
) {
  if (order.isEmpty) {
    return (tasks: base, hasManualOrder: false);
  }
  final byId = {for (final task in base) task.id: task};
  final applied = <Task>[];
  final used = <String>{};
  for (final id in order) {
    final task = byId[id];
    if (task == null || task.isComplete) continue;
    if (!used.add(id)) continue;
    applied.add(task);
  }
  final appended = [
    for (final task in base)
      if (!task.isComplete && !used.contains(task.id)) task,
  ];
  final completed = [
    for (final task in base)
      if (task.isComplete) task,
  ];
  return (
    tasks: [...applied, ...appended, ...completed],
    // applied 为空说明保存过的顺序已全部失效（完成或删除）：此时只做
    // "未完成在前、已完成在后"的稳定分组，不应声称手动顺序仍生效。
    hasManualOrder: applied.isNotEmpty,
  );
}

/// Pinned goals lead in their manual order; the rest keep the established
/// "has an unfinished task" then last-updated order. No user-visible task
/// sorting control is introduced here.
int compareGoalsByPinAndOrder(Goal left, Goal right) {
  if (left.isPinned != right.isPinned) return left.isPinned ? -1 : 1;
  if (left.isPinned) {
    final leftOrder = left.sortOrder ?? 1 << 30;
    final rightOrder = right.sortOrder ?? 1 << 30;
    if (leftOrder != rightOrder) return leftOrder.compareTo(rightOrder);
    final byCreated = left.createdAt.compareTo(right.createdAt);
    if (byCreated != 0) return byCreated;
    return left.id.compareTo(right.id);
  }
  // 未置顶目标一旦被手动排过序，就先按保存的序号；两边都没有序号时
  // 继续沿用既有"有未完成任务优先 + 最近更新"的回退顺序，旧数据不变。
  final leftOrder = left.sortOrder;
  final rightOrder = right.sortOrder;
  if (leftOrder != null || rightOrder != null) {
    final byOrder = (leftOrder ?? 1 << 30).compareTo(rightOrder ?? 1 << 30);
    if (byOrder != 0) return byOrder;
  }
  final leftHasExecutableTask = left.tasks.any((task) => !task.isComplete);
  final rightHasExecutableTask = right.tasks.any((task) => !task.isComplete);
  if (leftHasExecutableTask != rightHasExecutableTask) {
    return leftHasExecutableTask ? -1 : 1;
  }
  return left.updatedAt.compareTo(right.updatedAt);
}
