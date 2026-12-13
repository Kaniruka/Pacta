import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../tasks/task_database.dart';
import 'national_focus_models.dart';
import 'national_focus_store_helpers.dart';
import 'national_focus_tree_engine.dart';

/// 国策组改动会连带熄灭下游时抛出的确认信号。
///
/// UI 捕获它以后向用户确认；确认后带上 `confirmDownstreamCascade: true`
/// 重新调用同一个方法即可完成级联。
class NationalFocusCascadeConfirmationRequired extends StateError {
  NationalFocusCascadeConfirmationRequired(super.message);
}

/// Group lifecycle persistence & validation delegate for
/// [LocalNationalFocusRepository].
class NationalFocusGroupStore {
  const NationalFocusGroupStore(this._ctx);

  final NationalFocusStoreContext _ctx;

  PactaDatabase get _db => _ctx.database;
  String get _userId => _ctx.userId;

  void _assertAncestorAllowsMembers({
    required NationalFocusAncestorBlockReason? blockReason,
    required Iterable<NationalFocusCardState> states,
    required bool lightRequested,
  }) {
    if (lightRequested && blockReason != null) {
      throw StateError(
        blockReason == NationalFocusAncestorBlockReason.pendingTodayConfirmation
            ? '上级节点待今日确认期间不能点亮国策组成员。'
            : '上级节点熄灭期间不能点亮国策组成员。',
      );
    }
    if (blockReason == NationalFocusAncestorBlockReason.extinguished &&
        states.any((s) => s != NationalFocusCardState.extinguished)) {
      throw StateError('不能把仍在点亮或待确认的卡片放到熄灭父节点下。');
    }
    if (blockReason ==
            NationalFocusAncestorBlockReason.pendingTodayConfirmation &&
        states.any((s) => s == NationalFocusCardState.lit)) {
      throw StateError('不能把已点亮的卡片放到待确认父节点下。');
    }
  }

  LocalNationalFocusCardsCompanion _joinGroupCompanion({
    required String groupId,
    required NationalFocusCardState state,
    required bool light,
    required DateTime updatedAt,
  }) => LocalNationalFocusCardsCompanion(
    isInTree: const Value(true),
    parentId: const Value(null),
    parentGroupId: const Value(null),
    groupId: Value(groupId),
    state: Value(
      light ? NationalFocusCardState.lit.storageValue : state.storageValue,
    ),
    failureReason: light ? const Value(null) : const Value.absent(),
    cascadeSourceCardId: light ? const Value(null) : const Value.absent(),
    cascadeSourceGroupId: light ? const Value(null) : const Value.absent(),
    cascadePriorState: light ? const Value(null) : const Value.absent(),
    maintenanceCycleStarted: light ? const Value(true) : const Value.absent(),
    updatedAt: Value(updatedAt),
  );

  Future<NationalFocusGroup> createGroup({
    required NationalFocusGroupDraft draft,
    required List<String> memberCardIds,
    String? parentCardId,
    String? parentGroupId,
    bool lightUnlitMembers = false,
    bool confirmDownstreamCascade = false,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    draft.validated();
    if (memberCardIds.isEmpty) {
      throw ArgumentError('国策组至少需要一张成员卡片。');
    }
    if (memberCardIds.toSet().length != memberCardIds.length) {
      throw ArgumentError('同一张卡片不能重复加入国策组。');
    }
    if (parentCardId != null && parentGroupId != null) {
      throw ArgumentError('国策组的父卡片与父组不能同时指定。');
    }
    final created = await _db.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final members = <NationalFocusTreeCardNode>[];
      for (final cardId in memberCardIds) {
        final card = index.cardsById[cardId];
        if (card == null) throw StateError('要加入国策组的卡片不存在。');
        if (card.deletedAt != null) {
          throw StateError('已删除的国策卡需要先恢复到卡片库。');
        }
        if (card.groupId != null) {
          throw StateError('这张卡片已经属于另一个国策组，请先移出。');
        }
        if (index.hasDirectChildren(card.id)) {
          throw StateError('这张卡片还有下游节点；请先把下游节点移出，或改用升级为国策组。');
        }
        members.add(card);
      }

      final parentRef = index.resolveParent(
        parentCardId: parentCardId,
        parentGroupId: parentGroupId,
      );
      final ancestors = parentRef == null
          ? const NationalFocusAncestorWalk(chain: [], broken: false)
          : index.ancestorsOf(parentRef);
      final ancestorChain = parentRef == null
          ? const <NationalFocusTreeRef>[]
          : <NationalFocusTreeRef>[parentRef, ...ancestors.chain];
      final blockReason = ancestors.broken
          ? NationalFocusAncestorBlockReason.extinguished
          : index.ancestorBlockReason(ancestorChain);
      _assertAncestorAllowsMembers(
        blockReason: blockReason,
        states: members.map(index.stateOf),
        lightRequested: lightUnlitMembers,
      );

      final timestamp = _ctx.nextTimestamp();
      final group = NationalFocusGroup(
        id: _ctx.uuid.v4(),
        name: draft.name,
        iconKey: draft.iconKey,
        parentCardId: parentCardId,
        parentGroupId: parentGroupId,
        allowedFailures: draft.allowedFailures,
        createdAt: timestamp,
        updatedAt: timestamp,
      );
      final clamped = group.clampAllowedFailures(members.length);
      await _db
          .into(_db.localNationalFocusGroups)
          .insert(
            LocalNationalFocusGroupsCompanion.insert(
              userId: _userId,
              id: group.id,
              name: group.name,
              iconKey: Value(group.iconKey),
              parentCardId: Value(group.parentCardId),
              parentGroupId: Value(group.parentGroupId),
              allowedFailures: Value(clamped),
              createdAt: timestamp,
              updatedAt: timestamp,
            ),
          );
      for (final member in members) {
        final row = tree.cardRowsById[member.id]!;
        final light =
            lightUnlitMembers &&
            blockReason == null &&
            member.state == NationalFocusCardState.extinguished;
        await _ctx.updateCard(
          row,
          _joinGroupCompanion(
            groupId: group.id,
            state: member.state,
            light: light,
            updatedAt: _ctx.nextTimestamp(row.updatedAt),
          ),
        );
        if (light) {
          await _ctx.recordManualLightingLog(cardId: member.id);
        }
      }
      return group.copyWith(allowedFailures: clamped);
    });
    // 信号在事务提交后发出，避免协调器在事务 Zone 内取快照或写生命周期。
    _ctx.markUserChange();
    return created;
  }

  Future<NationalFocusGroup> upgradeCardToGroup({
    required String cardId,
    required NationalFocusGroupDraft draft,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    draft.validated();
    final created = await _db.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final card = tree.cardRowsById[cardId];
      if (card == null) throw StateError('国策卡不存在或不属于当前用户。');
      if (card.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (!card.isInTree) {
        throw StateError('卡片需要先放入国策树，才能升级为国策组。');
      }
      if (card.groupId != null) {
        throw StateError('国策组成员不能再升级为国策组。');
      }

      final timestamp = _ctx.nextTimestamp(card.updatedAt);
      final group = NationalFocusGroup(
        id: _ctx.uuid.v4(),
        name: draft.name,
        iconKey: draft.iconKey,
        parentCardId: card.parentId,
        parentGroupId: card.parentGroupId,
        allowedFailures: 0,
        createdAt: timestamp,
        updatedAt: timestamp,
      );
      await _db
          .into(_db.localNationalFocusGroups)
          .insert(
            LocalNationalFocusGroupsCompanion.insert(
              userId: _userId,
              id: group.id,
              name: group.name,
              iconKey: Value(group.iconKey),
              parentCardId: Value(group.parentCardId),
              parentGroupId: Value(group.parentGroupId),
              allowedFailures: const Value(0),
              createdAt: timestamp,
              updatedAt: timestamp,
            ),
          );
      for (final child in index.childCardsByCard[cardId] ?? const []) {
        final childRow = tree.cardRowsById[child.id]!;
        await _ctx.updateCard(
          childRow,
          LocalNationalFocusCardsCompanion(
            parentId: const Value(null),
            parentGroupId: Value(group.id),
            updatedAt: Value(_ctx.nextTimestamp(childRow.updatedAt)),
          ),
        );
      }
      for (final childGroup in index.childGroupsByCard[cardId] ?? const []) {
        final childGroupRow = tree.groupRowsById[childGroup.id]!;
        await _ctx.updateGroupRow(
          childGroupRow,
          LocalNationalFocusGroupsCompanion(
            parentCardId: const Value(null),
            parentGroupId: Value(group.id),
            updatedAt: Value(_ctx.nextTimestamp(childGroupRow.updatedAt)),
          ),
        );
      }
      await _ctx.updateCard(
        card,
        LocalNationalFocusCardsCompanion(
          groupId: Value(group.id),
          parentId: const Value(null),
          parentGroupId: const Value(null),
          updatedAt: Value(_ctx.nextTimestamp(card.updatedAt)),
        ),
      );
      return group;
    });
    _ctx.markUserChange();
    return created;
  }

  Future<NationalFocusGroup> updateGroup({
    required String groupId,
    required NationalFocusGroupDraft draft,
    String? parentCardId,
    String? parentGroupId,
    bool clearParent = false,
    bool confirmDownstreamCascade = false,
  }) async {
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    draft.validated();
    if (!clearParent && parentCardId != null && parentGroupId != null) {
      throw ArgumentError('国策组的父卡片与父组不能同时指定。');
    }
    final updated = await _db.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final row = tree.groupRowsById[groupId];
      if (row == null) throw StateError('国策组不存在或不属于当前用户。');

      var nextParentCardId = row.parentCardId;
      var nextParentGroupId = row.parentGroupId;
      var reparented = false;
      if (clearParent) {
        reparented = row.parentCardId != null || row.parentGroupId != null;
        nextParentCardId = null;
        nextParentGroupId = null;
      } else if (parentCardId != null || parentGroupId != null) {
        final parentRef = index.resolveParent(
          parentCardId: parentCardId,
          parentGroupId: parentGroupId,
        );
        if (parentRef != null && index.pathContains(parentRef, groupId)) {
          throw ArgumentError('不能把国策组放到自己或自己的后代节点下。');
        }
        reparented =
            parentCardId != row.parentCardId ||
            parentGroupId != row.parentGroupId;
        nextParentCardId = parentCardId;
        nextParentGroupId = parentGroupId;
      }

      final members = index.membersByGroup[groupId] ?? const [];
      final clamped = math.min(
        math.max(0, draft.allowedFailures),
        math.max(0, members.length - 1),
      );
      final nextAncestors = reparented
          ? index.ancestorsOfGroupAt(
              groupId: row.id,
              parentCardId: nextParentCardId,
              parentGroupId: nextParentGroupId,
            )
          : const NationalFocusAncestorWalk(chain: [], broken: false);
      final nextBlockReason = !reparented
          ? null
          : (nextAncestors.broken
                ? NationalFocusAncestorBlockReason.extinguished
                : index.ancestorBlockReason(nextAncestors.chain));
      final underExtinguishedAncestor =
          nextBlockReason == NationalFocusAncestorBlockReason.extinguished;
      final underPendingAncestor =
          nextBlockReason ==
          NationalFocusAncestorBlockReason.pendingTodayConfirmation;
      final before = index.metricsFor(groupId);
      final after = index.metricsFor(groupId, allowedFailuresOverride: clamped);
      final tipsOver = !before.isExtinguished && after.isExtinguished;
      if (underExtinguishedAncestor &&
          (!before.isExtinguished ||
              members.any(
                (member) =>
                    index.stateOf(member) !=
                    NationalFocusCardState.extinguished,
              ))) {
        throw StateError('不能把仍在点亮或待确认的国策组放到熄灭父节点下。');
      }
      if (underPendingAncestor &&
          (before.derivedState == NationalFocusCardState.lit ||
              members.any(
                (member) => index.stateOf(member) == NationalFocusCardState.lit,
              ) ||
              index
                  .downstreamCardsOfGroup(groupId)
                  .any(
                    (card) => index.stateOf(card) == NationalFocusCardState.lit,
                  ))) {
        throw StateError('不能把已点亮的国策组放到待确认父节点下。');
      }
      if (tipsOver &&
          index.hasActiveDownstreamCards(groupId) &&
          !confirmDownstreamCascade) {
        throw NationalFocusCascadeConfirmationRequired(
          '这次改动会让国策组「${row.name}」熄灭并连带熄灭下游节点，请确认后再继续。',
        );
      }

      final timestamp = _ctx.nextTimestamp(row.updatedAt);
      await _ctx.updateGroupRow(
        row,
        LocalNationalFocusGroupsCompanion(
          name: Value(draft.name),
          iconKey: Value(draft.iconKey),
          parentCardId: Value(nextParentCardId),
          parentGroupId: Value(nextParentGroupId),
          allowedFailures: Value(clamped),
          updatedAt: Value(timestamp),
        ),
      );
      if (tipsOver || underExtinguishedAncestor) {
        await _ctx.cascadeDownstreamOfGroup(
          tree,
          groupId: groupId,
          cascadeSourceCardId: null,
        );
      }
      return NationalFocusGroup(
        id: row.id,
        name: draft.name,
        iconKey: draft.iconKey,
        parentCardId: nextParentCardId,
        parentGroupId: nextParentGroupId,
        allowedFailures: clamped,
        createdAt: row.createdAt,
        updatedAt: timestamp,
      );
    });
    _ctx.markUserChange();
    return updated;
  }

  Future<void> addCardToGroup({
    required String cardId,
    required String groupId,
    bool lightImmediately = false,
    bool confirmDownstreamCascade = false,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    await _db.transaction(() async {
      final tree = await _ctx.loadTree();
      final index = tree.index;
      final groupRow = tree.groupRowsById[groupId];
      final groupNode = index.groupsById[groupId];
      if (groupRow == null || groupNode == null) {
        throw StateError('国策组不存在或不属于当前用户。');
      }
      final cardRow = tree.cardRowsById[cardId];
      final cardNode = index.cardsById[cardId];
      if (cardRow == null || cardNode == null) {
        throw StateError('国策卡不存在或不属于当前用户。');
      }
      if (cardNode.deletedAt != null) {
        throw StateError('已删除的国策卡需要先恢复到卡片库。');
      }
      if (cardNode.groupId != null) {
        throw StateError('这张卡片已经属于国策组，请先移出再重新加入。');
      }
      if (index.hasDirectChildren(cardNode.id)) {
        throw StateError('这张卡片还有下游节点；请先把下游节点移出，或改用升级为国策组。');
      }
      final ancestors = index.ancestorsOf(
        NationalFocusTreeRef.group(groupNode),
      );
      if (ancestors.chain.any((ref) => ref.isCard && ref.id == cardId)) {
        throw ArgumentError('不能把国策组的祖先卡片加入它自己的组。');
      }
      final blockReason = ancestors.broken
          ? NationalFocusAncestorBlockReason.extinguished
          : index.ancestorBlockReason(ancestors.chain);
      final state = cardNode.state;
      _assertAncestorAllowsMembers(
        blockReason: blockReason,
        states: [state],
        lightRequested: lightImmediately,
      );
      final light =
          lightImmediately && state == NationalFocusCardState.extinguished;

      final after = index.metricsFor(
        groupId,
        extraMemberStates: {
          cardNode.id: light ? NationalFocusCardState.lit : state,
        },
      );
      final tipsOver =
          after.isExtinguished && index.hasActiveDownstreamCards(groupId);
      if (tipsOver && !confirmDownstreamCascade) {
        throw NationalFocusCascadeConfirmationRequired(
          '这张卡片不点亮会让国策组「${groupRow.name}」熄灭并连带熄灭下游节点，请确认后再继续。',
        );
      }

      await _ctx.updateCard(
        cardRow,
        _joinGroupCompanion(
          groupId: groupId,
          state: state,
          light: light,
          updatedAt: _ctx.nextTimestamp(cardRow.updatedAt),
        ),
      );
      if (light) {
        await _ctx.recordManualLightingLog(cardId: cardNode.id);
      }
      final memberCount =
          (index.membersByGroup[groupId] ?? const []).length + 1;
      final clamped = math.min(
        math.max(0, groupRow.allowedFailures),
        math.max(0, memberCount - 1),
      );
      if (clamped != groupRow.allowedFailures) {
        await _ctx.updateGroupRow(
          groupRow,
          LocalNationalFocusGroupsCompanion(
            allowedFailures: Value(clamped),
            updatedAt: Value(_ctx.nextTimestamp(groupRow.updatedAt)),
          ),
        );
      }
      if (tipsOver) {
        await _ctx.cascadeDownstreamOfGroup(
          tree,
          groupId: groupId,
          cascadeSourceCardId: null,
        );
      }
    });
    _ctx.markUserChange();
  }

  Future<void> removeCardFromGroup({
    required String cardId,
    bool moveToLibrary = false,
  }) async {
    _ctx.writeGate?.requireWritesAllowed();
    await _ctx.settleDueCheckpoints();
    await _ctx.lifecycleAccess.requireActive();
    await _db.transaction(() async {
      final tree = await _ctx.loadTree();
      final cardRow = tree.cardRowsById[cardId];
      if (cardRow == null) throw StateError('国策卡不存在或不属于当前用户。');
      final groupId = cardRow.groupId;
      if (groupId == null) throw StateError('这张卡片不在任何国策组里。');
      await removeMember(
        tree,
        cardRow: cardRow,
        groupId: groupId,
        moveToLibrary: moveToLibrary,
      );
    });
    _ctx.markUserChange();
  }

  /// Removes [cardRow] from [groupId], either promoting it to the group's
  /// parent or moving it to the library (and disbanding the group if last).
  Future<void> removeMember(
    LoadedNationalFocusTree tree, {
    required LocalNationalFocusCard cardRow,
    required String groupId,
    required bool moveToLibrary,
  }) async {
    final index = tree.index;
    final group = tree.groupRowsById[groupId];
    if (group == null) throw StateError('国策组不存在或不属于当前用户。');
    final remaining = [
      for (final member in index.membersByGroup[groupId] ?? const [])
        if (member.id != cardRow.id) member,
    ];
    if (remaining.isEmpty) {
      await _ctx.promoteGroupChildren(tree, group);
      await _ctx.deleteGroupRow(group.id);
      if (moveToLibrary) {
        await _ctx.sendCardToLibrary(cardRow);
      } else {
        await _ctx.updateCard(
          cardRow,
          LocalNationalFocusCardsCompanion(
            groupId: const Value(null),
            parentId: Value(group.parentCardId),
            parentGroupId: Value(group.parentGroupId),
            updatedAt: Value(_ctx.nextTimestamp(cardRow.updatedAt)),
          ),
        );
      }
      return;
    }

    final nextAllowedFailures = math.min(
      group.allowedFailures,
      math.max(0, remaining.length - 1),
    );
    final remainingMetrics = index.metricsFor(
      groupId,
      allowedFailuresOverride: nextAllowedFailures,
      excludeCardIds: {cardRow.id},
    );
    if (remainingMetrics.isExtinguished &&
        index.hasActiveDownstreamCards(groupId)) {
      throw StateError(
        moveToLibrary
            ? '移入卡片库会让国策组「${group.name}」熄灭并连带熄灭下游节点；请先处理下游节点。'
            : '移除后国策组「${group.name}」会熄灭并连带熄灭下游节点；请先处理下游节点，或先点亮其余成员。',
      );
    }

    if (moveToLibrary) {
      await _ctx.sendCardToLibrary(cardRow);
    } else {
      await _ctx.updateCard(
        cardRow,
        LocalNationalFocusCardsCompanion(
          groupId: const Value(null),
          parentId: Value(group.parentCardId),
          parentGroupId: Value(group.parentGroupId),
          updatedAt: Value(_ctx.nextTimestamp(cardRow.updatedAt)),
        ),
      );
    }
    if (nextAllowedFailures != group.allowedFailures) {
      await _ctx.updateGroupRow(
        group,
        LocalNationalFocusGroupsCompanion(
          allowedFailures: Value(nextAllowedFailures),
          updatedAt: Value(_ctx.nextTimestamp(group.updatedAt)),
        ),
      );
    }
  }
}
