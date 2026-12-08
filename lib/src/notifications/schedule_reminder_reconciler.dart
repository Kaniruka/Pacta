import '../schedules/schedule_models.dart';
import 'focus_device_preferences.dart';
import 'notification_delivery.dart';
import 'schedule_reminder_plan.dart';

/// Reconciles ordinary schedule reminders with the platform queue.
///
/// Owner and epoch are captured when the caller submits the list, not when the
/// queued callback eventually runs: a list from a previous account must never
/// be accepted by a newer owner generation.
class ScheduleReminderReconciler {
  ScheduleReminderReconciler({
    required this.adapters,
    required this.settingsStore,
    required this.now,
    required this.currentOwnerId,
    required this.generation,
    required this.notificationsBlocked,
  });

  final NotificationDeliveryAdapter adapters;
  final Future<FocusDevicePreferencesStore> Function() settingsStore;
  final DateTime Function() now;
  final String? Function() currentOwnerId;
  final int Function() generation;
  final Future<bool> Function() notificationsBlocked;

  final Map<int, ScheduleReminderPlan> _planned = {};
  _ScheduleReminderSnapshot? _lastSnapshot;
  int _epoch = 0;

  /// The reconciliation currently queued, so disposal can await or abandon it.
  Future<void> get work => _work;
  Future<void> _work = Future<void>.value();

  /// Reconciles the ordinary schedule reminders the OS should still deliver.
  ///
  /// Only future instances are registered; a missed reminder is never replayed
  /// in a batch. Ordinary reminders never start a session, settle a chain or
  /// write a record of their own.
  Future<void> sync({
    required List<Schedule> schedules,
    required String timeZoneId,
  }) {
    final snapshot = _ScheduleReminderSnapshot(
      ownerId: currentOwnerId() ?? 'signed-out',
      generation: generation(),
      epoch: ++_epoch,
      schedules: List<Schedule>.unmodifiable(schedules),
      timeZoneId: timeZoneId,
    );
    _lastSnapshot = snapshot;
    final operation = _work.then((_) => _reconcile(snapshot));
    _work = operation.catchError((Object _) {});
    return operation;
  }

  /// Re-applies the last submitted schedule list, for example after the user
  /// enabled reminders again or granted the permission.
  Future<void> reconcileLast() {
    final snapshot = _lastSnapshot;
    if (snapshot == null || snapshot.generation != generation()) {
      return Future<void>.value();
    }
    return sync(schedules: snapshot.schedules, timeZoneId: snapshot.timeZoneId);
  }

  /// Drops the per-owner bookkeeping without touching the platform queue.
  void reset() {
    _planned.clear();
    _lastSnapshot = null;
  }

  /// Cancels every pending ordinary reminder of the owner that just left.
  Future<void> cancelPlanned() async {
    _planned.clear();
    try {
      for (final id in await adapters.pendingIds()) {
        if (!ScheduleReminderPlanner.ownsNotificationId(id)) continue;
        await adapters.cancel(id);
      }
    } catch (_) {
      // The next owner still reconciles from the platform queue.
    }
  }

  Future<void> _reconcile(_ScheduleReminderSnapshot snapshot) async {
    if (!_isCurrent(snapshot)) return;
    final owner = currentOwnerId();
    if (owner == null) {
      // No signed-in owner can own a pending reminder; the release path already
      // cancels the namespace, this only prevents registering the old list.
      return;
    }
    final preferences = await (await settingsStore()).load();
    if (!_isCurrent(snapshot)) return;
    // 日程提醒与「专注流程通知」开关（notificationsEnabled）解耦：那个开关
    // 只管预约与专注的流程事件。用户在日程上设了提醒就应当排程，只要独立的
    // 日程提醒开关还开着、系统通知权限还在。精确闹钟权限只决定送达精度
    // （exact > inexact），缺失时同样排程，只是精度低一档。
    final notificationsPermitted = !await notificationsBlocked();
    if (!_isCurrent(snapshot)) return;
    // 精确闹钟能力进入注册身份：用户从不允许改为允许后，同一批提醒必须以
    // exact 重新登记一次，否则队列里那张 inexact 闹钟永远不会被升级。
    final exactAllowed = await adapters.exactAlarmsAllowed();
    if (!_isCurrent(snapshot)) return;
    final plans = preferences.scheduleRemindersEnabled && notificationsPermitted
        ? ScheduleReminderPlanner.plan(
            schedules: snapshot.schedules,
            now: now(),
            timeZoneId: snapshot.timeZoneId,
            ownerId: owner,
            exactAllowed: exactAllowed,
          )
        : const <ScheduleReminderPlan>[];
    final desired = {for (final plan in plans) plan.notificationId: plan};
    final pendingIds = (await adapters.pendingIds()).toSet();
    if (!_isCurrent(snapshot)) return;
    for (final id in pendingIds.where(
      ScheduleReminderPlanner.ownsNotificationId,
    )) {
      if (desired.containsKey(id)) continue;
      await adapters.cancel(id);
    }
    _planned.removeWhere((id, _) => !desired.containsKey(id));

    for (final plan in plans) {
      if (!_isCurrent(snapshot)) return;
      final known = _planned[plan.notificationId];
      final registrationLive = pendingIds.contains(plan.notificationId);
      if (known != null && known.sameRegistration(plan) && registrationLive) {
        continue;
      }
      // 单条提醒的排程异常必须只影响它自己：一条过期或越界的边界提醒
      // 让循环整体抛出，会让排在它后面的所有提醒都收不到。失败的条目留在
      // 缓存外（不写入 _planned），下一轮重排自然重试。
      try {
        await adapters.schedule(
          PactaScheduledNotification(
            id: plan.notificationId,
            kind: PactaNotificationKind.scheduleReminder,
            title: plan.title,
            body: plan.body,
            at: plan.deliverAt.toUtc(),
            payload: plan.payload,
            timeZoneId: 'Etc/UTC',
            exact: plan.exactAllowed,
          ),
        );
      } catch (_) {
        _planned.remove(plan.notificationId);
        continue;
      }
      // A reconciliation that arrived while this call was in flight owns the
      // queue now; the just-registered item must not outlive its cancellation.
      if (!_isCurrent(snapshot)) {
        await adapters.cancel(plan.notificationId);
        _planned.remove(plan.notificationId);
        return;
      }
      _planned[plan.notificationId] = plan;
      pendingIds.add(plan.notificationId);
    }
  }

  bool _isCurrent(_ScheduleReminderSnapshot snapshot) =>
      generation() == snapshot.generation &&
      _epoch == snapshot.epoch &&
      currentOwnerId() == snapshot.ownerId;
}

class _ScheduleReminderSnapshot {
  const _ScheduleReminderSnapshot({
    required this.ownerId,
    required this.generation,
    required this.epoch,
    required this.schedules,
    required this.timeZoneId,
  });

  /// The account that submitted the list; a plan never crosses generations.
  final String? ownerId;
  final int generation;
  final int epoch;
  final List<Schedule> schedules;
  final String timeZoneId;
}
