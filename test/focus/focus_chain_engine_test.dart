import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/focus/focus_chain_engine.dart';
import 'package:pacta/src/focus/focus_models.dart';

void main() {
  const epochA = 'epoch-a';
  const epochB = 'epoch-b';
  final t0 = DateTime.utc(2026, 11, 10, 8);

  FocusSession activeSession({
    String id = 's1',
    String taskId = 't1',
    FocusChainMode mode = FocusChainMode.regular,
    int durationSeconds = 600,
    DateTime? startedAt,
    DateTime? endsAt,
    List<FocusTimeInterval>? intervals,
  }) {
    final start = startedAt ?? t0;
    return FocusSession(
      id: id,
      taskId: taskId,
      mode: mode,
      durationSeconds: durationSeconds,
      startedAt: start,
      endsAt: endsAt ?? start.add(Duration(seconds: durationSeconds)),
      status: FocusSessionStatus.active,
      completedAt: null,
      effectiveSeconds: 0,
      effectiveIntervals:
          intervals ??
          [
            FocusTimeInterval(
              startedAt: start,
              endedAt: null,
              clockEpochId: epochA,
              monotonicStartedMicroseconds: 0,
              monotonicCheckpointMicroseconds: 0,
              lastObservedWallTime: start,
            ),
          ],
    );
  }

  group('Clock jump detection & cross-process recovery', () {
    test('ignores drift smaller than 5 seconds', () {
      final session = activeSession();
      final result = applyClockJumpToSession(
        session: session,
        previous: FocusClockSample(
          wallTime: t0.add(const Duration(seconds: 60)),
          monotonic: const Duration(seconds: 60),
        ),
        current: FocusClockSample(
          wallTime: t0.add(const Duration(seconds: 64)),
          monotonic: const Duration(seconds: 61),
        ),
        clockEpochId: epochA,
      );
      expect(result, isNull);
    });

    test('splits reliable prefix, pending uncertain interval, and re-anchored open interval on forward jump', () {
      final session = activeSession(durationSeconds: 600);
      final previous = FocusClockSample(
        wallTime: t0.add(const Duration(minutes: 4)),
        monotonic: const Duration(minutes: 4),
      );
      // Wall clock jumps forward +20 minutes while monotonic only advances +10s.
      final current = FocusClockSample(
        wallTime: t0.add(const Duration(minutes: 24)),
        monotonic: const Duration(minutes: 4, seconds: 10),
      );

      final updated = applyClockJumpToSession(
        session: session,
        previous: previous,
        current: current,
        clockEpochId: epochA,
      )!;

      expect(updated.effectiveIntervals, hasLength(3));
      expect(updated.effectiveIntervals[0].durationSeconds, 240);
      expect(updated.effectiveIntervals[1].isAwaitingClockReview, isTrue);
      expect(updated.effectiveIntervals[1].measuredDurationSeconds, 10);
      expect(updated.effectiveIntervals[1].clockDiscrepancySeconds, 1190);
      expect(updated.effectiveIntervals[2].endedAt, isNull);
      expect(updated.effectiveIntervals[2].startedAt, current.wallTime);
      // Reliable time excludes pending interval until resolved.
      expect(updated.effectiveSeconds, 240);
      // Remaining = 600 - (240 + 10) = 350s after activeStart.
      expect(
        updated.endsAt,
        current.wallTime.add(const Duration(seconds: 350)),
      );
    });

    test('recovers normal process restart capped at deadline vs rollback creating pending review case', () {
      final session = activeSession(
        durationSeconds: 600,
        intervals: [
          FocusTimeInterval(
            startedAt: t0,
            endedAt: null,
            clockEpochId: epochA,
            monotonicStartedMicroseconds: 0,
            monotonicCheckpointMicroseconds: const Duration(minutes: 4)
                .inMicroseconds,
            lastObservedWallTime: t0.add(const Duration(minutes: 4)),
          ),
        ],
      );

      final normalRestart = recoverSessionFromPreviousProcess(
        session: session,
        sample: FocusClockSample(
          wallTime: t0.add(const Duration(minutes: 6)),
          monotonic: Duration.zero,
        ),
        clockEpochId: epochB,
      )!;
      expect(normalRestart.effectiveSeconds, 360);
      expect(buildFocusClockReviewCases([normalRestart]), isEmpty);

      final rollbackRestart = recoverSessionFromPreviousProcess(
        session: session,
        sample: FocusClockSample(
          wallTime: t0.add(const Duration(minutes: 2)),
          monotonic: Duration.zero,
        ),
        clockEpochId: epochB,
      )!;
      expect(rollbackRestart.effectiveSeconds, 240);
      final cases = buildFocusClockReviewCases([rollbackRestart]);
      expect(cases, hasLength(1));
      expect(cases.single.direction, FocusClockChangeDirection.backward);
      expect(cases.single.canAcceptMonotonicEstimate, isFalse);
      expect(
        () => resolveClockReviewInterval(
          cases.single.interval,
          FocusClockReviewDecision.acceptMonotonicEstimate,
        ),
        throwsStateError,
      );
      final resolved = resolveClockReviewInterval(
        cases.single.interval,
        FocusClockReviewDecision.keepReliableTimeOnly,
      );
      expect(resolved.clockReviewStatus, FocusClockReviewStatus.resolved);
      expect(resolved.excludeFromFocusProgress, isTrue);
    });
  });

  group('Countdown settlement, streak replay, and timezone projections', () {
    test('compensates sub-second monotonic deficit on normal countdown completion only', () {
      final endsAt = t0.add(const Duration(minutes: 25));
      final raw = [
        FocusTimeInterval(
          startedAt: t0,
          endedAt: endsAt,
          measuredDurationSeconds: 1499,
        ),
      ];
      final settled = settleCountdownIntervals(
        durationSeconds: 1500,
        intervals: raw,
        completedAt: endsAt,
      );
      expect(reliableIntervalSeconds(settled), 1500);

      final withPending = [
        FocusTimeInterval(
          startedAt: t0,
          endedAt: t0.add(const Duration(minutes: 10)),
          measuredDurationSeconds: 600,
          clockReviewStatus: FocusClockReviewStatus.pending,
        ),
        FocusTimeInterval(
          startedAt: t0.add(const Duration(minutes: 10)),
          endedAt: endsAt,
          measuredDurationSeconds: 899,
        ),
      ];
      final unboosted = settleCountdownIntervals(
        durationSeconds: 1500,
        intervals: withPending,
        completedAt: endsAt,
      );
      expect(reliableIntervalSeconds(unboosted), 899);
    });

    test('replays focus chain streaks chronologically ignoring awaiting-review and non-accepted sessions', () {
      FocusSession settled(
        String id,
        int minuteOffset,
        FocusSessionStatus status, {
        FocusRecordDisposition disposition = FocusRecordDisposition.accepted,
        bool awaitingClockReview = false,
      }) {
        final start = t0.add(Duration(minutes: minuteOffset));
        final end = start.add(const Duration(minutes: 10));
        return FocusSession(
          id: id,
          taskId: 't1',
          mode: FocusChainMode.regular,
          durationSeconds: 600,
          startedAt: start,
          endsAt: end,
          status: status,
          completedAt: end,
          effectiveSeconds: 600,
          reviewDisposition: disposition,
          effectiveIntervals: [
            FocusTimeInterval(
              startedAt: start,
              endedAt: end,
              measuredDurationSeconds: 600,
              clockReviewStatus: awaitingClockReview
                  ? FocusClockReviewStatus.pending
                  : FocusClockReviewStatus.none,
            ),
          ],
        );
      }

      final replay = replayFocusChainStreak([
        settled('s3', 40, FocusSessionStatus.completed),
        settled('s1', 0, FocusSessionStatus.completed),
        settled('s2', 20, FocusSessionStatus.completed),
        settled('s4', 60, FocusSessionStatus.failed),
        settled('s5', 80, FocusSessionStatus.completed),
        settled(
          's6',
          100,
          FocusSessionStatus.failed,
          disposition: FocusRecordDisposition.duplicate,
        ),
        settled(
          's7',
          120,
          FocusSessionStatus.completed,
          awaitingClockReview: true,
        ),
      ], mode: FocusChainMode.regular);

      expect(replay.bestConsecutive, 3);
      expect(replay.currentConsecutive, 1);
    });

    test('splits cross-midnight intervals cleanly across calendar days in account time zone', () {
      // 2026-11-10 15:30Z..16:30Z is 23:30..00:30 in Asia/Shanghai (UTC+8).
      final start = DateTime.utc(2026, 11, 10, 15, 30);
      final end = DateTime.utc(2026, 11, 10, 16, 30);
      final session = FocusSession(
        id: 'cross-day',
        taskId: 't1',
        mode: FocusChainMode.regular,
        durationSeconds: 3600,
        startedAt: start,
        endsAt: end,
        status: FocusSessionStatus.completed,
        completedAt: end,
        effectiveSeconds: 3600,
        effectiveIntervals: [
          FocusTimeInterval(
            startedAt: start,
            endedAt: end,
            measuredDurationSeconds: 3600,
          ),
        ],
      );

      final month = computeFocusMonthMetrics(
        sessions: [session],
        timeZoneId: 'Asia/Shanghai',
        month: DateTime.utc(2026, 11, 1),
      );
      expect(month.totalActiveSeconds, 3600);
      expect(month.activeDayCount, 2);
      expect(month.days[9].activeSeconds, 1800); // Nov 10
      expect(month.days[10].activeSeconds, 1800); // Nov 11

      final encoded = encodeFocusIntervals(session.effectiveIntervals);
      final decoded = decodeFocusIntervals(encoded);
      expect(decoded, hasLength(1));
      expect(decoded.single.measuredDurationSeconds, 3600);
    });
  });
}
