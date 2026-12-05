import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart';
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_grouped_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';
import '../support/plan_navigation.dart';

/// 工单 05： 「长按拖动排序」只在第一个真正可排序的分区出现一次。
/// 单项分区不能拖动，因此不该显示这条无法兑现的提示。
const _user = 'plan-reorder-hint';
const _hint = '长按拖动排序';

class _Harness {
  _Harness(this.database);

  final PactaDatabase database;
  late LocalTaskRepository tasks;
  late LocalFocusRepository focus;
  late LocalNationalFocusRepository nationalFocus;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tasks = LocalTaskRepository(
      database: database,
      userId: _user,
      remote: InMemoryTaskRemote(),
    );
    focus = LocalFocusRepository(
      database: database,
      userId: _user,
      remote: InMemoryFocusRemote(),
    );
    nationalFocus = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      cloudSyncEnabled: false,
    );
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = _user,
        taskRepositoryFactory: (_) => tasks,
        focusRepositoryFactory: (_) => focus,
        nationalFocusRepositoryFactory: (_) => nationalFocus,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> seed({
    required int pinnedCount,
    required int othersCount,
  }) async {
    for (var index = 0; index < pinnedCount + othersCount; index++) {
      final goal = await tasks.createGoal(
        GoalDraft(
          title: '目标${index + 1}',
          classification: TaskClassification.regular,
        ),
      );
      if (index < pinnedCount) {
        await tasks.setGoalPinned(goal.id, isPinned: true);
      }
    }
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    const limit = Duration(seconds: 10);
    await focus.dispose().timeout(limit, onTimeout: () {});
    await nationalFocus.dispose().timeout(limit, onTimeout: () {});
    await database.close().timeout(limit, onTimeout: () {});
  }
}

Finder _inPlan(Finder matching) =>
    find.descendant(of: find.byType(PlanPage), matching: matching);

Finder _planSectionHeader(String title) =>
    _inPlan(find.widgetWithText(PactaSectionHeader, title));

void main() {
  // 平台时区是系统边界：测试固定为 UTC，日历日期与显示时区才可复现。
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => call.method == 'getLocalTimezone' ? 'Etc/UTC' : null,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
  });

  for (final pinnedCount in [0, 1, 2]) {
    for (final othersCount in [0, 1, 2]) {
      testWidgets('置顶 $pinnedCount 项、其他 $othersCount 项：拖动提示出现在第一个可排序分区', (
        tester,
      ) async {
        final harness = _Harness(PactaDatabase(NativeDatabase.memory()));
        try {
          await harness.pump(tester);
          await harness.seed(
            pinnedCount: pinnedCount,
            othersCount: othersCount,
          );
          await tester.pumpAndSettle();
          await openPlan(tester);
          await tester.pumpAndSettle();

          // 分区标题与顺序不变：有置顶时第二组叫「其他目标」，否则「全部目标」。
          if (pinnedCount > 0) {
            expect(_planSectionHeader('置顶目标'), findsOneWidget);
          } else {
            expect(_planSectionHeader('置顶目标'), findsNothing);
          }
          if (othersCount > 0) {
            final othersTitle = pinnedCount > 0 ? '其他目标' : '全部目标';
            expect(_planSectionHeader(othersTitle), findsOneWidget);
          }

          final String? expectedSection = pinnedCount > 1
              ? '置顶目标'
              : (othersCount > 1 ? (pinnedCount > 0 ? '其他目标' : '全部目标') : null);

          final hint = _inPlan(find.text(_hint));
          if (expectedSection == null) {
            expect(hint, findsNothing, reason: '两个分区都只有 0/1 项，没有可拖动的列表');
          } else {
            expect(hint, findsOneWidget, reason: '同一屏只出现一次拖动提示');
            expect(
              find.descendant(
                of: _planSectionHeader(expectedSection),
                matching: find.text(_hint),
              ),
              findsOneWidget,
              reason: '提示属于第一个条目数大于 1 的分区',
            );
          }

          // 另一个分区绝不显示同一条提示。
          for (final otherTitle in [
            if (pinnedCount > 0 && expectedSection != '置顶目标') '置顶目标',
            if (othersCount > 0 &&
                expectedSection != (pinnedCount > 0 ? '其他目标' : '全部目标'))
              (pinnedCount > 0 ? '其他目标' : '全部目标'),
          ]) {
            expect(
              find.descendant(
                of: _planSectionHeader(otherTitle),
                matching: find.text(_hint),
              ),
              findsNothing,
              reason: '「$otherTitle」不是第一个可排序分区',
            );
          }
        } finally {
          await harness.dispose(tester);
        }
      });
    }
  }
}
