import 'dart:async';

import 'notification_delivery.dart';
import 'schedule_reminder_plan.dart';

/// Routes notification clicks and dismissals to the focus flow or Plan.
///
/// The adapter reports every platform activation here; this router keeps the
/// two request channels (focus flow and ordinary schedule reminders), the
/// cold-start pending slot, and the one-shot event bookkeeping that suppresses
/// duplicate transition notifications.
class NotificationActivationRouter {
  NotificationActivationRouter();

  /// 下载完成通知的负载：点击表示「安装已校验的更新」。
  static const String updateReadyPayload = 'update-ready';

  final _openFlowRequests = StreamController<String>.broadcast();
  final _openScheduleRequests =
      StreamController<ScheduleReminderRequest>.broadcast();
  final _updateReadyRequests = StreamController<void>.broadcast();

  final Set<String> _notifiedAppointmentTransitions = {};
  final Set<String> _notifiedSessionEnds = {};
  final Set<String> _acknowledgedSessionEndKeys = {};

  String? _pendingOpenRequest;
  ScheduleReminderRequest? _pendingScheduleRequest;

  Stream<String> get openFlowRequests => _openFlowRequests.stream;

  /// Clicks on ordinary schedule reminders.
  ///
  /// They stay separate from [openFlowRequests]: a reminder is not a focus
  /// commitment, so the Plan destination owns the follow-up navigation.
  Stream<ScheduleReminderRequest> get openScheduleRequests =>
      _openScheduleRequests.stream;

  /// 点击「下载完成」通知：请求安装已校验的更新包。
  Stream<void> get updateReadyRequests => _updateReadyRequests.stream;

  String? takePendingOpenRequest() {
    final request = _pendingOpenRequest;
    _pendingOpenRequest = null;
    return request;
  }

  ScheduleReminderRequest? takePendingScheduleRequest() {
    final request = _pendingScheduleRequest;
    _pendingScheduleRequest = null;
    return request;
  }

  /// Drops a cold-start schedule request that belongs to another account.
  void dropPendingScheduleRequestUnlessOwner(String? userId) {
    final pending = _pendingScheduleRequest;
    if (pending != null && pending.ownerId != userId) {
      _pendingScheduleRequest = null;
    }
  }

  /// Whether this appointment transition was already reported.
  bool markAppointmentTransitionNotified(String appointmentId) =>
      _notifiedAppointmentTransitions.add(appointmentId);

  void unmarkAppointmentTransition(String appointmentId) {
    _notifiedAppointmentTransitions.remove(appointmentId);
  }

  /// Whether this session-end event was already reported.
  bool markSessionEndNotified(String sessionId) =>
      _notifiedSessionEnds.add(sessionId);

  void unmarkSessionEnd(String sessionId) {
    _notifiedSessionEnds.remove(sessionId);
  }

  /// Consumes a dismissal that already acknowledged this session end.
  bool takeSessionEndAcknowledged(String key) =>
      _acknowledgedSessionEndKeys.remove(key);

  void acknowledgeSessionEndEvent(String key) {
    _acknowledgedSessionEndKeys.add(key);
  }

  void route(NotificationActivation activation) {
    if (!activation.dismissed) {
      final payload = activation.payload;
      if (activation.id == FocusNotificationIds.appointmentTransition &&
          payload?.startsWith('appointment:') == true) {
        _notifiedAppointmentTransitions.add(payload!.substring(12));
      } else if (activation.id == FocusNotificationIds.sessionEnd &&
          payload != null) {
        final eventKey = _eventKeyFromPayload(payload);
        if (eventKey != null) _acknowledgedSessionEndKeys.add(eventKey);
      }
    }
    final payload = activation.payload;
    if (payload == null || payload.isEmpty) return;
    // 只响应点击：划掉/关闭通知不触发安装。
    if (!activation.dismissed &&
        payload == NotificationActivationRouter.updateReadyPayload) {
      _updateReadyRequests.add(null);
      return;
    }
    final scheduleRequest = ScheduleReminderRequest.tryParse(payload);
    if (scheduleRequest != null) {
      _pendingScheduleRequest = scheduleRequest;
      _openScheduleRequests.add(scheduleRequest);
      return;
    }
    _pendingOpenRequest = payload;
    _openFlowRequests.add(payload);
  }

  /// Maps a notification response (tap or dismissal) into a route.
  void handleNotificationResponse({
    required int? id,
    required String? payload,
    required bool dismissed,
  }) => route(
    NotificationActivation(id: id, payload: payload, dismissed: dismissed),
  );

  Future<void> dispose() async {
    await _openFlowRequests.close();
    await _openScheduleRequests.close();
    await _updateReadyRequests.close();
  }

  static String? _eventKeyFromPayload(String payload) {
    if (ScheduleReminderRequest.tryParse(payload) != null) return null;
    if (payload.startsWith('appointment:')) return payload.substring(12);
    if (payload.startsWith('session:')) return payload.substring(8);
    return null;
  }
}
