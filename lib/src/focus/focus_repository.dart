import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../tasks/task_database.dart' as db;
import 'focus_appointment_store.dart';
import 'focus_chain_engine.dart';
import 'focus_models.dart';
import 'focus_session_store.dart';

export 'unavailable_focus_repository.dart' show UnavailableFocusRepository;

abstract interface class FocusRepository {
  Stream<List<FocusSession>> watchSessions();
  Stream<List<FocusClockReviewCase>> watchClockReviewCases();
  Future<List<FocusClockReviewCase>> getClockReviewCases();
  Future<void> deferClockReviewCase(String caseId);
  Future<void> resolveClockReviewCase({
    required String caseId,
    required FocusClockReviewDecision decision,
  });

  /// Watches dashboard metrics projected into the account display time zone
  /// [timeZoneId] (from `user_profiles`, falling back to `Etc/UTC`).
  Stream<FocusDashboardMetrics> watchDashboardMetrics({
    required String timeZoneId,
  });
  Future<FocusDashboardMetrics> getDashboardMetrics({
    required String timeZoneId,
  });

  /// Projects settled focus activity into the calendar month containing
  /// [month] using the account display time zone [timeZoneId].
  ///
  /// Only `month.year` and `month.month` are used.
  Future<FocusMonthMetrics> getMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  });

  /// Watches the calendar-month projection for [month] in [timeZoneId].
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  });
  Future<List<FocusSession>> getSessions();
  Future<FocusSession?> getSession(String sessionId);
  Future<FocusSession?> getActiveSession();
  Future<List<AppointmentPreparation>> getAppointments();
  Future<AppointmentPreparation?> getAppointment(String appointmentId);
  Future<AppointmentPreparation?> getActiveAppointment();
  Stream<AppointmentPreparation?> watchActiveAppointment();
  Future<AppointmentChainRecord> getAppointmentChainRecord();
  Future<FocusSession> startSession({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  });
  Future<AppointmentPreparation> startAppointment({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
    Duration preparation = AppointmentPreparationDuration.defaultDuration,
  });
  Future<AppointmentPreparation> updateAppointment({
    required String appointmentId,
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  });
  Future<FocusSession> enterAppointmentEarly(String appointmentId);
  Future<AppointmentPreparation> cancelAppointment({
    required String appointmentId,
    required String failureReason,
  });
  Future<void> settleDueAppointments();
  Future<void> settleDueSessions();
  Future<FocusSession> pauseSession(
    String sessionId, {
    required String ruleText,
  });
  Future<FocusSession> resumeSession(String sessionId);
  Future<FocusSession> completeEarlySession({
    required String sessionId,
    required String ruleText,
  });
  Future<FocusSession> abandonSession({
    required String sessionId,
    required String failureReason,
  });

  /// 把一条进行中或已完成的专注单向判为失败。
  ///
  /// 事后改判回收该会话生成的专注节点并按完整历史重算链连击，同时保留
  /// 原本累计的任务专注时长与有效区间；失败不可逆，已是失败的会话幂等
  /// 返回原记录。
  Future<FocusSession> markSessionFailed({
    required String sessionId,
    required String failureReason,
  });
  Future<void> updateFailureReason({
    required String sessionId,
    required String failureReason,
  });
  Future<void> updateNodeNote({required String nodeId, required String note});
  Future<List<FocusNode>> getNodes();
  Future<List<FocusChainRecord>> getChainRecords();
  Future<List<PrecedentRule>> getPrecedentRules();
  Future<PrecedentRule> createPrecedentRule({required String text});
  Future<PrecedentRule> updatePrecedentRule({
    required String ruleId,
    required String text,
  });
  Future<void> deletePrecedentRule(String ruleId);
  Future<FocusChainMode> getLastMode();
  Future<void> dispose();
}

class LocalFocusRepository implements FocusRepository {
  LocalFocusRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
    Duration Function()? monotonicNow,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now,
       _injectedMonotonicNow = monotonicNow,
       _clockJumpDetectionEnabled = now == null || monotonicNow != null {
    _store = FocusSessionStore(database: database, userId: userId, now: _now);
    _appointments = FocusAppointmentStore(
      store: _store,
      lifecycleAccess: this.lifecycleAccess,
      now: _now,
      sampleClock: _sampleClock,
      clockEpochId: _clockEpochId,
      settleDueSessions: _settleDueSessions,
      getSession: getSession,
      publish: _publish,
    );
  }

  final db.PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() _now;
  final Duration Function()? _injectedMonotonicNow;
  final bool _clockJumpDetectionEnabled;
  final _changes = StreamController<List<FocusSession>>.broadcast();
  final _uuid = const Uuid();
  final Stopwatch _monotonicStopwatch = Stopwatch()..start();
  late final String _clockEpochId = _uuid.v4();
  late final FocusSessionStore _store;
  late final FocusAppointmentStore _appointments;
  FocusClockSample? _lastClockSample;
  Timer? _clockWatchdog;
  Future<void>? _clockObservation;

  /// 旧记录缺少显式准备时长时沿用的历史值（15 分钟）。
  static const appointmentPreparationDuration =
      AppointmentPreparationDuration.defaultDuration;

  @override
  Stream<List<FocusSession>> watchSessions() async* {
    yield await getSessions();
    yield* _changes.stream;
  }

  @override
  Stream<List<FocusClockReviewCase>> watchClockReviewCases() async* {
    yield await getClockReviewCases();
    yield* _changes.stream.asyncMap((_) => getClockReviewCases());
  }

  @override
  Future<List<FocusClockReviewCase>> getClockReviewCases() async =>
      buildFocusClockReviewCases(await _store.getSessionsWithoutSettling());

  @override
  Future<void> deferClockReviewCase(String caseId) => _updateClockReview(
    caseId,
    (interval) =>
        interval.copyWith(clockReviewStatus: FocusClockReviewStatus.deferred),
  );

  @override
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
    final row = await _store.sessionRow(parsed.sessionId);
    if (row == null) throw StateError('专注记录已不存在。');
    final session = _store.sessionFromRow(row);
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
    await _store.saveSession(updated);
    if (!session.status.isUnfinished) {
      await _store.reconcileFocusEffectsAfterDispositionChanges(
        updates: {updated.id: updated},
      );
      await _store.reconcileTaskFocusProgressFromSessions();
    }
    await _publish();
  }

  @override
  Future<List<FocusSession>> getSessions() async {
    await _appointments.settleDueAppointments();
    await _settleDueSessions();
    return _store.getSessionsWithoutSettling();
  }

  @override
  Stream<FocusDashboardMetrics> watchDashboardMetrics({
    required String timeZoneId,
  }) => watchSessions().asyncMap(
    (_) => getDashboardMetrics(timeZoneId: timeZoneId),
  );

  @override
  Future<FocusDashboardMetrics> getDashboardMetrics({
    required String timeZoneId,
  }) async {
    await _settleDueSessions();
    return computeFocusDashboardMetrics(
      sessions: await _store.getSessionsWithoutSettling(),
      timeZoneId: timeZoneId,
      nowUtc: _now().toUtc(),
    );
  }

  @override
  Stream<FocusMonthMetrics> watchMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) => watchSessions().asyncMap(
    (_) => getMonthMetrics(timeZoneId: timeZoneId, month: month),
  );

  @override
  Future<FocusMonthMetrics> getMonthMetrics({
    required String timeZoneId,
    required DateTime month,
  }) async {
    await _settleDueSessions();
    return computeFocusMonthMetrics(
      sessions: await _store.getSessionsWithoutSettling(),
      timeZoneId: timeZoneId,
      month: month,
    );
  }

  @override
  Future<FocusSession?> getActiveSession() async {
    await _appointments.settleDueAppointments();
    await _settleDueSessions();
    final row = await _store.activeSessionRow();
    return row == null ? null : _store.sessionFromRow(row);
  }

  @override
  Future<FocusSession?> getSession(String sessionId) async {
    await _appointments.settleDueAppointments();
    await _settleDueSessions();
    final row = await _store.sessionRow(sessionId);
    return row == null ? null : _store.sessionFromRow(row);
  }

  @override
  Future<List<AppointmentPreparation>> getAppointments() =>
      _appointments.getAppointments();

  @override
  Future<AppointmentPreparation?> getAppointment(String appointmentId) =>
      _appointments.getAppointment(appointmentId);

  @override
  Future<AppointmentPreparation?> getActiveAppointment() =>
      _appointments.getActiveAppointment();

  @override
  Stream<AppointmentPreparation?> watchActiveAppointment() async* {
    yield await getActiveAppointment();
    yield* _changes.stream.asyncMap((_) => getActiveAppointment());
  }

  @override
  Future<AppointmentChainRecord> getAppointmentChainRecord() =>
      _appointments.getAppointmentChainRecord();

  @override
  Future<AppointmentPreparation> startAppointment({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
    Duration preparation = AppointmentPreparationDuration.defaultDuration,
  }) => _appointments.startAppointment(
    taskId: taskId,
    mode: mode,
    duration: duration,
    preparation: preparation,
  );

  @override
  Future<AppointmentPreparation> updateAppointment({
    required String appointmentId,
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  }) => _appointments.updateAppointment(
    appointmentId: appointmentId,
    taskId: taskId,
    mode: mode,
    duration: duration,
  );

  @override
  Future<FocusSession> enterAppointmentEarly(String appointmentId) =>
      _appointments.enterAppointmentEarly(appointmentId);

  @override
  Future<AppointmentPreparation> cancelAppointment({
    required String appointmentId,
    required String failureReason,
  }) => _appointments.cancelAppointment(
    appointmentId: appointmentId,
    failureReason: failureReason,
  );

  @override
  Future<void> settleDueAppointments() => _appointments.settleDueAppointments();

  @override
  Future<List<PrecedentRule>> getPrecedentRules() =>
      _appointments.getPrecedentRules();

  @override
  Future<PrecedentRule> createPrecedentRule({required String text}) =>
      _appointments.createPrecedentRule(text: text);

  @override
  Future<PrecedentRule> updatePrecedentRule({
    required String ruleId,
    required String text,
  }) => _appointments.updatePrecedentRule(ruleId: ruleId, text: text);

  @override
  Future<void> deletePrecedentRule(String ruleId) =>
      _appointments.deletePrecedentRule(ruleId);

  @override
  Future<FocusSession> startSession({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  }) async {
    validateFocusDuration(duration);
    final task = await _store.taskForStart(taskId);
    if (task.isComplete) throw StateError('已完成任务不能开始新的专注。');

    await _appointments.settleDueAppointments();
    await _settleDueSessions();
    await lifecycleAccess.requireActive();
    final appointment = await _store.activeAppointmentRow();
    if (appointment != null) {
      throw StateError('已有预约准备，请先返回原流程或提前进入/取消预约。');
    }
    final existing = await getActiveSession();
    if (existing != null) return existing;

    final clockSample = _sampleClock();
    final startedAt = clockSample.wallTime;
    final session = FocusSession(
      id: _uuid.v4(),
      taskId: taskId,
      mode: mode,
      durationSeconds: duration.inSeconds,
      startedAt: startedAt,
      endsAt: startedAt.add(duration),
      status: FocusSessionStatus.active,
      completedAt: null,
      effectiveSeconds: 0,
      effectiveIntervals: [
        FocusTimeInterval(
          startedAt: startedAt,
          endedAt: null,
          clockEpochId: _clockEpochId,
          monotonicStartedMicroseconds: clockSample.monotonic.inMicroseconds,
          monotonicCheckpointMicroseconds: clockSample.monotonic.inMicroseconds,
          lastObservedWallTime: clockSample.wallTime,
        ),
      ],
    );
    await database.transaction(() async {
      await _store.saveSession(session);
      await _store.saveLastMode(mode);
    });
    _ensureClockWatchdog();
    await _publish();
    return session;
  }

  @override
  Future<void> settleDueSessions() async {
    await _appointments.settleDueAppointments();
    await _settleDueSessions();
  }

  @override
  Future<FocusSession> pauseSession(
    String sessionId, {
    required String ruleText,
  }) async {
    final normalizedRule = requirePrecedentRuleText(ruleText);
    await _settleDueSessions();
    await lifecycleAccess.requireActive();
    final clockSample = _sampleClock();
    final now = clockSample.wallTime;
    await database.transaction(() async {
      final row = await _store.sessionRow(sessionId);
      if (row == null) throw StateError('专注会话不存在或已不属于当前用户。');
      if (row.status != 'active') {
        if (row.status == 'paused') return;
        throw StateError('当前专注会话已经结算。');
      }
      final closed = _closeIntervalForRow(row, now, clockSample: clockSample);
      await (database.update(database.focusSessions)
            ..where((session) => session.userId.equals(userId))
            ..where((session) => session.id.equals(sessionId)))
          .write(
            db.FocusSessionsCompanion(
              status: const Value('paused'),
              pausedAt: Value(now),
              pauseRuleText: Value(normalizedRule),
              effectiveIntervals: Value(encodeFocusIntervals(closed)),
            ),
          );
    });
    await _refreshClockWatchdog();
    await _publish();
    return (await getSession(sessionId))!;
  }

  @override
  Future<FocusSession> resumeSession(String sessionId) async {
    await lifecycleAccess.requireActive();
    await _observeDeviceClock();
    final clockSample = _sampleClock();
    final now = clockSample.wallTime;
    await database.transaction(() async {
      final row = await _store.sessionRow(sessionId);
      if (row == null) throw StateError('专注会话不存在或已不属于当前用户。');
      if (row.status == 'active') return;
      if (row.status != 'paused' || row.pausedAt == null) {
        throw StateError('当前专注会话不能继续。');
      }
      final pausedSeconds = now.difference(row.pausedAt!).inSeconds;
      final closedIntervals = decodeFocusIntervals(row.effectiveIntervals);
      final remainingSeconds =
          (row.durationSeconds - reliableIntervalSeconds(closedIntervals))
              .clamp(0, row.durationSeconds);
      final intervals = _closeIntervalForRow(row, row.pausedAt!)
        ..add(
          FocusTimeInterval(
            startedAt: now,
            endedAt: null,
            clockEpochId: _clockEpochId,
            monotonicStartedMicroseconds: clockSample.monotonic.inMicroseconds,
            monotonicCheckpointMicroseconds:
                clockSample.monotonic.inMicroseconds,
            lastObservedWallTime: clockSample.wallTime,
          ),
        );
      await (database.update(database.focusSessions)
            ..where((session) => session.userId.equals(userId))
            ..where((session) => session.id.equals(sessionId)))
          .write(
            db.FocusSessionsCompanion(
              status: const Value('active'),
              endsAt: Value(now.add(Duration(seconds: remainingSeconds))),
              pausedAt: const Value(null),
              pausedSeconds: Value(row.pausedSeconds + pausedSeconds),
              effectiveIntervals: Value(encodeFocusIntervals(intervals)),
            ),
          );
    });
    _ensureClockWatchdog();
    await _publish();
    return (await getSession(sessionId))!;
  }

  @override
  Future<FocusSession> completeEarlySession({
    required String sessionId,
    required String ruleText,
  }) async {
    final normalizedRule = requirePrecedentRuleText(ruleText);
    await _settleDueSessions();
    await lifecycleAccess.requireActive();
    final existing = await _store.sessionRow(sessionId);
    if (existing == null) throw StateError('专注会话不存在或已不属于当前用户。');
    if (existing.status == 'completed') {
      if (existing.completionType ==
          FocusSessionCompletionType.precedentRule.storageValue) {
        return (await getSession(sessionId))!;
      }
      throw StateError('正常完成的专注不能改为提前完成。');
    }
    if (existing.status == 'failed') {
      throw StateError('失败的专注不能改为提前完成。');
    }
    await _completeSession(
      sessionId,
      now: _now().toUtc(),
      completionType: FocusSessionCompletionType.precedentRule,
      completionRuleText: normalizedRule,
    );
    await _publish();
    return (await getSession(sessionId))!;
  }

  @override
  Future<FocusSession> abandonSession({
    required String sessionId,
    required String failureReason,
  }) => _failSession(sessionId: sessionId, failureReason: failureReason);

  @override
  Future<FocusSession> markSessionFailed({
    required String sessionId,
    required String failureReason,
  }) => _failSession(sessionId: sessionId, failureReason: failureReason);

  Future<FocusSession> _failSession({
    required String sessionId,
    required String failureReason,
  }) async {
    final reason = requireFocusFailureReason(failureReason);
    await _settleDueSessions();
    await lifecycleAccess.requireActive();
    final clockSample = _sampleClock();
    final now = clockSample.wallTime;
    await database.transaction(() async {
      final row = await _store.sessionRow(sessionId);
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
        await _store.recomputeChainRecordFromHistory(row.mode, now);
        return;
      }
      final intervals = _closeIntervalForRow(
        row,
        now,
        clockSample: clockSample,
      );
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
      if (row.reviewDisposition ==
          FocusRecordDisposition.accepted.storageValue) {
        await _store.addTaskProgress(row.taskId, effectiveSeconds);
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
    });
    await _refreshClockWatchdog();
    await _publish();
    return (await getSession(sessionId))!;
  }

  @override
  Future<void> updateFailureReason({
    required String sessionId,
    required String failureReason,
  }) async {
    await lifecycleAccess.requireActive();
    final reason = requireFocusFailureReason(failureReason);
    final row = await _store.sessionRow(sessionId);
    if (row == null) throw StateError('专注会话不存在或已不属于当前用户。');
    if (row.status != 'failed') throw StateError('只有失败的专注可以编辑失败原因。');
    await (database.update(database.focusSessions)
          ..where((session) => session.userId.equals(userId))
          ..where((session) => session.id.equals(sessionId)))
        .write(db.FocusSessionsCompanion(failureReason: Value(reason)));
    await _publish();
  }

  @override
  Future<void> updateNodeNote({
    required String nodeId,
    required String note,
  }) async {
    await lifecycleAccess.requireActive();
    final normalized = note.trim();
    if (normalized.length > 500) throw ArgumentError('节点备注不能超过 500 字。');
    final row =
        await (database.select(database.focusNodes)
              ..where((node) => node.userId.equals(userId))
              ..where((node) => node.id.equals(nodeId)))
            .getSingleOrNull();
    if (row == null) throw StateError('专注节点不存在或已不属于当前用户。');
    await (database.update(database.focusNodes)
          ..where((node) => node.userId.equals(userId))
          ..where((node) => node.id.equals(nodeId)))
        .write(
          db.FocusNodesCompanion(
            note: Value(normalized.isEmpty ? null : normalized),
          ),
        );
    await _publish();
  }

  @override
  Future<List<FocusNode>> getNodes() async {
    final rows =
        await (database.select(database.focusNodes)
              ..where((node) => node.userId.equals(userId))
              ..orderBy([(node) => OrderingTerm.desc(node.createdAt)]))
            .get();
    return [for (final row in rows) _store.nodeFromRow(row)];
  }

  @override
  Future<List<FocusChainRecord>> getChainRecords() async {
    final rows = await (database.select(
      database.focusChainRecords,
    )..where((record) => record.userId.equals(userId))).get();
    final byMode = {
      for (final row in rows) row.mode: _store.recordFromRow(row),
    };
    final now = _now().toUtc();
    return [
      for (final mode in FocusChainMode.values)
        byMode[mode.storageValue] ??
            FocusChainRecord(
              mode: mode,
              currentConsecutive: 0,
              bestConsecutive: 0,
              updatedAt: now,
            ),
    ];
  }

  @override
  Future<FocusChainMode> getLastMode() async {
    final row = await (database.select(
      database.focusPreferences,
    )..where((entry) => entry.userId.equals(userId))).getSingleOrNull();
    return row == null
        ? FocusChainMode.regular
        : FocusChainMode.fromStorage(row.lastMode);
  }

  @override
  Future<void> dispose() async {
    _clockWatchdog?.cancel();
    _clockWatchdog = null;
    await _changes.close();
  }

  Future<void> _observeDeviceClock() {
    final inFlight = _clockObservation;
    if (inFlight != null) return inFlight;
    final next = _observeDeviceClockOnce();
    _clockObservation = next;
    return next.whenComplete(() {
      if (identical(_clockObservation, next)) _clockObservation = null;
    });
  }

  Future<void> _observeDeviceClockOnce() async {
    final sample = _sampleClock();
    final previous = _lastClockSample;
    _lastClockSample = sample;
    if (!_clockJumpDetectionEnabled) return;
    final activeRows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.status.equals('active')))
            .get();
    var mutated = false;
    for (final row in activeRows) {
      final session = _store.sessionFromRow(row);
      final updated = previous == null
          ? recoverSessionFromPreviousProcess(
              session: session,
              sample: sample,
              clockEpochId: _clockEpochId,
            )
          : applyClockJumpToSession(
              session: session,
              previous: previous,
              current: sample,
              clockEpochId: _clockEpochId,
            );
      if (updated == null) continue;
      await _store.saveSession(updated);
      mutated = true;
    }
    if (mutated) await _publish();
  }

  Future<void> _settleDueSessions() async {
    await _observeDeviceClock();
    final clockSample = _sampleClock();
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
        _clockEpochId,
      );
      final dueByMonotonic = monotonicElapsed >= row.durationSeconds;
      if (dueByMonotonic || !row.endsAt.isAfter(now)) {
        await _completeSession(row.id, now: dueByMonotonic ? row.endsAt : now);
        settledAny = true;
      }
    }
    if (settledAny) await _publish();
    await _refreshClockWatchdog();
  }

  Future<void> _persistActiveClockCheckpoint(FocusClockSample sample) async {
    if (!_clockJumpDetectionEnabled) return;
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
      if (open.clockEpochId != _clockEpochId) continue;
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

  Future<void> _completeSession(
    String sessionId, {
    required DateTime now,
    FocusSessionCompletionType completionType =
        FocusSessionCompletionType.countdown,
    String? completionRuleText,
  }) async {
    await database.transaction(() async {
      final row = await _store.sessionRow(sessionId);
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
      final clockSample = _sampleClock();
      final completedAt = isEarlyCompletion ? now : row.endsAt;
      var intervals = _closeIntervalForRow(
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
          await _store.addTaskProgress(row.taskId, seconds);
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
  }

  List<FocusTimeInterval> _closeIntervalForRow(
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
    clockEpochId: _clockEpochId,
    clockSample: clockSample,
  );

  FocusClockSample _sampleClock() => FocusClockSample(
    wallTime: _now().toUtc(),
    monotonic:
        _injectedMonotonicNow?.call() ??
        (_clockJumpDetectionEnabled
            ? _monotonicStopwatch.elapsed
            : Duration(microseconds: _now().toUtc().microsecondsSinceEpoch)),
  );

  void _ensureClockWatchdog() {
    if (_clockWatchdog != null) return;
    _clockWatchdog = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_settleDueSessions());
    });
  }

  Future<void> _refreshClockWatchdog() async {
    if (!_clockJumpDetectionEnabled) {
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
      _ensureClockWatchdog();
    }
  }

  Future<void> _publish() async {
    if (_changes.hasListener) {
      _changes.add(await _store.getSessionsWithoutSettling());
    }
  }
}
