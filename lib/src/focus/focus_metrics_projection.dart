import 'dart:convert';

import 'package:timezone/timezone.dart' as timezone;

import '../time/pacta_time_zones.dart';
import 'focus_models.dart';

/// Aggregates accepted focus progress seconds per task across [sessions].
Map<String, int> computeTaskFocusProgressSeconds(
  Iterable<FocusSession> sessions,
) {
  final secondsByTask = <String, int>{};
  for (final session in sessions) {
    if (!contributesToFocusProjection(session)) continue;
    final effectiveSeconds = focusSecondsForProjection(session);
    if (effectiveSeconds <= 0) continue;
    secondsByTask.update(
      session.taskId,
      (seconds) => seconds + effectiveSeconds,
      ifAbsent: () => effectiveSeconds,
    );
  }
  return secondsByTask;
}

/// Computes the 7-day rolling focus dashboard metrics in [timeZoneId].
FocusDashboardMetrics computeFocusDashboardMetrics({
  required Iterable<FocusSession> sessions,
  required String timeZoneId,
  required DateTime nowUtc,
}) {
  final zoneId = PactaTimeZones.contains(timeZoneId) ? timeZoneId : 'Etc/UTC';
  final location = PactaTimeZones.location(zoneId);
  final focusProgressByTask = <String, int>{};
  final secondsByDay = <String, int>{};
  var totalSeconds = 0;

  for (final session in sessions) {
    if (!contributesToFocusProjection(session)) continue;
    final intervals = effectiveIntervalsForProjection(session);
    final sessionSeconds = intervals.fold<int>(
      0,
      (sum, interval) => sum + interval.durationSeconds,
    );
    if (sessionSeconds <= 0) continue;
    focusProgressByTask.update(
      session.taskId,
      (seconds) => seconds + sessionSeconds,
      ifAbsent: () => sessionSeconds,
    );
    totalSeconds += sessionSeconds;
    for (final interval in intervals) {
      addIntervalByCalendarDay(interval, location, secondsByDay);
    }
  }

  final localNow = timezone.TZDateTime.from(nowUtc.toUtc(), location);
  final today = timezone.TZDateTime(
    location,
    localNow.year,
    localNow.month,
    localNow.day,
  );
  const dayCount = 7;
  final recentActivity = [
    for (var daysAgo = dayCount - 1; daysAgo >= 0; daysAgo--)
      _activityDay(
        timezone.TZDateTime(
          location,
          today.year,
          today.month,
          today.day - daysAgo,
        ),
        secondsByDay,
      ),
  ];

  return FocusDashboardMetrics(
    focusProgressSecondsByTask: Map.unmodifiable(focusProgressByTask),
    recentActivity: List.unmodifiable(recentActivity),
    totalAcceptedFocusSeconds: totalSeconds,
    displayTimeZoneId: zoneId,
  );
}

/// Computes the calendar-month focus projection in [timeZoneId].
FocusMonthMetrics computeFocusMonthMetrics({
  required Iterable<FocusSession> sessions,
  required String timeZoneId,
  required DateTime month,
}) {
  final zoneId = PactaTimeZones.contains(timeZoneId) ? timeZoneId : 'Etc/UTC';
  final location = PactaTimeZones.location(zoneId);
  final monthStart = DateTime.utc(month.year, month.month);
  final secondsByDay = <String, int>{};
  for (final session in sessions) {
    if (!contributesToFocusProjection(session)) continue;
    for (final interval in effectiveIntervalsForProjection(session)) {
      addIntervalByCalendarDay(interval, location, secondsByDay);
    }
  }

  final dayCount = DateTime.utc(monthStart.year, monthStart.month + 1, 0).day;
  final days = <FocusActivityDay>[];
  var totalSeconds = 0;
  var activeDayCount = 0;
  for (var dayOfMonth = 1; dayOfMonth <= dayCount; dayOfMonth++) {
    final date = DateTime.utc(monthStart.year, monthStart.month, dayOfMonth);
    final seconds =
        secondsByDay[_calendarDateKey(date.year, date.month, date.day)] ?? 0;
    if (seconds > 0) {
      totalSeconds += seconds;
      activeDayCount++;
    }
    days.add(FocusActivityDay(date: date, activeSeconds: seconds));
  }

  return FocusMonthMetrics(
    displayTimeZoneId: zoneId,
    month: monthStart,
    days: List.unmodifiable(days),
    totalActiveSeconds: totalSeconds,
    activeDayCount: activeDayCount,
  );
}

/// Sessions that may contribute effective focus time.
bool contributesToFocusProjection(FocusSession session) =>
    (session.status == FocusSessionStatus.completed ||
        session.status == FocusSessionStatus.failed) &&
    session.reviewDisposition.contributesToFocusProgress;

List<FocusTimeInterval> effectiveIntervalsForProjection(FocusSession session) {
  final closedIntervals = session.effectiveIntervals
      .where(
        (interval) =>
            interval.endedAt != null &&
            interval.durationSeconds > 0 &&
            !interval.isAwaitingClockReview &&
            !interval.excludeFromFocusProgress,
      )
      .toList();
  if (closedIntervals.isNotEmpty) return closedIntervals;
  if (session.effectiveIntervals.isNotEmpty) return const [];
  if (session.effectiveSeconds <= 0) return const [];
  return [
    FocusTimeInterval(
      startedAt: session.startedAt,
      endedAt: session.startedAt.add(
        Duration(seconds: session.effectiveSeconds),
      ),
    ),
  ];
}

int focusSecondsForProjection(FocusSession session) =>
    effectiveIntervalsForProjection(
      session,
    ).fold<int>(0, (seconds, interval) => seconds + interval.durationSeconds);

void addIntervalByCalendarDay(
  FocusTimeInterval interval,
  timezone.Location location,
  Map<String, int> secondsByDay,
) {
  final end = interval.endedAt?.toUtc();
  if (end == null) return;
  var cursor = interval.startedAt.toUtc();
  if (!end.isAfter(cursor)) return;
  final intervalSeconds = interval.durationSeconds;
  if (intervalSeconds <= 0) return;
  final segments = <(String, int)>[];
  var segmentMicroseconds = 0;
  while (cursor.isBefore(end)) {
    final localCursor = timezone.TZDateTime.from(cursor, location);
    final nextDay = timezone.TZDateTime(
      location,
      localCursor.year,
      localCursor.month,
      localCursor.day + 1,
    ).toUtc();
    final boundary = nextDay.isAfter(cursor)
        ? nextDay
        : cursor.add(const Duration(days: 1));
    final segmentEnd = end.isBefore(boundary) ? end : boundary;
    final microseconds = segmentEnd.difference(cursor).inMicroseconds;
    if (microseconds > 0) {
      segments.add((
        _calendarDateKey(localCursor.year, localCursor.month, localCursor.day),
        microseconds,
      ));
      segmentMicroseconds += microseconds;
    }
    cursor = segmentEnd;
  }
  if (segments.isEmpty || segmentMicroseconds <= 0) return;
  if (segments.length == 1) {
    final key = segments.single.$1;
    secondsByDay.update(
      key,
      (seconds) => seconds + intervalSeconds,
      ifAbsent: () => intervalSeconds,
    );
    return;
  }
  var remaining = intervalSeconds;
  for (var index = 0; index < segments.length; index++) {
    final (key, microseconds) = segments[index];
    final share = index == segments.length - 1
        ? remaining
        : ((intervalSeconds * microseconds) ~/ segmentMicroseconds).clamp(
            0,
            remaining,
          );
    if (share > 0) {
      secondsByDay.update(
        key,
        (seconds) => seconds + share,
        ifAbsent: () => share,
      );
      remaining -= share;
    }
  }
}

String encodeFocusIntervals(List<FocusTimeInterval> intervals) =>
    jsonEncode([for (final interval in intervals) _intervalToJson(interval)]);

List<FocusTimeInterval> decodeFocusIntervals(String encoded) {
  try {
    return _intervalsFromJsonValue(jsonDecode(encoded));
  } on FormatException {
    return const [];
  }
}

FocusActivityDay _activityDay(
  timezone.TZDateTime date,
  Map<String, int> secondsByDay,
) => FocusActivityDay(
  date: DateTime.utc(date.year, date.month, date.day),
  activeSeconds:
      secondsByDay[_calendarDateKey(date.year, date.month, date.day)] ?? 0,
);

String _calendarDateKey(int year, int month, int day) =>
    '${year.toString().padLeft(4, '0')}-'
    '${month.toString().padLeft(2, '0')}-'
    '${day.toString().padLeft(2, '0')}';

Map<String, Object?> _intervalToJson(FocusTimeInterval interval) => {
  'started_at': _utcIso8601(interval.startedAt),
  'ended_at': interval.endedAt == null ? null : _utcIso8601(interval.endedAt!),
  'measured_duration_seconds': interval.measuredDurationSeconds,
  'clock_epoch_id': interval.clockEpochId,
  'monotonic_started_microseconds': interval.monotonicStartedMicroseconds,
  'monotonic_ended_microseconds': interval.monotonicEndedMicroseconds,
  'monotonic_checkpoint_microseconds': interval.monotonicCheckpointMicroseconds,
  'last_observed_wall_time': interval.lastObservedWallTime == null
      ? null
      : _utcIso8601(interval.lastObservedWallTime!),
  'observed_started_at': interval.observedStartedAt == null
      ? null
      : _utcIso8601(interval.observedStartedAt!),
  'observed_ended_at': interval.observedEndedAt == null
      ? null
      : _utcIso8601(interval.observedEndedAt!),
  'clock_discrepancy_seconds': interval.clockDiscrepancySeconds,
  'clock_review_status': interval.clockReviewStatus.storageValue,
  'exclude_from_focus_progress': interval.excludeFromFocusProgress,
};

List<FocusTimeInterval> _intervalsFromJsonValue(Object? value) {
  if (value is! List) return const [];
  final intervals = <FocusTimeInterval>[];
  for (final raw in value) {
    if (raw is! Map) continue;
    final item = Map<String, dynamic>.from(raw);
    final startedAt = item['started_at'];
    if (startedAt is! String) continue;
    final endedAt = item['ended_at'];
    intervals.add(
      FocusTimeInterval(
        startedAt: DateTime.parse(startedAt).toUtc(),
        endedAt: endedAt is String ? DateTime.parse(endedAt).toUtc() : null,
        measuredDurationSeconds: _optionalJsonInt(
          item['measured_duration_seconds'],
        ),
        clockEpochId: item['clock_epoch_id'] as String?,
        monotonicStartedMicroseconds: _optionalJsonInt(
          item['monotonic_started_microseconds'],
        ),
        monotonicEndedMicroseconds: _optionalJsonInt(
          item['monotonic_ended_microseconds'],
        ),
        monotonicCheckpointMicroseconds: _optionalJsonInt(
          item['monotonic_checkpoint_microseconds'],
        ),
        lastObservedWallTime: item['last_observed_wall_time'] is String
            ? DateTime.parse(item['last_observed_wall_time'] as String).toUtc()
            : null,
        observedStartedAt: item['observed_started_at'] is String
            ? DateTime.parse(item['observed_started_at'] as String).toUtc()
            : null,
        observedEndedAt: item['observed_ended_at'] is String
            ? DateTime.parse(item['observed_ended_at'] as String).toUtc()
            : null,
        clockDiscrepancySeconds: _optionalJsonInt(
          item['clock_discrepancy_seconds'],
        ),
        clockReviewStatus: FocusClockReviewStatus.fromStorage(
          item['clock_review_status'] as String?,
        ),
        excludeFromFocusProgress:
            item['exclude_from_focus_progress'] as bool? ?? false,
      ),
    );
  }
  return intervals;
}

int? _optionalJsonInt(Object? value) => value is num ? value.toInt() : null;

String _utcIso8601(DateTime value) => value.toUtc().toIso8601String();
