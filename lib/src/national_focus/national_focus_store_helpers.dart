import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../auth/user_lifecycle.dart';
import '../sync/cloud_auto_upload_signal.dart';
import '../tasks/task_database.dart';
import '../time/account_time_zone.dart';
import '../update/business_write_gate.dart';
import 'national_focus_models.dart';
import 'national_focus_tree_engine.dart';

/// Loaded snapshot of the user's National Focus tables plus its pure graph index.
class LoadedNationalFocusTree {
  const LoadedNationalFocusTree({
    required this.index,
    required this.cardRowsById,
    required this.groupRowsById,
  });

  final NationalFocusTreeIndex index;
  final Map<String, LocalNationalFocusCard> cardRowsById;
  final Map<String, LocalNationalFocusGroup> groupRowsById;
}

/// Shared Drift persistence & conversion helpers for National Focus stores.
class NationalFocusStoreContext {
  NationalFocusStoreContext({
    required this.database,
    required this.userId,
    required this.lifecycleAccess,
    required this.now,
    required this.settleDueCheckpoints,
    this.autoUploadSignal,
    this.writeGate,
  });

  final PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() now;
  final Future<void> Function() settleDueCheckpoints;

  /// 国策结构编辑、每日确认与失败回顾落库后的自动上传意图。
  /// 单张卡片的临时点亮/熄灭与检查点自动结算不报告。
  final CloudAutoUploadSignal? autoUploadSignal;

  /// 强制更新锁定期间冻结业务写入的共享闸门。
  final BusinessWriteGate? writeGate;

  void markUserChange() =>
      autoUploadSignal?.call(CloudAutoUploadScope.nationalFocus);
  final Uuid uuid = const Uuid();

  /// 手动将已熄灭卡片新点亮或复亮时，在同一事务内写入 R7 点亮日志。
  Future<void> recordManualLightingLog({
    required String cardId,
    DateTime? litAt,
  }) async {
    final accountRow = await (database.select(
      database.localProfileAccounts,
    )..where((entry) => entry.userId.equals(userId))).getSingleOrNull();
    final timestamp = (litAt ?? now()).toUtc();
    final dateKey = AccountTimeZones.civilDateKey(
      timestamp,
      accountTimeZoneId: accountRow?.timeZoneId,
    );
    await database
        .into(database.localNationalFocusLightingLogs)
        .insertOnConflictUpdate(
          LocalNationalFocusLightingLogsCompanion.insert(
            userId: userId,
            id: uuid.v4(),
            cardId: cardId,
            litAt: timestamp,
            dateKey: dateKey,
          ),
        );
  }

  DateTime trustedNow() => now().toUtc();

  Future<String> accountCheckpointTimeZoneId() async {
    final row = await (database.select(
      database.localProfileAccounts,
    )..where((entry) => entry.userId.equals(userId))).getSingleOrNull();
    return AccountTimeZones.checkpointTimeZoneId(row?.timeZoneId);
  }

  String requiredText(String value, String label) {
    final normalized = value.trim();
    if (normalized.isEmpty) throw ArgumentError('$label不能为空。');
    return normalized;
  }

  String? optionalText(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  DateTime nextTimestamp([DateTime? previous]) {
    final candidate = trustedNow();
    final second = DateTime.fromMillisecondsSinceEpoch(
      candidate.millisecondsSinceEpoch - candidate.millisecond,
      isUtc: true,
    );
    if (previous == null) return second;
    final previousUtc = previous.toUtc();
    return second.isAfter(previousUtc)
        ? second
        : previousUtc.add(const Duration(seconds: 1));
  }

  Future<LoadedNationalFocusTree> loadTree() async {
    final cardRows =
        await (database.select(database.localNationalFocusCards)
              ..where((card) => card.userId.equals(userId))
              ..orderBy([
                (card) => OrderingTerm.asc(card.createdAt),
                (card) => OrderingTerm.asc(card.id),
              ]))
            .get();
    final groupRows =
        await (database.select(database.localNationalFocusGroups)
              ..where((group) => group.userId.equals(userId))
              ..orderBy([
                (group) => OrderingTerm.asc(group.createdAt),
                (group) => OrderingTerm.asc(group.id),
              ]))
            .get();
    final index = NationalFocusTreeIndex(
      cards: [for (final row in cardRows) cardNodeFromRow(row)],
      groups: [for (final row in groupRows) groupNodeFromRow(row)],
    );
    return LoadedNationalFocusTree(
      index: index,
      cardRowsById: {for (final row in cardRows) row.id: row},
      groupRowsById: {for (final row in groupRows) row.id: row},
    );
  }

  NationalFocusTreeCardNode cardNodeFromRow(LocalNationalFocusCard row) =>
      NationalFocusTreeCardNode(
        id: row.id,
        isInTree: row.isInTree,
        deletedAt: row.deletedAt,
        parentId: row.parentId,
        groupId: row.groupId,
        parentGroupId: row.parentGroupId,
        state: NationalFocusCardState.fromStorage(row.state),
        createdAt: row.createdAt,
        maintenanceCycleStarted: row.maintenanceCycleStarted,
        failureReason: row.failureReason,
        cascadeSourceCardId: row.cascadeSourceCardId,
        cascadeSourceGroupId: row.cascadeSourceGroupId,
        cascadePriorState: row.cascadePriorState == null
            ? null
            : NationalFocusCardState.fromStorage(row.cascadePriorState!),
      );

  NationalFocusTreeGroupNode groupNodeFromRow(LocalNationalFocusGroup row) =>
      NationalFocusTreeGroupNode(
        id: row.id,
        parentCardId: row.parentCardId,
        parentGroupId: row.parentGroupId,
        allowedFailures: row.allowedFailures,
        createdAt: row.createdAt,
      );

  Future<LocalNationalFocusCard> findCardRow(String cardId) async {
    final row =
        await (database.select(database.localNationalFocusCards)
              ..where((card) => card.userId.equals(userId))
              ..where((card) => card.id.equals(cardId)))
            .getSingleOrNull();
    if (row == null) throw StateError('国策卡不存在或不属于当前用户。');
    return row;
  }

  Future<LocalNationalFocusGroup> findGroupRow(String groupId) async {
    final row =
        await (database.select(database.localNationalFocusGroups)
              ..where((group) => group.userId.equals(userId))
              ..where((group) => group.id.equals(groupId)))
            .getSingleOrNull();
    if (row == null) throw StateError('国策组不存在或不属于当前用户。');
    return row;
  }

  Future<void> updateCard(
    LocalNationalFocusCard card,
    LocalNationalFocusCardsCompanion update,
  ) async {
    await (database.update(database.localNationalFocusCards)
          ..where((candidate) => candidate.userId.equals(userId))
          ..where((candidate) => candidate.id.equals(card.id)))
        .write(update);
  }

  Future<void> updateGroupRow(
    LocalNationalFocusGroup group,
    LocalNationalFocusGroupsCompanion update,
  ) async {
    await (database.update(database.localNationalFocusGroups)
          ..where((candidate) => candidate.userId.equals(userId))
          ..where((candidate) => candidate.id.equals(group.id)))
        .write(update);
  }

  Future<void> deleteGroupRow(String groupId) async {
    await (database.delete(database.localNationalFocusGroups)
          ..where((row) => row.userId.equals(userId))
          ..where((row) => row.id.equals(groupId)))
        .go();
  }

  Future<void> sendCardToLibrary(LocalNationalFocusCard card) async {
    final node = cardNodeFromRow(card);
    await updateCard(
      card,
      LocalNationalFocusCardsCompanion(
        isInTree: const Value(false),
        parentId: const Value(null),
        groupId: const Value(null),
        parentGroupId: const Value(null),
        state: Value(
          needsRelightingOnLeavingTree(node)
              ? NationalFocusCardState.pendingTodayConfirmation.storageValue
              : node.state.storageValue,
        ),
        cascadeSourceCardId: const Value(null),
        cascadeSourceGroupId: const Value(null),
        cascadePriorState: const Value(null),
        updatedAt: Value(nextTimestamp(card.updatedAt)),
      ),
    );
  }

  /// 组解散（或移除最后一个成员）时，把成员和直接下游无损上移到组原来的父。
  Future<void> promoteGroupChildren(
    LoadedNationalFocusTree tree,
    LocalNationalFocusGroup group,
  ) async {
    for (final member in tree.index.membersByGroup[group.id] ?? const []) {
      final row = tree.cardRowsById[member.id]!;
      await updateCard(
        row,
        LocalNationalFocusCardsCompanion(
          groupId: const Value(null),
          parentId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(nextTimestamp(row.updatedAt)),
        ),
      );
    }
    for (final child in tree.index.childCardsByGroup[group.id] ?? const []) {
      final row = tree.cardRowsById[child.id]!;
      await updateCard(
        row,
        LocalNationalFocusCardsCompanion(
          parentId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(nextTimestamp(row.updatedAt)),
        ),
      );
    }
    for (final childGroup
        in tree.index.childGroupsByGroup[group.id] ?? const []) {
      final row = tree.groupRowsById[childGroup.id]!;
      await updateGroupRow(
        row,
        LocalNationalFocusGroupsCompanion(
          parentCardId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(nextTimestamp(row.updatedAt)),
        ),
      );
    }
  }

  /// 上游卡片 [card] 熄灭时，穿透国策组级联到所有下游卡片。
  Future<void> cascadeDownstreamOfCard(
    LoadedNationalFocusTree tree, {
    required LocalNationalFocusCard card,
    required String cascadeSourceCardId,
    DateTime? updatedAt,
  }) async {
    final descendants = tree.index.descendantCardsOf(
      card.id,
      includeGroupMembers: true,
    );
    for (final descendant in descendants) {
      final hasExistingCascade =
          descendant.cascadeSourceCardId != null ||
          descendant.cascadeSourceGroupId != null;
      if (descendant.state == NationalFocusCardState.extinguished &&
          !hasExistingCascade) {
        continue;
      }
      final stateBeforeCascade =
          descendant.cascadePriorState ?? descendant.state;
      final row = tree.cardRowsById[descendant.id]!;
      await updateCard(
        row,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.extinguished.storageValue),
          failureReason: const Value(null),
          cascadeSourceCardId: Value(cascadeSourceCardId),
          cascadeSourceGroupId: const Value(null),
          cascadePriorState: Value(stateBeforeCascade.storageValue),
          updatedAt: Value(updatedAt ?? nextTimestamp(row.updatedAt)),
        ),
      );
      tree.index.stateOverrides[descendant.id] =
          NationalFocusCardState.extinguished;
    }
  }

  /// 组超出容错时只连带熄灭组的下游；组内兄弟之间绝不互相熄灭。
  Future<void> cascadeDownstreamOfGroup(
    LoadedNationalFocusTree tree, {
    required String groupId,
    required String? cascadeSourceCardId,
    DateTime? updatedAt,
  }) async {
    for (final card in tree.index.downstreamCardsOfGroup(groupId)) {
      if (card.state == NationalFocusCardState.extinguished &&
          card.cascadeSourceCardId == null &&
          card.cascadeSourceGroupId == null) {
        continue;
      }
      final prior = card.cascadePriorState ?? card.state;
      final row = tree.cardRowsById[card.id]!;
      await updateCard(
        row,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.extinguished.storageValue),
          failureReason: const Value(null),
          cascadeSourceCardId: Value(cascadeSourceCardId),
          cascadeSourceGroupId: Value(
            cascadeSourceCardId == null ? groupId : null,
          ),
          cascadePriorState: Value(prior.storageValue),
          updatedAt: Value(updatedAt ?? nextTimestamp(row.updatedAt)),
        ),
      );
      tree.index.stateOverrides[card.id] = NationalFocusCardState.extinguished;
    }
  }

  Future<List<NationalFocusCard>> cardsFromRows(
    List<LocalNationalFocusCard> rows,
  ) => Future.wait(rows.map(cardFromRow));

  Future<NationalFocusCard> cardFromRow(LocalNationalFocusCard row) async {
    final levelRows =
        await (database.select(database.localNationalFocusStrengtheningLevels)
              ..where(
                (level) =>
                    level.userId.equals(userId) & level.cardId.equals(row.id),
              )
              ..orderBy([(level) => OrderingTerm.asc(level.levelNumber)]))
            .get();
    return NationalFocusCard(
      id: row.id,
      name: row.name,
      triggerCondition: row.triggerCondition,
      action: row.action,
      scope: row.scope,
      exceptionNotes: row.exceptionNotes,
      isInTree: row.isInTree,
      parentId: row.parentId,
      groupId: row.groupId,
      parentGroupId: row.parentGroupId,
      state: NationalFocusCardState.fromStorage(row.state),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      successfulDays: row.successfulDays,
      currentConsecutiveDays: row.currentConsecutiveDays,
      bestConsecutiveDays: row.bestConsecutiveDays,
      maintenanceCycleStarted: row.maintenanceCycleStarted,
      failureReason: row.failureReason,
      cascadeSourceCardId: row.cascadeSourceCardId,
      cascadeSourceGroupId: row.cascadeSourceGroupId,
      cascadePriorState: row.cascadePriorState == null
          ? null
          : NationalFocusCardState.fromStorage(row.cascadePriorState!),
      deletedAt: row.deletedAt,
      strengtheningLevels: levelRows
          .map(
            (level) => NationalFocusStrengtheningLevel(
              levelNumber: level.levelNumber,
              triggerCondition: level.triggerConditionOverride,
              action: level.actionOverride,
            ),
          )
          .toList(growable: false),
      activeStrengtheningLevel: row.activeStrengtheningLevel,
      iconKey: row.iconKey,
    );
  }

  Stream<List<NationalFocusGroup>> watchTreeGroups() async* {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusGroups)
      ..where((group) => group.userId.equals(userId))
      ..orderBy([
        (group) => OrderingTerm.asc(group.createdAt),
        (group) => OrderingTerm.asc(group.id),
      ]);
    yield* query.watch().map(groupsFromRows);
  }

  Future<List<NationalFocusGroup>> getTreeGroups() async {
    await settleDueCheckpoints();
    final rows =
        await (database.select(database.localNationalFocusGroups)
              ..where((group) => group.userId.equals(userId))
              ..orderBy([
                (group) => OrderingTerm.asc(group.createdAt),
                (group) => OrderingTerm.asc(group.id),
              ]))
            .get();
    return groupsFromRows(rows);
  }

  Future<NationalFocusGroup> getGroup(String groupId) async {
    await settleDueCheckpoints();
    return groupFromRow(await findGroupRow(groupId));
  }

  Future<void> disbandGroup(String groupId) async {
    writeGate?.requireWritesAllowed();
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final tree = await loadTree();
      final group = tree.groupRowsById[groupId];
      if (group == null) throw StateError('国策组不存在或不属于当前用户。');
      await promoteGroupChildren(tree, group);
      await deleteGroupRow(group.id);
    });
    markUserChange();
  }

  Future<void> moveGroupBranchToLibrary(String groupId) async {
    writeGate?.requireWritesAllowed();
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final tree = await loadTree();
      final group = tree.groupRowsById[groupId];
      if (group == null) throw StateError('国策组不存在或不属于当前用户。');
      final members = tree.index.membersByGroup[groupId] ?? const [];
      final downstream = tree.index.downstreamBranchOfGroup(groupId);
      for (final row in downstream.groups) {
        await deleteGroupRow(row.id);
      }
      await deleteGroupRow(group.id);
      for (final member in members) {
        await sendCardToLibrary(tree.cardRowsById[member.id]!);
      }
      for (final card in downstream.cards) {
        await sendCardToLibrary(tree.cardRowsById[card.id]!);
      }
    });
    markUserChange();
  }

  List<NationalFocusGroup> groupsFromRows(List<LocalNationalFocusGroup> rows) =>
      [for (final row in rows) groupFromRow(row)];

  NationalFocusGroup groupFromRow(LocalNationalFocusGroup row) =>
      NationalFocusGroup(
        id: row.id,
        name: row.name,
        iconKey: row.iconKey,
        parentCardId: row.parentCardId,
        parentGroupId: row.parentGroupId,
        allowedFailures: row.allowedFailures,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  /// 卡片是否被任何失败历史或当时冻结树快照引用，决定能否硬删除。
  Future<bool> isCardReferencedByFailureHistory(String cardId) async {
    final failures = await (database.select(
      database.localNationalFocusFailures,
    )..where((failure) => failure.userId.equals(userId))).get();
    for (final failure in failures) {
      if (failure.cardId == cardId) return true;
      try {
        final snapshot = jsonDecode(failure.treeSnapshot);
        final cards = snapshot is Map<String, dynamic>
            ? snapshot['cards'] as List<dynamic>? ?? const []
            : const <dynamic>[];
        if (cards.any(
          (entry) => (entry as Map<String, dynamic>)['id'] == cardId,
        )) {
          return true;
        }
      } on FormatException {
        throw StateError('无法读取国策历史快照；为保护历史记录，无法删除这张卡。');
      } on TypeError {
        throw StateError('国策历史快照格式无效；为保护历史记录，无法删除这张卡。');
      }
    }
    return false;
  }
}
