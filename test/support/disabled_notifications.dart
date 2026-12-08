import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/notifications/focus_device_preferences.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:pacta/src/notifications/notification_delivery.dart';
import 'package:pacta/src/notifications/schedule_reminder_plan.dart';
import 'package:pacta/src/schedules/schedule_models.dart';

/// A real [FocusNotificationService] that never touches the platform.
///
/// The delivery seam is the Noop adapter; the user's stored settings still
/// resolve normally (so a host that remembers "notifications off" reports
/// off), while the permission and mutating entry points stay inert.
class DisabledFocusNotificationService extends FocusNotificationService {
  DisabledFocusNotificationService()
    : super(deliveryAdapter: const NoopNotificationDeliveryAdapter());

  @override
  Future<void> initialize() async {}

  @override
  Future<FocusDevicePreferences> getPreferences() async =>
      const FocusDevicePreferences(
        notificationsEnabled: false,
        backgroundRunningEnabled: false,
        nationalFocusReminderEnabled: false,
      );

  @override
  Future<void> updatePreferences(FocusDevicePreferences preferences) async {}

  @override
  Future<bool> notificationsAllowed() async => false;

  @override
  Future<bool> requestNotificationPermission() async => false;

  @override
  Future<bool> exactAlarmsAllowed() async => false;

  @override
  Future<bool> requestExactAlarmPermission() async => false;

  @override
  Future<void> setUserId(String? userId) async {}

  @override
  Future<void> releaseUser(String? userId) async {}

  @override
  Future<bool> ensureNotificationPermissionForUse({
    bool forScheduleReminder = false,
  }) async => false;

  @override
  Future<void> reconcileSchedulesNow() async {}

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openAppSettings() async {}

  @override
  String? takePendingOpenRequest() => null;

  @override
  Future<void> sync({
    AppointmentPreparation? appointment,
    FocusSession? session,
    required String taskTitle,
  }) async {}

  @override
  Future<void> syncNationalFocusReminder({
    required bool hasPendingConfirmations,
  }) async {}

  @override
  Future<void> appointmentEnteredFocus({
    required String appointmentId,
    required String taskTitle,
  }) async {}

  @override
  Future<void> sessionEnded({
    required String sessionId,
    String? appointmentId,
    required String taskTitle,
    required FocusSessionStatus status,
  }) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<void> syncScheduleReminders({
    required List<Schedule> schedules,
    required String timeZoneId,
  }) async {}

  @override
  ScheduleReminderRequest? takePendingScheduleRequest() => null;

  @override
  Future<void> detachForProcessExit() async {}

  @override
  Future<void> dispose() async {}
}

/// Test probe that records focus-flow sync calls at the service surface.
class RecordingFocusNotificationService
    extends DisabledFocusNotificationService {
  int syncCalls = 0;
  int sessionEndedCalls = 0;

  @override
  Future<void> sync({
    AppointmentPreparation? appointment,
    FocusSession? session,
    required String taskTitle,
  }) async {
    syncCalls++;
  }

  @override
  Future<void> sessionEnded({
    required String sessionId,
    String? appointmentId,
    required String taskTitle,
    required FocusSessionStatus status,
  }) async {
    sessionEndedCalls++;
  }
}

/// Test probe that emits a notification tap through the real click route.
class NotificationTapProbe extends DisabledFocusNotificationService {
  void tap(String payload) => handleNotificationResponse(
    NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      id: 2206,
      payload: payload,
    ),
  );
}

/// A service whose focus-flow sync blocks until [release] completes.
class DelayedCleanupNotificationService
    extends DisabledFocusNotificationService {
  bool armed = false;
  final release = Completer<void>();

  @override
  Future<void> sync({
    AppointmentPreparation? appointment,
    FocusSession? session,
    required String taskTitle,
  }) async {
    if (armed && appointment == null && session == null) await release.future;
  }
}

/// A service that records owner releases and focus-reminder sync submissions.
class RecordingNotificationLifecycleService
    extends DisabledFocusNotificationService {
  final releasedUserIds = <String?>[];
  bool? pendingConfirmations;
  List<Schedule>? schedules;
  String? timeZoneId;

  @override
  Future<void> releaseUser(String? userId) async {
    releasedUserIds.add(userId);
  }

  @override
  Future<void> syncNationalFocusReminder({
    required bool hasPendingConfirmations,
  }) async {
    pendingConfirmations = hasPendingConfirmations;
  }

  @override
  Future<void> syncScheduleReminders({
    required List<Schedule> schedules,
    required String timeZoneId,
  }) async {
    this.schedules = schedules;
    this.timeZoneId = timeZoneId;
  }
}

/// A service that records owner binding calls.
class OwnerTrackingNotificationService
    extends DisabledFocusNotificationService {
  final setUserIdCalls = <String?>[];
  final releaseUserCalls = <String?>[];

  @override
  Future<void> setUserId(String? userId) async {
    setUserIdCalls.add(userId);
  }

  @override
  Future<void> releaseUser(String? userId) async {
    releaseUserCalls.add(userId);
  }
}
