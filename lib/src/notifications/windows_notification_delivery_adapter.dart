import 'dart:async';

import 'package:flutter/services.dart';

import 'notification_delivery.dart';
import 'windows_notification_adapter.dart';

/// The Windows delivery adapter over the runner's tray and OS-scheduled queue.
///
/// Ordinary reminders and focus transitions are registered with the OS
/// scheduler so they survive a normal process exit; the tray channel stays the
/// in-process countdown surface only. When the OS registration is refused the
/// adapter keeps the tray countdown and reports [schedulingReady] false, so the
/// orchestrator arms its own fallback timers.
class WindowsNotificationDeliveryAdapter
    implements NotificationDeliveryAdapter {
  WindowsNotificationDeliveryAdapter({MethodChannel? channel, this.scheduler})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.pacta/focus_status';

  final MethodChannel _channel;

  /// Test fixture at the Windows OS-notification seam; production resolves the
  /// runner adapter lazily.
  final WindowsNotificationAdapter? scheduler;

  WindowsNotificationAdapter? _resolvedScheduler;
  bool _schedulerInitialized = false;
  bool _osReady = false;
  bool _backgroundRunningEnabled = false;
  bool _statusActive = false;
  void Function(NotificationActivation activation)? _onActivated;

  /// The focus event registrations the current plan owns, keyed by id, so an
  /// unchanged plan keeps them instead of stacking duplicates every sync.
  final Map<int, String> _focusEventRegistrations = {};

  @override
  bool get supported => true;

  @override
  bool get schedulingReady => _osReady;

  @override
  bool get needsStatusTicker => true;

  @override
  bool get mirrorsObservedEvents => false;

  @override
  Stream<void> get capabilitiesChanged => const Stream.empty();

  @override
  Future<void> initialize({
    required void Function(NotificationActivation activation) onActivated,
  }) async {
    _onActivated = onActivated;
    // The Windows tray sends the payload back when its reminder is clicked.
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'notificationClicked') return null;
      final payload = call.arguments;
      if (payload is! String || payload.isEmpty) return null;
      _onActivated?.call(NotificationActivation(payload: payload));
      return null;
    });
    await _prepareScheduler();
  }

  /// Registers this app's OS queue once and reports whether the OS accepted it.
  Future<WindowsNotificationAdapter?> _prepareScheduler() async {
    if (!_schedulerInitialized) {
      _schedulerInitialized = true;
      final adapter =
          scheduler ??
          (_resolvedScheduler = RunnerWindowsNotificationAdapter());
      try {
        _osReady = await adapter.initialize(
          onResponse: (response) {
            final payload = response.payload;
            if (payload == null || payload.isEmpty) return;
            _onActivated?.call(
              NotificationActivation(id: response.id, payload: payload),
            );
          },
        );
      } catch (_) {
        // Hosts without the native plugin (unit tests, unsupported builds)
        // keep the tray channel; ordinary reminders stay unregistered there.
        _osReady = false;
      }
    }
    return _osReady ? (scheduler ?? _resolvedScheduler) : null;
  }

  @override
  Future<bool> notificationsAllowed() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> exactAlarmsAllowed() async => true;

  @override
  Future<bool> requestExactAlarmPermission() async => true;

  @override
  Future<List<int>> pendingIds() async {
    final adapter = await _prepareScheduler();
    if (adapter == null) return const [];
    try {
      return await adapter.pendingIds();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> schedule(PactaScheduledNotification notification) async {
    final adapter = await _prepareScheduler();
    if (adapter == null) return;
    try {
      await adapter.schedule(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        at: notification.at,
        payload: notification.payload,
      );
    } catch (_) {
      // A refused registration leaves the in-process tray intact.
    }
  }

  @override
  Future<void> show(PactaNotification notification) => _showTrayNotification(
    title: notification.title,
    body: notification.body,
    payload: notification.payload,
  );

  @override
  Future<void> cancel(int id) async {
    final adapter = await _prepareScheduler();
    if (adapter == null) return;
    try {
      await adapter.cancel(id);
    } catch (_) {
      // Cancelling an id the OS no longer holds is not a state change.
    }
  }

  @override
  Future<void> cancelOwned(Set<int> ids) async {
    for (final id in ids) {
      await cancel(id);
    }
    await clearStatus();
  }

  @override
  Future<void> applyFocusStatus(
    FocusStatusSurface surface, {
    List<PactaScheduledNotification> events = const [],
  }) async {
    _backgroundRunningEnabled = surface.backgroundRunningEnabled;
    await _channel.invokeMethod<void>(
      'setBackgroundRunningEnabled',
      surface.backgroundRunningEnabled,
    );
    await _syncFocusEvents(events);
    if (!surface.showStatus || !surface.hasPlan) {
      _statusActive = false;
      await _channel.invokeMethod<void>('clearStatus');
      return;
    }
    _statusActive = true;
    await tickStatus(surface);
  }

  /// Registers exactly the transitions the current plan needs and cancels the
  /// rest. Delivery must not depend on this process, so an unchanged pending
  /// registration is not re-added.
  Future<void> _syncFocusEvents(List<PactaScheduledNotification> events) async {
    final adapter = await _prepareScheduler();
    if (adapter == null) return;
    final desired = {for (final event in events) event.id: event};
    final candidates = {
      FocusNotificationIds.appointmentTransition,
      FocusNotificationIds.sessionEnd,
      ...desired.keys,
    };
    for (final id in candidates) {
      final target = desired[id];
      final next = target == null ? null : _registrationKey(target);
      final known = _focusEventRegistrations[id];
      if (next == null) {
        if (known != null) {
          _focusEventRegistrations.remove(id);
          await adapter.cancel(id);
        }
        continue;
      }
      if (known == next) continue;
      _focusEventRegistrations.remove(id);
      await adapter.schedule(
        id: target!.id,
        title: target.title,
        body: target.body,
        at: target.at,
        payload: target.payload,
      );
      _focusEventRegistrations[id] = next;
    }
  }

  @override
  Future<void> tickStatus(FocusStatusSurface surface) async {
    if (!_statusActive) return;
    final status = switch (surface.stage) {
      FocusStatusStage.paused =>
        '专注已暂停（${surface.remainingClock}）- ${surface.taskTitle}',
      FocusStatusStage.preparation =>
        '预约准备中（${surface.remainingClock}）- ${surface.taskTitle}',
      FocusStatusStage.active =>
        '专注中（${surface.remainingClock}）- ${surface.taskTitle}',
      FocusStatusStage.none => '',
    };
    if (status.isEmpty) return;
    await _channel.invokeMethod<void>('updateStatus', {
      'text': status,
      'active': _backgroundRunningEnabled,
    });
  }

  @override
  Future<void> clearStatus() async {
    _statusActive = false;
    await _channel.invokeMethod<void>('clearStatus');
  }

  @override
  Future<void> detachForProcessExit() async {
    _channel.setMethodCallHandler(null);
  }

  @override
  Future<void> dispose() async {
    await detachForProcessExit();
    await _resolvedScheduler?.dispose();
  }

  /// Full-content identity of one OS registration; any change re-registers.
  String _registrationKey(PactaScheduledNotification event) =>
      '${event.id}:${event.at.toUtc().microsecondsSinceEpoch}:'
      '${event.title}:${event.body}:${event.payload}:${event.detailTag ?? ''}';

  Future<void> _showTrayNotification({
    required String title,
    required String body,
    String? payload,
  }) => _channel.invokeMethod<void>('showNotification', {
    'title': title,
    'body': body,
    'payload': ?payload,
  });
}
