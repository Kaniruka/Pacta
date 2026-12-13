import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../tasks/task_database.dart' as db;
import '../update/business_write_gate.dart';
import 'focus_chain_engine.dart';
import 'focus_models.dart';
import 'focus_session_store.dart';

/// Owns device-clock observation, due-session settlement and the watchdog that
/// keeps a running session settling even while no screen reads it.
class FocusSessionSettlement {
  FocusSessionSettlement({
    required this.database,
    required this.userId,
    required this.store,
    required this.now,
    required this.injectedMonotonicNow,
    required this.clockJumpDetectionEnabled,
    required this.lifecycleAccess,
    required this.publish,
    required this.getSession,
    this.onSettled,
    this.writeGate,
  });

  final db.PactaDatabase database;
  final String userId;
  final FocusSessionStore store;
  final DateTime Function() now;
  final Duration Function()? injectedMonotonicNow;
  final bool clockJumpDetectionEnabled;
  final UserLifecycleAccess lifecycleAccess;
  final Future<void> Function() publish;

  /// 专注结算完成后的自动上传意图；进行中时钟心跳与设备时钟恢复不报告。
  final void Function()? onSettled;
  final Future<FocusSession?> Function(String sessionId) getSession;

  /// 强制更新锁定期间冻结结算写入；deferred 阶段仍放行让当前会话自然收尾。
  final BusinessWriteGate? writeGate;
  late final String clockEpochId = const Uuid().v4();
  final Stopwatch _monotonicStopwatch = Stopwatch()..start();
  FocusClockSample? _lastClockSample;
  Timer? _clockWatchdog;
  Future<void>? _clockObservation;

  Future<void> observeDeviceClock() {
    final inFlight = _clockObservation;
    if (inFlight != null) return inFlight;
    final next = observeDeviceClockOnce();
    _clockObservation = next;
    return next.whenComplete(() {
      if (identical(_clockObservation, next)) _clockObservation = null;
    });
  }

  Future<void> observeDeviceClockOnce() async {
    final sample = sampleClock();
    final previous = _lastClockSample;
    _lastClockSample = sample;
    if (!clockJumpDetectionEnabled) return;
    final activeRows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.status.equals('active')))
            .get();
    var mutated = false;
    for (final row in activeRows) {
      final session = store.sessionFromRow(row);
      final updated = previous == null
          ? recoverSessionFromPreviousProcess(
              session: session,
              sample: sample,
              clockEpochId: clockEpochId,
            )
          : applyClockJumpToSession(
              session: session,
              previous: previous,
              current: sample,
              clockEpochId: clockEpochId,
            );
      if (updated == null) continue;
      await store.saveSession(updated);
      mutated = true;
    }
    if (mutated) await publish();
  }

  Future<void> settleDueSessions() async {
    if (writeGate?.allowsWrites == false) return;
    await observeDeviceClock();
    final clockSample = sampleClock();
    await _persistActiveClockCheckpoint(clockSample);
    final now = clockSample.wallTime;
    final rows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.status.equals('active'))
              ..where(
                (session) => session.reviewDisposition.equals(
                  FocusRecordDisposition.accepted.storageValue,
                ),
              ))
            .get();
    var settledAny = false;
    for (final row in rows) {
      final monotonicElapsed = activeElapsedSeconds(
        decodeFocusIntervals(row.effectiveIntervals),
        clockSample,
        clockEpochId,
      );
      final dueByMonotonic = monotonicElapsed >= row.durationSeconds;
      if (dueByMonotonic || !row.endsAt.isAfter(now)) {
        await completeSession(
          row.id,
          now: dueByMonotonic ? row.endsAt : now,
          reportSettlement: false,
        );
        settledAny = true;
      }
    }
    if (settledAny) _reportSettlement();
    if (settledAny) await publish();
    await refreshWatchdog();
  }

  Future<void> _persistActiveClockCheckpoint(FocusClockSample sample) async {
    if (!clockJumpDetectionEnabled) return;
    final rows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.status.equals('active')))
            .get();
    for (final row in rows) {
      final intervals = decodeFocusIntervals(row.effectiveIntervals);
      final openIndex = intervals.lastIndexWhere((i) => i.endedAt == null);
      if (openIndex < 0) continue;
      final open = intervals[openIndex];
      if (open.clockEpochId != clockEpochId) continue;
      if (open.monotonicCheckpointMicroseconds ==
          sample.monotonic.inMicroseconds) {
        continue;
      }
      final wallSample = sample.wallTime.isAfter(row.endsAt)
          ? row.endsAt
          : sample.wallTime;
      final lastObserved = open.lastObservedWallTime;
      final checkpointWallTime =
          lastObserved == null || wallSample.isAfter(lastObserved)
          ? wallSample
          : lastObserved;
      intervals[openIndex] = open.copyWith(
        monotonicCheckpointMicroseconds: sample.monotonic.inMicroseconds,
        lastObservedWallTime: checkpointWallTime,
      );
      await (database.update(database.focusSessions)
            ..where((session) => session.userId.equals(userId))
            ..where((session) => session.id.equals(row.id)))
          .write(
            db.FocusSessionsCompanion(
              effectiveIntervals: Value(encodeFocusIntervals(intervals)),
            ),
          );
    }
  }

  Future<void> completeSession(
    String sessionId, {
    required DateTime now,
    FocusSessionCompletionType completionType =
        FocusSessionCompletionType.countdown,
    String? completionRuleText,
    bool reportSettlement = true,
  }) async {
    var completed = false;
    await database.transaction(() async {
      final row = await store.sessionRow(sessionId);
      final isEarlyCompletion =
          completionType == FocusSessionCompletionType.precedentRule;
      if (row == null ||
          (!isEarlyCompletion &&
              (row.status != 'active' || row.endsAt.isAfter(now))) ||
          (isEarlyCompletion &&
              row.status != 'active' &&
              row.status != 'paused')) {
        return;
      }
      final clockSample = sampleClock();
      final completedAt = isEarlyCompletion ? now : row.endsAt;
      var intervals = closeIntervalForRow(
        row,
        completedAt,
        clockSample: clockSample,
      );
      if (!isEarlyCompletion) {
        intervals = settleCountdownIntervals(
          durationSeconds: row.durationSeconds,
          intervals: intervals,
          completedAt: completedAt,
        );
      }
      final seconds = reliableIntervalSeconds(intervals);
      if (isEarlyCompletion && seconds <= 0) {
        throw StateError('至少需要有有效专注时间才能提前完成。');
      }
      await (database.update(database.focusSessions)
            ..where((session) => session.userId.equals(userId))
            ..where((session) => session.id.equals(sessionId)))
          .write(
            db.FocusSessionsCompanion(
              status: const Value('completed'),
              completedAt: Value(completedAt),
              effectiveSeconds: Value(seconds),
              completionType: Value(completionType.storageValue),
              completionRuleText: Value(completionRuleText),
              pausedAt: const Value(null),
              effectiveIntervals: Value(encodeFocusIntervals(intervals)),
            ),
          );
      completed = true;
      if (row.reviewDisposition ==
          FocusRecordDisposition.accepted.storageValue) {
        final existingNode =
            await (database.select(database.focusNodes)
                  ..where((node) => node.userId.equals(userId))
                  ..where((node) => node.id.equals(sessionId)))
                .getSingleOrNull();
        if (existingNode == null) {
          await database
              .into(database.focusNodes)
              .insert(
                db.FocusNodesCompanion.insert(
                  userId: userId,
                  id: sessionId,
                  sessionId: sessionId,
                  taskId: row.taskId,
                  mode: row.mode,
                  createdAt: completedAt,
                  effectiveSeconds: seconds,
                ),
              );
          await store.addTaskProgress(row.taskId, seconds);
          if (!intervals.any((interval) => interval.isAwaitingClockReview)) {
            final record =
                await (database.select(database.focusChainRecords)
                      ..where((entry) => entry.userId.equals(userId))
                      ..where((entry) => entry.mode.equals(row.mode)))
                    .getSingleOrNull();
            final current = (record?.currentConsecutive ?? 0) + 1;
            final best = current > (record?.bestConsecutive ?? 0)
                ? current
                : (record?.bestConsecutive ?? 0);
            await database
                .into(database.focusChainRecords)
                .insertOnConflictUpdate(
                  db.FocusChainRecordsCompanion.insert(
                    userId: userId,
                    mode: row.mode,
                    currentConsecutive: Value(current),
                    bestConsecutive: Value(best),
                    updatedAt: completedAt,
                  ),
                );
          }
        }
      }
    });
    if (completed && reportSettlement) _reportSettlement();
  }

  void _reportSettlement() => onSettled?.call();

  List<FocusTimeInterval> closeIntervalForRow(
    db.FocusSession row,
    DateTime endedAt, {
    FocusClockSample? clockSample,
  }) => closeOpenFocusInterval(
    intervals: decodeFocusIntervals(row.effectiveIntervals),
    status: switch (row.status) {
      'active' => FocusSessionStatus.active,
      'paused' => FocusSessionStatus.paused,
      'failed' => FocusSessionStatus.failed,
      _ => FocusSessionStatus.completed,
    },
    startedAt: row.startedAt,
    pausedAt: row.pausedAt,
    pausedSeconds: row.pausedSeconds,
    durationSeconds: row.durationSeconds,
    endedAt: endedAt,
    clockEpochId: clockEpochId,
    clockSample: clockSample,
  );

  FocusClockSample sampleClock() => FocusClockSample(
    wallTime: now().toUtc(),
    monotonic:
        injectedMonotonicNow?.call() ??
        (clockJumpDetectionEnabled
            ? _monotonicStopwatch.elapsed
            : Duration(microseconds: now().toUtc().microsecondsSinceEpoch)),
  );

  void ensureWatchdog() {
    if (_clockWatchdog != null) return;
    _clockWatchdog = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(settleDueSessions());
    });
  }

  Future<void> refreshWatchdog() async {
    if (!clockJumpDetectionEnabled) {
      _clockWatchdog?.cancel();
      _clockWatchdog = null;
      return;
    }
    final active =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.status.equals('active'))
              ..limit(1))
            .getSingleOrNull();
    if (active == null) {
      _clockWatchdog?.cancel();
      _clockWatchdog = null;
    } else {
      ensureWatchdog();
    }
  }

  Future<FocusSession> failSession({
    required String sessionId,
    required String failureReason,
  }) async {
    final reason = requireFocusFailureReason(failureReason);
    await settleDueSessions();
    await lifecycleAccess.requireActive();
    final clockSample = sampleClock();
    final now = clockSample.wallTime;
    var failed = false;
    await database.transaction(() async {
      final row = await store.sessionRow(sessionId);
      if (row == null) throw StateError('专注会话不存在或已不属于当前用户。');
      if (row.status == 'failed') return;
      if (row.status == 'completed') {
        await (database.update(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.id.equals(row.id)))
            .write(
              db.FocusSessionsCompanion(
                status: const Value('failed'),
                failureReason: Value(reason),
                completionRuleText: const Value(null),
                pausedAt: const Value(null),
              ),
            );
        await (database.delete(database.focusNodes)
              ..where((node) => node.userId.equals(userId))
              ..where((node) => node.sessionId.equals(row.id)))
            .go();
        await store.recomputeChainRecordFromHistory(row.mode, now);
        failed = true;
        return;
      }
      final intervals = closeIntervalForRow(row, now, clockSample: clockSample);
      final effectiveSeconds = reliableIntervalSeconds(intervals);
      await (database.update(database.focusSessions)
            ..where((session) => session.userId.equals(userId))
            ..where((session) => session.id.equals(sessionId)))
          .write(
            db.FocusSessionsCompanion(
              status: const Value('failed'),
              completedAt: Value(now),
              pausedAt: const Value(null),
              effectiveSeconds: Value(effectiveSeconds),
              failureReason: Value(reason),
              effectiveIntervals: Value(encodeFocusIntervals(intervals)),
            ),
          );
      failed = true;
      if (row.reviewDisposition ==
          FocusRecordDisposition.accepted.storageValue) {
        await store.addTaskProgress(row.taskId, effectiveSeconds);
        // 区间待核对时，链历史把本次结算投影为「时钟待核对」：既不推进
        // 也不重置链号（见规格「单端时钟校准审核」）。因此不得断链清零，
        // 保留当前与最高连击，与 buildFocusChainHistory 的首屏同源。
        if (!intervals.any((interval) => interval.isAwaitingClockReview)) {
          final record =
              await (database.select(database.focusChainRecords)
                    ..where((entry) => entry.userId.equals(userId))
                    ..where((entry) => entry.mode.equals(row.mode)))
                  .getSingleOrNull();
          await database
              .into(database.focusChainRecords)
              .insertOnConflictUpdate(
                db.FocusChainRecordsCompanion.insert(
                  userId: userId,
                  mode: row.mode,
                  currentConsecutive: const Value(0),
                  bestConsecutive: Value(record?.bestConsecutive ?? 0),
                  updatedAt: now,
                ),
              );
        }
      }
    });
    if (failed) _reportSettlement();
    await refreshWatchdog();
    await publish();
    return (await getSession(sessionId))!;
  }

  Future<List<FocusClockReviewCase>> getClockReviewCases() async =>
      buildFocusClockReviewCases(await store.getSessionsWithoutSettling());

  Future<void> deferClockReviewCase(String caseId) => _updateClockReview(
    caseId,
    (interval) =>
        interval.copyWith(clockReviewStatus: FocusClockReviewStatus.deferred),
  );

  Future<void> resolveClockReviewCase({
    required String caseId,
    required FocusClockReviewDecision decision,
  }) => _updateClockReview(
    caseId,
    (interval) => resolveClockReviewInterval(interval, decision),
  );

  Future<void> _updateClockReview(
    String caseId,
    FocusTimeInterval Function(FocusTimeInterval interval) update,
  ) async {
    await lifecycleAccess.requireActive();
    final parsed = parseClockReviewCaseId(caseId);
    final row = await store.sessionRow(parsed.sessionId);
    if (row == null) throw StateError('专注记录已不存在。');
    final session = store.sessionFromRow(row);
    if (parsed.intervalIndex < 0 ||
        parsed.intervalIndex >= session.effectiveIntervals.length) {
      throw StateError('这段时钟证据已不存在。');
    }
    final intervals = [...session.effectiveIntervals];
    final interval = intervals[parsed.intervalIndex];
    if (!interval.isAwaitingClockReview) return;
    intervals[parsed.intervalIndex] = update(interval);
    final updated = FocusSession(
      id: session.id,
      taskId: session.taskId,
      mode: session.mode,
      durationSeconds: session.durationSeconds,
      startedAt: session.startedAt,
      endsAt: session.endsAt,
      status: session.status,
      completedAt: session.completedAt,
      effectiveSeconds: reliableIntervalSeconds(intervals),
      completionType: session.completionType,
      completionRuleText: session.completionRuleText,
      pausedAt: session.pausedAt,
      pausedSeconds: session.pausedSeconds,
      pauseRuleText: session.pauseRuleText,
      failureReason: session.failureReason,
      appointmentId: session.appointmentId,
      effectiveIntervals: intervals,
      reviewDisposition: session.reviewDisposition,
      reviewDispositionUpdatedAt: session.reviewDispositionUpdatedAt,
      configurationBasisSourceId: session.configurationBasisSourceId,
      outcomeBasisSourceId: session.outcomeBasisSourceId,
    );
    await store.saveSession(updated);
    if (!session.status.isUnfinished) {
      await store.reconcileFocusEffectsAfterDispositionChanges(
        updates: {updated.id: updated},
      );
      await store.reconcileTaskFocusProgressFromSessions();
    }
    await publish();
  }

  void dispose() {
    _clockWatchdog?.cancel();
    _clockWatchdog = null;
  }
}
