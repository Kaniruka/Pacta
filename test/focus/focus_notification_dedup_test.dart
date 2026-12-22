import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/disabled_notifications.dart';
import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

void main() {
  testWidgets('重复点击专注通知只保留一个会话页，返回一次回到外壳', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(
              'dev.fluttercommunity.plus/connectivity_status',
            ),
            null,
          ),
    );
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = PactaDatabase(NativeDatabase.memory());
    final now = DateTime.utc(2026, 11, 15, 9);
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'dedup',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'dedup',
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: 'dedup',
    );
    final service = NotificationTapProbe();
    try {
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '通知验收目标',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '通知验收任务',
          classification: TaskClassification.regular,
        ),
      );
      final session = await focus.startSession(
        taskId: task.id,
        mode: FocusChainMode.regular,
        duration: const Duration(minutes: 25),
      );

      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = 'dedup',
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          focusNotificationService: service,
          displayClock: () => now,
        ),
      );
      await tester.pumpAndSettle();

      service.tap('session:${session.id}');
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsOneWidget);

      service.tap('session:${session.id}');
      await tester.pumpAndSettle();
      expect(
        find.byType(FocusSessionPage),
        findsOneWidget,
        reason: '再次点击同一会话通知应回到已有页面，而不是叠加新页',
      );

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsNothing);
      expect(find.byType(AppShell), findsOneWidget, reason: '只返回一次就应回到应用外壳');
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
      const limit = Duration(seconds: 10);
      await focus.dispose().timeout(limit, onTimeout: () {});
      await tasks.dispose().timeout(limit, onTimeout: () {});
      await tree.dispose().timeout(limit, onTimeout: () {});
      await database.close().timeout(limit, onTimeout: () {});
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  testWidgets('手动进入专注后点通知不叠加页面，返回直接回外壳', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(
              'dev.fluttercommunity.plus/connectivity_status',
            ),
            null,
          ),
    );
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = PactaDatabase(NativeDatabase.memory());
    final now = DateTime.utc(2026, 11, 15, 9);
    final tasks = LocalTaskRepository(
      database: database,
      userId: 'dedup',
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: 'dedup',
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: 'dedup',
    );
    final service = NotificationTapProbe();
    try {
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '通知验收目标',
          classification: TaskClassification.regular,
        ),
      );
      await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '通知验收任务',
          classification: TaskClassification.regular,
        ),
      );

      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = 'dedup',
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          focusNotificationService: service,
          displayClock: () => now,
        ),
      );
      await tester.pumpAndSettle();
      await openDestination(tester, '专注链');
      await tester.tap(find.text('选择任务'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('通知验收任务'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('开始倒计时'));
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsOneWidget);
      final session = (await focus.getActiveSession())!;

      service.tap('session:${session.id}');
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 20));
      const limit = Duration(seconds: 10);
      await focus.dispose().timeout(limit, onTimeout: () {});
      await tasks.dispose().timeout(limit, onTimeout: () {});
      await tree.dispose().timeout(limit, onTimeout: () {});
      await database.close().timeout(limit, onTimeout: () {});
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
}
