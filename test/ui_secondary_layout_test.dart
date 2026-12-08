import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_clock_review_page.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_strengthening_page.dart';
import 'package:pacta/src/notifications/focus_device_preferences.dart';
import 'package:pacta/src/notifications/focus_notification_service.dart';
import 'package:pacta/src/notifications/focus_notification_settings_page.dart';
import 'package:pacta/src/notifications/windows_notification_delivery_adapter.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_import_page.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_models.dart';
import 'package:pacta/src/schedules/system_calendar/system_calendar_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_calendar_provider.dart';

void main() {
  testWidgets('320 dp / 200% notification time stays reachable', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('secondary-layout-notifications');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
    final service = FocusNotificationService(
      preferencesStore: FocusDevicePreferencesStore(
        await SharedPreferences.getInstance(),
      ),
      deliveryAdapter: WindowsNotificationDeliveryAdapter(channel: channel),
    );
    addTearDown(() async {
      await service.dispose();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await _mount(tester, FocusNotificationSettingsPage(service: service));
    await _reveal(
      tester,
      find.byKey(const Key('national-focus-reminder-time')),
    );
    expect(find.text('22:00'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('national-focus-reminder-time')))
          .height,
      greaterThanOrEqualTo(48),
    );
    await _scan(tester);
  });

  testWidgets('320 dp / 200% calendar import preview stays readable', (
    tester,
  ) async {
    final database = PactaDatabase(NativeDatabase.memory());
    final repository = LocalSystemCalendarImportRepository(
      provider: FakeCalendarProvider(
        sources: const [
          CalendarSource(
            id: 'source',
            displayName: '工作与家庭的共享规划日历来源',
            timeZoneId: 'Asia/Shanghai',
            localCalendarId: '3',
          ),
        ],
        permission: CalendarPermissionState.granted,
      ),
    );
    final schedules = LocalScheduleRepository(
      database: database,
      userId: 'layout-user',
    );
    addTearDown(() async {
      await schedules.dispose();
      await database.close();
    });
    await _mount(
      tester,
      SystemCalendarImportPage(
        repository: repository,
        isAndroid: true,
        displayTimeZoneIdLoader: () async => 'Etc/UTC',
        scheduleRepository: schedules,
      ),
    );
    await _reveal(tester, find.text('导入系统日历'));
    await tester.tap(find.byKey(const Key('calendar-import-start')));
    await tester.pumpAndSettle();
    await _reveal(tester, find.text('工作与家庭的共享规划日历来源'));
    await _reveal(tester, find.text('日期范围'));
    await _scan(tester);
  });

  testWidgets(
    '320 dp / 200% strengthening header wraps and editor remains accessible',
    (tester) async {
      await _mount(
        tester,
        NationalFocusStrengtheningPage(
          repository: _CardRepository(),
          cardId: 'card',
        ),
      );
      await _reveal(tester, find.text('新建强化要求'));
      final heading = tester.getRect(find.text('0 / 5 级'));
      final action = tester.getRect(find.text('新建强化要求'));
      expect(action.top, greaterThan(heading.bottom));
      await tester.tap(find.text('新建强化要求'));
      await tester.pumpAndSettle();
      expect(find.text('保存'), findsOneWidget);
      await _reveal(tester, find.byKey(const ValueKey('strengthened-rule')));
      await tester.enterText(
        find.byKey(const ValueKey('strengthened-rule')),
        '早餐后阅读十分钟',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('保存').hitTestable(), findsOneWidget);
      await _scan(tester);
    },
  );

  testWidgets(
    '320 dp / 200% deferred clock review keeps original evidence and decisions',
    (tester) async {
      await _mount(
        tester,
        FocusClockReviewPage(repository: _ClockRepository()),
      );
      expect(find.text('已暂缓'), findsOneWidget);
      await _reveal(tester, find.textContaining('原始设备时间：'));
      await _reveal(tester, find.text('采用连续计时并核对顺序'));
      await _scan(tester);
    },
  );
}

Future<void> _mount(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewInsets();
  });
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: page,
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    160,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  final rect = tester.getRect(target);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(320));
}

Future<void> _scan(WidgetTester tester) async {
  final scroll = find.byType(Scrollable).first;
  for (var i = 0; i < 12; i++) {
    await tester.drag(scroll, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

class _CardRepository extends UnavailableNationalFocusRepository {
  @override
  Future<NationalFocusCard> getCard(String id) async => NationalFocusCard(
    name: '每天早餐结束后',
    id: id,
    triggerCondition: '每天早餐结束后',
    action: '整理今天的工作计划',
    isInTree: true,
    state: NationalFocusCardState.lit,
    createdAt: DateTime.utc(2026, 10, 4),
    updatedAt: DateTime.utc(2026, 10, 4),
  );
}

class _ClockRepository extends UnavailableFocusRepository {
  @override
  Stream<List<FocusClockReviewCase>> watchClockReviewCases() => Stream.value([
    FocusClockReviewCase(
      id: 'clock',
      sessionId: 'session-original-source',
      taskId: 'task',
      direction: FocusClockChangeDirection.forward,
      reliableSeconds: 120,
      interval: FocusTimeInterval(
        startedAt: DateTime.utc(2026, 10, 4, 8),
        endedAt: DateTime.utc(2026, 10, 4, 9),
        measuredDurationSeconds: 60,
        clockReviewStatus: FocusClockReviewStatus.deferred,
      ),
    ),
  ]);
}
