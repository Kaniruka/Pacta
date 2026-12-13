import 'dart:convert';

import 'package:drift/drift.dart';

import '../tasks/task_database.dart';
import '../time/national_focus_checkpoints.dart';
import 'national_focus_models.dart';
import 'national_focus_store_helpers.dart';
import 'national_focus_tree_engine.dart';

/// 冻结树快照的 Cloud Snapshot v5 JSON：严格对象结构
/// {"cards": [...], "groups": [...]}，不为 v4 的裸数组留兼容分支。
String encodeNationalFocusTreeSnapshot({
  required List<Map<String, Object?>> cards,
  required List<Map<String, Object?>> groups,
}) => jsonEncode({'cards': cards, 'groups': groups});

/// 冻结树快照里出现过的全部卡片 id（含当时在卡片库的节点）。
///
/// 只读 `{"cards": [...], "groups": [...]}` 的 `cards` 结构，不改写快照。
/// 结构不是 v5 对象时抛出 [StateError]：历史引用可能由此丢失，调用方应
/// 放弃删除而不是冒删错卡的风险。
Set<String> decodeNationalFocusSnapshotCardIds(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    throw StateError('国策历史快照格式无效；为保护历史记录，无法删除这批失败记录。');
  }
  final cards = decoded is Map<String, dynamic> ? decoded['cards'] : null;
  if (cards is! List<dynamic>) {
    throw StateError('国策历史快照格式无效；为保护历史记录，无法删除这批失败记录。');
  }
  return {
    for (final entry in cards)
      if (entry is Map<String, dynamic> && entry['id'] is String)
        entry['id'] as String,
  };
}

/// 快照里的国策组结构（只冻结结构，不冻结任何统计）。
List<NationalFocusGroup> decodeNationalFocusSnapshotGroups(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw.whereType<Map<String, dynamic>>())
      NationalFocusGroup(
        id: item['id'] as String,
        name: item['name'] as String,
        iconKey: item['iconKey'] as String?,
        parentCardId: item['parentCardId'] as String?,
        parentGroupId: item['parentGroupId'] as String?,
        allowedFailures: item['allowedFailures'] as int? ?? 0,
        createdAt: DateTime.parse(item['createdAt'] as String),
        updatedAt: DateTime.parse(item['updatedAt'] as String),
      ),
  ];
}

/// Daily confirmation, checkpoint settlement, and failure history persistence
/// delegate for [LocalNationalFocusRepository].
class NationalFocusCheckpointSettlementStore {
  const NationalFocusCheckpointSettlementStore(this._ctx);

  final NationalFocusStoreContext _ctx;

  PactaDatabase get _db => _ctx.database;
  String get _userId => _ctx.userId;

  Future<int> confirmToday({DateTime? expectedConfirmationCheckpoint}) async {
    _ctx.writeGate?.requireWritesAllowed();
    await settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final zoneId = await _ctx.accountCheckpointTimeZoneId();
    final count = await _db.transaction(() async {
      if (expectedConfirmationCheckpoint != null) {
        final windowEnd = nextNationalFocusCheckpoint(
          _ctx.trustedNow(),
          timeZoneId: zoneId,
        );
        if (!windowEnd.isAtSameMomentAs(expectedConfirmationCheckpoint)) {
          return 0;
        }
      }
      final tree = await _ctx.loadTree();
      final index = tree.index;
      var confirmed = 0;
      for (final card in index.treeCardsInTopologicalOrder()) {
        if (index.stateOf(card) !=
            NationalFocusCardState.pendingTodayConfirmation) {
          continue;
        }
        final row = tree.cardRowsById[card.id]!;
        if (row.exceptionNotes?.trim().isNotEmpty ?? false) continue;
        if (index.isBlockedForConfirmation(card)) continue;
        await _ctx.updateCard(
          row,
          LocalNationalFocusCardsCompanion(
            state: Value(NationalFocusCardState.lit.storageValue),
            failureReason: const Value(null),
            cascadeSourceCardId: const Value(null),
            cascadeSourceGroupId: const Value(null),
            cascadePriorState: const Value(null),
            updatedAt: Value(_ctx.nextTimestamp(row.updatedAt)),
          ),
        );
        index.stateOverrides[card.id] = NationalFocusCardState.lit;
        confirmed++;
      }
      return confirmed;
    });
    // 信号必须在事务提交后发出：协调器的访问判定会写本地生命周期状态，
    // 在事务 Zone 内启动的异步链会拿到已关闭的事务。
    if (count > 0) _ctx.markUserChange();
    return count;
  }

  Future<void> settleDueCheckpoints() async {
    if (_ctx.writeGate?.allowsWrites == false) return;
    await _db.transaction(() async {
      await _settleCheckpointsThrough(_ctx.trustedNow());
    });
  }

  Future<void> _settleCheckpointsThrough(DateTime now) async {
    final zoneId = await _ctx.accountCheckpointTimeZoneId();
    final progress = await (_db.select(
      _db.localNationalFocusMaintenance,
    )..where((row) => row.userId.equals(_userId))).getSingleOrNull();
    if (progress == null) {
      await _db
          .into(_db.localNationalFocusMaintenance)
          .insert(
            LocalNationalFocusMaintenanceCompanion.insert(
              userId: _userId,
              lastSettledCheckpointAt: nationalFocusCheckpointAtOrBefore(
                now,
                timeZoneId: zoneId,
              ),
            ),
          );
      return;
    }

    var lastSettled = progress.lastSettledCheckpointAt.toUtc();
    var checkpoint = nextNationalFocusCheckpoint(
      lastSettled,
      timeZoneId: zoneId,
      lastSettledCheckpointAt: lastSettled,
    );
    while (!checkpoint.isAfter(now)) {
      await _settleCheckpoint(checkpoint);
      lastSettled = checkpoint;
      await (_db.update(
        _db.localNationalFocusMaintenance,
      )..where((row) => row.userId.equals(_userId))).write(
        LocalNationalFocusMaintenanceCompanion(
          lastSettledCheckpointAt: Value(checkpoint),
        ),
      );
      checkpoint = nextNationalFocusCheckpoint(
        lastSettled,
        timeZoneId: zoneId,
        lastSettledCheckpointAt: lastSettled,
      );
    }
  }

  Future<void> _settleCheckpoint(DateTime checkpoint) async {
    final tree = await _ctx.loadTree();
    final index = tree.index;
    final storedCards =
        [
          for (final card in index.cardsById.values)
            if (card.isInTree || card.maintenanceCycleStarted) card,
        ]..sort((left, right) {
          final byCreated = left.createdAt.compareTo(right.createdAt);
          return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
        });
    if (storedCards.isEmpty) return;

    final plannedFailures = planIndependentNationalFocusFailures(
      storedCards,
      index,
    );
    final failureSourceCardIds = computeNationalFocusFailureSourceCardIds(
      storedCards,
      index,
      plannedFailures,
    );
    final failedCardIds = {
      for (final entry in failureSourceCardIds.entries)
        if (entry.key == entry.value) entry.key,
    };
    final plannedCascades = planSettledNationalFocusCascades(
      index,
      failedCardIds: failedCardIds,
    );
    final snapshotJson = await _failureSnapshotJson(
      tree,
      storedCards,
      failureSourceCardIds: failureSourceCardIds,
      plannedCascades: plannedCascades,
    );
    final missedConfirmationBatchId =
        plannedFailures.values.any(
          (failure) =>
              failure.cause == NationalFocusFailureCause.missedConfirmation,
        )
        ? _ctx.uuid.v4()
        : null;

    for (final card in storedCards) {
      final plannedFailure = plannedFailures[card.id];
      if (plannedFailure == null) continue;
      await _db
          .into(_db.localNationalFocusFailures)
          .insert(
            LocalNationalFocusFailuresCompanion.insert(
              userId: _userId,
              id: _ctx.uuid.v4(),
              batchId:
                  plannedFailure.cause ==
                      NationalFocusFailureCause.missedConfirmation
                  ? missedConfirmationBatchId!
                  : _ctx.uuid.v4(),
              cardId: card.id,
              checkpointAt: checkpoint,
              cause: plannedFailure.cause.storageValue,
              failureReason: Value(plannedFailure.failureReason),
              sharedExplanation: const Value(null),
              treeSnapshot: snapshotJson,
            ),
          );
    }

    for (final card in storedCards) {
      final row = tree.cardRowsById[card.id]!;
      final failureSourceId = failureSourceCardIds[card.id];
      final state = card.state;
      if (failureSourceId != null ||
          state == NationalFocusCardState.extinguished) {
        if (state == NationalFocusCardState.extinguished &&
            !card.maintenanceCycleStarted &&
            card.cascadeSourceCardId == null &&
            card.cascadeSourceGroupId == null) {
          continue;
        }
        final cascade = plannedCascades[card.id];
        final preserveExistingCascade =
            cascade == null &&
            !card.maintenanceCycleStarted &&
            failureSourceId == null;
        await _ctx.updateCard(
          row,
          LocalNationalFocusCardsCompanion(
            state: Value(NationalFocusCardState.extinguished.storageValue),
            currentConsecutiveDays: const Value(0),
            maintenanceCycleStarted: const Value(false),
            failureReason: const Value(null),
            cascadeSourceCardId: preserveExistingCascade
                ? const Value.absent()
                : Value(cascade?.cascadeSourceCardId),
            cascadeSourceGroupId: preserveExistingCascade
                ? const Value.absent()
                : Value(cascade?.cascadeSourceGroupId),
            cascadePriorState: preserveExistingCascade
                ? const Value.absent()
                : Value(cascade?.cascadePriorState.storageValue),
            updatedAt: Value(checkpoint),
          ),
        );
        index.stateOverrides[card.id] = NationalFocusCardState.extinguished;
      } else if (state == NationalFocusCardState.lit) {
        final currentConsecutive = row.currentConsecutiveDays + 1;
        await _ctx.updateCard(
          row,
          LocalNationalFocusCardsCompanion(
            state: Value(
              NationalFocusCardState.pendingTodayConfirmation.storageValue,
            ),
            successfulDays: Value(row.successfulDays + 1),
            currentConsecutiveDays: Value(currentConsecutive),
            bestConsecutiveDays: Value(
              currentConsecutive > row.bestConsecutiveDays
                  ? currentConsecutive
                  : row.bestConsecutiveDays,
            ),
            maintenanceCycleStarted: const Value(true),
            failureReason: const Value(null),
            cascadeSourceCardId: const Value(null),
            cascadeSourceGroupId: const Value(null),
            cascadePriorState: const Value(null),
            updatedAt: Value(checkpoint),
          ),
        );
        index.stateOverrides[card.id] =
            NationalFocusCardState.pendingTodayConfirmation;
      }
    }
  }

  Future<List<NationalFocusFailure>> getFailures({String? cardId}) async {
    await settleDueCheckpoints();
    final query = _db.select(_db.localNationalFocusFailures)
      ..where((failure) => failure.userId.equals(_userId))
      ..orderBy([
        (failure) => OrderingTerm.desc(failure.checkpointAt),
        (failure) => OrderingTerm.asc(failure.cardId),
      ]);
    if (cardId != null) {
      query.where((failure) => failure.cardId.equals(cardId));
    }
    return (await query.get()).map(_failureFromRow).toList(growable: false);
  }

  Stream<List<NationalFocusFailure>> watchFailures() async* {
    await settleDueCheckpoints();
    final query = _db.select(_db.localNationalFocusFailures)
      ..where((failure) => failure.userId.equals(_userId))
      ..orderBy([
        (failure) => OrderingTerm.desc(failure.checkpointAt),
        (failure) => OrderingTerm.asc(failure.cardId),
      ]);
    yield* query.watch().map(
      (rows) => rows.map(_failureFromRow).toList(growable: false),
    );
  }

  Future<void> markFailureReviewed({required String batchId}) async {
    _ctx.writeGate?.requireWritesAllowed();
    await settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final reviewedAt = _ctx.nextTimestamp();
    var changed = false;
    await _db.transaction(() async {
      final updated =
          await (_db.update(_db.localNationalFocusFailures)
                ..where((failure) => failure.userId.equals(_userId))
                ..where((failure) => failure.batchId.equals(batchId))
                ..where((failure) => failure.reviewedAt.isNull()))
              .write(
                LocalNationalFocusFailuresCompanion(
                  reviewedAt: Value(reviewedAt),
                ),
              );
      changed = updated > 0;
      if (updated == 0) {
        final existing =
            await (_db.select(_db.localNationalFocusFailures)
                  ..where((failure) => failure.userId.equals(_userId))
                  ..where((failure) => failure.batchId.equals(batchId))
                  ..limit(1))
                .getSingleOrNull();
        if (existing == null) throw StateError('找不到这组国策失败记录。');
      }
    });
    if (changed) _ctx.markUserChange();
  }

  Future<void> updateFailureExplanation({
    required String batchId,
    required String? explanation,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    final normalized = _ctx.optionalText(explanation);
    if (normalized != null && normalized.length > 500) {
      throw ArgumentError('补充说明不能超过 500 个字符。');
    }
    await _db.transaction(() async {
      final updated =
          await (_db.update(_db.localNationalFocusFailures)
                ..where((failure) => failure.userId.equals(_userId))
                ..where((failure) => failure.batchId.equals(batchId)))
              .write(
                LocalNationalFocusFailuresCompanion(
                  sharedExplanation: Value(normalized),
                ),
              );
      if (updated == 0) throw StateError('找不到这组国策失败记录。');
    });
    _ctx.markUserChange();
  }

  Future<String> _failureSnapshotJson(
    LoadedNationalFocusTree tree,
    List<NationalFocusTreeCardNode> cards, {
    required Map<String, String> failureSourceCardIds,
    required Map<String, PlannedNationalFocusCascade> plannedCascades,
  }) async {
    final snapshotCards = await Future.wait(
      cards.map(
        (card) => _snapshotJson(
          tree.cardRowsById[card.id]!,
          failureSourceCardId: failureSourceCardIds[card.id],
          cascadeAttribution: plannedCascades[card.id],
        ),
      ),
    );
    return encodeNationalFocusTreeSnapshot(
      cards: snapshotCards,
      groups: [
        for (final group in tree.groupRowsById.values)
          {
            'id': group.id,
            'name': group.name,
            'iconKey': group.iconKey,
            'parentCardId': group.parentCardId,
            'parentGroupId': group.parentGroupId,
            'allowedFailures': group.allowedFailures,
            'createdAt': group.createdAt.toUtc().toIso8601String(),
            'updatedAt': group.updatedAt.toUtc().toIso8601String(),
          },
      ],
    );
  }

  Future<Map<String, Object?>> _snapshotJson(
    LocalNationalFocusCard row, {
    String? failureSourceCardId,
    PlannedNationalFocusCascade? cascadeAttribution,
  }) async {
    final activeLevel = row.activeStrengtheningLevel;
    LocalNationalFocusStrengtheningLevel? strengths;
    if (activeLevel != null) {
      strengths =
          await (_db.select(_db.localNationalFocusStrengtheningLevels)..where(
                (level) =>
                    level.userId.equals(_userId) &
                    level.cardId.equals(row.id) &
                    level.levelNumber.equals(activeLevel),
              ))
              .getSingleOrNull();
    }
    return {
      'id': row.id,
      'name': row.name,
      'iconKey': row.iconKey,
      'triggerCondition': row.triggerCondition,
      'action': row.action,
      'effectiveTriggerCondition':
          strengths?.triggerConditionOverride ?? row.triggerCondition,
      'effectiveAction': strengths?.actionOverride ?? row.action,
      'activeStrengtheningLevel': activeLevel,
      'scope': row.scope,
      'exceptionNotes': row.exceptionNotes,
      'isInTree': row.isInTree,
      'parentId': row.parentId,
      'groupId': row.groupId,
      'parentGroupId': row.parentGroupId,
      'state': row.state,
      'successfulDays': row.successfulDays,
      'currentConsecutiveDays': row.currentConsecutiveDays,
      'bestConsecutiveDays': row.bestConsecutiveDays,
      'maintenanceCycleStarted': row.maintenanceCycleStarted,
      'failureReason': row.failureReason,
      'cascadeSourceCardId': cascadeAttribution != null
          ? cascadeAttribution.cascadeSourceCardId
          : row.cascadeSourceCardId,
      'cascadeSourceGroupId': cascadeAttribution != null
          ? cascadeAttribution.cascadeSourceGroupId
          : row.cascadeSourceGroupId,
      'cascadePriorState': cascadeAttribution != null
          ? cascadeAttribution.cascadePriorState.storageValue
          : row.cascadePriorState,
      'failureSourceCardId': failureSourceCardId,
      'createdAt': row.createdAt.toUtc().toIso8601String(),
      'updatedAt': row.updatedAt.toUtc().toIso8601String(),
    };
  }

  NationalFocusFailure _failureFromRow(LocalNationalFocusFailure row) {
    final decoded = jsonDecode(row.treeSnapshot);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('国策历史快照不是 v5 结构；请重置开发数据库。');
    }
    final groups = decodeNationalFocusSnapshotGroups(decoded['groups']);
    final snapshot = (decoded['cards'] as List<dynamic>)
        .map((value) {
          final item = value as Map<String, dynamic>;
          return NationalFocusCardSnapshot(
            id: item['id'] as String,
            name: item['name'] as String,
            triggerCondition: item['triggerCondition'] as String,
            action: item['action'] as String,
            scope: item['scope'] as String?,
            exceptionNotes: item['exceptionNotes'] as String?,
            isInTree: item['isInTree'] as bool,
            parentId: item['parentId'] as String?,
            groupId: item['groupId'] as String?,
            parentGroupId: item['parentGroupId'] as String?,
            state: NationalFocusCardState.fromStorage(item['state'] as String),
            successfulDays: item['successfulDays'] as int,
            currentConsecutiveDays: item['currentConsecutiveDays'] as int,
            bestConsecutiveDays: item['bestConsecutiveDays'] as int,
            maintenanceCycleStarted: item['maintenanceCycleStarted'] as bool,
            failureReason: item['failureReason'] as String?,
            cascadeSourceCardId: item['cascadeSourceCardId'] as String?,
            cascadePriorState: item['cascadePriorState'] == null
                ? null
                : NationalFocusCardState.fromStorage(
                    item['cascadePriorState'] as String,
                  ),
            cascadeSourceGroupId: item['cascadeSourceGroupId'] as String?,
            failureSourceCardId: item['failureSourceCardId'] as String?,
            activeStrengtheningLevel: item['activeStrengtheningLevel'] as int?,
            iconKey: item['iconKey'] as String?,
            effectiveTriggerCondition:
                item['effectiveTriggerCondition'] as String?,
            effectiveAction: item['effectiveAction'] as String?,
            createdAt: DateTime.parse(item['createdAt'] as String),
            updatedAt: DateTime.parse(item['updatedAt'] as String),
          );
        })
        .toList(growable: false);
    return NationalFocusFailure(
      id: row.id,
      batchId: row.batchId,
      cardId: row.cardId,
      checkpointAt: row.checkpointAt,
      cause: NationalFocusFailureCause.fromStorage(row.cause),
      failureReason: row.failureReason,
      sharedExplanation: row.sharedExplanation,
      treeSnapshot: snapshot,
      treeGroups: groups,
      reviewedAt: row.reviewedAt,
    );
  }
}
