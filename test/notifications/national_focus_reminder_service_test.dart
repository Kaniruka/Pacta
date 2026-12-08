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
    'a due National Focus reminder is sent once and remains sent after restart',
    () async {
      final fake = FakeNotificationDeliveryAdapter(schedulingReady: false);
      var now = DateTime.utc(2026, 9, 26, 14, 5);
      final preferences = await SharedPreferences.getInstance();
      final store = FocusDevicePreferencesStore(preferences);
      await store.save(
        const FocusDevicePreferences(
          notificationsEnabled: false,
          backgroundRunningEnabled: false,
        ),
      );
      final firstService = FocusNotificationService(
        preferencesStore: store,
        deliveryAdapter: fake,
        now: () => now,
      );
      addTearDown(() async {
        await firstService.clear();
        await firstService.dispose();
      });

      await firstService.syncNationalFocusReminder(
        hasPendingConfirmations: true,
      );
      await firstService.syncNationalFocusReminder(
        hasPendingConfirmations: true,
      );

      expect(fake.shown, hasLength(1));
      expect(fake.shown.single.title, '国策待确认');

      final restoredService = FocusNotificationService(
        preferencesStore: store,
        deliveryAdapter: fake,
        now: () => now,
      );
      addTearDown(() async {
        await restoredService.clear();
        await restoredService.dispose();
      });
      await restoredService.syncNationalFocusReminder(
        hasPendingConfirmations: true,
      );

      expect(fake.shown, hasLength(1));
    },
  );

  test('a pending reminder waits until an active flow ends', () async {
    final fake = FakeNotificationDeliveryAdapter(schedulingReady: false);
    var now = DateTime.utc(2026, 9, 26, 13, 59);
    final preferences = await SharedPreferences.getInstance();
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(preferences),
      deliveryAdapter: fake,
      now: () => now,
    );
    addTearDown(() async {
      await service.clear();
      await service.dispose();
    });

    await service.syncNationalFocusReminder(hasPendingConfirmations: true);
    await service.sync(
      session: _activeSession(DateTime.utc(2026, 9, 26, 15)),
      taskTitle: 'Write a report',
    );
    await service.syncNationalFocusReminder(hasPendingConfirmations: true);
    now = DateTime.utc(2026, 9, 26, 14, 5);
    await service.sync(
      session: _activeSession(DateTime.utc(2026, 9, 26, 15)),
      taskTitle: 'Write a report',
    );
    expect(fake.shown, isEmpty);

    now = DateTime.utc(2026, 9, 26, 15);
    await service.sync(taskTitle: '当前任务');
    expect(fake.shown, hasLength(1));
  });

  test('confirming every pending node cancels a waiting reminder', () async {
    final fake = FakeNotificationDeliveryAdapter(schedulingReady: false);
    var now = DateTime.utc(2026, 9, 26, 13, 59);
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(
        await SharedPreferences.getInstance(),
      ),
      deliveryAdapter: fake,
      now: () => now,
    );
    addTearDown(() async {
      await service.clear();
      await service.dispose();
    });

    await service.syncNationalFocusReminder(hasPendingConfirmations: true);
    await service.syncNationalFocusReminder(hasPendingConfirmations: false);
    now = DateTime.utc(2026, 9, 26, 14, 5);
    await service.syncNationalFocusReminder(hasPendingConfirmations: false);

    expect(fake.shown, isEmpty);
  });
}

FocusSession _activeSession(DateTime endsAt) => FocusSession(
  id: 'session-1',
  taskId: 'task-1',
  mode: FocusChainMode.regular,
  durationSeconds: 30 * 60,
  startedAt: endsAt.subtract(const Duration(minutes: 30)),
  endsAt: endsAt,
  status: FocusSessionStatus.active,
  completedAt: null,
  effectiveSeconds: 0,
);
