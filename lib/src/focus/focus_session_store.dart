import 'package:drift/drift.dart';

import '../tasks/task_database.dart' as db;
import 'focus_chain_engine.dart';
import 'focus_chain_history.dart';
import 'focus_models.dart';

/// Internal Drift persistence & reconciliation helpers for [LocalFocusRepository].
class FocusSessionStore {
  const FocusSessionStore({
    required this.database,
    required this.userId,
    required this.now,
  });

  final db.PactaDatabase database;
  final String userId;
  final DateTime Function() now;

  Future<List<FocusSession>> getSessionsWithoutSettling() async {
    final rows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..orderBy([(session) => OrderingTerm.desc(session.startedAt)]))
            .get();
    return [for (final row in rows) sessionFromRow(row)];
  }

  Future<db.FocusSession?> sessionRow(String sessionId) {
    return (database.select(database.focusSessions)
          ..where((session) => session.userId.equals(userId))
          ..where((session) => session.id.equals(sessionId)))
        .getSingleOrNull();
  }

  Future<db.FocusAppointment?> appointmentRow(String appointmentId) {
    return (database.select(database.focusAppointments)
          ..where((appointment) => appointment.userId.equals(userId))
          ..where((appointment) => appointment.id.equals(appointmentId)))
        .getSingleOrNull();
  }

  Future<db.FocusAppointment?> activeAppointmentRow() {
    return (database.select(database.focusAppointments)
          ..where((appointment) => appointment.userId.equals(userId))
          ..where(
            (appointment) => appointment.status.equals(
              AppointmentPreparationStatus.active.storageValue,
            ),
          )
          ..orderBy([(appointment) => OrderingTerm.desc(appointment.startedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<db.FocusSession?> activeSessionRow() {
    return (database.select(database.focusSessions)
          ..where((session) => session.userId.equals(userId))
          ..where((session) => session.status.isIn(['active', 'paused']))
          ..orderBy([(session) => OrderingTerm.desc(session.startedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<db.LocalTask> taskForStart(
    String taskId, {
    bool allowDeleted = false,
  }) async {
    final task =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.id.equals(taskId)))
            .getSingleOrNull();
    if (task == null || (!allowDeleted && task.deletedAt != null)) {
      throw StateError('任务不存在或已删除。');
    }
    return task;
  }

  Future<void> saveSession(FocusSession session) async {
    await database
        .into(database.focusSessions)
        .insertOnConflictUpdate(
          db.FocusSessionsCompanion.insert(
            userId: userId,
            id: session.id,
            appointmentId: Value(session.appointmentId),
            taskId: session.taskId,
            mode: session.mode.storageValue,
            durationSeconds: session.durationSeconds,
            startedAt: session.startedAt,
            endsAt: session.endsAt,
            status: session.status.storageValue,
            completedAt: Value(session.completedAt),
            effectiveSeconds: Value(session.effectiveSeconds),
            completionType: Value(session.completionType.storageValue),
            completionRuleText: Value(session.completionRuleText),
            pausedAt: Value(session.pausedAt),
            pausedSeconds: Value(session.pausedSeconds),
            pauseRuleText: Value(session.pauseRuleText),
            failureReason: Value(session.failureReason),
            effectiveIntervals: Value(
              encodeFocusIntervals(session.effectiveIntervals),
            ),
            reviewDisposition: Value(session.reviewDisposition.storageValue),
            reviewDispositionUpdatedAt: Value(
              session.reviewDispositionUpdatedAt,
            ),
            configurationBasisSourceId: Value(
              session.configurationBasisSourceId,
            ),
            outcomeBasisSourceId: Value(session.outcomeBasisSourceId),
          ),
        );
  }

  Future<void> saveAppointment(AppointmentPreparation appointment) async {
    await database
        .into(database.focusAppointments)
        .insertOnConflictUpdate(
          db.FocusAppointmentsCompanion.insert(
            userId: userId,
            id: appointment.id,
            taskId: appointment.taskId,
            mode: appointment.mode.storageValue,
            durationSeconds: appointment.durationSeconds,
            startedAt: appointment.startedAt,
            endsAt: appointment.endsAt,
            status: appointment.status.storageValue,
            settledAt: Value(appointment.settledAt),
            sessionId: Value(appointment.sessionId),
            failureReason: Value(appointment.failureReason),
            updatedAt: appointment.updatedAt,
            reviewDisposition: Value(
              appointment.reviewDisposition.storageValue,
            ),
            reviewDispositionUpdatedAt: Value(
              appointment.reviewDispositionUpdatedAt,
            ),
            configurationBasisSourceId: Value(
              appointment.configurationBasisSourceId,
            ),
            preparationSeconds: Value(appointment.preparationSeconds),
          ),
        );
  }

  Future<void> saveLastMode(FocusChainMode mode) async {
    final preferences = await (database.select(
      database.focusPreferences,
    )..where((entry) => entry.userId.equals(userId))).getSingleOrNull();
    if (preferences == null) {
      await database
          .into(database.focusPreferences)
          .insert(
            db.FocusPreferencesCompanion.insert(
              userId: userId,
              lastMode: mode.storageValue,
            ),
          );
    } else {
      await (database.update(
        database.focusPreferences,
      )..where((entry) => entry.userId.equals(userId))).write(
        db.FocusPreferencesCompanion(lastMode: Value(mode.storageValue)),
      );
    }
  }

  Future<void> addTaskProgress(String taskId, int seconds) async {
    if (seconds <= 0) return;
    final task =
        await (database.select(database.localTasks)
              ..where((task) => task.userId.equals(userId))
              ..where((task) => task.id.equals(taskId)))
            .getSingleOrNull();
    if (task == null) return;
    await (database.update(database.localTasks)
          ..where((task) => task.userId.equals(userId))
          ..where((task) => task.id.equals(taskId)))
        .write(
          db.LocalTasksCompanion(
            focusProgressSeconds: Value(task.focusProgressSeconds + seconds),
          ),
        );
  }

  /// 用完整历史回放重算一条链的当前连击与最高连胜。
  Future<void> recomputeChainRecordFromHistory(
    String mode,
    DateTime updatedAt,
  ) async {
    final rows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where((session) => session.mode.equals(mode)))
            .get();
    final timeline = buildFocusChainHistory(
      sessions: [for (final row in rows) sessionFromRow(row)],
    ).timelineFor(FocusChainType.fromMode(FocusChainMode.fromStorage(mode)));
    final existing =
        await (database.select(database.focusChainRecords)
              ..where((record) => record.userId.equals(userId))
              ..where((record) => record.mode.equals(mode)))
            .getSingleOrNull();
    final recordUpdatedAt =
        existing != null && existing.updatedAt.isAfter(updatedAt)
        ? existing.updatedAt
        : updatedAt;
    await database
        .into(database.focusChainRecords)
        .insertOnConflictUpdate(
          db.FocusChainRecordsCompanion.insert(
            userId: userId,
            mode: mode,
            currentConsecutive: Value(timeline.currentStreak),
            bestConsecutive: Value(timeline.bestStreak),
            updatedAt: recordUpdatedAt,
          ),
        );
  }

  Future<void> reconcileFocusEffectsAfterDispositionChanges({
    required Map<String, FocusSession> updates,
  }) async {
    await database.transaction(() async {
      for (final session in updates.values) {
        await (database.update(database.focusSessions)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.id.equals(session.id)))
            .write(
              db.FocusSessionsCompanion(
                reviewDisposition: Value(
                  session.reviewDisposition.storageValue,
                ),
                reviewDispositionUpdatedAt: Value(
                  session.reviewDispositionUpdatedAt,
                ),
              ),
            );
      }
      final changedRows =
          await (database.select(database.focusSessions)
                ..where((row) => row.userId.equals(userId))
                ..where((row) => row.id.isIn(updates.keys)))
              .get();
      final dispositionChangedAtBySession = {
        for (final row in changedRows)
          if (row.reviewDispositionUpdatedAt != null)
            row.id: row.reviewDispositionUpdatedAt!,
      };
      for (final row in changedRows) {
        final nodes =
            await (database.select(database.focusNodes)
                  ..where((node) => node.userId.equals(userId))
                  ..where((node) => node.sessionId.equals(row.id)))
                .get();
        final shouldHaveNode =
            row.status == FocusSessionStatus.completed.storageValue &&
            FocusRecordDisposition.fromStorage(row.reviewDisposition)
                .contributesToFocusProgress;
        if (shouldHaveNode) {
          final note = nodes.isEmpty ? null : nodes.first.note;
          await database
              .into(database.focusNodes)
              .insertOnConflictUpdate(
                db.FocusNodesCompanion.insert(
                  userId: userId,
                  id: row.id,
                  sessionId: row.id,
                  taskId: row.taskId,
                  mode: row.mode,
                  createdAt: row.completedAt ?? row.endsAt,
                  effectiveSeconds: row.effectiveSeconds,
                  note: Value(note),
                ),
              );
        } else {
          for (final node in nodes) {
            await (database.delete(database.focusNodes)
                  ..where((candidate) => candidate.userId.equals(userId))
                  ..where((candidate) => candidate.id.equals(node.id)))
                .go();
          }
        }
      }

      for (final mode in FocusChainMode.values) {
        final rows =
            await (database.select(database.focusSessions)
                  ..where((row) => row.userId.equals(userId))
                  ..where((row) => row.mode.equals(mode.storageValue))
                  ..where(
                    (row) => row.status.isIn([
                      FocusSessionStatus.completed.storageValue,
                      FocusSessionStatus.failed.storageValue,
                    ]),
                  ))
                .get();
        final replayed = replayFocusChainStreak([
          for (final row in rows) sessionFromRow(row),
        ], mode: mode);
        final existing =
            await (database.select(database.focusChainRecords)
                  ..where((record) => record.userId.equals(userId))
                  ..where((record) => record.mode.equals(mode.storageValue)))
                .getSingleOrNull();
        var updatedAt = now().toUtc();
        if (existing != null && existing.updatedAt.isAfter(updatedAt)) {
          updatedAt = existing.updatedAt;
        }
        for (final timestamp in dispositionChangedAtBySession.values) {
          if (timestamp.isAfter(updatedAt)) updatedAt = timestamp;
        }
        await database
            .into(database.focusChainRecords)
            .insertOnConflictUpdate(
              db.FocusChainRecordsCompanion.insert(
                userId: userId,
                mode: mode.storageValue,
                currentConsecutive: Value(replayed.currentConsecutive),
                bestConsecutive: Value(replayed.bestConsecutive),
                updatedAt: updatedAt,
              ),
            );
      }
    });
  }

  Future<void> reconcileTaskFocusProgressFromSessions() async {
    final settledRows =
        await (database.select(database.focusSessions)
              ..where((session) => session.userId.equals(userId))
              ..where(
                (session) => session.status.isIn(['completed', 'failed']),
              ))
            .get();
    final secondsByTask = computeTaskFocusProgressSeconds([
      for (final row in settledRows) sessionFromRow(row),
    ]);
    final taskRows = await (database.select(
      database.localTasks,
    )..where((task) => task.userId.equals(userId))).get();
    for (final task in taskRows) {
      final reconciled = secondsByTask[task.id] ?? 0;
      if (task.focusProgressSeconds == reconciled) continue;
      await (database.update(database.localTasks)
            ..where((row) => row.userId.equals(userId))
            ..where((row) => row.id.equals(task.id)))
          .write(
            db.LocalTasksCompanion(focusProgressSeconds: Value(reconciled)),
          );
    }
  }

  FocusSession sessionFromRow(db.FocusSession row) => FocusSession(
    id: row.id,
    appointmentId: row.appointmentId,
    taskId: row.taskId,
    mode: FocusChainMode.fromStorage(row.mode),
    durationSeconds: row.durationSeconds,
    startedAt: row.startedAt,
    endsAt: row.endsAt,
    status: switch (row.status) {
      'active' => FocusSessionStatus.active,
      'paused' => FocusSessionStatus.paused,
      'failed' => FocusSessionStatus.failed,
      _ => FocusSessionStatus.completed,
    },
    completedAt: row.completedAt,
    effectiveSeconds: row.effectiveSeconds,
    completionType: FocusSessionCompletionType.fromStorage(row.completionType),
    completionRuleText: row.completionRuleText,
    pausedAt: row.pausedAt,
    pausedSeconds: row.pausedSeconds,
    pauseRuleText: row.pauseRuleText,
    failureReason: row.failureReason,
    effectiveIntervals: decodeFocusIntervals(row.effectiveIntervals),
    reviewDisposition: FocusRecordDisposition.fromStorage(
      row.reviewDisposition,
    ),
    reviewDispositionUpdatedAt: row.reviewDispositionUpdatedAt,
    configurationBasisSourceId: row.configurationBasisSourceId,
    outcomeBasisSourceId: row.outcomeBasisSourceId,
  );

  AppointmentPreparation appointmentFromRow(db.FocusAppointment row) =>
      AppointmentPreparation(
        id: row.id,
        taskId: row.taskId,
        mode: FocusChainMode.fromStorage(row.mode),
        durationSeconds: row.durationSeconds,
        startedAt: row.startedAt,
        endsAt: row.endsAt,
        status: AppointmentPreparationStatus.fromStorage(row.status),
        settledAt: row.settledAt,
        updatedAt: row.updatedAt,
        sessionId: row.sessionId,
        failureReason: row.failureReason,
        reviewDisposition: FocusRecordDisposition.fromStorage(
          row.reviewDisposition,
        ),
        reviewDispositionUpdatedAt: row.reviewDispositionUpdatedAt,
        configurationBasisSourceId: row.configurationBasisSourceId,
        preparationSeconds: row.preparationSeconds,
      );

  FocusNode nodeFromRow(db.FocusNode row) => FocusNode(
    id: row.id,
    sessionId: row.sessionId,
    taskId: row.taskId,
    mode: FocusChainMode.fromStorage(row.mode),
    createdAt: row.createdAt,
    effectiveSeconds: row.effectiveSeconds,
    note: row.note,
  );

  FocusChainRecord recordFromRow(db.FocusChainRecord row) => FocusChainRecord(
    mode: FocusChainMode.fromStorage(row.mode),
    currentConsecutive: row.currentConsecutive,
    bestConsecutive: row.bestConsecutive,
    updatedAt: row.updatedAt,
  );

  PrecedentRule precedentRuleFromRow(db.FocusPrecedentRule row) =>
      PrecedentRule(
        id: row.id,
        text: row.ruleText,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
