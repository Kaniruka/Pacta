import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../tasks/task_database.dart' as db;
import '../update/business_write_gate.dart';
import 'focus_chain_engine.dart';
import 'focus_models.dart';
import 'focus_session_store.dart';

/// Internal persistence delegate for appointment preparation & precedent rules.
class FocusAppointmentStore {
  FocusAppointmentStore({
    required this.store,
    required this.lifecycleAccess,
    required this.now,
    required this.sampleClock,
    required this.clockEpochId,
    required this.settleDueSessions,
    required this.getSession,
    required this.publish,
    this.onSettled,
    this.writeGate,
  });

  final FocusSessionStore store;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() now;
  final FocusClockSample Function() sampleClock;
  final String clockEpochId;
  final Future<void> Function() settleDueSessions;
  final Future<FocusSession?> Function(String sessionId) getSession;
  final Future<void> Function() publish;

  /// 预约结算完成后的自动上传意图；开始、改期与准备心跳不报告。
  final void Function()? onSettled;

  /// 强制更新锁定期间冻结业务写入的共享闸门。
  final BusinessWriteGate? writeGate;

  final _uuid = const Uuid();
  Future<void>? _appointmentSettlement;

  db.PactaDatabase get _database => store.database;
  String get _userId => store.userId;

  Future<List<AppointmentPreparation>> getAppointments() async {
    await settleDueAppointments();
    final rows =
        await (_database.select(_database.focusAppointments)
              ..where((appointment) => appointment.userId.equals(_userId))
              ..orderBy([
                (appointment) => OrderingTerm.desc(appointment.startedAt),
              ]))
            .get();
    return [for (final row in rows) store.appointmentFromRow(row)];
  }

  Future<AppointmentPreparation?> getAppointment(String appointmentId) async {
    await settleDueAppointments();
    final row = await store.appointmentRow(appointmentId);
    return row == null ? null : store.appointmentFromRow(row);
  }

  Future<AppointmentPreparation?> getActiveAppointment() async {
    await settleDueAppointments();
    final row = await store.activeAppointmentRow();
    return row == null ? null : store.appointmentFromRow(row);
  }

  Future<AppointmentChainRecord> getAppointmentChainRecord() async {
    final row = await (_database.select(
      _database.appointmentChainRecords,
    )..where((record) => record.userId.equals(_userId))).getSingleOrNull();
    return row == null
        ? AppointmentChainRecord(
            currentConsecutive: 0,
            bestConsecutive: 0,
            updatedAt: now().toUtc(),
          )
        : AppointmentChainRecord(
            currentConsecutive: row.currentConsecutive,
            bestConsecutive: row.bestConsecutive,
            updatedAt: row.updatedAt,
          );
  }

  Future<AppointmentPreparation> startAppointment({
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
    Duration preparation = AppointmentPreparationDuration.defaultDuration,
  }) async {
    writeGate?.requireWritesAllowed();
    validateFocusDuration(duration);
    final preparationDuration = AppointmentPreparationDuration.validate(
      preparation,
    );
    final task = await store.taskForStart(taskId);
    requireLockedChainMode(task.classification, mode);
    if (task.isComplete) throw StateError('已完成任务不能开始新的预约。');

    await settleDueAppointments();
    await settleDueSessions();
    await lifecycleAccess.requireActive();
    final existing = await store.activeAppointmentRow();
    if (existing != null) return store.appointmentFromRow(existing);
    final activeSession = await store.activeSessionRow();
    if (activeSession != null) {
      throw StateError('已有进行中的专注，请先返回原流程或处理它的结束操作。');
    }

    // 采样必须是写入前的最后一步：结算、生命周期与冲突检查都排在它之前。
    final clockSample = sampleClock();
    final startedAt = clockSample.wallTime;
    final appointment = AppointmentPreparation(
      id: _uuid.v4(),
      taskId: taskId,
      mode: mode,
      durationSeconds: duration.inSeconds,
      startedAt: startedAt,
      endsAt: startedAt.add(preparationDuration),
      status: AppointmentPreparationStatus.active,
      settledAt: null,
      updatedAt: startedAt,
      preparationSeconds: preparationDuration.inSeconds,
    );
    await _database.transaction(() async {
      await store.saveAppointment(appointment);
      await store.saveLastMode(mode);
    });
    await publish();
    return appointment;
  }

  Future<AppointmentPreparation> updateAppointment({
    required String appointmentId,
    required String taskId,
    required FocusChainMode mode,
    required Duration duration,
  }) async {
    writeGate?.requireWritesAllowed();
    validateFocusDuration(duration);
    await settleDueAppointments();
    await lifecycleAccess.requireActive();
    final row = await store.appointmentRow(appointmentId);
    if (row == null) throw StateError('预约准备不存在或已不属于当前用户。');
    if (row.status != AppointmentPreparationStatus.active.storageValue) {
      throw StateError('预约准备已经结算，不能再修改配置。');
    }
    final task = await store.taskForStart(
      taskId,
      allowDeleted: taskId == row.taskId,
    );
    requireLockedChainMode(task.classification, mode);
    if (task.isComplete) throw StateError('已完成任务不能用于预约。');
    final updatedAt = now().toUtc();
    await _database.transaction(() async {
      await (_database.update(_database.focusAppointments)
            ..where((appointment) => appointment.userId.equals(_userId))
            ..where((appointment) => appointment.id.equals(appointmentId))
            ..where(
              (appointment) => appointment.reviewDisposition.equals(
                FocusRecordDisposition.accepted.storageValue,
              ),
            ))
          .write(
            db.FocusAppointmentsCompanion(
              taskId: Value(taskId),
              mode: Value(mode.storageValue),
              durationSeconds: Value(duration.inSeconds),
              configurationBasisSourceId: const Value(null),
              updatedAt: Value(updatedAt),
            ),
          );
    });
    await publish();
    return (await getAppointment(appointmentId))!;
  }

  Future<FocusSession> enterAppointmentEarly(String appointmentId) async {
    await settleDueAppointments();
    await lifecycleAccess.requireActive();
    final row = await store.appointmentRow(appointmentId);
    if (row == null) throw StateError('预约准备不存在或已不属于当前用户。');
    if (row.status == AppointmentPreparationStatus.failed.storageValue) {
      throw StateError('失败的预约不能进入专注。');
    }
    if (row.status == AppointmentPreparationStatus.succeeded.storageValue) {
      final existingSession = await store.sessionRow(
        row.sessionId ?? appointmentId,
      );
      if (existingSession == null) {
        throw StateError('预约已成功但对应的专注记录尚未恢复。');
      }
      return store.sessionFromRow(existingSession);
    }

    final clockSample = sampleClock();
    final currentWall = clockSample.wallTime;
    final session = FocusSession(
      id: row.sessionId ?? row.id,
      appointmentId: row.id,
      taskId: row.taskId,
      mode: FocusChainMode.fromStorage(row.mode),
      durationSeconds: row.durationSeconds,
      startedAt: currentWall,
      endsAt: currentWall.add(Duration(seconds: row.durationSeconds)),
      status: FocusSessionStatus.active,
      completedAt: null,
      effectiveSeconds: 0,
      effectiveIntervals: [
        FocusTimeInterval(
          startedAt: currentWall,
          endedAt: null,
          clockEpochId: clockEpochId,
          monotonicStartedMicroseconds: clockSample.monotonic.inMicroseconds,
          monotonicCheckpointMicroseconds: clockSample.monotonic.inMicroseconds,
          lastObservedWallTime: currentWall,
        ),
      ],
      reviewDisposition: FocusRecordDisposition.fromStorage(
        row.reviewDisposition,
      ),
      reviewDispositionUpdatedAt: row.reviewDispositionUpdatedAt,
    );
    var settledNow = false;
    await _database.transaction(() async {
      final current = await store.appointmentRow(appointmentId);
      if (current == null ||
          current.status != AppointmentPreparationStatus.active.storageValue) {
        return;
      }
      await store.saveSession(session);
      final succeeded = await _succeedAppointment(
        appointmentId,
        sessionId: session.id,
        settledAt: currentWall,
        updatedAt: currentWall,
      );
      if (succeeded) {
        settledNow = true;
        if (current.reviewDisposition ==
            FocusRecordDisposition.accepted.storageValue) {
          await _incrementAppointmentRecord(currentWall);
        }
      }
    });
    if (settledNow) onSettled?.call();
    await publish();
    return (await getSession(session.id))!;
  }

  Future<AppointmentPreparation> cancelAppointment({
    required String appointmentId,
    required String failureReason,
  }) async {
    final reason = requireFocusFailureReason(failureReason);
    await settleDueAppointments();
    await lifecycleAccess.requireActive();
    final row = await store.appointmentRow(appointmentId);
    if (row == null) throw StateError('预约准备不存在或已不属于当前用户。');
    if (row.status == AppointmentPreparationStatus.succeeded.storageValue) {
      throw StateError('成功的预约不能取消。');
    }
    if (row.status == AppointmentPreparationStatus.failed.storageValue) {
      return store.appointmentFromRow(row);
    }

    final timestamp = now().toUtc();
    var cancelled = false;
    await _database.transaction(() async {
      final current = await store.appointmentRow(appointmentId);
      if (current == null ||
          current.status != AppointmentPreparationStatus.active.storageValue) {
        return;
      }
      final changed =
          await (_database.update(_database.focusAppointments)
                ..where((appointment) => appointment.userId.equals(_userId))
                ..where((appointment) => appointment.id.equals(appointmentId)))
              .write(
                db.FocusAppointmentsCompanion(
                  status: const Value('failed'),
                  settledAt: Value(timestamp),
                  failureReason: Value(reason),
                  updatedAt: Value(timestamp),
                ),
              );
      if (changed == 0) return;
      cancelled = true;
      if (current.reviewDisposition ==
          FocusRecordDisposition.accepted.storageValue) {
        await _resetAppointmentRecord(timestamp);
      }
    });
    if (cancelled) onSettled?.call();
    await publish();
    return (await getAppointment(appointmentId))!;
  }

  Future<void> settleDueAppointments() {
    final inFlight = _appointmentSettlement;
    if (inFlight != null) return inFlight;
    final future = _settleDueAppointmentsInternal();
    _appointmentSettlement = future;
    return future.whenComplete(() {
      if (identical(_appointmentSettlement, future)) {
        _appointmentSettlement = null;
      }
    });
  }

  Future<List<PrecedentRule>> getPrecedentRules() async {
    final rows =
        await (_database.select(_database.focusPrecedentRules)
              ..where((rule) => rule.userId.equals(_userId))
              ..where((rule) => rule.deletedAt.isNull())
              ..orderBy([(rule) => OrderingTerm.desc(rule.updatedAt)]))
            .get();
    return [for (final row in rows) store.precedentRuleFromRow(row)];
  }

  Future<PrecedentRule> createPrecedentRule({required String text}) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final ruleText = requirePrecedentRuleText(text);
    final timestamp = now().toUtc();
    final rule = PrecedentRule(
      id: _uuid.v4(),
      text: ruleText,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    await _database
        .into(_database.focusPrecedentRules)
        .insert(
          db.FocusPrecedentRulesCompanion.insert(
            userId: _userId,
            id: rule.id,
            ruleText: rule.text,
            createdAt: rule.createdAt,
            updatedAt: rule.updatedAt,
          ),
        );
    return rule;
  }

  Future<PrecedentRule> updatePrecedentRule({
    required String ruleId,
    required String text,
  }) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final ruleText = requirePrecedentRuleText(text);
    final row =
        await (_database.select(_database.focusPrecedentRules)
              ..where((rule) => rule.userId.equals(_userId))
              ..where((rule) => rule.id.equals(ruleId)))
            .getSingleOrNull();
    if (row == null || row.deletedAt != null) {
      throw StateError('下必为例不存在或已删除。');
    }
    final timestamp = now().toUtc();
    await (_database.update(_database.focusPrecedentRules)
          ..where((rule) => rule.userId.equals(_userId))
          ..where((rule) => rule.id.equals(ruleId)))
        .write(
          db.FocusPrecedentRulesCompanion(
            ruleText: Value(ruleText),
            updatedAt: Value(timestamp),
          ),
        );
    return PrecedentRule(
      id: row.id,
      text: ruleText,
      createdAt: row.createdAt,
      updatedAt: timestamp,
    );
  }

  Future<void> deletePrecedentRule(String ruleId) async {
    writeGate?.requireWritesAllowed();
    await lifecycleAccess.requireActive();
    final row =
        await (_database.select(_database.focusPrecedentRules)
              ..where((rule) => rule.userId.equals(_userId))
              ..where((rule) => rule.id.equals(ruleId)))
            .getSingleOrNull();
    if (row == null || row.deletedAt != null) return;
    final timestamp = now().toUtc();
    await (_database.update(_database.focusPrecedentRules)
          ..where((rule) => rule.userId.equals(_userId))
          ..where((rule) => rule.id.equals(ruleId)))
        .write(
          db.FocusPrecedentRulesCompanion(
            updatedAt: Value(timestamp),
            deletedAt: Value(timestamp),
          ),
        );
  }

  Future<void> _settleDueAppointmentsInternal() async {
    if (writeGate?.allowsWrites == false) return;
    final timestamp = now().toUtc();
    final rows =
        await (_database.select(_database.focusAppointments)
              ..where((appointment) => appointment.userId.equals(_userId))
              ..where(
                (appointment) => appointment.status.equals(
                  AppointmentPreparationStatus.active.storageValue,
                ),
              )
              ..where(
                (appointment) => appointment.reviewDisposition.equals(
                  FocusRecordDisposition.accepted.storageValue,
                ),
              )
              ..where(
                (appointment) =>
                    appointment.endsAt.isSmallerOrEqualValue(timestamp),
              ))
            .get();
    for (final row in rows) {
      await _database.transaction(() async {
        final current = await store.appointmentRow(row.id);
        if (current == null ||
            current.status !=
                AppointmentPreparationStatus.active.storageValue ||
            current.reviewDisposition !=
                FocusRecordDisposition.accepted.storageValue) {
          return;
        }
        final sessionId = current.sessionId ?? current.id;
        final existingSession = await store.sessionRow(sessionId);
        if (existingSession == null) {
          final session = FocusSession(
            id: sessionId,
            appointmentId: current.id,
            taskId: current.taskId,
            mode: FocusChainMode.fromStorage(current.mode),
            durationSeconds: current.durationSeconds,
            startedAt: current.endsAt,
            endsAt: current.endsAt.add(
              Duration(seconds: current.durationSeconds),
            ),
            status: FocusSessionStatus.active,
            completedAt: null,
            effectiveSeconds: 0,
            effectiveIntervals: [
              FocusTimeInterval(startedAt: current.endsAt, endedAt: null),
            ],
          );
          await store.saveSession(session);
        }
        final succeeded = await _succeedAppointment(
          current.id,
          sessionId: sessionId,
          settledAt: current.endsAt,
          updatedAt: timestamp,
        );
        if (succeeded) {
          await _incrementAppointmentRecord(current.endsAt);
        }
      });
    }
    if (rows.isNotEmpty) {
      onSettled?.call();
      await publish();
    }
  }

  Future<bool> _succeedAppointment(
    String appointmentId, {
    required String sessionId,
    required DateTime settledAt,
    required DateTime updatedAt,
  }) async {
    final update = _database.update(_database.focusAppointments)
      ..where((appointment) => appointment.userId.equals(_userId))
      ..where((appointment) => appointment.id.equals(appointmentId))
      ..where(
        (appointment) => appointment.status.equals(
          AppointmentPreparationStatus.active.storageValue,
        ),
      );
    final changed = await update.write(
      db.FocusAppointmentsCompanion(
        status: const Value('succeeded'),
        settledAt: Value(settledAt),
        sessionId: Value(sessionId),
        updatedAt: Value(updatedAt),
      ),
    );
    return changed > 0;
  }

  Future<void> _incrementAppointmentRecord(DateTime updatedAt) async {
    final current = await (_database.select(
      _database.appointmentChainRecords,
    )..where((record) => record.userId.equals(_userId))).getSingleOrNull();
    final consecutive = (current?.currentConsecutive ?? 0) + 1;
    final best = consecutive > (current?.bestConsecutive ?? 0)
        ? consecutive
        : (current?.bestConsecutive ?? 0);
    await _database
        .into(_database.appointmentChainRecords)
        .insertOnConflictUpdate(
          db.AppointmentChainRecordsCompanion.insert(
            userId: _userId,
            currentConsecutive: Value(consecutive),
            bestConsecutive: Value(best),
            updatedAt: updatedAt,
          ),
        );
  }

  Future<void> _resetAppointmentRecord(DateTime updatedAt) async {
    final current = await (_database.select(
      _database.appointmentChainRecords,
    )..where((record) => record.userId.equals(_userId))).getSingleOrNull();
    await _database
        .into(_database.appointmentChainRecords)
        .insertOnConflictUpdate(
          db.AppointmentChainRecordsCompanion.insert(
            userId: _userId,
            currentConsecutive: const Value(0),
            bestConsecutive: Value(current?.bestConsecutive ?? 0),
            updatedAt: updatedAt,
          ),
        );
  }
}
