import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/fake_auth_repository.dart';

/// 计划页每个目标各自订阅一次看板指标流时，订阅次数会随目标数线性增长，
/// 而每次指标事件都要全量重算并重建所有目标卡。这个测试锁住"页面只订阅
/// 一次"。
const _user = 'plan-metrics-subscription-user';

class _CountingFocusRepository extends LocalFocusRepository {
  _CountingFocusRepository({required super.database, required super.userId})
    : super(remote: InMemoryFocusRemote(), cloudSyncEnabled: false);

  int dashboardMetricSubscriptions = 0;

  @override
  Stream<FocusDashboardMetrics> watchDashboardMetrics({
    required String timeZoneId,
  }) {
    dashboardMetricSubscriptions += 1;
    return super.watchDashboardMetrics(timeZoneId: timeZoneId);
  }
}

void main() {
  testWidgets('计划页对看板指标只订阅一次', (tester) async {
    final database = PactaDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final tasks = LocalTaskRepository(
      database: database,
      userId: _user,
      remote: InMemoryTaskRemote(),
    );
    final focus = _CountingFocusRepository(database: database, userId: _user);
    for (var index = 0; index < 5; index++) {
      final goal = await tasks.createGoal(
        GoalDraft(
          title: '目标 $index',
          classification: TaskClassification.values.first,
        ),
      );
      await tasks.createTask(goal.id, TaskDraft(title: '任务 $index'));
    }

    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = _user,
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      focus.dashboardMetricSubscriptions,
      1,
      reason: '每个目标一条订阅会让 N 个目标收到 N 份全量重算的指标流',
    );
  });
}
