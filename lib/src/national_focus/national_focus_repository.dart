import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../auth/user_lifecycle.dart';
import '../tasks/task_database.dart';
import '../time/account_time_zone.dart';
import '../time/national_focus_checkpoints.dart';
import 'national_focus_card_edits.dart';
import 'national_focus_checkpoint_settlement.dart';
import 'national_focus_group_store.dart';
import 'national_focus_models.dart';
import 'national_focus_store_helpers.dart';
import 'national_focus_tree_engine.dart';

export 'national_focus_checkpoint_settlement.dart'
    show decodeNationalFocusSnapshotGroups, encodeNationalFocusTreeSnapshot;
export 'national_focus_group_store.dart'
    show NationalFocusCascadeConfirmationRequired;
export 'unavailable_national_focus_repository.dart'
    show UnavailableNationalFocusRepository;

/// 读取本地账号的国策结算检查点时区；无账号或未设置时回落默认国策时区。
Future<String> readAccountCheckpointTimeZoneId(
  PactaDatabase database,
  String? userId,
) async {
  if (userId == null) {
    return AccountTimeZones.defaultNationalFocusTimeZoneId;
  }
  final row = await (database.select(
    database.localProfileAccounts,
  )..where((entry) => entry.userId.equals(userId))).getSingleOrNull();
  return AccountTimeZones.checkpointTimeZoneId(row?.timeZoneId);
}

abstract interface class NationalFocusRepository {
  Stream<List<NationalFocusCard>> watchTreeCards();
  Stream<List<NationalFocusCard>> watchLibraryCards();
  Stream<List<NationalFocusCard>> watchDeletedCards();
  Future<List<NationalFocusCard>> getTreeCards();
  Future<List<NationalFocusCard>> getLibraryCards();
  Future<List<NationalFocusCard>> getDeletedCards();
  Future<NationalFocusCard> getCard(String cardId);
  Stream<List<NationalFocusGroup>> watchTreeGroups();
  Future<List<NationalFocusGroup>> getTreeGroups();
  Future<NationalFocusGroup> getGroup(String groupId);
  Future<NationalFocusGroup> createGroup({
    required NationalFocusGroupDraft draft,
    required List<String> memberCardIds,
    String? parentCardId,
    String? parentGroupId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
  });
  Future<NationalFocusGroup> upgradeCardToGroup({
    required String cardId,
    required NationalFocusGroupDraft draft,
  });
  Future<NationalFocusGroup> updateGroup({
    required String groupId,
    required NationalFocusGroupDraft draft,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    bool confirmDownstreamCascade = false,
  });
  Future<void> addCardToGroup({
    required String cardId,
    required String groupId,
    bool lightImmediately = false,
    bool confirmDownstreamCascade = false,
  });
  Future<void> removeCardFromGroup({
    required String cardId,
    bool moveToLibrary = false,
  });
  Future<void> disbandGroup(String groupId);
  Future<void> moveGroupBranchToLibrary(String groupId);
  Future<NationalFocusCard> createCard(NationalFocusCardDraft draft);
  Future<void> updateCard({
    required String cardId,
    required NationalFocusCardDraft draft,
  });
  Future<void> renameCard({required String cardId, required String name});
  Future<NationalFocusStrengtheningLevel> saveStrengtheningLevel({
    required String cardId,
    int? levelNumber,
    required NationalFocusStrengtheningLevelDraft draft,
  });
  Future<void> selectStrengtheningLevel({
    required String cardId,
    required int? levelNumber,
  });
  Future<void> placeCard({
    required String cardId,
    String? parentId,
    String? parentGroupId,
  });
  Future<void> moveCardToLibrary(String cardId);
  Future<NationalFocusCardDeletion> deleteCard(String cardId);
  Future<void> restoreDeletedCard(String cardId);
  Future<void> lightCard(
    String cardId, {
    DateTime? expectedConfirmationCheckpoint,
  });
  Future<void> extinguishCard({
    required String cardId,
    String? failureReason,
    DateTime? expectedConfirmationCheckpoint,
  });
  Future<int> confirmToday({DateTime? expectedConfirmationCheckpoint});
  Future<void> settleDueCheckpoints();
  Stream<List<NationalFocusFailure>> watchFailures();
  Future<List<NationalFocusFailure>> getFailures({String? cardId});
  Future<void> updateFailureExplanation({
    required String batchId,
    required String? explanation,
  });

  /// 把一组失败记录标为已回顾；重复标记是幂等的，不产生额外副作用。
  Future<void> markFailureReviewed({required String batchId});
  Future<void> dispose();
}

class LocalNationalFocusRepository implements NationalFocusRepository {
  LocalNationalFocusRepository({
    required this.database,
    required this.userId,
    UserLifecycleAccess? lifecycleAccess,
    DateTime Function()? now,
  }) : lifecycleAccess =
           lifecycleAccess ?? const AlwaysActiveUserLifecycleAccess(),
       _now = now ?? DateTime.now {
    if (userId.trim().isEmpty) {
      throw ArgumentError.value(userId, 'userId', '用户标识不能为空。');
    }
    _ctx = NationalFocusStoreContext(
      database: database,
      userId: userId,
      lifecycleAccess: this.lifecycleAccess,
      now: _now,
      settleDueCheckpoints: settleDueCheckpoints,
    );
    _cardEdits = NationalFocusCardEditsStore(_ctx);
    _groups = NationalFocusGroupStore(_ctx);
    _settlement = NationalFocusCheckpointSettlementStore(_ctx);
  }

  final PactaDatabase database;
  final String userId;
  final UserLifecycleAccess lifecycleAccess;
  final DateTime Function() _now;
  late final NationalFocusStoreContext _ctx;
  late final NationalFocusCardEditsStore _cardEdits;
  late final NationalFocusGroupStore _groups;
  late final NationalFocusCheckpointSettlementStore _settlement;

  /// 供界面读取同一份结算时区，避免界面显示的窗口与仓储实际结算的窗口分叉。
  Future<String> checkpointTimeZoneId() => _ctx.accountCheckpointTimeZoneId();

  @override
  Stream<List<NationalFocusCard>> watchTreeCards() =>
      _watchCards(inTree: true, deleted: false);

  @override
  Stream<List<NationalFocusCard>> watchLibraryCards() =>
      _watchCards(inTree: false, deleted: false);

  @override
  Stream<List<NationalFocusCard>> watchDeletedCards() =>
      _watchCards(inTree: false, deleted: true);

  Stream<List<NationalFocusCard>> _watchCards({
    required bool inTree,
    required bool deleted,
  }) async* {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusCards)
      ..where((card) => card.userId.equals(userId))
      ..where((card) => card.isInTree.equals(inTree))
      ..where(
        (card) =>
            deleted ? card.deletedAt.isNotNull() : card.deletedAt.isNull(),
      )
      ..orderBy([
        (card) => OrderingTerm.asc(card.createdAt),
        (card) => OrderingTerm.asc(card.id),
      ]);
    yield* query.watch().asyncMap(_ctx.cardsFromRows);
  }

  @override
  Future<List<NationalFocusCard>> getTreeCards() =>
      _getCards(inTree: true, deleted: false);

  @override
  Future<List<NationalFocusCard>> getLibraryCards() =>
      _getCards(inTree: false, deleted: false);

  @override
  Future<List<NationalFocusCard>> getDeletedCards() =>
      _getCards(inTree: false, deleted: true);

  @override
  Future<NationalFocusCard> getCard(String cardId) async {
    await settleDueCheckpoints();
    return _ctx.cardFromRow(await _ctx.findCardRow(cardId));
  }

  @override
  Future<NationalFocusCard> createCard(NationalFocusCardDraft draft) =>
      _cardEdits.createCard(draft);

  @override
  Future<void> updateCard({
    required String cardId,
    required NationalFocusCardDraft draft,
  }) => _cardEdits.updateCard(cardId: cardId, draft: draft);

  @override
  Future<void> renameCard({required String cardId, required String name}) =>
      _cardEdits.renameCard(cardId: cardId, name: name);

  @override
  Future<NationalFocusStrengtheningLevel> saveStrengtheningLevel({
    required String cardId,
    int? levelNumber,
    required NationalFocusStrengtheningLevelDraft draft,
  }) => _cardEdits.saveStrengtheningLevel(
    cardId: cardId,
    levelNumber: levelNumber,
    draft: draft,
  );

  @override
  Future<void> selectStrengtheningLevel({
    required String cardId,
    required int? levelNumber,
  }) => _cardEdits.selectStrengtheningLevel(
    cardId: cardId,
    levelNumber: levelNumber,
  );

  @override
  Stream<List<NationalFocusGroup>> watchTreeGroups() => _ctx.watchTreeGroups();

  @override
  Future<List<NationalFocusGroup>> getTreeGroups() => _ctx.getTreeGroups();

  @override
  Future<NationalFocusGroup> getGroup(String groupId) => _ctx.getGroup(groupId);

  @override
  Future<NationalFocusGroup> createGroup({
    required NationalFocusGroupDraft draft,
    required List<String> memberCardIds,
    String? parentCardId,
    String? parentGroupId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
  }) => _groups.createGroup(
    draft: draft,
    memberCardIds: memberCardIds,
    parentCardId: parentCardId,
    parentGroupId: parentGroupId,
    lightUnlitMembers: lightUnlitMembers,
    confirmDownstreamCascade: confirmDownstreamCascade,
  );

  @override
  Future<NationalFocusGroup> upgradeCardToGroup({
    required String cardId,
    required NationalFocusGroupDraft draft,
  }) => _groups.upgradeCardToGroup(cardId: cardId, draft: draft);

  @override
  Future<NationalFocusGroup> updateGroup({
    required String groupId,
    required NationalFocusGroupDraft draft,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    bool confirmDownstreamCascade = false,
  }) => _groups.updateGroup(
    groupId: groupId,
    draft: draft,
    parentCardId: parentCardId,
    parentGroupId: parentGroupId,
    clearParent: clearParent,
    confirmDownstreamCascade: confirmDownstreamCascade,
  );

  @override
  Future<void> addCardToGroup({
    required String cardId,
    required String groupId,
    bool lightImmediately = false,
    bool confirmDownstreamCascade = false,
  }) => _groups.addCardToGroup(
    cardId: cardId,
    groupId: groupId,
    lightImmediately: lightImmediately,
    confirmDownstreamCascade: confirmDownstreamCascade,
  );

  @override
  Future<void> removeCardFromGroup({
    required String cardId,
    bool moveToLibrary = false,
  }) =>
      _groups.removeCardFromGroup(cardId: cardId, moveToLibrary: moveToLibrary);

  @override
  Future<void> disbandGroup(String groupId) => _ctx.disbandGroup(groupId);

  @override
  Future<void> moveGroupBranchToLibrary(String groupId) =>
      _ctx.moveGroupBranchToLibrary(groupId);

  @override
  Future<void> placeCard({
    required String cardId,
    String? parentId,
    String? parentGroupId,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    if (parentId != null && parentGroupId != null) {
      throw ArgumentError('父卡片与父国策组不能同时指定。');
    }
    await database.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final card = index.cardsById[cardId];
      final cardRow = tree.cardRowsById[cardId];
      if (card == null || cardRow == null) {
        throw StateError('国策卡不存在或不属于当前用户。');
      }
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (card.groupId != null) {
        throw StateError('这张卡片在国策组里；请先把它移出组，再改挂位置。');
      }

      final targetRef = index.resolveParent(
        parentCardId: parentId,
        parentGroupId: parentGroupId,
      );
      if (targetRef != null) {
        if (targetRef.isCard && targetRef.id == cardId) {
          throw ArgumentError('国策卡不能成为自己的父节点。');
        }
        if (index.pathContains(targetRef, cardId)) {
          throw ArgumentError('不能把国策卡放到自己的后代节点下。');
        }
        final walk = index.ancestorsOf(targetRef);
        if (walk.broken) {
          throw StateError('所选父节点的树结构无效，无法继续放置。');
        }
        final blockReason = index.ancestorBlockReason([
          targetRef,
          ...walk.chain,
        ]);
        if (blockReason == NationalFocusAncestorBlockReason.extinguished) {
          final movedBranch = [card, ...index.descendantCardsOf(cardId)];
          if (movedBranch.any(
            (candidate) =>
                candidate.state == NationalFocusCardState.lit ||
                candidate.state ==
                    NationalFocusCardState.pendingTodayConfirmation,
          )) {
            throw StateError('不能把仍在点亮或待确认的分支放到熄灭父节点下。');
          }
        } else if (blockReason ==
            NationalFocusAncestorBlockReason.pendingTodayConfirmation) {
          final movedBranch = [card, ...index.descendantCardsOf(cardId)];
          if (movedBranch.any(
            (candidate) => candidate.state == NationalFocusCardState.lit,
          )) {
            throw StateError('不能把已点亮的分支放到待确认父节点下。');
          }
        }
      }

      if (card.isInTree &&
          card.parentId == parentId &&
          card.parentGroupId == parentGroupId) {
        return;
      }
      await _ctx.updateCard(
        cardRow,
        LocalNationalFocusCardsCompanion(
          isInTree: const Value(true),
          parentId: Value(parentId),
          parentGroupId: Value(parentGroupId),
          updatedAt: Value(_ctx.nextTimestamp(cardRow.updatedAt)),
        ),
      );
    });
  }

  @override
  Future<void> moveCardToLibrary(String cardId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final tree = await _ctx.loadTree();
      final cardRow = tree.cardRowsById[cardId];
      if (cardRow == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (cardRow.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      final groupId = cardRow.groupId;
      if (groupId != null) {
        await _groups.removeMember(
          tree,
          cardRow: cardRow,
          groupId: groupId,
          moveToLibrary: true,
        );
        return;
      }
      if (!cardRow.isInTree) return;
      final branch = [
        cardRow,
        for (final node in tree.index.descendantCardsOf(cardRow.id))
          tree.cardRowsById[node.id]!,
      ];
      for (final branchCard in branch) {
        await _ctx.sendCardToLibrary(branchCard);
      }
    });
  }

  @override
  Future<NationalFocusCardDeletion> deleteCard(String cardId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    return database.transaction(() async {
      final card =
          await (database.select(database.localNationalFocusCards)
                ..where((candidate) => candidate.userId.equals(userId))
                ..where((candidate) => candidate.id.equals(cardId)))
              .getSingleOrNull();
      if (card == null) {
        return NationalFocusCardDeletion.permanentlyDeleted;
      }
      if (card.deletedAt != null) {
        return NationalFocusCardDeletion.softDeleted;
      }
      if (card.isInTree) {
        throw StateError('请先把国策卡移入卡片库，再删除。');
      }
      final attachedCards =
          await (database.select(database.localNationalFocusCards)
                ..where((candidate) => candidate.userId.equals(userId))
                ..where((candidate) => candidate.parentId.equals(cardId)))
              .get();
      if (attachedCards.isNotEmpty) {
        throw StateError('请先把所属分支移入卡片库，再删除。');
      }

      final failures = await (database.select(
        database.localNationalFocusFailures,
      )..where((failure) => failure.userId.equals(userId))).get();
      var referencedByHistory = false;
      for (final failure in failures) {
        if (failure.cardId == cardId) {
          referencedByHistory = true;
          break;
        }
        try {
          final snapshot = jsonDecode(failure.treeSnapshot);
          final cards = snapshot is Map<String, dynamic>
              ? snapshot['cards'] as List<dynamic>? ?? const []
              : const <dynamic>[];
          if (cards.any(
            (entry) => (entry as Map<String, dynamic>)['id'] == cardId,
          )) {
            referencedByHistory = true;
            break;
          }
        } on FormatException {
          throw StateError('无法读取国策历史快照；为保护历史记录，无法删除这张卡。');
        } on TypeError {
          throw StateError('国策历史快照格式无效；为保护历史记录，无法删除这张卡。');
        }
      }

      if (!referencedByHistory) {
        // 卡片行即将彻底消失：日程与重复规则上的链接必须在同一事务里清空，
        // 否则本机导出的快照会带着悬空引用，被校验（及服务端 PT426）整体
        // 拒绝，之后每次上传都无法成功。
        await _detachSchedulesFromCard(cardId);
        await (database.delete(database.localNationalFocusStrengtheningLevels)
              ..where(
                (level) =>
                    level.userId.equals(userId) & level.cardId.equals(cardId),
              ))
            .go();
        await (database.delete(database.localNationalFocusCardEdits)..where(
              (edit) => edit.userId.equals(userId) & edit.cardId.equals(cardId),
            ))
            .go();
        await (database.delete(database.localNationalFocusCards)
              ..where((candidate) => candidate.userId.equals(userId))
              ..where((candidate) => candidate.id.equals(cardId)))
            .go();
        return NationalFocusCardDeletion.permanentlyDeleted;
      }

      final deletedAt = _ctx.nextTimestamp(card.updatedAt);
      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          deletedAt: Value(deletedAt),
          updatedAt: Value(deletedAt),
        ),
      );
      return NationalFocusCardDeletion.softDeleted;
    });
  }

  /// 硬删除卡片前解除日程与重复规则上的关联。
  ///
  /// 软删除的卡仍保留「已删除的国策卡」链接，但硬删除后卡片行彻底不存在，
  /// 悬空 id 会让本机导出快照过不了引用校验（服务端同样以 PT426 拒绝整份
  /// 载荷），重试永远无法恢复。这里在删除事务内、用户范围内把两张日程表
  /// 的关联清空，`updated_at` 按 `LocalScheduleRepository` 的写入约定推进：
  /// 内容变化换一个本地写入序号，观察日程的流也据此重新推送。规则模板与
  /// 实例都必须清，否则后续按范围懒展开的新实例还会继承悬空链接。
  Future<void> _detachSchedulesFromCard(String cardId) async {
    final scheduleRows =
        await (database.select(database.localSchedules)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.nationalFocusCardId.equals(cardId)))
            .get();
    for (final row in scheduleRows) {
      await (database.update(database.localSchedules)
            ..where((candidate) => candidate.userId.equals(userId))
            ..where((candidate) => candidate.id.equals(row.id)))
          .write(
            LocalSchedulesCompanion(
              nationalFocusCardId: const Value(null),
              updatedAt: Value(_ctx.nextTimestamp(row.updatedAt)),
            ),
          );
    }
    final ruleRows =
        await (database.select(database.localScheduleRecurrences)
              ..where((row) => row.userId.equals(userId))
              ..where((row) => row.nationalFocusCardId.equals(cardId)))
            .get();
    for (final row in ruleRows) {
      await (database.update(database.localScheduleRecurrences)
            ..where((candidate) => candidate.userId.equals(userId))
            ..where((candidate) => candidate.id.equals(row.id)))
          .write(
            LocalScheduleRecurrencesCompanion(
              nationalFocusCardId: const Value(null),
              updatedAt: Value(_ctx.nextTimestamp(row.updatedAt)),
            ),
          );
    }
  }

  @override
  Future<void> restoreDeletedCard(String cardId) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    await database.transaction(() async {
      final card = await _ctx.findCardRow(cardId);
      if (card.deletedAt == null && !card.isInTree) return;
      if (card.deletedAt == null || card.isInTree) {
        throw StateError('已删除列表中找不到这张国策卡。');
      }
      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          deletedAt: const Value(null),
          isInTree: const Value(false),
          parentId: const Value(null),
          updatedAt: Value(_ctx.nextTimestamp(card.updatedAt)),
        ),
      );
    });
  }

  @override
  Future<void> lightCard(
    String cardId, {
    DateTime? expectedConfirmationCheckpoint,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final zoneId = await _ctx.accountCheckpointTimeZoneId();
    await database.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final card = index.cardsById[cardId];
      final cardRow = tree.cardRowsById[cardId];
      if (card == null || cardRow == null) {
        throw StateError('国策卡不存在或不属于当前用户。');
      }
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (!card.isInTree) {
        throw StateError('卡片需要先放入国策树才能点亮。');
      }
      if (expectedConfirmationCheckpoint != null) {
        final windowEnd = nextNationalFocusCheckpoint(
          _ctx.trustedNow(),
          timeZoneId: zoneId,
        );
        if (!windowEnd.isAtSameMomentAs(expectedConfirmationCheckpoint)) {
          throw StateError('确认窗口已跨过检查点；请刷新后重试。');
        }
        if (card.state == NationalFocusCardState.extinguished) {
          throw StateError('这个节点已按检查点结算，不能再按旧确认点亮。');
        }
      }
      final ancestors = index.ancestorsOf(NationalFocusTreeRef.card(card));
      if (ancestors.broken) {
        throw StateError('现有国策树结构无效，无法点亮节点。');
      }
      String? pendingBlockMessage;
      for (final ancestor in ancestors.chain) {
        final ancestorCard = ancestor.card;
        if (ancestorCard != null) {
          final ancestorState = index.stateOf(ancestorCard);
          if (ancestorState == NationalFocusCardState.extinguished) {
            throw StateError('父节点熄灭期间不能点亮子节点。');
          }
          if (ancestorState ==
              NationalFocusCardState.pendingTodayConfirmation) {
            pendingBlockMessage ??= '请先确认父节点今日有效。';
          }
        } else {
          final groupState = index.metricsFor(ancestor.id).derivedState;
          if (groupState == NationalFocusCardState.extinguished) {
            throw StateError('上级国策组熄灭期间不能点亮它的下游节点。');
          }
          if (groupState == NationalFocusCardState.pendingTodayConfirmation) {
            pendingBlockMessage ??= '请先确认上级国策组今日有效。';
          }
        }
      }
      if (pendingBlockMessage != null) {
        throw StateError(pendingBlockMessage);
      }
      if (card.state == NationalFocusCardState.lit) return;

      await _ctx.updateCard(
        cardRow,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.lit.storageValue),
          currentConsecutiveDays: Value(
            cardRow.maintenanceCycleStarted
                ? cardRow.currentConsecutiveDays
                : 0,
          ),
          maintenanceCycleStarted: const Value(true),
          failureReason: const Value(null),
          cascadeSourceCardId: const Value(null),
          cascadeSourceGroupId: const Value(null),
          cascadePriorState: const Value(null),
          updatedAt: Value(_ctx.nextTimestamp(cardRow.updatedAt)),
        ),
      );
    });
  }

  @override
  Future<void> extinguishCard({
    required String cardId,
    String? failureReason,
    DateTime? expectedConfirmationCheckpoint,
  }) async {
    await settleDueCheckpoints();
    await lifecycleAccess.requireActive();
    final zoneId = await _ctx.accountCheckpointTimeZoneId();
    await database.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final card = index.cardsById[cardId];
      final cardRow = tree.cardRowsById[cardId];
      if (card == null || cardRow == null) {
        throw StateError('国策卡不存在或不属于当前用户。');
      }
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (!card.isInTree) {
        throw StateError('卡片不在国策树中。');
      }
      if (expectedConfirmationCheckpoint != null) {
        final windowEnd = nextNationalFocusCheckpoint(
          _ctx.trustedNow(),
          timeZoneId: zoneId,
        );
        if (!windowEnd.isAtSameMomentAs(expectedConfirmationCheckpoint)) {
          throw StateError('熄灭窗口已跨过检查点；请刷新后重试。');
        }
      }
      if (card.state == NationalFocusCardState.extinguished) return;
      await _ctx.updateCard(
        cardRow,
        LocalNationalFocusCardsCompanion(
          state: Value(NationalFocusCardState.extinguished.storageValue),
          failureReason: Value(_ctx.optionalText(failureReason)),
          updatedAt: Value(_ctx.nextTimestamp(cardRow.updatedAt)),
        ),
      );
      index.stateOverrides[card.id] = NationalFocusCardState.extinguished;

      final groupId = card.groupId;
      if (groupId != null) {
        final metricsAfter = index.metricsFor(
          groupId,
          extraMemberStates: {card.id: NationalFocusCardState.extinguished},
        );
        if (metricsAfter.isExtinguished) {
          await _ctx.cascadeDownstreamOfGroup(
            tree,
            groupId: groupId,
            cascadeSourceCardId: null,
          );
        }
      } else {
        await _ctx.cascadeDownstreamOfCard(
          tree,
          card: cardRow,
          cascadeSourceCardId: card.id,
        );
      }
    });
  }

  @override
  Future<int> confirmToday({DateTime? expectedConfirmationCheckpoint}) =>
      _settlement.confirmToday(
        expectedConfirmationCheckpoint: expectedConfirmationCheckpoint,
      );

  @override
  Future<void> settleDueCheckpoints() => _settlement.settleDueCheckpoints();

  @override
  Stream<List<NationalFocusFailure>> watchFailures() =>
      _settlement.watchFailures();

  @override
  Future<List<NationalFocusFailure>> getFailures({String? cardId}) =>
      _settlement.getFailures(cardId: cardId);

  @override
  Future<void> markFailureReviewed({required String batchId}) =>
      _settlement.markFailureReviewed(batchId: batchId);

  @override
  Future<void> updateFailureExplanation({
    required String batchId,
    required String? explanation,
  }) => _settlement.updateFailureExplanation(
    batchId: batchId,
    explanation: explanation,
  );

  @override
  Future<void> dispose() async {}

  Future<List<NationalFocusCard>> _getCards({
    required bool inTree,
    required bool deleted,
  }) async {
    await settleDueCheckpoints();
    final query = database.select(database.localNationalFocusCards)
      ..where((card) => card.userId.equals(userId))
      ..where((card) => card.isInTree.equals(inTree))
      ..where(
        (card) =>
            deleted ? card.deletedAt.isNotNull() : card.deletedAt.isNull(),
      )
      ..orderBy([
        (card) => OrderingTerm.asc(card.createdAt),
        (card) => OrderingTerm.asc(card.id),
      ]);
    return _ctx.cardsFromRows(await query.get());
  }
}
