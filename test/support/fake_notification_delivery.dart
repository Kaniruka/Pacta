import 'dart:async';

import 'package:pacta/src/notifications/notification_delivery.dart';

class ScheduledNotificationRecord {
  const ScheduledNotificationRecord({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.payload,
    this.timeZoneId,
    this.exact = false,
    this.repeatDaily = false,
  });

  final int id;
  final PactaNotificationKind kind;
  final String title;
  final String body;
  final DateTime at;
  final String? payload;
  final String? timeZoneId;
  final bool exact;
  final bool repeatDaily;
}

class ShownNotificationRecord {
  const ShownNotificationRecord({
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
  final String? tag;
}

/// Fake at the platform-delivery seam: it mimics what an OS queue and tray
/// would report, so tests observe scheduling behavior, never adapter internals.
///
/// The default is an OS-scheduled host ([schedulingReady] true). Set
/// `schedulingReady: false` to model a host whose reminders must fall back to
/// in-process timers.
class FakeNotificationDeliveryAdapter implements NotificationDeliveryAdapter {
  FakeNotificationDeliveryAdapter({
    this.supported = true,
    this.schedulingReady = true,
    this.needsStatusTicker = false,
    this.mirrorsObservedEvents = false,
    Iterable<int> pending = const [],
    this.onShow,
  }) : _pending = {...pending};

  /// Observes tray deliveries as the arguments a native notification would
  /// carry: `{title, body, payload}`.
  final void Function(Map<Object?, Object?> notification)? onShow;

  @override
  final bool supported;

  @override
  bool schedulingReady;

  @override
  final bool needsStatusTicker;

  @override
  final bool mirrorsObservedEvents;

  final Set<int> _pending;
  final Map<int, ScheduledNotificationRecord> scheduled = {};
  final List<ScheduledNotificationRecord> scheduleCalls = [];
  final List<ShownNotificationRecord> shown = [];
  final List<int> cancelled = [];
  final List<FocusStatusSurface> statuses = [];
  final List<FocusStatusSurface> ticks = [];
  int clearStatusCalls = 0;
  bool initialized = false;
  bool detached = false;

  /// Capability verdicts a test controls directly.
  bool notificationsPermitted = true;
  bool exactPermitted = true;
  int permissionRequests = 0;

  /// Blocks the next platform registration to expose async races.
  Future<void> Function()? beforeSchedule;
  Future<void> Function()? beforePending;

  void Function(NotificationActivation activation)? onActivated;

  final _capabilities = StreamController<void>.broadcast();

  /// Pre-loads ids the previous process left in the OS queue.
  void satisfyPending(Iterable<int> ids) => _pending.addAll(ids);

  /// Models the OS dropping a registration without the app's knowledge (a
  /// process-exit delivery or a system purge).
  void drop(int id) {
    scheduled.remove(id);
    _pending.remove(id);
  }

  Iterable<ScheduledNotificationRecord> scheduledOfKind(
    PactaNotificationKind kind,
  ) => scheduled.values.where((item) => item.kind == kind);

  @override
  Stream<void> get capabilitiesChanged => _capabilities.stream;

  void emitCapabilityChanged() => _capabilities.add(null);

  void activate(NotificationActivation activation) =>
      onActivated?.call(activation);

  @override
  Future<void> initialize({
    required void Function(NotificationActivation activation) onActivated,
  }) async {
    initialized = true;
    this.onActivated = onActivated;
  }

  @override
  Future<bool> notificationsAllowed() async => notificationsPermitted;

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequests++;
    return notificationsPermitted;
  }

  @override
  Future<bool> exactAlarmsAllowed() async => exactPermitted;

  @override
  Future<bool> requestExactAlarmPermission() async => exactPermitted;

  @override
  Future<List<int>> pendingIds() async {
    await beforePending?.call();
    return _pending.toList();
  }

  @override
  Future<void> schedule(PactaScheduledNotification notification) async {
    await beforeSchedule?.call();
    _pending.remove(notification.id);
    scheduleCalls.add(
      ScheduledNotificationRecord(
        id: notification.id,
        kind: notification.kind,
        title: notification.title,
        body: notification.body,
        at: notification.at,
        payload: notification.payload,
        timeZoneId: notification.timeZoneId,
        exact: notification.exact,
        repeatDaily: notification.repeatDaily,
      ),
    );
    scheduled[notification.id] = scheduleCalls.last;
    _pending.add(notification.id);
  }

  @override
  Future<void> show(PactaNotification notification) async {
    onShow?.call({
      'title': notification.title,
      'body': notification.body,
      if (notification.payload != null) 'payload': notification.payload,
    });
    shown.add(
      ShownNotificationRecord(
        id: notification.id,
        kind: notification.kind,
        title: notification.title,
        body: notification.body,
        payload: notification.payload,
        tag: notification.tag,
      ),
    );
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
    _pending.remove(id);
  }

  @override
  Future<void> cancelOwned(Set<int> ids) async {
    cancelled.addAll(ids);
    for (final id in ids) {
      scheduled.remove(id);
      _pending.remove(id);
    }
  }

  @override
  Future<void> applyFocusStatus(
    FocusStatusSurface surface, {
    List<PactaScheduledNotification> events = const [],
  }) async {
    statuses.add(surface);
    for (final event in events) {
      await schedule(event);
    }
  }

  @override
  Future<void> tickStatus(FocusStatusSurface surface) async {
    ticks.add(surface);
  }

  @override
  Future<void> clearStatus() async {
    clearStatusCalls++;
  }

  @override
  Future<void> detachForProcessExit() async {
    detached = true;
  }

  @override
  Future<void> dispose() async {
    unawaited(_capabilities.close());
  }
}
