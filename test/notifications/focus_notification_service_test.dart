import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/notifications/focus_device_preferences.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_notification_delivery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'automatic appointment handoff and session end notify only once',
    () async {
      final fake = FakeNotificationDeliveryAdapter(schedulingReady: false);
      final preferences = await SharedPreferences.getInstance();
      final service = FocusNotificationService(
        preferencesStore: FocusDevicePreferencesStore(preferences),
        deliveryAdapter: fake,
      );
      addTearDown(() async {
        await service.clear();
        await service.dispose();
      });

      await service.updatePreferences(
        const FocusDevicePreferences(
          notificationsEnabled: true,
          backgroundRunningEnabled: true,
        ),
      );

      final now = DateTime.now();
      final appointment = AppointmentPreparation(
        id: 'appointment-1',
        taskId: 'task-1',
        mode: FocusChainMode.regular,
        durationSeconds: 600,
        startedAt: now,
        endsAt: now.add(const Duration(minutes: 10)),
        status: AppointmentPreparationStatus.active,
        settledAt: null,
        updatedAt: now,
      );
      await service.sync(appointment: appointment, taskTitle: 'Write a report');

      final session = FocusSession(
        id: 'session-1',
        appointmentId: appointment.id,
        taskId: appointment.taskId,
        mode: appointment.mode,
        durationSeconds: appointment.durationSeconds,
        startedAt: appointment.endsAt,
        endsAt: appointment.endsAt.add(
          Duration(seconds: appointment.durationSeconds),
        ),
        status: FocusSessionStatus.active,
        completedAt: null,
        effectiveSeconds: 0,
      );
      await service.sync(session: session, taskTitle: 'Write a report');
      await service.appointmentEnteredFocus(
        appointmentId: appointment.id,
        taskTitle: 'Write a report',
      );
      await service.sessionEnded(
        sessionId: session.id,
        appointmentId: appointment.id,
        taskTitle: 'Write a report',
        status: FocusSessionStatus.completed,
      );
      await service.sessionEnded(
        sessionId: session.id,
        appointmentId: appointment.id,
        taskTitle: 'Write a report',
        status: FocusSessionStatus.completed,
      );

      expect(fake.shown, hasLength(2));
      expect(fake.shown[0].title, '已进入专注');
      expect(fake.shown[1].title, '专注已完成');
    },
  );

  test('opening a scheduled event does not show it again after sync', () async {
    final fake = FakeNotificationDeliveryAdapter(schedulingReady: false);
    final preferences = await SharedPreferences.getInstance();
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(preferences),
      deliveryAdapter: fake,
    );
    addTearDown(() async {
      await service.clear();
      await service.dispose();
    });
    await service.updatePreferences(
      const FocusDevicePreferences(
        notificationsEnabled: true,
        backgroundRunningEnabled: true,
      ),
    );

    service.handleNotificationResponse(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 2202,
        payload: 'appointment:appointment-tapped',
      ),
    );
    expect(service.takePendingOpenRequest(), 'appointment:appointment-tapped');
    await service.appointmentEnteredFocus(
      appointmentId: 'appointment-tapped',
      taskTitle: 'Tapped appointment',
    );

    service.handleNotificationResponse(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 2203,
        payload: 'appointment:appointment-tapped',
      ),
    );
    expect(service.takePendingOpenRequest(), 'appointment:appointment-tapped');
    await service.sessionEnded(
      sessionId: 'session-tapped',
      appointmentId: 'appointment-tapped',
      taskTitle: 'Tapped appointment',
      status: FocusSessionStatus.completed,
    );

    service.handleNotificationResponse(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 2203,
        payload: 'session:session-without-appointment',
      ),
    );
    await service.sessionEnded(
      sessionId: 'session-without-appointment',
      taskTitle: 'Standalone session',
      status: FocusSessionStatus.completed,
    );

    expect(fake.shown, isEmpty);
  });
}
