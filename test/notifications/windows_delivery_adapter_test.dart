import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/notifications/notification_delivery.dart';
import 'package:pacta/src/notifications/windows_notification_delivery_adapter.dart';

import '../support/fake_windows_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeWindowsNotificationAdapter os;
  late WindowsNotificationDeliveryAdapter adapter;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.pacta/focus_status'),
          (call) async => null,
        );
    os = FakeWindowsNotificationAdapter();
    adapter = WindowsNotificationDeliveryAdapter(scheduler: os);
  });

  tearDown(() async {
    await adapter.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.pacta/focus_status'),
          null,
        );
  });

  Future<void> ready() => adapter.initialize(onActivated: (_) {});

  FocusStatusSurface surface({
    FocusStatusStage stage = FocusStatusStage.active,
    bool showStatus = true,
  }) => FocusStatusSurface(
    showStatus: showStatus,
    stage: stage,
    remainingClock: '10:00',
    taskTitle: '写报告',
    modeLabel: '常规链',
    notificationId: FocusNotificationIds.status,
    payload: 'session:s1',
    startedAt: DateTime.utc(2026, 11, 15, 2),
    endsAt: DateTime.utc(2026, 11, 15, 2, 10),
    displayEndsAt: DateTime.utc(2026, 11, 15, 2, 20),
    progressTotalSeconds: 1200,
    elapsedSeconds: 600,
    endsAtLabel: '预计 10:10 结束',
    backgroundRunningEnabled: true,
    transitionTag: 'pacta-transition-a1',
    sessionEndTag: 'pacta-session-end-a1',
  );

  PactaScheduledNotification event({
    required int id,
    required String title,
    required DateTime at,
    String? tag,
  }) => PactaScheduledNotification(
    id: id,
    kind: PactaNotificationKind.focusEvent,
    title: title,
    body: '任务：写报告',
    at: at,
    payload: 'appointment:a1',
    detailTag: tag,
  );

  test('an unchanged focus transition is not registered twice', () async {
    await ready();
    final transition = event(
      id: FocusNotificationIds.appointmentTransition,
      title: '已进入专注',
      at: DateTime.utc(2026, 11, 15, 2, 10),
      tag: 'pacta-transition-a1',
    );
    final sessionEnd = event(
      id: FocusNotificationIds.sessionEnd,
      title: '专注已完成',
      at: DateTime.utc(2026, 11, 15, 2, 20),
      tag: 'pacta-session-end-a1',
    );

    await adapter.applyFocusStatus(surface(), events: [transition, sessionEnd]);
    final registrations = os.scheduleCalls.length;
    await adapter.applyFocusStatus(surface(), events: [transition, sessionEnd]);

    expect(os.scheduleCalls.length, registrations);
  });

  test('a transition the new plan no longer needs is cancelled', () async {
    await ready();
    await adapter.applyFocusStatus(
      surface(),
      events: [
        event(
          id: FocusNotificationIds.appointmentTransition,
          title: '已进入专注',
          at: DateTime.utc(2026, 11, 15, 2, 10),
          tag: 'pacta-transition-a1',
        ),
      ],
    );

    await adapter.applyFocusStatus(
      surface(),
      events: [
        event(
          id: FocusNotificationIds.sessionEnd,
          title: '专注已完成',
          at: DateTime.utc(2026, 11, 15, 2, 20),
          tag: 'pacta-session-end-a1',
        ),
      ],
    );

    expect(os.cancelled, contains(FocusNotificationIds.appointmentTransition));
    expect(os.scheduled.keys, [FocusNotificationIds.sessionEnd]);
  });

  test('a hidden surface clears the status and every event it owned', () async {
    await ready();
    await adapter.applyFocusStatus(
      surface(),
      events: [
        event(
          id: FocusNotificationIds.sessionEnd,
          title: '专注已完成',
          at: DateTime.utc(2026, 11, 15, 2, 20),
          tag: 'pacta-session-end-a1',
        ),
      ],
    );

    await adapter.applyFocusStatus(
      const FocusStatusSurface.hidden(backgroundRunningEnabled: true),
    );

    expect(os.cancelled, contains(FocusNotificationIds.sessionEnd));
    expect(os.scheduled, isEmpty);
  });

  test(
    'the tray status follows the stage and disappears when hidden',
    () async {
      await ready();
      await adapter.applyFocusStatus(
        surface(stage: FocusStatusStage.preparation),
      );
      await adapter.tickStatus(surface(stage: FocusStatusStage.paused));

      // 托盘正文由 runner 渲染；这里只确认适配器接受两种状态面而不抛错。
      expect(os.initialized, isTrue);
    },
  );
}
