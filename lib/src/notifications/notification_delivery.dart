import '../focus/focus_models.dart';

/// Platform notification ids the focus and reminder system owns.
///
/// The ids are part of the delivery contract: an adapter must cancel exactly
/// these when the owner releases them, and the reminder planners allocate
/// outside this range.
abstract final class FocusNotificationIds {
  static const int status = 2200;
  static const int appointmentStatus = 2201;
  static const int appointmentTransition = 2202;
  static const int sessionEnd = 2203;
  static const int nationalFocusReminder = 2204;
  static const int dailyOpenReminder = 2205;

  static const Set<int> owned = {
    status,
    appointmentStatus,
    appointmentTransition,
    sessionEnd,
    nationalFocusReminder,
    dailyOpenReminder,
  };

  /// Ids the platform scheduler may hold for the focus flow's transitions.
  static const Set<int> focusEvents = {appointmentTransition, sessionEnd};
}

/// The semantic class of one notification; adapters own the platform details.
enum PactaNotificationKind {
  focusStatus,
  focusEvent,
  scheduleReminder,
  nationalFocusReminder,
  dailyOpenReminder,
}

/// One notification that must be delivered immediately.
class PactaNotification {
  const PactaNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.payload,
    this.tag,
  });

  final int id;
  final PactaNotificationKind kind;
  final String title;
  final String body;
  final String? payload;

  /// Android replaces a shown notification with the same id and tag instead of
  /// stacking a second copy; other platforms ignore it.
  final String? tag;
}

/// One notification the platform scheduler should deliver at [at].
class PactaScheduledNotification {
  const PactaScheduledNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.payload,
    this.timeZoneId,
    this.exact = false,
    this.repeatDaily = false,
    this.detailTag,
    this.endsAt,
  });

  final int id;
  final PactaNotificationKind kind;
  final String title;
  final String body;

  /// The absolute instant the platform should deliver at, in UTC.
  final DateTime at;
  final String? payload;

  /// The IANA zone whose wall clock the plan was made in, used by platforms
  /// that repeat on a local-clock component.
  final String? timeZoneId;

  /// Whether the OS allowed exact alarms when this delivery was planned.
  ///
  /// The capability is part of the registration: the same instant registered
  /// as inexact is a different delivery promise and must be re-registered once
  /// the user allows exact alarms.
  final bool exact;

  /// Repeats at the same wall-clock time every day on platforms that support
  /// it; other platforms re-arm from the next reconciliation.
  final bool repeatDaily;

  /// Android tag that lets a re-shown event replace the copy on screen; it is
  /// also part of the registration identity.
  final String? detailTag;

  /// For a countdown surface delivered later (the appointment-to-focus status):
  /// the instant the chronometer counts toward.
  final DateTime? endsAt;
}

/// The stage of the ongoing focus surface.
enum FocusStatusStage { none, preparation, active, paused }

/// A platform activation of a notification: a click or a dismissal.
class NotificationActivation {
  const NotificationActivation({this.id, this.payload, this.dismissed = false});

  final int? id;
  final String? payload;
  final bool dismissed;
}

/// Platform-neutral description of the ongoing focus status surface.
///
/// The orchestrator resolves the active plan into this value; adapters only map
/// it onto their platform. Every field an adapter needs is here, so no adapter
/// asks the domain a platform question in return.
class FocusStatusSurface {
  const FocusStatusSurface({
    required this.showStatus,
    required this.stage,
    required this.remainingClock,
    required this.taskTitle,
    required this.modeLabel,
    required this.notificationId,
    required this.payload,
    required this.startedAt,
    required this.endsAt,
    required this.displayEndsAt,
    required this.progressTotalSeconds,
    required this.elapsedSeconds,
    required this.endsAtLabel,
    required this.backgroundRunningEnabled,
    required this.transitionTag,
    required this.sessionEndTag,
  });

  /// No plan is active: every surface must disappear.
  const FocusStatusSurface.hidden({required this.backgroundRunningEnabled})
    : showStatus = false,
      stage = FocusStatusStage.none,
      remainingClock = '00:00',
      taskTitle = '',
      modeLabel = '',
      notificationId = FocusNotificationIds.status,
      payload = '',
      startedAt = null,
      endsAt = null,
      displayEndsAt = null,
      progressTotalSeconds = 1,
      elapsedSeconds = 0,
      endsAtLabel = '',
      transitionTag = '',
      sessionEndTag = '';

  /// Whether the persistent status surface may be shown at all: the user asked
  /// for background running and the platform allows notifications.
  final bool showStatus;
  final FocusStatusStage stage;

  /// `MM:SS` remaining in the current stage, already bounded to one day.
  final String remainingClock;
  final String taskTitle;
  final String modeLabel;
  final int notificationId;
  final String payload;
  final DateTime? startedAt;

  /// The instant the current stage (preparation) ends; null when paused.
  final DateTime? endsAt;

  /// The instant the whole focus session ends (chronometer target).
  final DateTime? displayEndsAt;
  final int progressTotalSeconds;
  final int elapsedSeconds;

  /// The account-time-zone label for [endsAt], for example 「预计 09:30 进入专注」.
  final String endsAtLabel;
  final bool backgroundRunningEnabled;

  /// Android tags that let a re-shown transition or session-end notification
  /// replace the copy already on screen instead of stacking a second one.
  final String transitionTag;
  final String sessionEndTag;

  bool get hasPlan => stage != FocusStatusStage.none;
}

/// The single platform-delivery seam of the notification subsystem.
///
/// Every platform branch of the domain lives in a concrete adapter; the
/// scheduler and orchestrator only ask capability questions and hand over
/// semantic notifications. A host without notification support receives
/// [NoopNotificationDeliveryAdapter], which reports nothing is supported.
abstract interface class NotificationDeliveryAdapter {
  /// Whether this host can deliver notifications at all.
  bool get supported;

  /// Whether one-shots registered with the platform survive a process exit.
  ///
  /// When false, callers must keep their own in-process fallback timer.
  bool get schedulingReady;

  /// Whether the status surface needs an in-process one-second tick.
  bool get needsStatusTicker;

  /// Whether the foreground copy of an observed transition must be shown here.
  ///
  /// A host whose tray only mirrors what this process shows has to reflect the
  /// transition the user just reached; a host with its own OS queue only needs
  /// the fallback when that queue is unavailable.
  bool get mirrorsObservedEvents;

  /// Emits when a platform capability that changes scheduling became available
  /// (for example the user granted exact alarms in system settings).
  Stream<void> get capabilitiesChanged;

  /// Registers the click callback and any platform channels this adapter owns.
  Future<void> initialize({
    required void Function(NotificationActivation activation) onActivated,
  });

  Future<bool> notificationsAllowed();
  Future<bool> requestNotificationPermission();
  Future<bool> exactAlarmsAllowed();
  Future<bool> requestExactAlarmPermission();

  /// Ids the platform still holds for this app.
  Future<List<int>> pendingIds();

  Future<void> schedule(PactaScheduledNotification notification);

  /// Delivers immediately; adapters may skip re-alerting an already-visible
  /// notification with the same id and tag.
  Future<void> show(PactaNotification notification);

  Future<void> cancel(int id);

  /// Cancels every given id, whether pending in the OS queue or already shown.
  Future<void> cancelOwned(Set<int> ids);

  /// Renders the desired focus status surface and registers its transition
  /// events. A hidden surface removes the status and every event.
  Future<void> applyFocusStatus(
    FocusStatusSurface surface, {
    List<PactaScheduledNotification> events = const [],
  });

  /// Refreshes the status surface; called once per tick when
  /// [needsStatusTicker] is true.
  Future<void> tickStatus(FocusStatusSurface surface);

  /// Removes the ongoing status surface and its shown status notifications.
  Future<void> clearStatus();

  /// Stops in-process listeners without cancelling OS-scheduled deliveries.
  Future<void> detachForProcessExit();

  Future<void> dispose();
}

/// The adapter for hosts without notification support.
///
/// It is a real adapter, not a disabled subclass: the orchestrator keeps one
/// code path and every capability question answers "not available".
class NoopNotificationDeliveryAdapter implements NotificationDeliveryAdapter {
  const NoopNotificationDeliveryAdapter();

  @override
  bool get supported => false;

  @override
  bool get schedulingReady => false;

  @override
  bool get needsStatusTicker => false;

  @override
  bool get mirrorsObservedEvents => false;

  @override
  Stream<void> get capabilitiesChanged => const Stream.empty();

  @override
  Future<void> initialize({
    required void Function(NotificationActivation activation) onActivated,
  }) async {}

  @override
  Future<bool> notificationsAllowed() async => false;

  @override
  Future<bool> requestNotificationPermission() async => false;

  @override
  Future<bool> exactAlarmsAllowed() async => false;

  @override
  Future<bool> requestExactAlarmPermission() async => false;

  @override
  Future<List<int>> pendingIds() async => const [];

  @override
  Future<void> schedule(PactaScheduledNotification notification) async {}

  @override
  Future<void> show(PactaNotification notification) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelOwned(Set<int> ids) async {}

  @override
  Future<void> applyFocusStatus(
    FocusStatusSurface surface, {
    List<PactaScheduledNotification> events = const [],
  }) async {}

  @override
  Future<void> tickStatus(FocusStatusSurface surface) async {}

  @override
  Future<void> clearStatus() async {}

  @override
  Future<void> detachForProcessExit() async {}

  @override
  Future<void> dispose() async {}
}

enum FocusNotificationStage { preparation, active, paused }

/// The device-local status and transition times for one unfinished focus flow.
class FocusNotificationPlan {
  const FocusNotificationPlan({
    required this.flowId,
    required this.taskTitle,
    required this.modeLabel,
    required this.stage,
    required this.stageEndsAt,
    required this.focusEndsAt,
    this.appointmentId,
    this.sessionId,
    this.pausedAt,
    this.startedAt,
    this.totalSeconds,
  });

  factory FocusNotificationPlan.forAppointment(
    AppointmentPreparation appointment, {
    required String taskTitle,
  }) => FocusNotificationPlan(
    flowId: appointment.id,
    appointmentId: appointment.id,
    taskTitle: taskTitle,
    modeLabel: appointment.mode.label,
    stage: FocusNotificationStage.preparation,
    stageEndsAt: appointment.endsAt,
    focusEndsAt: appointment.endsAt.add(
      Duration(seconds: appointment.durationSeconds),
    ),
    startedAt: appointment.startedAt,
    // 进度分母取准备窗口本身：显式存过的准备时长优先，旧记录退回起止时刻。
    totalSeconds: appointment.effectivePreparationSeconds,
  );

  factory FocusNotificationPlan.forSession(
    FocusSession session, {
    required String taskTitle,
  }) => FocusNotificationPlan(
    flowId: session.id,
    appointmentId: session.appointmentId,
    sessionId: session.id,
    taskTitle: taskTitle,
    modeLabel: session.mode.label,
    stage: session.isPaused
        ? FocusNotificationStage.paused
        : FocusNotificationStage.active,
    stageEndsAt: session.isPaused ? null : session.endsAt,
    focusEndsAt: session.endsAt,
    pausedAt: session.isPaused ? session.pausedAt : null,
    startedAt: session.startedAt,
    totalSeconds: session.durationSeconds,
  );

  final String flowId;
  final String? appointmentId;
  final String? sessionId;
  final DateTime? pausedAt;
  final String taskTitle;
  final String modeLabel;
  final FocusNotificationStage stage;
  final DateTime? stageEndsAt;
  final DateTime focusEndsAt;

  /// 本段计时的起点；旧调用方不传时进度条退化为不确定进度。
  final DateTime? startedAt;

  /// 本段计时的总秒数；[startedAt] 缺失或非正时由起止时刻推导。
  final int? totalSeconds;

  String get notificationPayload => appointmentId == null
      ? 'session:$sessionId'
      : 'appointment:$appointmentId';

  bool get isPaused => stage == FocusNotificationStage.paused;
  bool get isPreparing => stage == FocusNotificationStage.preparation;

  /// 进度条分母：排程给出的总秒数优先，缺失时退回起止时刻差，最后兜底 1。
  int get progressTotalSeconds {
    final supplied = totalSeconds;
    if (supplied != null && supplied > 0) return supplied;
    final start = startedAt;
    if (start == null) return 1;
    final derived = focusEndsAt.difference(start).inSeconds;
    return derived > 0 ? derived : 1;
  }

  /// 已经过去的秒数；暂停时冻结在暂停时刻，进度条不会自己往前爬。
  ///
  /// 恢复后的会话把 [focusEndsAt] 整体向后平移了暂停时长，直接拿
  /// [startedAt] 相减会把暂停的时间也算成"专注过"，进度条一次跳满。改为
  /// 用分母减去剩余时间反推，暂停只体现为结束时刻后移，不再污染进度。
  int elapsedSecondsAt(DateTime now) {
    final start = startedAt;
    if (start == null) return 0;
    if (isPaused) {
      final frozen = pausedAt ?? now;
      return frozen.difference(start).inSeconds.clamp(0, progressTotalSeconds);
    }
    final targetEnd = isPreparing ? (stageEndsAt ?? focusEndsAt) : focusEndsAt;
    final remaining = targetEnd.difference(now).inSeconds;
    return (progressTotalSeconds - remaining).clamp(0, progressTotalSeconds);
  }

  int remainingSecondsAt(DateTime now) {
    final reference = isPaused ? pausedAt ?? now : now;
    return focusEndsAt.difference(reference).inSeconds.clamp(0, 24 * 60 * 60);
  }
}
