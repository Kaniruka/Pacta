import 'dart:async';

import '../schedules/schedule_models.dart';
import 'focus_device_preferences.dart';
import 'notification_delivery.dart';
import 'reminder_plans.dart';
import 'reminder_state_store.dart';
import 'schedule_reminder_reconciler.dart';

// 影响“提醒计划”的公共类型保持从原入口可见：测试与调用方沿用同一个导入。
export 'reminder_plans.dart'
    show DailyOpenReminderPlan, NationalFocusReminderPlan;

/// Reconciles the three OS-delivered reminder kinds behind [NotificationDeliveryAdapter].
///
/// This is the platform-agnostic reminder scheduler: the daily open-Pacta
/// reminder, the National Focus pending-confirmation reminder and the ordinary
/// schedule reminders all converge here. It owns owner generations, exact-alarm
/// upgrades, per-registration bookkeeping and the in-process fallback timers a
/// non-scheduling host needs; the adapter never asks which OS it runs on.
class ReminderScheduler {
  ReminderScheduler({
    required this.settingsStore,
    required this.dailyOpenStateStore,
    required this.nationalFocusStateStore,
    required this.now,
    required this.timeZoneIdReader,
    required this.accountTimeZoneReader,
    required this.timers,
    required this.adapters,
    this.activeFlowReader,
    this.ownerStaleReader,
    this.ownerIdReader,
    this.notificationsAllowedOverride,
  });

  /// Awaitable per-owner stores: the orchestrator resolves them lazily so an
  /// owner switch never hands the scheduler a previous user's preferences.
  final Future<FocusDevicePreferencesStore> Function() settingsStore;
  final Future<DailyOpenReminderStateStore> Function() dailyOpenStateStore;
  final Future<NationalFocusReminderStateStore> Function()
  nationalFocusStateStore;
  final DateTime Function() now;
  final Future<String> Function() timeZoneIdReader;
  final Future<String> Function() accountTimeZoneReader;
  final Timer Function(Duration delay, void Function() callback) timers;
  final FocusNotificationPlan? Function()? activeFlowReader;
  final bool Function()? ownerStaleReader;
  final String? Function()? ownerIdReader;

  /// Test seam: a probe already answers this capability itself.
  final Future<bool> Function()? notificationsAllowedOverride;
  final NotificationDeliveryAdapter adapters;

  bool? _hasPendingNationalFocusConfirmations;
  Timer? _dailyOpenTimer;
  Timer? _nationalFocusTimer;
  Future<void> _dailyWork = Future<void>.value();
  Future<void> _nationalFocusWork = Future<void>.value();
  int _generation = 0;
  bool _started = false;

  FocusNotificationPlan? _activeFlow() => activeFlowReader?.call();

  String? get _currentOwnerId => _ownerUserId ?? ownerIdReader?.call();

  bool _stale(int generation) => generation != _generation;

  String? _ownerUserId;

  /// Binds the scheduler to the signed-in user and invalidates in-flight work.
  Future<void> bindOwner({required String? userId}) async {
    _ownerUserId = userId;
    _generation++;
    _hasPendingNationalFocusConfirmations = null;
    _dailyOpenTimer?.cancel();
    _dailyOpenTimer = null;
    _nationalFocusTimer?.cancel();
    _nationalFocusTimer = null;
    _reconciler?.reset();
  }

  /// Registers the platform-capability listener once.
  StreamSubscription<void>? _capabilitiesSubscription;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _capabilitiesSubscription = adapters.capabilitiesChanged.listen((_) {
      unawaited(reconcileAll().catchError((Object _) {}));
    });
  }

  /// Drops every in-process timer without cancelling OS-scheduled deliveries.
  void detachForProcessExit() {
    _dailyOpenTimer?.cancel();
    _nationalFocusTimer?.cancel();
  }

  Future<void> dispose() async {
    _dailyOpenTimer?.cancel();
    _nationalFocusTimer?.cancel();
    await _capabilitiesSubscription?.cancel();
    _capabilitiesSubscription = null;
    // Queued reconciliations may still be awaiting the platform. Disposal must
    // not hang on them: they are owner-guarded and cannot resurrect a plan
    // after this point.
    unawaited(_dailyWork.catchError((Object _) {}));
    unawaited(_nationalFocusWork.catchError((Object _) {}));
    unawaited(_reconciler?.work.catchError((Object _) {}));
  }

  // ---------------------------------------------------------------------------
  // Daily open-Pacta reminder
  // ---------------------------------------------------------------------------

  /// Reconciles the device-local daily reminder with the user's settings.
  ///
  /// Safe to call on every start or resume: an unchanged plan keeps the one
  /// pending reminder instead of creating another.
  Future<void> syncDailyOpenReminder() => _queueDaily();

  Future<void> _queueDaily() {
    final operation = _dailyWork.then((_) => _reconcileDaily());
    _dailyWork = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _reconcileDaily() async {
    final generation = _generation;
    final preferences = await (await settingsStore()).load();
    if (_stale(generation)) return;
    if (!preferences.dailyOpenReminderEnabled) {
      await _cancelDaily();
      return;
    }
    if (await _notificationsBlocked()) {
      await _cancelDaily();
      return;
    }

    final nowValue = now();
    final plan = DailyOpenReminderPlan.next(
      now: nowValue,
      minuteOfDay: preferences.dailyOpenReminderMinutesAfterMidnight,
    );
    final timeZoneId = await timeZoneIdReader();
    if (_stale(generation)) return;
    await _applyDaily(plan, timeZoneId, nowValue, generation);
  }

  Future<void> _applyDaily(
    DailyOpenReminderPlan plan,
    String timeZoneId,
    DateTime nowValue,
    int generation,
  ) async {
    final scheduled = (await dailyOpenStateStore()).loadScheduled();
    final exact = await adapters.exactAlarmsAllowed();
    final deliveredWhileClosed = await _registrationDropped(
      FocusNotificationIds.dailyOpenReminder,
    );
    final unchanged =
        scheduled != null &&
        scheduled.dayKey == plan.dayKey &&
        scheduled.scheduledAt.isAtSameMomentAs(plan.scheduledAt) &&
        scheduled.timeZoneId == timeZoneId &&
        scheduled.exactAllowed == exact &&
        !deliveredWhileClosed;
    if (_stale(generation)) return;

    if (adapters.schedulingReady) {
      if (unchanged) return;
      // 交给 OS 之后进程内不再持有计时器，避免同一天提醒两次。
      _dailyOpenTimer?.cancel();
      _dailyOpenTimer = null;
      await adapters.schedule(
        PactaScheduledNotification(
          id: FocusNotificationIds.dailyOpenReminder,
          kind: PactaNotificationKind.dailyOpenReminder,
          title: '打开 Pacta',
          body: '查看今天的计划与进度。',
          at: plan.scheduledAt.toUtc(),
          payload: 'daily-open-reminder:${plan.dayKey}',
          timeZoneId: timeZoneId,
          exact: exact,
          repeatDaily: true,
        ),
      );
      await _saveDailySchedule(plan, timeZoneId, exact);
      return;
    }

    // 没有 OS 排程能力时才退回进程内 Timer。计划不变时保存不动，但本进程
    // 重启后计时器已随旧进程消失，必须为同一个计划重新武装一次。
    if (!unchanged) {
      await _saveDailySchedule(plan, timeZoneId, exact);
      if (_stale(generation)) return;
    }
    if (unchanged && _dailyOpenTimer?.isActive == true) return;
    _dailyOpenTimer?.cancel();
    final delay = plan.scheduledAt.difference(nowValue);
    final dayKey = plan.dayKey;
    _dailyOpenTimer = timers(
      delay.isNegative ? Duration.zero : delay,
      () => _queueDailyDelivery(dayKey),
    );
  }

  Future<void> _saveDailySchedule(
    DailyOpenReminderPlan plan,
    String timeZoneId,
    bool exact,
  ) async {
    await (await dailyOpenStateStore()).saveScheduled(
      DailyOpenReminderSchedule(
        dayKey: plan.dayKey,
        scheduledAt: plan.scheduledAt,
        timeZoneId: timeZoneId,
        exactAllowed: exact,
      ),
    );
  }

  void _queueDailyDelivery(String dayKey) {
    final operation = _dailyWork.then((_) => _deliverDaily(dayKey));
    _dailyWork = operation.catchError((Object _) {});
  }

  Future<void> _deliverDaily(String dayKey) async {
    final generation = _generation;
    if (_stale(generation)) return;
    if (adapters.schedulingReady) {
      // 系统通知中心已经替我们送达；这一天的标记只向前推进。
      await (await dailyOpenStateStore()).markSent(dayKey);
      return;
    }
    try {
      await adapters.show(
        PactaNotification(
          id: FocusNotificationIds.dailyOpenReminder,
          kind: PactaNotificationKind.dailyOpenReminder,
          title: '打开 Pacta',
          body: '查看今天的计划与进度。',
          payload: 'daily-open-reminder:$dayKey',
        ),
      );
      await (await dailyOpenStateStore()).markSent(dayKey);
    } catch (_) {
      // A tray delivery failure must not leave the reminder stuck on one day.
    }
    if (_stale(generation)) return;
    unawaited(_queueDaily());
  }

  Future<void> _cancelDaily() async {
    _dailyOpenTimer?.cancel();
    _dailyOpenTimer = null;
    // 系统通知中心持有的是 2205 本身：切号/登出必须显式撤掉它，否则下一位
    // 用户会在同一台设备上收到上一位用户的提醒。
    await adapters.cancel(FocusNotificationIds.dailyOpenReminder);
    await (await dailyOpenStateStore()).clearScheduled();
  }

  // ---------------------------------------------------------------------------
  // National Focus pending-confirmation reminder
  // ---------------------------------------------------------------------------

  Future<void> syncNationalFocusReminder({
    required bool hasPendingConfirmations,
  }) async {
    _hasPendingNationalFocusConfirmations = hasPendingConfirmations;
    await _queueNationalFocus();
  }

  Future<void> _queueNationalFocus() {
    final operation = _nationalFocusWork.then((_) => _reconcileNationalFocus());
    _nationalFocusWork = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _reconcileNationalFocus() async {
    final generation = _generation;
    final preferences = await (await settingsStore()).load();
    if (_stale(generation)) return;
    final pending = _hasPendingNationalFocusConfirmations;
    if (pending == null && preferences.nationalFocusReminderEnabled) return;

    if (!preferences.nationalFocusReminderEnabled ||
        pending != true ||
        await _notificationsBlocked()) {
      await _cancelNationalFocus();
      return;
    }

    final nowUtc = now().toUtc();
    final timeZoneId = await accountTimeZoneReader();
    final lastSentDayKey = (await nationalFocusStateStore())
        .loadLastSentDayKey();
    final reminder = NationalFocusReminderPlan.next(
      now: nowUtc,
      minuteOfDay: preferences.nationalFocusReminderMinutesAfterMidnight,
      hasPendingConfirmations: true,
      lastNotifiedDayKey: lastSentDayKey,
      activeFlow: _activeFlow(),
      timeZoneId: timeZoneId,
    );
    if (_stale(generation)) return;
    if (reminder == null) {
      await _cancelNationalFocus();
      return;
    }
    await _applyNationalFocus(reminder, preferences, generation, timeZoneId);
  }

  Future<void> _applyNationalFocus(
    NationalFocusReminderPlan reminder,
    FocusDevicePreferences preferences,
    int generation,
    String timeZoneId,
  ) async {
    _nationalFocusTimer?.cancel();
    _nationalFocusTimer = null;
    if (_stale(generation)) return;

    final nowUtc = now().toUtc();
    final exact = await adapters.exactAlarmsAllowed();
    final scheduled = (await nationalFocusStateStore()).loadScheduled();
    final registrationDropped = await _registrationDropped(
      FocusNotificationIds.nationalFocusReminder,
    );
    if (_stale(generation)) return;

    // 进程不在场时 OS 已经替我们送达了 2204：通知中心不再持有这个 id，而
    // 本地还留着"已排程"标记就说明是关闭期间的这次投递。只推进状态并在
    // 系统队列里排下一天，绝不再补一张即时 toast，否则同一天提醒两次。
    if (scheduled != null &&
        !scheduled.scheduledAt.isAfter(nowUtc) &&
        registrationDropped) {
      await (await nationalFocusStateStore()).markSent(scheduled.dayKey);
      final advanced = _planNext(
        now: now(),
        preferences: preferences,
        lastNotifiedDayKey: scheduled.dayKey,
      );
      if (advanced == null || !advanced.scheduledAt.isAfter(now())) {
        await _cancelNationalFocus();
        return;
      }
      await _armNationalFocus(advanced, preferences, timeZoneId, exact);
      return;
    }

    if (!reminder.scheduledAt.isAfter(nowUtc)) {
      // 已经到点：立刻投递一次，再把下一次排进平台队列。
      await adapters.cancel(FocusNotificationIds.nationalFocusReminder);
      await adapters.show(
        PactaNotification(
          id: FocusNotificationIds.nationalFocusReminder,
          kind: PactaNotificationKind.nationalFocusReminder,
          title: '国策待确认',
          body: '请确认今日仍有效的国策。',
          payload: 'national-focus-reminder:${reminder.dayKey}',
        ),
      );
      await (await nationalFocusStateStore()).markSent(reminder.dayKey);
      final next = _planNext(
        now: now(),
        preferences: preferences,
        lastNotifiedDayKey: reminder.dayKey,
      );
      if (next != null) {
        await _armNationalFocus(next, preferences, timeZoneId, exact);
      }
      return;
    }

    final unchanged =
        !registrationDropped &&
        scheduled != null &&
        scheduled.dayKey == reminder.dayKey &&
        scheduled.scheduledAt.isAtSameMomentAs(reminder.scheduledAt) &&
        scheduled.repeatsDaily == !reminder.isDeferred &&
        scheduled.exactAllowed == exact;
    if (unchanged) return;
    await _armNationalFocus(reminder, preferences, timeZoneId, exact);
  }

  NationalFocusReminderPlan? _planNext({
    required DateTime now,
    required FocusDevicePreferences preferences,
    required String lastNotifiedDayKey,
  }) => NationalFocusReminderPlan.next(
    now: now.toUtc(),
    minuteOfDay: preferences.nationalFocusReminderMinutesAfterMidnight,
    hasPendingConfirmations: _hasPendingNationalFocusConfirmations == true,
    lastNotifiedDayKey: lastNotifiedDayKey,
    activeFlow: _activeFlow(),
    timeZoneId:
        _lastNationalTimeZoneId ?? NationalFocusReminderPlan.defaultTimeZoneId,
  );

  String? _lastNationalTimeZoneId;

  Future<void> _armNationalFocus(
    NationalFocusReminderPlan reminder,
    FocusDevicePreferences preferences,
    String timeZoneId,
    bool exact,
  ) async {
    _lastNationalTimeZoneId = timeZoneId;
    final repeatsDaily = !reminder.isDeferred;
    _nationalFocusTimer?.cancel();
    _nationalFocusTimer = null;
    if (adapters.schedulingReady) {
      await adapters.schedule(
        PactaScheduledNotification(
          id: FocusNotificationIds.nationalFocusReminder,
          kind: PactaNotificationKind.nationalFocusReminder,
          title: '国策待确认',
          body: '请确认今日仍有效的国策。',
          at: reminder.scheduledAt.toUtc(),
          payload: 'national-focus-reminder:${reminder.dayKey}',
          timeZoneId: timeZoneId,
          exact: exact,
          repeatDaily: repeatsDaily,
        ),
      );
    } else {
      final delay = reminder.scheduledAt.difference(now());
      _nationalFocusTimer = timers(
        delay.isNegative ? Duration.zero : delay,
        () => unawaited(_queueNationalFocus()),
      );
    }
    await (await nationalFocusStateStore()).saveScheduled(
      NationalFocusReminderSchedule(
        dayKey: reminder.dayKey,
        scheduledAt: reminder.scheduledAt,
        repeatsDaily: repeatsDaily,
        exactAllowed: exact,
      ),
    );
  }

  Future<void> _cancelNationalFocus() async {
    _nationalFocusTimer?.cancel();
    _nationalFocusTimer = null;
    await adapters.cancel(FocusNotificationIds.nationalFocusReminder);
    await (await nationalFocusStateStore()).clearScheduled();
  }

  // ---------------------------------------------------------------------------
  // Ordinary schedule reminders
  // ---------------------------------------------------------------------------

  /// Reconciles the ordinary schedule reminders the OS should still deliver.
  Future<void> syncScheduleReminders({
    required List<Schedule> schedules,
    required String timeZoneId,
  }) => _scheduleReconciler.sync(schedules: schedules, timeZoneId: timeZoneId);

  ScheduleReminderReconciler get _scheduleReconciler {
    final existing = _reconciler;
    if (existing != null) return existing;
    return _reconciler = ScheduleReminderReconciler(
      adapters: adapters,
      settingsStore: settingsStore,
      now: now,
      currentOwnerId: () => _currentOwnerId,
      generation: () => _generation,
      notificationsBlocked: _notificationsBlocked,
    );
  }

  ScheduleReminderReconciler? _reconciler;

  // ---------------------------------------------------------------------------
  // Shared reconciliation
  // ---------------------------------------------------------------------------

  /// Re-registers every reminder this installation owns.
  ///
  /// Called after a permission verdict changed (notification permission, exact
  /// alarms, or a resume from the system settings screen) so the OS queue is
  /// upgraded to match the capability that is now available.
  Future<void> reconcileAll() async {
    await _scheduleReconciler.reconcileLast();
    await _queueNationalFocus();
    await _queueDaily();
  }

  /// Cancels everything the previous owner had scheduled.
  Future<void> releaseScheduled() async {
    await _scheduleReconciler.cancelPlanned();
    await _cancelNationalFocus();
    await _cancelDaily();
  }

  /// Whether this host cannot deliver right now (no notification support or
  /// the permission is denied).
  Future<bool> _notificationsBlocked() async {
    final override = notificationsAllowedOverride;
    if (override != null) return !await override();
    if (!adapters.supported) return true;
    return !await adapters.notificationsAllowed();
  }

  /// Whether an id that should still be queued is no longer held by the
  /// platform (delivered while the process was closed, or dropped).
  Future<bool> _registrationDropped(int id) async {
    if (!adapters.schedulingReady) return false;
    try {
      return !(await adapters.pendingIds()).contains(id);
    } catch (_) {
      return false;
    }
  }
}
