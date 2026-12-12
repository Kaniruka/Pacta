import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_chain_history.dart';
import 'package:pacta/src/focus/focus_models.dart';
import 'package:pacta/src/focus/focus_repository.dart';
import 'package:pacta/src/tasks/task_database.dart' show PactaDatabase;
import 'package:pacta/src/tasks/task_models.dart';
import 'package:pacta/src/tasks/task_repository.dart';

import '../support/focus_session_seed.dart';

void main() {
  late PactaDatabase database;
  late LocalTaskRepository taskRepository;
  late LocalFocusRepository focusRepository;
  late DateTime wallTime;
  late Duration monotonicTime;
  final focusRepositories = <LocalFocusRepository>[];
  final taskRepositories = <LocalTaskRepository>[];
  final databases = <PactaDatabase>[];

  setUp(() {
    wallTime = DateTime.utc(2026, 9, 25, 8);
    monotonicTime = Duration.zero;
    database = PactaDatabase(NativeDatabase.memory());
    databases.add(database);
    taskRepository = LocalTaskRepository(
      database: database,
      userId: 'clock-user',
      now: () => wallTime,
    );
    taskRepositories.add(taskRepository);
    focusRepository = _newFocusRepository(
      database: database,
      wallTime: () => wallTime,
      monotonicTime: () => monotonicTime,
      register: focusRepositories.add,
    );
  });

  tearDown(() async {
    for (final repository in focusRepositories) {
      await repository.dispose();
    }
    focusRepositories.clear();
    for (final repository in taskRepositories) {
      await repository.dispose();
    }
    taskRepositories.clear();
    for (final item in databases) {
      await item.close();
    }
    databases.clear();
  });

  Future<Task> createTask(String title) async {
    final goal = await taskRepository.createGoal(
      const GoalDraft(
        title: 'T12 设备时钟核对',
        classification: TaskClassification.regular,
      ),
    );
    return taskRepository.createTask(
      goal.id,
      TaskDraft(title: title, classification: TaskClassification.regular),
    );
  }

  Future<(FocusSession, FocusClockReviewCase)> createClockJump({
    required bool forward,
    Duration duration = const Duration(minutes: 20),
  }) async {
    final task = await createTask(forward ? '前跳专注' : '后跳专注');
    final started = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: duration,
    );
    wallTime = wallTime.add(const Duration(minutes: 5));
    monotonicTime += const Duration(minutes: 5);
    await focusRepository.getSession(started.id);

    wallTime = wallTime.add(
      forward ? const Duration(hours: 2) : -const Duration(hours: 2),
    );
    monotonicTime += const Duration(seconds: 1);
    final session = (await focusRepository.getSession(started.id))!;
    final reviewCase = (await focusRepository.getClockReviewCases()).single;
    return (session, reviewCase);
  }

  test('前跳保留可靠时间，可暂缓、继续新专注並核对单调计时', () async {
    final (afterJump, reviewCase) = await createClockJump(forward: true);

    expect(afterJump.status, FocusSessionStatus.active);
    expect(afterJump.isFailed, isFalse);
    expect(reviewCase.direction, FocusClockChangeDirection.forward);
    expect(reviewCase.reliableSeconds, const Duration(minutes: 5).inSeconds);
    expect(reviewCase.uncertainSeconds, 1);
    expect(afterJump.endsAt.isAfter(wallTime), isTrue);
    expect(
      afterJump.effectiveIntervals.map((interval) => interval.startedAt),
      orderedEquals(
        afterJump.effectiveIntervals
            .map((interval) => interval.startedAt)
            .toList()
          ..sort(),
      ),
    );

    await focusRepository.deferClockReviewCase(reviewCase.id);
    final deferred = (await focusRepository.getClockReviewCases()).single;
    expect(deferred.isDeferred, isTrue);
    expect(deferred.interval.isAwaitingClockReview, isTrue);
    expect(
      deferred.interval.observedStartedAt,
      reviewCase.interval.observedStartedAt,
    );
    expect(
      deferred.interval.observedEndedAt,
      reviewCase.interval.observedEndedAt,
    );

    wallTime = wallTime.add(const Duration(minutes: 15));
    monotonicTime += const Duration(minutes: 15);
    final completed = (await focusRepository.getSession(afterJump.id))!;
    expect(completed.status, FocusSessionStatus.completed);
    expect(completed.isFailed, isFalse);
    expect(
      completed.effectiveSeconds,
      const Duration(minutes: 19, seconds: 59).inSeconds,
    );
    expect(
      (await focusRepository.getClockReviewCases()).single.isDeferred,
      isTrue,
    );

    final nextTask = await createTask('继续处理其他任务');
    final nextSession = await focusRepository.startSession(
      taskId: nextTask.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 3),
    );
    expect(nextSession.id, isNot(completed.id));
    expect(nextSession.isActive, isTrue);

    await focusRepository.resolveClockReviewCase(
      caseId: reviewCase.id,
      decision: FocusClockReviewDecision.acceptMonotonicEstimate,
    );
    expect(await focusRepository.getClockReviewCases(), isEmpty);
    final resolved = (await focusRepository.getSession(completed.id))!;
    expect(resolved.effectiveSeconds, const Duration(minutes: 20).inSeconds);
    expect(
      resolved.effectiveIntervals.any(
        (interval) =>
            interval.clockReviewStatus == FocusClockReviewStatus.resolved &&
            interval.observedStartedAt != null &&
            interval.observedEndedAt != null,
      ),
      isTrue,
    );
    final metrics = await focusRepository.getDashboardMetrics(
      timeZoneId: 'Etc/UTC',
    );
    expect(metrics.focusProgressSecondsByTask[completed.taskId], 20 * 60);
  });

  test('放弃带时钟待核对区间的专注保留链记录，首屏与时间轴同源', () async {
    // 先完成一次普通链专注，建立 currentConsecutive = 1 的链记录。
    final settledTask = await createTask('完成一次普通链');
    final settled = await focusRepository.startSession(
      taskId: settledTask.id,
      mode: FocusChainMode.regular,
      duration: const Duration(seconds: 60),
    );
    wallTime = wallTime.add(const Duration(seconds: 60));
    monotonicTime += const Duration(seconds: 60);
    final completed = (await focusRepository.getSession(settled.id))!;
    expect(completed.status, FocusSessionStatus.completed);

    var record = (await focusRepository.getChainRecords()).singleWhere(
      (entry) => entry.mode == FocusChainMode.regular,
    );
    expect(record.currentConsecutive, 1);
    expect(record.bestConsecutive, 1);

    // 时钟前跳留下待核对区间后放弃：该结算记录在链历史里是「时钟待核对」，
    // 既不推进也不重置链号（规格「单端时钟校准审核」），因此不得清零连击。
    final (jumped, _) = await createClockJump(forward: true);
    expect(
      jumped.effectiveIntervals.any(
        (interval) => interval.isAwaitingClockReview,
      ),
      isTrue,
    );
    final failed = await focusRepository.abandonSession(
      sessionId: jumped.id,
      failureReason: '设备时钟跳变后放弃',
    );
    expect(failed.isFailed, isTrue);
    expect(
      failed.effectiveIntervals.any(
        (interval) => interval.isAwaitingClockReview,
      ),
      isTrue,
      reason: '结算保留待核对证据，不能因放弃而丢失',
    );

    record = (await focusRepository.getChainRecords()).singleWhere(
      (entry) => entry.mode == FocusChainMode.regular,
    );
    expect(record.currentConsecutive, 1, reason: '待核对故意不重置链号');
    expect(record.bestConsecutive, 1);

    final timeline = buildFocusChainHistory(
      sessions: await focusRepository.getSessions(),
    ).timelineFor(FocusChainType.regular);
    expect(timeline.awaitingClockReview.single.id, failed.id);
    expect(
      timeline.awaitingClockReview.single.kind,
      FocusChainHistoryEntryKind.awaitingClockReview,
    );
    expect(
      timeline.currentStreak,
      record.currentConsecutive,
      reason: '首屏与时间轴同源',
    );
    expect(timeline.bestStreak, record.bestConsecutive);
  });

  test('后跳采用连续计时排序，不产生重叠或重复统计', () async {
    final (afterJump, reviewCase) = await createClockJump(
      forward: false,
      duration: const Duration(minutes: 20),
    );
    final intervals = afterJump.effectiveIntervals;
    expect(afterJump.status, FocusSessionStatus.active);
    expect(afterJump.isFailed, isFalse);
    expect(reviewCase.direction, FocusClockChangeDirection.backward);
    expect(reviewCase.reliableSeconds, const Duration(minutes: 5).inSeconds);
    expect(intervals, hasLength(3));
    expect(intervals[0].endedAt, intervals[1].startedAt);
    expect(intervals[1].endedAt, intervals[2].startedAt);
    expect(intervals[1].endedAt!.isAfter(wallTime), isTrue);
    expect(intervals[2].startedAt.isAfter(wallTime), isTrue);

    wallTime = wallTime.add(const Duration(minutes: 15));
    monotonicTime += const Duration(minutes: 15);
    final completed = (await focusRepository.getSession(afterJump.id))!;
    expect(completed.status, FocusSessionStatus.completed);
    expect(
      completed.effectiveSeconds,
      const Duration(minutes: 19, seconds: 59).inSeconds,
    );

    await focusRepository.resolveClockReviewCase(
      caseId: reviewCase.id,
      decision: FocusClockReviewDecision.keepReliableTimeOnly,
    );
    final resolved = (await focusRepository.getSession(completed.id))!;
    expect(
      resolved.effectiveSeconds,
      const Duration(minutes: 19, seconds: 59).inSeconds,
    );
    expect(resolved.effectiveIntervals[1].excludeFromFocusProgress, isTrue);
    final metrics = await focusRepository.getDashboardMetrics(
      timeZoneId: 'Etc/UTC',
    );
    expect(
      metrics.focusProgressSecondsByTask[completed.taskId],
      const Duration(minutes: 19, seconds: 59).inSeconds,
    );
  });

  test('无时钟异常时完整计时并自动结算', () async {
    final task = await createTask('正常计时');
    final started = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(seconds: 60),
    );
    wallTime = wallTime.add(const Duration(seconds: 60));
    monotonicTime += const Duration(seconds: 60);

    final completed = (await focusRepository.getSession(started.id))!;
    expect(completed.status, FocusSessionStatus.completed);
    expect(completed.effectiveSeconds, 60);
    expect(await focusRepository.getClockReviewCases(), isEmpty);
  });

  test('仅有待核对区间时不会回退到过时的 effectiveSeconds 汇总值', () async {
    final task = await createTask('核对前不计争议时间');
    final startedAt = wallTime.subtract(const Duration(hours: 1));
    final endedAt = startedAt.add(const Duration(seconds: 45));
    await seedFocusSessions(
      database,
      userId: 'clock-user',
      sessions: [
        FocusSession(
          id: 'pending-only-session',
          taskId: task.id,
          mode: FocusChainMode.regular,
          durationSeconds: 60,
          startedAt: startedAt,
          endsAt: endedAt,
          status: FocusSessionStatus.completed,
          completedAt: endedAt,
          // Simulate an older or stale aggregate. The retained interval is
          // the authority while its clock evidence is pending.
          effectiveSeconds: 45,
          effectiveIntervals: [
            FocusTimeInterval(
              startedAt: startedAt,
              endedAt: endedAt,
              measuredDurationSeconds: 45,
              observedStartedAt: startedAt,
              observedEndedAt: endedAt,
              clockDiscrepancySeconds: 7200,
              clockReviewStatus: FocusClockReviewStatus.pending,
            ),
          ],
        ),
      ],
    );

    await focusRepository.settleDueSessions();

    final metrics = await focusRepository.getDashboardMetrics(
      timeZoneId: 'Etc/UTC',
    );
    expect(metrics.focusProgressSecondsByTask.containsKey(task.id), isFalse);
    expect(metrics.totalAcceptedFocusSeconds, 0);
    expect(await focusRepository.getNodes(), isEmpty);
  });

  test('正常进程重启保留原倒计时结束点并恢复有效专注时间', () async {
    final task = await createTask('重启后继续');
    final started = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 10),
    );
    final originalEndsAt = started.endsAt;
    wallTime = wallTime.add(const Duration(minutes: 4));
    monotonicTime += const Duration(minutes: 4);
    await focusRepository.getSession(started.id);

    await focusRepository.dispose();
    focusRepositories.clear();
    monotonicTime = Duration.zero;
    focusRepository = _newFocusRepository(
      database: database,
      wallTime: () => wallTime,
      monotonicTime: () => monotonicTime,
      register: focusRepositories.add,
    );

    final recovered = (await focusRepository.getActiveSession())!;
    expect(recovered.status, FocusSessionStatus.active);
    expect(recovered.endsAt.isAtSameMomentAs(originalEndsAt), isTrue);
    expect(recovered.effectiveSeconds, const Duration(minutes: 4).inSeconds);
    expect(await focusRepository.getClockReviewCases(), isEmpty);
    expect(recovered.isFailed, isFalse);

    wallTime = originalEndsAt;
    monotonicTime = const Duration(minutes: 6);
    final completed = (await focusRepository.getSession(started.id))!;
    expect(completed.status, FocusSessionStatus.completed);
    expect(completed.completedAt?.isAtSameMomentAs(originalEndsAt), isTrue);
    expect(completed.effectiveSeconds, const Duration(minutes: 10).inSeconds);
    expect(await focusRepository.getClockReviewCases(), isEmpty);
  });

  test('进程停止期间回拨未越过会话开始点也保留待核对证据', () async {
    final task = await createTask('重启后识别设备后跳');
    final started = await focusRepository.startSession(
      taskId: task.id,
      mode: FocusChainMode.regular,
      duration: const Duration(minutes: 10),
    );
    wallTime = wallTime.add(const Duration(minutes: 4));
    monotonicTime += const Duration(minutes: 4);
    await focusRepository.getSession(started.id);

    await focusRepository.dispose();
    focusRepositories.clear();
    wallTime = wallTime.subtract(const Duration(minutes: 2));
    monotonicTime = Duration.zero;
    focusRepository = _newFocusRepository(
      database: database,
      wallTime: () => wallTime,
      monotonicTime: () => monotonicTime,
      register: focusRepositories.add,
    );

    final recovered = (await focusRepository.getActiveSession())!;
    final reviewCase = (await focusRepository.getClockReviewCases()).single;
    expect(recovered.status, FocusSessionStatus.active);
    expect(recovered.isFailed, isFalse);
    expect(recovered.effectiveSeconds, const Duration(minutes: 4).inSeconds);
    expect(reviewCase.direction, FocusClockChangeDirection.backward);
    expect(reviewCase.canAcceptMonotonicEstimate, isFalse);
    expect(reviewCase.interval.isAwaitingClockReview, isTrue);
    expect(
      reviewCase.interval.observedStartedAt,
      started.startedAt.add(const Duration(minutes: 4)),
    );
    expect(reviewCase.interval.observedEndedAt, wallTime);
  });
}

LocalFocusRepository _newFocusRepository({
  required PactaDatabase database,
  required DateTime Function() wallTime,
  required Duration Function() monotonicTime,
  required void Function(LocalFocusRepository repository) register,
}) {
  final repository = LocalFocusRepository(
    database: database,
    userId: 'clock-user',
    now: wallTime,
    monotonicNow: monotonicTime,
  );
  register(repository);
  return repository;
}
