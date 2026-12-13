import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/main.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/national_focus/national_focus_failure_pages.dart';
import 'package:pacta/src/national_focus/national_focus_lighting_log_repository.dart';
import 'package:pacta/src/national_focus/national_focus_models.dart';
import 'package:pacta/src/national_focus/national_focus_repository.dart';
import 'package:pacta/src/profile/profile_models.dart';
import 'package:pacta/src/profile/profile_repository.dart';
import 'package:pacta/src/quick_notes/quick_note_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' hide FocusSession;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/fake_auth_repository.dart';
import '../support/focus_session_seed.dart';
import '../support/plan_navigation.dart';
import '../support/test_database.dart';

/// 数据页（ADR 0015）：KPI、纯专注热力、点亮回溯与 7/30 天趋势。
const _user = 'data-page-user';

class _FixedProfileRepository extends UnavailableProfileRepository {
  _FixedProfileRepository(this.timeZoneId);

  final String? timeZoneId;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.value(
    ProfileAccount(userId: _user, displayTimeZoneId: timeZoneId),
  );

  @override
  Future<ProfileAccount> getProfile() async =>
      ProfileAccount(userId: _user, displayTimeZoneId: timeZoneId);
}

void main() {
  testWidgets('数据页展示 KPI、点亮回溯与 7/30 天趋势，热力不画安排点', (tester) async {
    final database = openTestDatabase();
    // 02:00Z = 上海 10:00；今天与 9 天前各有一条已结算专注。
    final now = DateTime.utc(2026, 11, 12, 2);
    final tasks = LocalTaskRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final lighting = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    try {
      await database
          .into(database.localProfileAccounts)
          .insert(
            LocalProfileAccountsCompanion.insert(
              userId: _user,
              timeZoneId: const Value('Asia/Shanghai'),
              updatedAt: now,
            ),
          );
      final goal = await tasks.createGoal(
        const GoalDraft(
          title: '发布',
          classification: TaskClassification.regular,
        ),
      );
      final task = await tasks.createTask(
        goal.id,
        const TaskDraft(
          title: '整理素材',
          classification: TaskClassification.regular,
        ),
      );
      for (final (index, day, minutes) in [(0, 0, 13), (1, 9, 30)]) {
        final start = DateTime.utc(2026, 11, 12 - day, 2);
        final end = start.add(Duration(minutes: minutes));
        await seedFocusSessions(
          database,
          userId: _user,
          sessions: [
            FocusSession(
              id: 'data-session-$index',
              taskId: task.id,
              mode: FocusChainMode.regular,
              durationSeconds: minutes * 60,
              startedAt: start,
              endsAt: end,
              completedAt: end,
              status: FocusSessionStatus.completed,
              effectiveSeconds: minutes * 60,
              effectiveIntervals: [
                FocusTimeInterval(startedAt: start, endedAt: end),
              ],
              reviewDisposition: FocusRecordDisposition.accepted,
            ),
          ],
        );
      }
      await focus.settleDueSessions();

      final card = await tree.createCard(
        const NationalFocusCardDraft(name: '早睡', action: '十一点关灯'),
      );
      await tree.placeCard(cardId: card.id, parentId: null);
      await tree.lightCard(card.id);

      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = _user,
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          quickNoteRepositoryFactory: (_) => LocalQuickNoteRepository(
            database: database,
            userId: _user,
            now: () => now,
          ),
          lightingLogRepositoryFactory: (_) => lighting,
          profileRepositoryFactory: (_) =>
              _FixedProfileRepository('Asia/Shanghai'),
          displayClock: () => now,
        ),
      );
      await tester.pumpAndSettle();
      await openData(tester);

      expect(find.byKey(const ValueKey('data-page')), findsOneWidget);
      expect(find.text('本月有效专注'), findsOneWidget);
      expect(find.text('当前点亮国策'), findsOneWidget);
      expect(find.text('1 张'), findsOneWidget);
      expect(find.text('链连击'), findsOneWidget);
      expect(find.textContaining('预约 #0'), findsOneWidget);
      expect(find.byKey(const ValueKey('data-heatmap-card')), findsOneWidget);

      // 热力卡底部留白 >= 16dp，图例不贴底边。
      final heatmapRect = tester.getRect(
        find.byKey(const ValueKey('data-heatmap-card')),
      );
      final legendRect = tester.getRect(find.text('国策失败'));
      expect(
        heatmapRect.bottom - legendRect.bottom,
        greaterThanOrEqualTo(15.5),
      );

      // 840dp 桌面端即切换双栏布局：热力在左，单日回溯在右。
      final retroRect = tester.getRect(
        find.byKey(const ValueKey('data-day-retrospective')),
      );
      expect(retroRect.left, greaterThan(heatmapRect.right));

      // 热力只画专注与国策：今天有新点亮金点，没有安排点或格内“今”。
      expect(
        find.byKey(const ValueKey('board-focus-lighting-dot-12')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('data-heatmap-card')),
          matching: find.text('今'),
        ),
        findsNothing,
        reason: '热力日格不画格内今日字形',
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'board-focus-schedule-dot-',
              ),
        ),
        findsNothing,
        reason: '数据热力不画安排点',
      );

      // 单日回溯：有效专注、当日新点亮国策与（无失败时的）无失败块。
      expect(
        find.byKey(const ValueKey('data-day-retrospective')),
        findsOneWidget,
      );
      expect(find.text('单日回溯'), findsOneWidget);
      expect(find.text('11月12日（今日）'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('data-day-duration')))
            .data,
        '13 分钟',
      );
      expect(find.text('当日新点亮国策'), findsOneWidget);
      expect(find.text('10:00 早睡'), findsOneWidget);
      expect(find.byKey(const ValueKey('data-day-failure')), findsNothing);

      // 趋势默认 7 天，切到 30 天后重排 30 根柱。
      expect(find.text('专注时长趋势'), findsOneWidget);
      expect(find.byKey(const ValueKey('data-trend-bar-6')), findsOneWidget);
      expect(find.byKey(const ValueKey('data-trend-bar-7')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('data-trend-range-30')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('data-trend-range-30')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('data-trend-bar-29')), findsOneWidget);
      expect(find.byKey(const ValueKey('data-trend-bar-30')), findsNothing);

      // 链连击 KPI 卡整卡可点，下钻到专注历史。
      await tester.tap(find.byKey(const ValueKey('data-kpi-streak')));
      await tester.pumpAndSettle();
      expect(find.byType(FocusHistoryPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tree.dispose();
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    }
  });

  testWidgets('数据页 840dp 双栏成立，单日失败 3 条默认折叠 2 条且点击直达只读冻结树', (tester) async {
    final database = openTestDatabase();
    final now = DateTime.utc(2026, 11, 12, 2);
    final tasks = LocalTaskRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final focus = LocalFocusRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final tree = LocalNationalFocusRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    final lighting = LocalNationalFocusLightingLogRepository(
      database: database,
      userId: _user,
      now: () => now,
    );
    try {
      await database
          .into(database.localProfileAccounts)
          .insert(
            LocalProfileAccountsCompanion.insert(
              userId: _user,
              timeZoneId: const Value('Asia/Shanghai'),
              updatedAt: now,
            ),
          );
      for (var i = 1; i <= 3; i++) {
        await database
            .into(database.localNationalFocusFailures)
            .insert(
              LocalNationalFocusFailuresCompanion.insert(
                userId: _user,
                id: 'fail-$i',
                batchId: 'batch-$i',
                cardId: 'card-$i',
                checkpointAt: now,
                cause: 'missed_confirmation',
                treeSnapshot:
                    '{"cards":[{"id":"card-$i","name":"国策$i","triggerCondition":"","action":"行动$i","scope":null,"exceptionNotes":null,"isInTree":true,"parentId":null,"groupId":null,"parentGroupId":null,"state":"extinguished","successfulDays":1,"currentConsecutiveDays":0,"bestConsecutiveDays":1,"maintenanceCycleStarted":true,"failureReason":null,"cascadeSourceCardId":null,"cascadePriorState":null,"cascadeSourceGroupId":null,"failureSourceCardId":null,"activeStrengtheningLevel":null,"iconKey":null,"effectiveTriggerCondition":"","effectiveAction":"行动$i","createdAt":"2026-11-10T00:00:00Z","updatedAt":"2026-11-12T02:00:00Z"}],"groups":[]}',
              ),
            );
      }

      tester.view.physicalSize = const Size(840, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        PactaApp(
          authRepository: FakeAuthRepository()..signedInUser = _user,
          taskRepositoryFactory: (_) => tasks,
          focusRepositoryFactory: (_) => focus,
          nationalFocusRepositoryFactory: (_) => tree,
          quickNoteRepositoryFactory: (_) => LocalQuickNoteRepository(
            database: database,
            userId: _user,
            now: () => now,
          ),
          lightingLogRepositoryFactory: (_) => lighting,
          profileRepositoryFactory: (_) =>
              _FixedProfileRepository('Asia/Shanghai'),
          displayClock: () => now,
        ),
      );
      await tester.pumpAndSettle();
      await openData(tester);

      final heatmapRect = tester.getRect(
        find.byKey(const ValueKey('data-heatmap-card')),
      );
      final retroRect = tester.getRect(
        find.byKey(const ValueKey('data-day-retrospective')),
      );
      expect(retroRect.left, greaterThan(heatmapRect.right));

      expect(
        find.byKey(const ValueKey('data-day-failure-item-fail-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('data-day-failure-item-fail-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('data-day-failure-item-fail-3')),
        findsNothing,
      );
      expect(find.text('展开其余 1 条'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('data-day-failure-toggle')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('data-day-failure-item-fail-3')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('data-day-failure-item-fail-1')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NationalFocusFailureTreePage), findsOneWidget);
      expect(find.byType(NationalFocusFailureHistoryPage), findsNothing);
      expect(
        find.byKey(const ValueKey('national-focus-failure-tree-back')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tree.dispose();
      await focus.dispose();
      await tasks.dispose();
      await database.close();
    }
  });

  testWidgets('数据页读取失败后连续点击重试不复用单订阅流，恢复后正常显示数据', (tester) async {
    final now = DateTime.utc(2026, 11, 12, 2);
    final profileRepo = _ToggleProfileRepository(now: now);
    final focusRepo = _ToggleFocusRepository(now: now);
    final treeRepo = _ToggleNationalFocusRepository(now: now);
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      PactaApp(
        authRepository: FakeAuthRepository()..signedInUser = _user,
        focusRepositoryFactory: (_) => focusRepo,
        nationalFocusRepositoryFactory: (_) => treeRepo,
        profileRepositoryFactory: (_) => profileRepo,
        displayClock: () => now,
      ),
    );
    await tester.pumpAndSettle();
    await openData(tester);

    expect(find.text('暂时无法读取'), findsWidgets);
    expect(
      find.byKey(const ValueKey('board-focus-heat-retry')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // 失败态连续点击热力图重试与 KPI 重试，不应抛出 Stream has already been listened to。
    await tester.ensureVisible(
      find.byKey(const ValueKey('board-focus-heat-retry')),
    );
    await tester.tap(find.byKey(const ValueKey('board-focus-heat-retry')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('board-focus-heat-retry')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const ValueKey('data-kpi-focus')));
    await tester.tap(find.byKey(const ValueKey('data-kpi-focus')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ErrorWidget), findsNothing);
    expect(find.text('暂时无法读取'), findsWidgets);

    // 恢复仓储为可用单订阅流后再次点击重试，页内全部数据正常渲染。
    profileRepo.fail = false;
    focusRepo.fail = false;
    treeRepo.fail = false;
    await tester.ensureVisible(
      find.byKey(const ValueKey('board-focus-heat-retry')),
    );
    await tester.tap(find.byKey(const ValueKey('board-focus-heat-retry')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ErrorWidget), findsNothing);
    expect(find.text('暂时无法读取'), findsNothing);
    expect(find.text('25 分钟'), findsWidgets);
    expect(find.text('1 张'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}

class _ToggleProfileRepository extends UnavailableProfileRepository {
  _ToggleProfileRepository({required this.now});

  final DateTime now;
  bool fail = true;

  @override
  Stream<ProfileAccount> watchProfile() => Stream.fromFuture(getProfile());

  @override
  Future<ProfileAccount> getProfile() async {
    if (fail) throw StateError('Simulated profile failure');
    return const ProfileAccount(
      userId: _user,
      displayTimeZoneId: 'Asia/Shanghai',
    );
  }
}

class _ToggleFocusRepository extends UnavailableFocusRepository {
  _ToggleFocusRepository({required this.now});

  final DateTime now;
  bool fail = true;

  @override
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) =>
      _openStream(() => getMonthMetrics(timeZoneId: timeZoneId, month: month));

  @override
  Future<FocusMonthMetrics> getMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) async {
    if (fail) throw StateError('Simulated month metrics failure');
    return FocusMonthMetrics(
      displayTimeZoneId: timeZoneId,
      month: month,
      days: [
        for (var day = 1; day <= 30; day++)
          FocusActivityDay(
            date: DateTime.utc(month.year, month.month, day),
            activeSeconds: day == 12 ? 1500 : 0,
          ),
      ],
      totalActiveSeconds: 1500,
      activeDayCount: 1,
    );
  }

  @override
  Stream<List<FocusSession>> watchSessions() => _openStream(getSessions);

  @override
  Future<List<FocusSession>> getSessions() async {
    if (fail) return const [];
    return [
      FocusSession(
        id: 'retry-session-1',
        taskId: 'task-1',
        mode: FocusChainMode.elite,
        durationSeconds: 1500,
        startedAt: now.subtract(const Duration(minutes: 25)),
        endsAt: now,
        completedAt: now,
        status: FocusSessionStatus.completed,
        effectiveSeconds: 1500,
        effectiveIntervals: [
          FocusTimeInterval(
            startedAt: now.subtract(const Duration(minutes: 25)),
            endedAt: now,
          ),
        ],
      ),
    ];
  }
}

class _ToggleNationalFocusRepository
    extends UnavailableNationalFocusRepository {
  _ToggleNationalFocusRepository({required this.now});

  final DateTime now;
  bool fail = true;

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() => _openStream(() async {
    if (fail) throw StateError('Simulated card fail');
    return [
      NationalFocusCard(
        id: 'nf-1',
        name: '早睡',
        triggerCondition: '十一点',
        action: '关灯',
        isInTree: true,
        state: NationalFocusCardState.lit,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  });

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() => _openStream(() async {
    if (fail) throw StateError('Simulated lib fail');
    return const [];
  });

  @override
  Stream<List<NationalFocusFailure>> watchFailures() => Stream.value(const []);
}

Stream<T> _openStream<T>(Future<T> Function() load) {
  late StreamController<T> controller;
  controller = StreamController<T>(
    onListen: () {
      load().then(
        (value) {
          if (!controller.isClosed) controller.add(value);
        },
        onError: (Object error, StackTrace stack) {
          if (!controller.isClosed) controller.addError(error, stack);
        },
      );
    },
  );
  return controller.stream;
}
