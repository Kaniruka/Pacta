import 'focus_models.dart';

export 'focus_metrics_projection.dart';

/// Paired wall-clock and monotonic sample taken at one instant.
class FocusClockSample {
  const FocusClockSample({required this.wallTime, required this.monotonic});

  final DateTime wallTime;
  final Duration monotonic;
}

/// Minimum wall-vs-monotonic drift that triggers single-device clock review.
const Duration focusClockJumpThreshold = Duration(seconds: 5);

/// Validates a session or appointment duration.
void validateFocusDuration(Duration duration) {
  if (duration <= Duration.zero) {
    throw ArgumentError('专注时长必须大于 0。');
  }
}

/// Validates and normalizes a failure reason.
String requireFocusFailureReason(String reason) {
  final normalized = reason.trim();
  if (normalized.isEmpty) throw ArgumentError('失败原因不能为空。');
  if (normalized.length > 200) throw ArgumentError('失败原因不能超过 200 字。');
  return normalized;
}

/// Validates and normalizes a precedent-rule text.
String requirePrecedentRuleText(String ruleText) {
  final normalized = ruleText.trim();
  if (normalized.isEmpty) throw ArgumentError('下必为例内容不能为空。');
  if (normalized.length > 500) throw ArgumentError('下必为例内容不能超过 500 字。');
  return normalized;
}

String clockReviewCaseId(String sessionId, int intervalIndex) =>
    '$sessionId:$intervalIndex';

({String sessionId, int intervalIndex}) parseClockReviewCaseId(String caseId) {
  final separator = caseId.lastIndexOf(':');
  if (separator <= 0) throw StateError('时钟核对记录不存在。');
  final sessionId = caseId.substring(0, separator);
  final intervalIndex = int.tryParse(caseId.substring(separator + 1));
  if (intervalIndex == null) throw StateError('时钟核对记录不存在。');
  return (sessionId: sessionId, intervalIndex: intervalIndex);
}

/// Applies a user's resolution decision to one awaiting-review interval.
FocusTimeInterval resolveClockReviewInterval(
  FocusTimeInterval interval,
  FocusClockReviewDecision decision,
) {
  if (decision == FocusClockReviewDecision.acceptMonotonicEstimate &&
      interval.measuredDurationSeconds == null) {
    throw StateError('这段时间缺少连续计时依据，只能保留已确认区间。');
  }
  return interval.copyWith(
    clockReviewStatus: FocusClockReviewStatus.resolved,
    excludeFromFocusProgress:
        decision == FocusClockReviewDecision.keepReliableTimeOnly,
    endedAt: decision == FocusClockReviewDecision.keepReliableTimeOnly
        ? interval.startedAt
        : interval.endedAt,
  );
}

/// Collects and orders all intervals awaiting clock review across [sessions].
List<FocusClockReviewCase> buildFocusClockReviewCases(
  Iterable<FocusSession> sessions,
) {
  final cases = <FocusClockReviewCase>[];
  for (final session in sessions) {
    var reliableSeconds = 0;
    for (var index = 0; index < session.effectiveIntervals.length; index++) {
      final interval = session.effectiveIntervals[index];
      if (interval.isAwaitingClockReview) {
        cases.add(
          FocusClockReviewCase(
            id: clockReviewCaseId(session.id, index),
            sessionId: session.id,
            taskId: session.taskId,
            direction: (interval.clockDiscrepancySeconds ?? 0) >= 0
                ? FocusClockChangeDirection.forward
                : FocusClockChangeDirection.backward,
            reliableSeconds: reliableSeconds,
            interval: interval,
          ),
        );
      } else {
        reliableSeconds += interval.durationSeconds;
      }
    }
  }
  cases.sort((left, right) {
    final leftAt = left.interval.observedEndedAt ?? left.interval.startedAt;
    final rightAt = right.interval.observedEndedAt ?? right.interval.startedAt;
    return rightAt.compareTo(leftAt);
  });
  return List.unmodifiable(cases);
}

/// Detects a wall-clock jump between [previous] and [current] and, if one
/// affects an active [session] owned by [clockEpochId], returns the updated
/// session with its reliable prefix preserved, an uncertain interval queued
/// for review, and a re-anchored open interval.
FocusSession? applyClockJumpToSession({
  required FocusSession session,
  required FocusClockSample previous,
  required FocusClockSample current,
  required String clockEpochId,
}) {
  if (session.status != FocusSessionStatus.active) return null;
  final wallDelta = current.wallTime.difference(previous.wallTime);
  final monotonicDelta = current.monotonic - previous.monotonic;
  final discrepancy = wallDelta - monotonicDelta;
  if (discrepancy.abs() < focusClockJumpThreshold) return null;

  final intervals = [...session.effectiveIntervals];
  final openIndex = intervals.lastIndexWhere(
    (interval) => interval.endedAt == null,
  );
  if (openIndex < 0) return null;
  final open = intervals[openIndex];
  final openedAt = open.monotonicStartedMicroseconds;
  if (open.clockEpochId != clockEpochId || openedAt == null) return null;

  final reliablePrefixSeconds =
      ((previous.monotonic.inMicroseconds - openedAt) /
              Duration.microsecondsPerSecond)
          .floor()
          .clamp(0, session.durationSeconds);
  intervals.removeAt(openIndex);
  if (previous.wallTime.isAfter(open.startedAt) && reliablePrefixSeconds > 0) {
    intervals.add(
      FocusTimeInterval(
        startedAt: open.startedAt,
        endedAt: previous.wallTime,
        measuredDurationSeconds: reliablePrefixSeconds,
        clockEpochId: clockEpochId,
        monotonicStartedMicroseconds: openedAt,
        monotonicEndedMicroseconds: previous.monotonic.inMicroseconds,
      ),
    );
  }
  final uncertainSeconds = monotonicDelta.inSeconds.clamp(0, 86400);
  final uncertainStart = previous.wallTime;
  final uncertainEnd = uncertainStart.add(Duration(seconds: uncertainSeconds));
  // Keep the new segment ordered after the uncertain interval for a backward
  // jump, and re-anchor after the forward jump so wall-clock settlement cannot
  // finish the session immediately.
  final activeStart = current.wallTime.isAfter(uncertainEnd)
      ? current.wallTime
      : uncertainEnd;
  intervals.add(
    FocusTimeInterval(
      startedAt: uncertainStart,
      endedAt: uncertainEnd,
      measuredDurationSeconds: uncertainSeconds,
      clockEpochId: clockEpochId,
      monotonicStartedMicroseconds: previous.monotonic.inMicroseconds,
      monotonicEndedMicroseconds: current.monotonic.inMicroseconds,
      observedStartedAt: previous.wallTime,
      observedEndedAt: current.wallTime,
      clockDiscrepancySeconds: discrepancy.inSeconds,
      clockReviewStatus: FocusClockReviewStatus.pending,
    ),
  );
  intervals.add(
    FocusTimeInterval(
      startedAt: activeStart,
      endedAt: null,
      clockEpochId: clockEpochId,
      monotonicStartedMicroseconds: current.monotonic.inMicroseconds,
      monotonicCheckpointMicroseconds: current.monotonic.inMicroseconds,
      observedStartedAt: current.wallTime,
      lastObservedWallTime: current.wallTime,
    ),
  );
  final elapsedSeconds = activeElapsedSeconds(intervals, current, clockEpochId);
  final remainingSeconds = (session.durationSeconds - elapsedSeconds).clamp(
    0,
    session.durationSeconds,
  );
  return _sessionWithIntervals(
    session,
    intervals: intervals,
    endsAt: activeStart.add(Duration(seconds: remainingSeconds)),
  );
}

/// Recovers an active [session] whose open interval belongs to a previous
/// process epoch.
///
/// Returns `null` when the session has no open interval from an older epoch.
FocusSession? recoverSessionFromPreviousProcess({
  required FocusSession session,
  required FocusClockSample sample,
  required String clockEpochId,
}) {
  if (session.status != FocusSessionStatus.active) return null;
  final intervals = [...session.effectiveIntervals];
  final openIndex = intervals.lastIndexWhere(
    (interval) => interval.endedAt == null,
  );
  if (openIndex < 0) return null;
  final open = intervals[openIndex];
  if (open.clockEpochId == null || open.clockEpochId == clockEpochId) {
    return null;
  }

  intervals.removeAt(openIndex);
  final elapsedBeforeOpen = activeElapsedSeconds(
    intervals,
    sample,
    clockEpochId,
  );
  final remainingSeconds = (session.durationSeconds - elapsedBeforeOpen).clamp(
    0,
    session.durationSeconds,
  );
  final lastObservedWallTime = open.lastObservedWallTime ?? open.startedAt;
  final rolledBackDuringRestart = sample.wallTime.isBefore(
    lastObservedWallTime.subtract(focusClockJumpThreshold),
  );
  late DateTime recoveryStart;
  if (rolledBackDuringRestart) {
    final monoStart = open.monotonicStartedMicroseconds;
    final monoCheckpoint = open.monotonicCheckpointMicroseconds;
    final confirmedSeconds =
        monoStart == null ||
            monoCheckpoint == null ||
            monoCheckpoint < monoStart
        ? 0
        : ((monoCheckpoint - monoStart) / Duration.microsecondsPerSecond)
              .floor()
              .clamp(0, remainingSeconds);
    final confirmedEnd = open.startedAt.add(
      Duration(seconds: confirmedSeconds),
    );
    if (confirmedSeconds > 0) {
      intervals.add(
        open.copyWith(
          endedAt: confirmedEnd,
          measuredDurationSeconds: confirmedSeconds,
          observedEndedAt: lastObservedWallTime,
        ),
      );
    }
    recoveryStart = confirmedEnd.isAfter(lastObservedWallTime)
        ? confirmedEnd
        : lastObservedWallTime;
    // A rollback across process recovery cannot be measured by either
    // process's monotonic clock. Preserve the confirmed prefix and both wall
    // samples; the new interval resumes after that uncertain gap.
    intervals.add(
      FocusTimeInterval(
        startedAt: recoveryStart,
        endedAt: recoveryStart,
        clockEpochId: open.clockEpochId,
        monotonicStartedMicroseconds: open.monotonicStartedMicroseconds,
        monotonicCheckpointMicroseconds: open.monotonicCheckpointMicroseconds,
        lastObservedWallTime: lastObservedWallTime,
        observedStartedAt: lastObservedWallTime,
        observedEndedAt: sample.wallTime,
        clockDiscrepancySeconds: sample.wallTime
            .difference(lastObservedWallTime)
            .inSeconds,
        clockReviewStatus: FocusClockReviewStatus.pending,
      ),
    );
  } else {
    // A normal process restart keeps the core countdown recovery contract:
    // count the old open segment only up to its scheduled deadline.
    final recoveryEnd = sample.wallTime.isAfter(session.endsAt)
        ? session.endsAt
        : sample.wallTime;
    final recoveredSeconds = recoveryEnd
        .difference(open.startedAt)
        .inSeconds
        .clamp(0, remainingSeconds);
    final recoveredEnd = open.startedAt.add(
      Duration(seconds: recoveredSeconds),
    );
    if (recoveredSeconds > 0) {
      intervals.add(
        open.copyWith(
          endedAt: recoveredEnd,
          measuredDurationSeconds: recoveredSeconds,
          observedEndedAt: recoveryEnd,
        ),
      );
    }
    recoveryStart = sample.wallTime.isAfter(recoveredEnd)
        ? sample.wallTime
        : recoveredEnd;
  }
  if (recoveryStart.isBefore(session.endsAt)) {
    intervals.add(
      FocusTimeInterval(
        startedAt: recoveryStart,
        endedAt: null,
        clockEpochId: clockEpochId,
        monotonicStartedMicroseconds: sample.monotonic.inMicroseconds,
        monotonicCheckpointMicroseconds: sample.monotonic.inMicroseconds,
        lastObservedWallTime: sample.wallTime,
      ),
    );
  }
  return _sessionWithIntervals(session, intervals: intervals);
}

/// Closes any currently open interval on [session] at [endedAt].
List<FocusTimeInterval> closeOpenFocusInterval({
  required List<FocusTimeInterval> intervals,
  required FocusSessionStatus status,
  required DateTime startedAt,
  required DateTime? pausedAt,
  required int pausedSeconds,
  required int durationSeconds,
  required DateTime endedAt,
  required String clockEpochId,
  FocusClockSample? clockSample,
}) {
  final updated = [...intervals];
  final openIndex = updated.lastIndexWhere(
    (interval) => interval.endedAt == null,
  );
  if (openIndex >= 0) {
    final open = updated[openIndex];
    final activeEnd = status == FocusSessionStatus.paused && pausedAt != null
        ? pausedAt
        : endedAt;
    final monoStart = open.monotonicStartedMicroseconds;
    final hasSameEpochSample =
        clockSample != null &&
        open.clockEpochId == clockEpochId &&
        monoStart != null;
    var measuredSeconds = activeEnd.difference(open.startedAt).inSeconds;
    var closedAt = activeEnd;
    int? monoEnd;
    if (hasSameEpochSample) {
      measuredSeconds =
          ((clockSample.monotonic.inMicroseconds - monoStart) /
                  Duration.microsecondsPerSecond)
              .floor();
      final alreadyElapsed = activeElapsedSeconds(
        updated.where((interval) => !identical(interval, open)),
        clockSample,
        clockEpochId,
      );
      measuredSeconds = measuredSeconds.clamp(
        0,
        (durationSeconds - alreadyElapsed).clamp(0, durationSeconds),
      );
      monoEnd = clockSample.monotonic.inMicroseconds;
      if (measuredSeconds > 0 && !activeEnd.isAfter(open.startedAt)) {
        closedAt = open.startedAt.add(Duration(seconds: measuredSeconds));
      }
    }
    if (measuredSeconds <= 0 && !activeEnd.isAfter(open.startedAt)) {
      updated.removeAt(openIndex);
    } else {
      updated[openIndex] = open.copyWith(
        endedAt: closedAt,
        measuredDurationSeconds: measuredSeconds.clamp(0, durationSeconds),
        monotonicEndedMicroseconds: monoEnd,
        observedEndedAt: activeEnd,
      );
    }
    return updated;
  }
  if (updated.isNotEmpty) return updated;

  // Older sessions did not retain pause boundaries. Preserve their active
  // duration by placing the known paused time at the end of the interval.
  final activeEnd = status == FocusSessionStatus.paused && pausedAt != null
      ? pausedAt
      : endedAt;
  final estimatedEnd = activeEnd.subtract(Duration(seconds: pausedSeconds));
  if (!estimatedEnd.isAfter(startedAt)) return [];
  return [FocusTimeInterval(startedAt: startedAt, endedAt: estimatedEnd)];
}

/// 正常倒计时到点结算时，把末段区间的实测秒数补齐到会话预设时长。
///
/// 单调时钟按秒向下取整：墙钟刚跨过 `endsAt` 时，单调时钟往往只走了
/// 1499.95 秒，1499 便被记成 24 分 59 秒；中途暂停再继续时，每一段的余量
/// 都会各自丢失，缺口还会叠加。只在无待审/排除区间且末段恰好结束在
/// [completedAt] 时补足缺口。
List<FocusTimeInterval> settleCountdownIntervals({
  required int durationSeconds,
  required List<FocusTimeInterval> intervals,
  required DateTime completedAt,
}) {
  if (intervals.isEmpty) return intervals;
  if (intervals.any(
    (interval) =>
        interval.isAwaitingClockReview || interval.excludeFromFocusProgress,
  )) {
    return intervals;
  }
  final lastIndex = intervals.lastIndexWhere(
    (interval) => interval.endedAt != null,
  );
  if (lastIndex < 0) return intervals;
  final last = intervals[lastIndex];
  if (!last.endedAt!.isAtSameMomentAs(completedAt)) return intervals;
  final deficit = durationSeconds - reliableIntervalSeconds(intervals);
  if (deficit <= 0) return intervals;
  final settled = [...intervals];
  settled[lastIndex] = last.copyWith(
    measuredDurationSeconds: last.durationSeconds + deficit,
  );
  return settled;
}

/// Replays settled sessions for [mode] in chronological order to compute the
/// authoritative current and best streak.
({int currentConsecutive, int bestConsecutive}) replayFocusChainStreak(
  Iterable<FocusSession> sessions, {
  required FocusChainMode mode,
}) {
  final settled = [
    for (final session in sessions)
      if (session.mode == mode &&
          (session.status == FocusSessionStatus.completed ||
              session.status == FocusSessionStatus.failed))
        session,
  ];
  settled.sort((left, right) {
    final leftAt = (left.completedAt ?? left.endsAt).toUtc();
    final rightAt = (right.completedAt ?? right.endsAt).toUtc();
    final byTime = leftAt.compareTo(rightAt);
    return byTime == 0 ? left.id.compareTo(right.id) : byTime;
  });
  var current = 0;
  var best = 0;
  for (final session in settled) {
    if (session.effectiveIntervals.any(
      (interval) => interval.isAwaitingClockReview,
    )) {
      continue;
    }
    if (!session.reviewDisposition.contributesToFocusProgress) {
      continue;
    }
    if (session.status == FocusSessionStatus.completed) {
      current++;
      if (current > best) best = current;
    } else {
      current = 0;
    }
  }
  return (currentConsecutive: current, bestConsecutive: best);
}

int reliableIntervalSeconds(Iterable<FocusTimeInterval> intervals) =>
    intervals.fold<int>(0, (seconds, interval) {
      if (interval.isAwaitingClockReview || interval.excludeFromFocusProgress) {
        return seconds;
      }
      return seconds + interval.durationSeconds;
    });

int activeElapsedSeconds(
  Iterable<FocusTimeInterval> intervals,
  FocusClockSample sample,
  String clockEpochId,
) => intervals.fold<int>(0, (seconds, interval) {
  final endedAt = interval.endedAt;
  if (endedAt != null) return seconds + interval.durationSeconds;
  if (interval.clockEpochId != clockEpochId) return seconds;
  final start = interval.monotonicStartedMicroseconds;
  if (start == null) return seconds;
  final elapsed =
      ((sample.monotonic.inMicroseconds - start) /
              Duration.microsecondsPerSecond)
          .floor();
  return seconds + elapsed.clamp(0, 86400);
});

FocusSession _sessionWithIntervals(
  FocusSession session, {
  required List<FocusTimeInterval> intervals,
  DateTime? endsAt,
}) => FocusSession(
  id: session.id,
  appointmentId: session.appointmentId,
  taskId: session.taskId,
  mode: session.mode,
  durationSeconds: session.durationSeconds,
  startedAt: session.startedAt,
  endsAt: endsAt ?? session.endsAt,
  status: session.status,
  completedAt: session.completedAt,
  effectiveSeconds: reliableIntervalSeconds(intervals),
  completionType: session.completionType,
  completionRuleText: session.completionRuleText,
  pausedAt: session.pausedAt,
  pausedSeconds: session.pausedSeconds,
  pauseRuleText: session.pauseRuleText,
  failureReason: session.failureReason,
  effectiveIntervals: intervals,
  reviewDisposition: session.reviewDisposition,
  reviewDispositionUpdatedAt: session.reviewDispositionUpdatedAt,
  configurationBasisSourceId: session.configurationBasisSourceId,
  outcomeBasisSourceId: session.outcomeBasisSourceId,
);
