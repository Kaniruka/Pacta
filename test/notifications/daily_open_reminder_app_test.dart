import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/app/pacta_destinations.dart';
import 'package:pacta/src/app/pacta_floating_nav_bar.dart';
import 'package:pacta/src/notifications/focus_device_preferences.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_notification_delivery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          null,
        );
  });

  testWidgets('opening the daily reminder returns to the board', (
    tester,
  ) async {
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(
        await SharedPreferences.getInstance(),
      ),
      deliveryAdapter: FakeNotificationDeliveryAdapter(),
      localTimeZone: () async => 'Asia/Shanghai',
      // Reminder timers stay outside the widget-test fake zone.
      reminderTimers: (delay, callback) =>
          Zone.root.createTimer(delay, callback),
    );

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = 'issue95-user',
        focusNotificationService: service,
      ),
    );
    await _pumpFrames(tester);
    expect(find.byType(AppShell), findsOneWidget);
    expect(_selectedDestination(tester), 0);

    // 国策树现在是践行内部的视图：先落到践行，再点内部切换器。
    await tester.tap(
      find.descendant(
        of: find.byType(PactaFloatingNavBar),
        matching: find.text('践行'),
      ),
    );
    await _pumpFrames(tester);
    await tester.tap(find.byKey(const ValueKey('practice-switcher-tree')));
    await _pumpFrames(tester);
    expect(_selectedDestination(tester), PactaDestination.practice.index);

    service.handleNotificationResponse(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 2205,
        payload: 'daily-open-reminder:2026-11-13',
      ),
    );
    await _pumpFrames(tester);

    expect(_selectedDestination(tester), 0);
    expect(service.takePendingOpenRequest(), isNull);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 24}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

int _selectedDestination(WidgetTester tester) => tester
    .widget<IndexedStack>(find.byKey(const ValueKey('app-shell-destinations')))
    .index!;
