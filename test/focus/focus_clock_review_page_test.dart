import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_clock_review_page.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' show PactaDatabase;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';
import 'package:pacta/src/ui/pacta_expressive_loading_indicator.dart';

import '../support/focus_session_seed.dart';
import '../support/test_database.dart';

class _InterceptingFocusRepository extends UnavailableFocusRepository {
  _InterceptingFocusRepository(this._delegate);

  final LocalFocusRepository _delegate;
  Future<void> Function(String caseId)? onDefer;
  Future<void> Function(String caseId, FocusClockReviewDecision decision)?
  onResolve;

  @override
  Stream<List<FocusClockReviewCase>> watchClockReviewCases() =>
      _delegate.watchClockReviewCases();

  @override
  Future<List<FocusClockReviewCase>> getClockReviewCases() =>
      _delegate.getClockReviewCases();

  @override
  Future<void> deferClockReviewCase(String caseId) async {
    final hook = onDefer;
    if (hook != null) {
      await hook(caseId);
      return;
    }
    await _delegate.deferClockReviewCase(caseId);
  }

  @override
  Future<void> resolveClockReviewCase({
    required String caseId,
    required FocusClockReviewDecision decision,
  }) async {
    final hook = onResolve;
    if (hook != null) {
      await hook(caseId, decision);
      return;
    }
    await _delegate.resolveClockReviewCase(caseId: caseId, decision: decision);
  }
}

class _PendingFocusRepository extends UnavailableFocusRepository {
  final controller = StreamController<List<FocusClockReviewCase>>();

  @override
  Stream<List<FocusClockReviewCase>> watchClockReviewCases() =>
      controller.stream;
}

void main() {
  late PactaDatabase database;
  late LocalTaskRepository taskRepository;
  late LocalFocusRepository focusRepository;
  late DateTime wallTime;
  late Duration monotonicTime;

  setUp(() {
    wallTime = DateTime.utc(2026, 9, 25, 8);
    monotonicTime = Duration.zero;
    database = openTestDatabase();
    taskRepository = LocalTaskRepository(
      database: database,
      userId: 'clock-review-ui-user',
      now: () => wallTime,
    );
    focusRepository = LocalFocusRepository(
      database: database,
      userId: 'clock-review-ui-user',
      now: () => wallTime,
      monotonicNow: () => monotonicTime,
    );
  });

  tearDown(() async {
    await focusRepository.dispose();
    await taskRepository.dispose();
    await database.close();
  });

  Future<Task> createTask(String title) async {
    final goal = await taskRepository.createGoal(
      const GoalDraft(
        title: '时钟核对目标',
        classification: TaskClassification.regular,
      ),
    );
    return taskRepository.createTask(
      goal.id,
      TaskDraft(title: title, classification: TaskClassification.regular),
    );
  }

  Future<(FocusSession, FocusClockReviewCase)> createClockJumpCase({
    required bool forward,
    Duration elapsedBeforeJump = const Duration(minutes: 5),
    Duration monotonicDuringJump = const Duration(seconds: 12),
  }) async {
    final task = await createTask(forward ? '前跳任务' : '后跳任务');
    final started = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 25),
    );
    wallTime = wallTime.add(elapsedBeforeJump);
    monotonicTime += elapsedBeforeJump;
    await focusRepository.getSession(started.id);

    wallTime = wallTime.add(
      forward ? const Duration(hours: 2) : -const Duration(hours: 2),
    );
    monotonicTime += monotonicDuringJump;
    final session = (await focusRepository.getSession(started.id))!;
    final cases = await focusRepository.getClockReviewCases();
    final reviewCase = cases.firstWhere((item) => item.sessionId == session.id);
    return (session, reviewCase);
  }

  Widget buildPage({
    FocusRepository? repository,
    String? displayTimeZoneId = 'Asia/Shanghai',
  }) => MaterialApp(
    home: FocusClockReviewPage(
      repository: repository ?? focusRepository,
      displayTimeZoneId: displayTimeZoneId,
    ),
  );

  testWidgets('等待记录流首帧显示整页加载指示器', (tester) async {
    final pending = _PendingFocusRepository();
    addTearDown(pending.controller.close);
    await tester.pumpWidget(buildPage(repository: pending));
    await tester.pump();

    expect(find.byType(PactaPageLoadingIndicator), findsOneWidget);
    expect(find.text('没有待核对的设备时间记录'), findsNothing);
  });

  testWidgets('无待核对记录时展示空状态与页面标题', (tester) async {
    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();

    expect(find.text('设备时间核对'), findsOneWidget);
    expect(find.text('没有待核对的设备时间记录'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('按仓储顺序渲染前跳/后跳待核对区间、时区格式化与操作按钮', (tester) async {
    final task = await createTask('双场景核对');
    final firstStart = DateTime.utc(2026, 9, 25, 1, 0, 0);
    final firstReliableEnd = firstStart.add(const Duration(minutes: 5));
    final firstObservedEnd = firstReliableEnd.add(const Duration(hours: 2));

    final secondStart = DateTime.utc(2026, 9, 25, 4, 0, 0);
    final secondReliableEnd = secondStart.add(const Duration(minutes: 3));
    final secondObservedEnd = secondReliableEnd.subtract(
      const Duration(minutes: 10),
    );

    await tester.runAsync(
      () => seedFocusSessions(
        database,
        userId: 'clock-review-ui-user',
        sessions: [
          FocusSession(
            id: 'session-forward',
            taskId: task.id,
            mode: FocusChainMode.regular,
            durationSeconds: 1800,
            startedAt: firstStart,
            endsAt: firstObservedEnd,
            status: FocusSessionStatus.completed,
            completedAt: firstObservedEnd,
            effectiveSeconds: 300,
            effectiveIntervals: [
              FocusTimeInterval(
                startedAt: firstStart,
                endedAt: firstReliableEnd,
              ),
              FocusTimeInterval(
                startedAt: firstReliableEnd,
                endedAt: firstReliableEnd.add(const Duration(seconds: 45)),
                measuredDurationSeconds: 45,
                observedStartedAt: firstReliableEnd,
                observedEndedAt: firstObservedEnd,
                clockDiscrepancySeconds: 7200,
                clockReviewStatus: FocusClockReviewStatus.pending,
              ),
            ],
          ),
          FocusSession(
            id: 'session-backward-no-monotonic',
            taskId: task.id,
            mode: FocusChainMode.regular,
            durationSeconds: 1800,
            startedAt: secondStart,
            endsAt: secondReliableEnd,
            status: FocusSessionStatus.completed,
            completedAt: secondReliableEnd,
            effectiveSeconds: 180,
            effectiveIntervals: [
              FocusTimeInterval(
                startedAt: secondStart,
                endedAt: secondReliableEnd,
              ),
              FocusTimeInterval(
                startedAt: secondReliableEnd,
                endedAt: secondReliableEnd,
                observedStartedAt: secondReliableEnd,
                observedEndedAt: secondObservedEnd,
                clockDiscrepancySeconds: -600,
                clockReviewStatus: FocusClockReviewStatus.pending,
              ),
            ],
          ),
        ],
      ),
    );

    final orderedCases = await tester.runAsync(
      focusRepository.getClockReviewCases,
    );
    expect(orderedCases, hasLength(2));

    await tester.pumpWidget(buildPage(displayTimeZoneId: 'Asia/Shanghai'));
    await tester.pumpAndSettle();

    expect(find.byType(Card), findsNWidgets(2));
    expect(find.text('设备时钟前跳'), findsOneWidget);
    expect(find.text('设备时钟后跳'), findsOneWidget);
    expect(find.text('专注记录：session-forward'), findsOneWidget);
    expect(find.text('专注记录：session-backward-no-monotonic'), findsOneWidget);

    // 验证卡片垂直顺序与仓储返回顺序一致。
    final firstCardY = tester
        .getTopLeft(find.text('专注记录：${orderedCases![0].sessionId}'))
        .dy;
    final secondCardY = tester
        .getTopLeft(find.text('专注记录：${orderedCases[1].sessionId}'))
        .dy;
    expect(firstCardY, lessThan(secondCardY));

    // Asia/Shanghai (+08:00): 01:05:00Z -> 09:05:00, 03:05:00Z -> 11:05:00.
    expect(
      find.textContaining('2026-09-25 09:05:00 → 2026-09-25 11:05:00'),
      findsOneWidget,
    );
    expect(find.text('跳变前已确认 5 分 00 秒'), findsOneWidget);
    expect(find.text('跳变期间连续计时约 0 分 45 秒；原始时间仍待核对。'), findsOneWidget);
    expect(find.text('采用连续计时并核对顺序'), findsOneWidget);
    expect(find.text('排除这段不确定时间'), findsOneWidget);

    expect(find.text('跳变前已确认 3 分 00 秒'), findsOneWidget);
    expect(find.text('跳变期间缺少连续计时证据，这段时间暂不计入。'), findsOneWidget);
    expect(find.text('仅保留已确认时间'), findsOneWidget);
  });

  testWidgets('暂缓后显示已暂缓标记并保留证据，随后采用连续计时完成核对并更新统计', (tester) async {
    final (session, reviewCase) = await tester.runAsync(
      () => createClockJumpCase(
        forward: true,
        elapsedBeforeJump: const Duration(minutes: 5),
        monotonicDuringJump: const Duration(seconds: 30),
      ),
    ) as (FocusSession, FocusClockReviewCase);

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();

    expect(find.text('设备时钟前跳'), findsOneWidget);
    expect(find.text('已暂缓'), findsNothing);

    await tester.tap(find.text('稍后处理'));
    await tester.pumpAndSettle();

    expect(find.text('已暂缓；原始时间证据仍会保留并同步。'), findsOneWidget);
    expect(find.text('已暂缓'), findsOneWidget);
    final afterDefer = await tester.runAsync(
      focusRepository.getClockReviewCases,
    );
    expect(afterDefer!.single.id, reviewCase.id);
    expect(afterDefer.single.isDeferred, isTrue);

    // 等上一条 SnackBar 自动退场后再触发下一次操作，避免队列遮挡新提示。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('采用连续计时并核对顺序'));
    await tester.pumpAndSettle();

    expect(find.text('已更新专注统计和记录顺序。'), findsOneWidget);
    expect(find.text('没有待核对的设备时间记录'), findsOneWidget);

    final remaining = await tester.runAsync(
      focusRepository.getClockReviewCases,
    );
    expect(remaining, isEmpty);
    final resolvedSession = await tester.runAsync(
      () => focusRepository.getSession(session.id),
    );
    expect(resolvedSession!.effectiveSeconds, greaterThanOrEqualTo(330));
  });

  testWidgets('排除不确定时间后标记区间不计入专注进度', (tester) async {
    final (session, _) = await tester.runAsync(
      () => createClockJumpCase(
        forward: false,
        elapsedBeforeJump: const Duration(minutes: 4),
        monotonicDuringJump: const Duration(seconds: 20),
      ),
    ) as (FocusSession, FocusClockReviewCase);

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();

    expect(find.text('设备时钟后跳'), findsOneWidget);
    await tester.tap(find.text('排除这段不确定时间'));
    await tester.pumpAndSettle();

    expect(find.text('已更新专注统计和记录顺序。'), findsOneWidget);
    expect(find.text('没有待核对的设备时间记录'), findsOneWidget);
    final resolved = await tester.runAsync(
      () => focusRepository.getSession(session.id),
    );
    expect(
      resolved!.effectiveIntervals.any(
        (interval) => interval.excludeFromFocusProgress,
      ),
      isTrue,
    );
  });

  testWidgets('缺少单调计时证据时仅展示并执行「仅保留已确认时间」', (tester) async {
    final task = await tester.runAsync(() => createTask('无单调证据'));
    final base = DateTime.utc(2026, 9, 25, 10);
    await tester.runAsync(
      () => seedFocusSessions(
        database,
        userId: 'clock-review-ui-user',
        sessions: [
          FocusSession(
            id: 'no-monotonic-session',
            taskId: task!.id,
            mode: FocusChainMode.regular,
            durationSeconds: 600,
            startedAt: base,
            endsAt: base.add(const Duration(minutes: 2)),
            status: FocusSessionStatus.completed,
            completedAt: base.add(const Duration(minutes: 2)),
            effectiveSeconds: 120,
            effectiveIntervals: [
              FocusTimeInterval(
                startedAt: base,
                endedAt: base.add(const Duration(minutes: 2)),
              ),
              FocusTimeInterval(
                startedAt: base.add(const Duration(minutes: 2)),
                endedAt: base.add(const Duration(minutes: 2)),
                observedStartedAt: base.add(const Duration(minutes: 2)),
                observedEndedAt: base.subtract(const Duration(minutes: 5)),
                clockDiscrepancySeconds: -420,
                clockReviewStatus: FocusClockReviewStatus.pending,
              ),
            ],
          ),
        ],
      ),
    );

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();

    expect(find.text('仅保留已确认时间'), findsOneWidget);
    expect(find.text('采用连续计时并核对顺序'), findsNothing);
    expect(find.text('排除这段不确定时间'), findsNothing);

    await tester.tap(find.text('仅保留已确认时间'));
    await tester.pumpAndSettle();

    expect(find.text('已更新专注统计和记录顺序。'), findsOneWidget);
    expect(find.text('没有待核对的设备时间记录'), findsOneWidget);
    expect(await tester.runAsync(focusRepository.getClockReviewCases), isEmpty);
  });

  testWidgets('仓储操作进行中展示进度条并防重入，失败时弹出可读错误并恢复可操作', (tester) async {
    await tester.runAsync(() => createClockJumpCase(forward: true));
    final deferGate = Completer<void>();
    var resolveCalls = 0;
    final wrapped = _InterceptingFocusRepository(focusRepository);
    wrapped.onDefer = (_) => deferGate.future;
    wrapped.onResolve = (_, _) async {
      resolveCalls++;
      throw StateError('核对写入失败，请稍后重试');
    };

    await tester.pumpWidget(buildPage(repository: wrapped));
    await tester.pumpAndSettle();

    await tester.tap(find.text('稍后处理'));
    await tester.pump();

    expect(find.byType(PactaExpressiveLoadingIndicator), findsOneWidget);
    expect(find.text('稍后处理'), findsNothing);

    deferGate.completeError(StateError('暂缓操作失败'));
    await tester.pumpAndSettle();

    expect(find.text('暂缓操作失败'), findsOneWidget);
    expect(find.byType(PactaExpressiveLoadingIndicator), findsNothing);
    expect(find.text('采用连续计时并核对顺序'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('采用连续计时并核对顺序'));
    await tester.pumpAndSettle();

    expect(resolveCalls, 1);
    expect(find.text('核对写入失败，请稍后重试'), findsOneWidget);
    expect(find.text('采用连续计时并核对顺序'), findsOneWidget);
  });
}
