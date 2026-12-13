import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../sync/cloud_auto_upload_signal.dart';
import '../tasks/task_database.dart' as db;
import '../update/business_write_gate.dart';
import 'focus_appointment_store.dart';
import 'focus_chain_engine.dart';
import 'focus_models.dart';
import 'focus_repository_interface.dart';
import 'focus_session_settlement.dart';
import 'focus_session_store.dart';

export 'focus_repository_interface.dart';
export 'unavailable_focus_repository.dart' show UnavailableFocusRepository;

class LocalFocusRepository implements FocusRepository {
  LocalFocusRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
    Duration Function()? monotonicNow,
    this.autoUploadSignal,
    this.writeGate,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now,
       _injectedMonotonicNow = monotonicNow,
       _clockJumpDetectionEnabled = now == null || monotonicNow != null {
    _store = FocusSessionStore(database: database, userId: userId, now: _now);
    _settlement = FocusSessionSettlement(
      database: database,
      userId: userId,
      store: _store,
      now: _now,
      injectedMonotonicNow: _injectedMonotonicNow,
      clockJumpDetectionEnabled: _clockJumpDetectionEnabled,
      lifecycleAccess: this.lifecycleAccess,
      publish: _publish,
      getSession: getSession,
      onSettled: () => autoUploadSignal?.call(
        CloudAutoUploadScope.focusAppointmentSettlement,
      ),
      writeGate: writeGate,
    );
    _appointments = FocusAppointmentStore(
      store: _store,
      lifecycleAccess: this.lifecycleAccess,
      now: _now,
      sampleClock: _settlement.sampleClock,
      clockEpochId: _settlement.clockEpochId,
      settleDueSessions: _settlement.settleDueSessions,
      getSession: getSession,
      publish: _publish,
      onSettled: () => autoUploadSignal?.call(
        CloudAutoUploadScope.focusAppointmentSettlement,
      ),
      writeGate: writeGate,
    );
  }

  final db.PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;

  /// 专注或预约结算完成后报告自动上传意图；计时心跳与准备倒计时不报告。
  final CloudAutoUploadSignal? autoUploadSignal;

  /// 强制更新锁定期间冻结业务写入的共享闸门。
  final BusinessWriteGate? writeGate;
  final DateTime Function() _now;
  final Duration Function()? _injectedMonotonicNow;
  final bool _clockJumpDetectionEnabled;
  final _changes = StreamController<List<FocusSession>>.broadcast();
  final _uuid = const Uuid();
  late final FocusSessionStore _store;
  late final FocusAppointmentStore _appointments;
  late final FocusSessionSettlement _settlement;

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
  Future<List<FocusClockReviewCase>> getClockReviewCases() =>
      _settlement.getClockReviewCases();

  @override
  Future<void> deferClockReviewCase(String caseId) =>
      _settlement.deferClockReviewCase(caseId);

  @override
  Future<void> resolveClockReviewCase({
    required String caseId,
    required FocusClockReviewDecision decision,
  }) => _settlement.resolveClockReviewCase(caseId: caseId, decision: decision);

  @override
  Future<List<FocusSession>> getSessions() async {
    await _appointments.settleDueAppointments();
    await _settlement.settleDueSessions();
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
    await _settlement.settleDueSessions();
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
    await _settlement.settleDueSessions();
    return computeFocusMonthMetrics(
      sessions: await _store.getSessionsWithoutSettling(),
      timeZoneId: timeZoneId,
      month: month,
    );
  }

  @override
  Future<FocusSession?> getActiveSession() async {
    await _appointments.settleDueAppointments();
    await _settlement.settleDueSessions();
    final row = await _store.activeSessionRow();
    return row == null ? null : _store.sessionFromRow(row);
  }

  @override
  Future<FocusSession?> getSession(String sessionId) async {
    await _appointments.settleDueAppointments();
    await _settlement.settleDueSessions();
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
    writeGate?.requireWritesAllowed();
    validateFocusDuration(duration);
    final task = await _store.taskForStart(taskId);
    requireLockedChainMode(task.classification, mode);
    if (task.isComplete) throw StateError('已完成任务不能开始新的专注。');

    await _appointments.settleDueAppointments();
    await _settlement.settleDueSessions();
    await lifecycleAccess.requireActive();
    final appointment = await _store.activeAppointmentRow();
    if (appointment != null) {
      throw StateError('已有预约准备，请先返回原流程或提前进入/取消预约。');
    }
    final existing = await getActiveSession();
    if (existing != null) return existing;

    final clockSample = _settlement.sampleClock();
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
          clockEpochId: _settlement.clockEpochId,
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
    _settlement.ensureWatchdog();
    await _publish();
    return session;
  }

  @override
  Future<void> settleDueSessions() async {
    await _appointments.settleDueAppointments();
    await _settlement.settleDueSessions();
  }

  @override
  Future<FocusSession> pauseSession(
    String sessionId, {
    required String ruleText,
  }) async {
    final normalizedRule = requirePrecedentRuleText(ruleText);
    await _settlement.settleDueSessions();
    await lifecycleAccess.requireActive();
    final clockSample = _settlement.sampleClock();
    final now = clockSample.wallTime;
    await database.transaction(() async {
      final row = await _store.sessionRow(sessionId);
      if (row == null) throw StateError('专注会话不存在或已不属于当前用户。');
      if (row.status != 'active') {
        if (row.status == 'paused') return;
        throw StateError('当前专注会话已经结算。');
      }
      final closed = _settlement.closeIntervalForRow(
        row,
        now,
        clockSample: clockSample,
      );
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
    await _settlement.refreshWatchdog();
    await _publish();
    return (await getSession(sessionId))!;
  }

  @override
  Future<FocusSession> resumeSession(String sessionId) async {
    await lifecycleAccess.requireActive();
    await _settlement.observeDeviceClock();
    final clockSample = _settlement.sampleClock();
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
      final intervals = _settlement.closeIntervalForRow(row, row.pausedAt!)
        ..add(
          FocusTimeInterval(
            startedAt: now,
            endedAt: null,
            clockEpochId: _settlement.clockEpochId,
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
    _settlement.ensureWatchdog();
    await _publish();
    return (await getSession(sessionId))!;
  }

  @override
  Future<FocusSession> completeEarlySession({
    required String sessionId,
    required String ruleText,
  }) async {
    final normalizedRule = requirePrecedentRuleText(ruleText);
    await _settlement.settleDueSessions();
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
    await _settlement.completeSession(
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
  }) => _settlement.failSession(
    sessionId: sessionId,
    failureReason: failureReason,
  );

  @override
  Future<FocusSession> markSessionFailed({
    required String sessionId,
    required String failureReason,
  }) => _settlement.failSession(
    sessionId: sessionId,
    failureReason: failureReason,
  );

  @override
  Future<void> updateFailureReason({
    required String sessionId,
    required String failureReason,
  }) async {
    writeGate?.requireWritesAllowed();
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
    writeGate?.requireWritesAllowed();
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
    _settlement.dispose();
    await _changes.close();
  }

  Future<void> _publish() async {
    if (_changes.hasListener) {
      _changes.add(await _store.getSessionsWithoutSettling());
    }
  }
}
