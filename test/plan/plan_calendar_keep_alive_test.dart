import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/plan/plan_calendar_view.dart';
import 'package:pacta/src/schedules/schedule_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

const _user = 'plan-calendar-keep-alive';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => call.method == 'getLocalTimezone' ? 'Etc/UTC' : null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          null,
        );
  });

  testWidgets('目标与日历切换保留日历 State、月份选择且不重新进入加载态', (tester) async {
    tester.view.physicalSize = const Size(411, 731);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = PactaDatabase(NativeDatabase.memory());
    final tasks = LocalTaskRepository(database: database, userId: _user);
    final focus = LocalFocusRepository(database: database, userId: _user);
    final schedules = LocalScheduleRepository(
      database: database,
      userId: _user,
    );
    try {
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = _user,
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          scheduleRepositoryFactory: (_) => schedules,
        ),
      );
      await tester.pumpAndSettle();
      await openPlan(tester);

      await tester.tap(find.text('日历'));
      await tester.pumpAndSettle();
      final calendar = find.byType(PlanCalendarView);
      expect(calendar, findsOneWidget);
      final stateBefore = tester.state(calendar);
      expect(find.byType(PactaSectionLoadingIndicator), findsNothing);

      await tester.tap(find.byTooltip('下个月'));
      await tester.pumpAndSettle();
      final monthAfterTap = tester
          .widget<Text>(find.byKey(const ValueKey('plan-month-label')))
          .data;
      expect(monthAfterTap, isNotNull);

      await tester.tap(find.text('目标'));
      await tester.pumpAndSettle();
      final offstageCalendar = find.byType(
        PlanCalendarView,
        skipOffstage: false,
      );
      expect(offstageCalendar, findsOneWidget, reason: '日历页常驻后台（离屏挂载），不随切页销毁');
      expect(identical(tester.state(offstageCalendar), stateBefore), isTrue);

      await tester.tap(find.text('日历'));
      await tester.pumpAndSettle();
      expect(identical(tester.state(calendar), stateBefore), isTrue);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('plan-month-label')))
            .data,
        monthAfterTap,
        reason: '切回日历后保留之前浏览的月份与选中日期',
      );
      expect(
        find.byType(PactaSectionLoadingIndicator),
        findsNothing,
        reason: '切回日历不重新订阅数据源，也不闪加载指示器',
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
      const limit = Duration(seconds: 10);
      await schedules.dispose().timeout(limit, onTimeout: () {});
      await focus.dispose().timeout(limit, onTimeout: () {});
      await tasks.dispose().timeout(limit, onTimeout: () {});
      await database.close().timeout(limit, onTimeout: () {});
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
}
