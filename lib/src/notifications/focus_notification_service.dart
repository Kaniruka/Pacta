import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show NotificationDetails, NotificationResponse, NotificationResponseType;
import 'package:shared_preferences/shared_preferences.dart';

import '../focus/focus_models.dart';
import '../schedules/schedule_models.dart';
import 'android_notification_adapter.dart';
import 'device_permission_gateway.dart';
import 'focus_device_preferences.dart';
import 'focus_time_zone_resolver.dart';
import 'focus_timer_service_gateway.dart';
import 'notification_activation_router.dart';
import 'notification_delivery.dart';
import 'reminder_scheduler.dart';
import 'reminder_state_store.dart';
import 'schedule_reminder_plan.dart';
import 'windows_notification_delivery_adapter.dart';

export 'notification_delivery.dart'
    show
        FocusNotificationIds,
        FocusNotificationPlan,
        FocusNotificationStage,
        NotificationActivation;
export 'reminder_state_store.dart'
    show DailyOpenReminderSchedule, DailyOpenReminderStateStore;
export 'reminder_state_store.dart'
    show NationalFocusReminderSchedule, NationalFocusReminderStateStore;

/// Focus-flow notifications and reminder reconciliation for one installation.
///
/// This class is the deep orchestrator over [NotificationDeliveryAdapter]:
/// every OS-specific decision lives in the adapter, every reminder plan lives
/// in [ReminderScheduler]. It owns the focus-flow status surface, click and
/// dismissal routing, and the owner lifecycle that keeps one account's
/// notifications from outliving it.
class FocusNotificationService {
  FocusNotificationService({
    this.preferencesStore,
    this.nationalFocusReminderStateStore,
    this.dailyOpenReminderStateStore,
    NotificationDeliveryAdapter? deliveryAdapter,
    DateTime Function()? now,
    this.localTimeZone,
    this.permissionGateway,
    this.timerServiceGateway,
    this.accountTimeZoneReader,
    Timer Function(Duration delay, void Function() callback)? reminderTimers,
    this.androidPlatformOverride,
    this.adapterFactory,
  }) : _now = now ?? DateTime.now,
       _reminderTimers = reminderTimers ?? Timer.new,
       _injectedAdapter = deliveryAdapter;

  final FocusDevicePreferencesStore? preferencesStore;
  final NationalFocusReminderStateStore? nationalFocusReminderStateStore;
  final DailyOpenReminderStateStore? dailyOpenReminderStateStore;
  final DateTime Function() _now;
  final Future<String> Function()? localTimeZone;
  final DevicePermissionGateway? permissionGateway;

  /// 专注进度前台服务的可测试边界；为空时按平台取生产实现。
  final FocusTimerServiceGateway? timerServiceGateway;

  /// 账号时区（IANA）。国策待确认提醒按该时区的当地墙钟排程；未提供时沿用
  /// 北京时间，旧调用方与旧测试的行为不变。
  final Future<String> Function()? accountTimeZoneReader;

  /// 测试用的 Android 判定覆盖。
  ///
  /// `dart:io` 的 [Platform.isAndroid] 在桌面宿主上恒为 false，Android 排程
  /// 分支因此只能在真机验证。注入 true 之后，通知与提醒这条路径在桌面宿主
  /// 上也会走真实的 Android 分支，单测才能锁住 zonedSchedule 的实参。
  final bool? androidPlatformOverride;

  /// Test seam that supplies the delivery adapter for the current host.
  ///
  /// Production resolves Android, Windows or NoOp from the platform; a probe
  /// uses it to drive the real Android adapter on a desktop test host.
  final NotificationDeliveryAdapter Function()? adapterFactory;

  final Timer Function(Duration delay, void Function() callback)
  _reminderTimers;
  final NotificationDeliveryAdapter? _injectedAdapter;

  NotificationDeliveryAdapter? _adapter;
  ReminderScheduler? _reminders;
  FocusDevicePreferencesStore? _resolvedPreferencesStore;
  NationalFocusReminderStateStore? _resolvedNationalFocusReminderStateStore;
  DailyOpenReminderStateStore? _resolvedDailyOpenReminderStateStore;
  FocusNotificationPlan? _currentPlan;

  Timer? _statusTicker;
  String? _ownerUserId;
  int _ownerGeneration = 0;
  bool _permissionRequestInFlight = false;

  /// Pending owner release; null means the previous owner is fully settled.
  Future<void>? _ownerSwitch;

  /// Replaces the slow cancellation of an owner switch in tests.
  @visibleForTesting
  Future<void> Function()? ownerSwitchWork;

  bool _initialized = false;
  late final _timeZones = FocusTimeZoneResolver(
    now: _now,
    localTimeZone: localTimeZone,
    accountTimeZoneReader: accountTimeZoneReader,
  );
  final NotificationActivationRouter _activations =
      NotificationActivationRouter();

  Stream<String> get openFlowRequests => _activations.openFlowRequests;

  /// 点击「下载完成」通知：外壳据此安装已校验的更新包。
  Stream<void> get updateReadyRequests => _activations.updateReadyRequests;

  /// Clicks on ordinary schedule reminders.
  ///
  /// They stay separate from [openFlowRequests]: a reminder is not a focus
  /// commitment, so the Plan destination owns the follow-up navigation.
  Stream<ScheduleReminderRequest> get openScheduleRequests =>
      _activations.openScheduleRequests;

  /// The account this service currently schedules reminders for.
  ///
  /// Null means signed out: no schedule may be registered until a later
  /// [setUserId] binds an owner.
  String? get ownerUserId => _ownerUserId;

  /// The platform delivery seam this process actually uses.
  @visibleForTesting
  NotificationDeliveryAdapter get deliveryAdapter => _resolvedAdapter;

  /// Whether this process treats the host as Android.
  bool get _isAndroid => androidPlatformOverride ?? Platform.isAndroid;

  NotificationDeliveryAdapter get _resolvedAdapter =>
      _adapter ?? (_adapter = _injectedAdapter ?? _createAdapter());

  NotificationDeliveryAdapter _createAdapter() {
    final factory = adapterFactory;
    if (factory != null) return factory();
    if (_isAndroid) {
      return AndroidNotificationDeliveryAdapter(
        timerService: timerServiceGateway,
        now: _now,
      );
    }
    if (Platform.isWindows) {
      return WindowsNotificationDeliveryAdapter();
    }
    return const NoopNotificationDeliveryAdapter();
  }

  ReminderScheduler get _reminderScheduler {
    final existing = _reminders;
    if (existing != null) return existing;
    final created = _reminders = _createScheduler();
    // Start the adapter-capability listener at first use: returning a Future
    // from a getter is not possible, and a timer-only host must still see the
    // capability stream once its first reconciliation has queued work.
    unawaited(created.start());
    return created;
  }

  ReminderScheduler _createScheduler() => ReminderScheduler(
    settingsStore: () => _settingsStore,
    dailyOpenStateStore: () => _dailyReminderStateStore,
    nationalFocusStateStore: () => _reminderStateStore,
    now: _now,
    timeZoneIdReader: _timeZones.currentTimeZoneId,
    accountTimeZoneReader: _timeZones.nationalFocusReminderTimeZoneId,
    timers: _reminderTimers,
    adapters: _resolvedAdapter,
    activeFlowReader: () => _currentPlan,
    ownerIdReader: () => _ownerUserId,
    notificationsAllowedOverride: adapterFactory == null
        ? null
        : notificationsAllowed,
  );

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final adapter = _resolvedAdapter;
    await adapter.initialize(onActivated: _handleActivation);
    await _reminderScheduler.start();
    await _reminderScheduler.bindOwner(userId: _ownerUserId);
  }

  /// 常驻倒计时通知的平台细节，供测试断言 `showWhen`/`usesChronometer`。
  ///
  /// 依附当前生效的投递适配器：Android 适配器公开计时渲染契约，其余宿主
  /// 没有这种通知形态。
  @visibleForTesting
  NotificationDetails? statusNotificationDetails({
    DateTime? endAt,
    DateTime? timeoutAt,
    Duration? timeoutAfter,
    bool showProgress = false,
    int maxProgress = 0,
    int progress = 0,
  }) {
    final adapter = _resolvedAdapter;
    if (adapter is! AndroidNotificationDeliveryAdapter) return null;
    return adapter.statusDetails(
      endAt: endAt,
      timeoutAt: timeoutAt,
      timeoutAfter: timeoutAfter,
      showProgress: showProgress,
      maxProgress: maxProgress,
      progress: progress,
    );
  }

  Future<FocusDevicePreferences> getPreferences() async {
    // A host with no delivery surface never stores notification settings; the
    // documented defaults apply without a platform store read.
    if (!_resolvedAdapter.supported) {
      return const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
      );
    }
    return (await _settingsStore).load();
  }

  Future<void> updatePreferences(FocusDevicePreferences preferences) async {
    if (!_resolvedAdapter.supported) return;
    await (await _settingsStore).save(preferences);
    await _applyCurrentPlan();
    // Disabling must cancel the ordinary reminders immediately; enabling only
    // re-registers future instances, never the missed ones.
    await _reminderScheduler.reconcileAll();
  }

  Future<void> syncNationalFocusReminder({
    required bool hasPendingConfirmations,
  }) async {
    if (!_resolvedAdapter.supported) return;
    await _reminderScheduler.syncNationalFocusReminder(
      hasPendingConfirmations: hasPendingConfirmations,
    );
  }

  Future<bool> notificationsAllowed() async {
    if (!_resolvedAdapter.supported) return false;
    return _resolvedAdapter.notificationsAllowed();
  }

  /// Asks for the notification permission at the first user action that needs
  /// it, and never repeats the system prompt afterwards.
  ///
  /// The lock is taken synchronously, the settings store is captured for this
  /// attempt, and the outcome is only recorded for the same owner that asked.
  /// Other device settings are never rewritten and no failure escapes into the
  /// calling business action.
  ///
  /// [forScheduleReminder] 用于日程提醒：日程提醒与「专注流程通知」开关解耦，
  /// 用户关掉专注通知后仍可能给日程设提醒，这条路径不能因为开关关闭而放弃
  /// 申请权限。
  Future<bool> ensureNotificationPermissionForUse({
    bool forScheduleReminder = false,
  }) async {
    if (!_resolvedAdapter.supported) return false;
    if (_permissionRequestInFlight) return false;
    _permissionRequestInFlight = true;
    final generation = _ownerGeneration;
    try {
      final store = await _settingsStore;
      final preferences = await store.load();
      // 常驻倒计时状态通知也依赖通知权限：只开了后台运行开关时同样要申请，
      // 否则状态栏永远不出现倒计时。日程提醒不受这两个开关约束。
      if (!forScheduleReminder &&
          !preferences.notificationsEnabled &&
          !preferences.backgroundRunningEnabled) {
        return false;
      }
      if (await notificationsAllowed()) return true;
      if (preferences.notificationPermissionRequested) return false;
      if (_staleOwner(generation)) return false;

      final allowed = await requestNotificationPermission();
      if (_staleOwner(generation)) return allowed;
      await store.markNotificationPermissionRequested();
      if (allowed) {
        unawaited(_applyCurrentPlan().catchError((Object _) {}));
        unawaited(reconcileSchedulesNow().catchError((Object _) {}));
      }
      return allowed;
    } catch (_) {
      // A platform or store failure must not break the user's action.
      return false;
    } finally {
      _permissionRequestInFlight = false;
    }
  }

  Future<bool> requestNotificationPermission() =>
      _resolvedAdapter.requestNotificationPermission();

  Future<bool> exactAlarmsAllowed() async {
    if (!_resolvedAdapter.supported) return false;
    return _resolvedAdapter.exactAlarmsAllowed();
  }

  Future<bool> requestExactAlarmPermission() =>
      _resolvedAdapter.requestExactAlarmPermission();

  /// Opens the system screen that owns this app's notification permission.
  Future<void> openNotificationSettings() =>
      _permissions.openNotificationSettings();

  /// Opens this app's system settings page, where calendar access lives.
  Future<void> openAppSettings() => _permissions.openAppSettings();

  DevicePermissionGateway get _permissions =>
      permissionGateway ?? createDevicePermissionGateway();

  /// Stops this process's listeners and timers when the shell goes away.
  ///
  /// A normal exit must keep future OS-scheduled reminders: an explicit sign-out
  /// or account switch is the only path that cancels them.
  Future<void> detachForProcessExit() async {
    _statusTicker?.cancel();
    _statusTicker = null;
    _reminderScheduler.detachForProcessExit();
    await _resolvedAdapter.detachForProcessExit();
  }

  /// Reconciles the ordinary schedule reminders the OS should still deliver.
  ///
  /// Only future instances are registered; a missed reminder is never replayed
  /// in a batch. Ordinary reminders never start a session, settle a chain or
  /// write a record of their own.
  Future<void> syncScheduleReminders({
    required List<Schedule> schedules,
    required String timeZoneId,
  }) async {
    if (!_resolvedAdapter.supported) return;
    await _reminderScheduler.syncScheduleReminders(
      schedules: schedules,
      timeZoneId: timeZoneId,
    );
  }

  /// Re-registers every reminder this installation owns.
  ///
  /// Called after a permission verdict changes (notification permission, exact
  /// alarms, or a resume from the system settings screen) so the OS queue is
  /// upgraded to match the capability that is now available.
  Future<void> reconcileSchedulesNow() async {
    if (!_resolvedAdapter.supported) return;
    await _reminderScheduler.reconcileAll();
  }

  /// Reconciles the device-local daily open-Pacta reminder with its settings.
  ///
  /// Safe to call on every app start or resume: an unchanged plan keeps the one
  /// pending reminder instead of creating another.
  Future<void> syncDailyOpenReminder() async {
    if (!_resolvedAdapter.supported) return;
    await _reminderScheduler.syncDailyOpenReminder();
  }

  /// Drains the reminder work queued by reconciliation and by delivery.
  @visibleForTesting
  Future<void> get pendingDailyReminderWork async {
    await _reminderScheduler.syncDailyOpenReminder();
  }

  String? takePendingOpenRequest() => _activations.takePendingOpenRequest();

  ScheduleReminderRequest? takePendingScheduleRequest() =>
      _activations.takePendingScheduleRequest();

  Future<void> sync({
    AppointmentPreparation? appointment,
    FocusSession? session,
    required String taskTitle,
  }) async {
    if (!_resolvedAdapter.supported) return;
    final previousPlan = _currentPlan;
    if (session != null && session.isUnfinished) {
      _currentPlan = FocusNotificationPlan.forSession(
        session,
        taskTitle: taskTitle,
      );
    } else if (appointment != null && appointment.isActive) {
      _currentPlan = FocusNotificationPlan.forAppointment(
        appointment,
        taskTitle: taskTitle,
      );
    } else {
      _currentPlan = null;
    }
    final nextPlan = _currentPlan;
    final enteredAppointmentId =
        previousPlan?.isPreparing == true &&
            previousPlan?.appointmentId != null &&
            nextPlan?.sessionId != null &&
            previousPlan!.appointmentId == nextPlan!.appointmentId
        ? previousPlan.appointmentId
        : null;
    if (enteredAppointmentId != null && nextPlan != null) {
      await appointmentEnteredFocus(
        appointmentId: enteredAppointmentId,
        taskTitle: nextPlan.taskTitle,
      );
    }
    await _applyCurrentPlan();
  }

  /// Shows the「已进入专注」event once per appointment.
  Future<void> appointmentEnteredFocus({
    required String appointmentId,
    required String taskTitle,
  }) async {
    if (!_resolvedAdapter.supported) return;
    final preferences = await (await _settingsStore).load();
    if (!preferences.notificationsEnabled || !await notificationsAllowed()) {
      return;
    }
    if (!_activations.markAppointmentTransitionNotified(appointmentId)) {
      return;
    }
    try {
      final adapter = _resolvedAdapter;
      // A host that mirrors what this process observes shows the transition the
      // user just reached; the adapter de-duplicates the OS-delivered copy.
      // A host with its own OS queue only needs the fallback when that queue is
      // unavailable, because the scheduled alarm is the authoritative alert.
      if (!adapter.mirrorsObservedEvents && adapter.schedulingReady) return;
      await adapter.show(
        PactaNotification(
          id: FocusNotificationIds.appointmentTransition,
          kind: PactaNotificationKind.focusEvent,
          title: '已进入专注',
          body: '任务：$taskTitle',
          payload: 'appointment:$appointmentId',
          tag: _appointmentTransitionTag(appointmentId),
        ),
      );
    } catch (_) {
      _activations.unmarkAppointmentTransition(appointmentId);
    }
  }

  /// Shows the「专注已结束」event once per session or appointment.
  Future<void> sessionEnded({
    required String sessionId,
    required String taskTitle,
    required FocusSessionStatus status,
    String? appointmentId,
  }) async {
    if (!_resolvedAdapter.supported) return;
    final preferences = await (await _settingsStore).load();
    if (!preferences.notificationsEnabled || !await notificationsAllowed()) {
      return;
    }
    final eventKey = appointmentId ?? sessionId;
    final sessionWasAcknowledged = _activations.takeSessionEndAcknowledged(
      sessionId,
    );
    final appointmentWasAcknowledged =
        appointmentId != null &&
        _activations.takeSessionEndAcknowledged(appointmentId);
    if (sessionWasAcknowledged || appointmentWasAcknowledged) {
      _activations.markSessionEndNotified(eventKey);
      return;
    }
    if (!_activations.markSessionEndNotified(eventKey)) return;
    final ending = switch (status) {
      FocusSessionStatus.completed => '专注已完成',
      FocusSessionStatus.failed => '专注已结束',
      _ => '专注已结束',
    };
    try {
      final adapter = _resolvedAdapter;
      // Same split as the appointment transition: a mirroring host shows the end
      // the user just reached; an OS-queue host falls back only without one.
      if (!adapter.mirrorsObservedEvents && adapter.schedulingReady) return;
      await adapter.show(
        PactaNotification(
          id: FocusNotificationIds.sessionEnd,
          kind: PactaNotificationKind.focusEvent,
          title: ending,
          body: '任务：$taskTitle',
          payload: 'session:$sessionId',
          tag: _sessionEndTag(eventKey),
        ),
      );
    } catch (_) {
      _activations.unmarkSessionEnd(eventKey);
    }
  }

  Future<void> clear() async {
    _currentPlan = null;
    _statusTicker?.cancel();
    _statusTicker = null;
    final adapter = _resolvedAdapter;
    await adapter.clearStatus();
    await adapter.cancelOwned(FocusNotificationIds.owned);
    await _reminderScheduler.releaseScheduled();
    await (await _reminderStateStore).clearScheduled();
    await (await _dailyReminderStateStore).clearScheduled();
  }

  Future<void> dispose() async {
    _statusTicker?.cancel();
    _statusTicker = null;
    await _reminderScheduler.dispose();
    await _resolvedAdapter.dispose();
    await _activations.dispose();
  }

  Future<FocusDevicePreferencesStore> get _settingsStore async {
    final supplied = preferencesStore;
    if (supplied != null) return supplied;
    return _resolvedPreferencesStore ??= FocusDevicePreferencesStore(
      await SharedPreferences.getInstance(),
      userId: _ownerUserId,
    );
  }

  /// Binds reminder settings to the signed-in user of this installation.
  ///
  /// Switching accounts cancels everything the previous user had scheduled so
  /// nobody receives another person's reminder, and invalidates in-flight work
  /// so a slow reconciliation cannot reschedule the previous user's alarm.
  Future<void> setUserId(String? userId) async {
    if (_ownerUserId == userId) return;
    final previousUserId = _ownerUserId;
    // Resolve the stores for the new owner before the switch invalidates them.
    await _settingsStore;
    await _dailyReminderStateStore;
    await _reminderStateStore;
    _ownerUserId = userId;
    _ownerGeneration++;
    _resolvedPreferencesStore = null;
    _resolvedNationalFocusReminderStateStore = null;
    _resolvedDailyOpenReminderStateStore = null;
    _currentPlan = null;
    _statusTicker?.cancel();
    _statusTicker = null;
    // A cold-start activation arrives before the first owner binding; only a
    // request that belongs to a different account is dropped.
    _activations.dropPendingScheduleRequestUnlessOwner(userId);
    await _reminderScheduler.bindOwner(userId: userId);
    // Stores resolve against the new owner from now on; the inserted owner is
    // recorded when the next schedule list is submitted.

    // New work waits behind this barrier, so the previous owner's alarms are
    // removed before the next owner may schedule anything.
    final previousSwitch = _ownerSwitch;
    final switchWork = _releasePreviousOwner(previousSwitch, previousUserId);
    _ownerSwitch = switchWork.catchError((Object _) {});
    await _ownerSwitch;
  }

  Future<void> _releasePreviousOwner(
    Future<void>? previousSwitch,
    String? previousUserId,
  ) async {
    if (previousSwitch != null) await previousSwitch;
    await (ownerSwitchWork?.call() ?? _cancelOwnedNotifications());
    await _reminderScheduler.releaseScheduled();
    await _clearOutgoingSchedule(previousUserId);
  }

  Future<void> _cancelOwnedNotifications() async {
    // 切号与登出不经过 clear()：前台进度服务必须先停下，否则上一位用户的
    // 倒计时通知会留在通知栏，下一位用户登录后还会看到它。
    _statusTicker?.cancel();
    _statusTicker = null;
    try {
      final adapter = _resolvedAdapter;
      await adapter.clearStatus();
      await adapter.cancelOwned(FocusNotificationIds.owned);
    } catch (_) {
      // Cancelling a previous owner's alarm is best effort.
    }
  }

  /// Drops the transient schedule markers of the user who just left, so a
  /// signed-out or switched installation advertises no pending reminder.
  /// Their saved choices stay scoped to them and are replanned on return.
  Future<void> _clearOutgoingSchedule(String? previousUserId) async {
    if (previousUserId == null) return;
    if (dailyOpenReminderStateStore != null ||
        nationalFocusReminderStateStore != null) {
      return;
    }
    final preferences = await SharedPreferences.getInstance();
    await DailyOpenReminderStateStore(
      preferences,
      userId: previousUserId,
    ).clearScheduled();
    await NationalFocusReminderStateStore(
      preferences,
      userId: previousUserId,
    ).clearScheduled();
  }

  /// Releases the shell of [userId] without touching a newer user's reminders.
  ///
  /// Signing out deactivates the owner entirely: the daily reminder, the
  /// National Focus reminder and every pending alarm are cancelled, so nothing
  /// fires for an account that is no longer signed in.
  Future<void> releaseUser(String? userId) async {
    if (_ownerUserId != userId) return;
    await setUserId(null);
  }

  Future<DailyOpenReminderStateStore> get _dailyReminderStateStore async {
    final supplied = dailyOpenReminderStateStore;
    if (supplied != null) return supplied;
    return _resolvedDailyOpenReminderStateStore ??= DailyOpenReminderStateStore(
      await SharedPreferences.getInstance(),
      userId: _ownerUserId,
    );
  }

  Future<NationalFocusReminderStateStore> get _reminderStateStore async {
    final supplied = nationalFocusReminderStateStore;
    if (supplied != null) return supplied;
    return _resolvedNationalFocusReminderStateStore ??=
        NationalFocusReminderStateStore(
          await SharedPreferences.getInstance(),
          userId: _ownerUserId,
        );
  }

  Future<void> _applyCurrentPlan() async {
    // 计划属于捕获它的 owner：读取设置的 await 期间用户可能已经切号或登出，
    // 迟到的计划不能替上一位（或下一位）用户重新拉起计时与提醒。
    await _awaitOwnerSettled();
    // A host with no delivery surface has nothing to reconcile; skipping the
    // store read also keeps the flow path free of platform plugin calls.
    if (!_resolvedAdapter.supported) return;
    final generation = _ownerGeneration;
    final preferences = await (await _settingsStore).load();
    if (_staleOwner(generation)) return;
    final adapter = _resolvedAdapter;
    if (adapter.supported) {
      final notificationsPermitted = await adapter.notificationsAllowed();
      if (_staleOwner(generation)) return;
      final plan = _currentPlan;
      final showStatus =
          notificationsPermitted && preferences.backgroundRunningEnabled;
      final exactAllowed = await adapter.exactAlarmsAllowed();
      if (_staleOwner(generation)) return;
      final events = <PactaScheduledNotification>[];
      if (plan != null) {
        events.addAll(
          _focusEventsFor(
            plan,
            preferences: preferences,
            notificationsPermitted: notificationsPermitted,
            exactAllowed: exactAllowed,
          ),
        );
      }
      final label = plan == null
          ? ''
          : await _timeZones.focusTimerEndsAtLabel(
              _statusStageEnd(plan)!,
              preparing: plan.isPreparing,
            );
      if (_staleOwner(generation)) return;
      final surface = _statusSurface(
        plan,
        showStatus: showStatus && plan != null,
        label: label,
        backgroundRunningEnabled: preferences.backgroundRunningEnabled,
      );
      await adapter.applyFocusStatus(surface, events: events);
      _armStatusTicker(surface, plan);
    }
    await _reminderScheduler.reconcileAll();
  }

  /// Registers the focus-flow transition events the current plan still needs.
  ///
  /// The persistent countdown itself is the adapter's status surface; these are
  /// the one-shot events (appointment → focus, session end).
  List<PactaScheduledNotification> _focusEventsFor(
    FocusNotificationPlan plan, {
    required FocusDevicePreferences preferences,
    required bool notificationsPermitted,
    required bool exactAllowed,
  }) {
    if (!preferences.notificationsEnabled || !notificationsPermitted) {
      return const [];
    }
    final now = _now();
    final events = <PactaScheduledNotification>[];
    final transitionAt = plan.stageEndsAt;
    if (plan.isPreparing && transitionAt != null && transitionAt.isAfter(now)) {
      events.add(
        PactaScheduledNotification(
          id: FocusNotificationIds.appointmentTransition,
          kind: PactaNotificationKind.focusEvent,
          title: '已进入专注',
          body: '任务：${plan.taskTitle}',
          at: transitionAt.toUtc(),
          payload: plan.notificationPayload,
          timeZoneId: 'Etc/UTC',
          exact: exactAllowed,
          detailTag: _appointmentTransitionTag(
            plan.appointmentId ?? plan.flowId,
          ),
        ),
      );
    }
    if (plan.isPreparing && transitionAt != null && transitionAt.isAfter(now)) {
      events.add(
        PactaScheduledNotification(
          id: FocusNotificationIds.appointmentStatus,
          kind: PactaNotificationKind.focusStatus,
          title: '专注进行中',
          body: '${plan.taskTitle}（${plan.modeLabel}）',
          at: transitionAt.toUtc(),
          endsAt: plan.focusEndsAt.toUtc(),
          payload: plan.notificationPayload,
          timeZoneId: 'Etc/UTC',
          exact: exactAllowed,
        ),
      );
    }
    if (!plan.isPaused && plan.focusEndsAt.isAfter(now)) {
      events.add(
        PactaScheduledNotification(
          id: FocusNotificationIds.sessionEnd,
          kind: PactaNotificationKind.focusEvent,
          title: '专注已完成',
          body: '任务：${plan.taskTitle}',
          at: plan.focusEndsAt.toUtc(),
          payload: plan.notificationPayload,
          timeZoneId: 'Etc/UTC',
          exact: exactAllowed,
          detailTag: _sessionEndTag(
            plan.appointmentId ?? plan.sessionId ?? plan.flowId,
          ),
        ),
      );
    }
    return events;
  }

  FocusStatusSurface _statusSurface(
    FocusNotificationPlan? plan, {
    required bool showStatus,
    required String label,
    required bool backgroundRunningEnabled,
  }) {
    if (plan == null || !showStatus) {
      return FocusStatusSurface.hidden(
        backgroundRunningEnabled: backgroundRunningEnabled,
      );
    }
    final stage = switch (plan.stage) {
      FocusNotificationStage.preparation => FocusStatusStage.preparation,
      FocusNotificationStage.active => FocusStatusStage.active,
      FocusNotificationStage.paused => FocusStatusStage.paused,
    };
    final now = _now();
    final remainingSeconds = plan.isPaused
        ? plan.remainingSecondsAt(now)
        : (plan.isPreparing
                  ? (plan.stageEndsAt ?? plan.focusEndsAt)
                  : plan.focusEndsAt)
              .difference(now)
              .inSeconds;
    return FocusStatusSurface(
      showStatus: true,
      stage: stage,
      remainingClock: _formatClock(remainingSeconds),
      taskTitle: plan.taskTitle,
      modeLabel: plan.modeLabel,
      notificationId: FocusNotificationIds.status,
      payload: plan.notificationPayload,
      startedAt: plan.startedAt,
      endsAt: plan.stageEndsAt,
      displayEndsAt: plan.focusEndsAt,
      progressTotalSeconds: plan.progressTotalSeconds,
      elapsedSeconds: plan.elapsedSecondsAt(now),
      endsAtLabel: label,
      backgroundRunningEnabled: backgroundRunningEnabled,
      transitionTag: _appointmentTransitionTag(
        plan.appointmentId ?? plan.flowId,
      ),
      sessionEndTag: _sessionEndTag(
        plan.appointmentId ?? plan.sessionId ?? plan.flowId,
      ),
    );
  }

  DateTime? _statusStageEnd(FocusNotificationPlan plan) =>
      plan.isPreparing ? plan.stageEndsAt : plan.focusEndsAt;

  void _armStatusTicker(
    FocusStatusSurface surface,
    FocusNotificationPlan? plan,
  ) {
    _statusTicker?.cancel();
    _statusTicker = null;
    final adapter = _resolvedAdapter;
    if (!adapter.needsStatusTicker || plan == null || !surface.showStatus) {
      return;
    }
    // The Windows tray status is rendered by the adapter; the plan identity is
    // captured so a newer plan's surface is never overwritten by a stale tick.
    final captured = plan;
    _statusTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!identical(_currentPlan, captured)) {
        _statusTicker?.cancel();
        _statusTicker = null;
        return;
      }
      final next = _statusSurface(
        captured,
        showStatus: true,
        label: surface.endsAtLabel,
        backgroundRunningEnabled: surface.backgroundRunningEnabled,
      );
      unawaited(adapter.tickStatus(next).catchError((Object _) {}));
    });
  }

  /// True once another user owns the reminders, so in-flight work must stop.
  bool _staleOwner(int generation) => generation != _ownerGeneration;

  Future<void> _awaitOwnerSettled() async {
    while (true) {
      final barrier = _ownerSwitch;
      if (barrier == null) return;
      await barrier;
      if (identical(barrier, _ownerSwitch)) return;
    }
  }

  /// 前台服务正文里的静态预计时刻。
  ///
  /// 用账号时区渲染，和提醒文案同一口径；读不到账号时区时退回本机时区，
  /// 依然只表达同一个绝对时刻。
  @visibleForTesting
  void handleNotificationResponse(NotificationResponse response) {
    _activations.handleNotificationResponse(
      id: response.id,
      payload: response.payload,
      dismissed:
          response.notificationResponseType ==
          NotificationResponseType.notificationDismissed,
    );
  }

  void _handleActivation(NotificationActivation activation) =>
      _activations.route(activation);

  String _formatClock(int seconds) {
    final bounded = seconds.clamp(0, 24 * 60 * 60);
    final minutes = bounded ~/ 60;
    final remainder = bounded % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  String _appointmentTransitionTag(String appointmentId) =>
      'pacta-transition-$appointmentId';

  String _sessionEndTag(String eventKey) => 'pacta-session-end-$eventKey';
}
