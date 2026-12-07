import 'national_focus_models.dart';
import 'national_focus_tree_engine.dart';

/// Planned independent failure at a checkpoint settlement boundary.
class PlannedNationalFocusFailure {
  const PlannedNationalFocusFailure(this.cause, this.failureReason);

  final NationalFocusFailureCause cause;
  final String? failureReason;
}

/// Planned downstream cascade attribution computed during checkpoint settlement.
class PlannedNationalFocusCascade {
  const PlannedNationalFocusCascade({
    required this.cascadeSourceCardId,
    required this.cascadeSourceGroupId,
    required this.cascadePriorState,
  });

  final String? cascadeSourceCardId;
  final String? cascadeSourceGroupId;
  final NationalFocusCardState cascadePriorState;
}

/// Determines all cards with independent failure obligations at a checkpoint
/// (missed confirmations, active extinguishes, and orphaned cascades).
Map<String, PlannedNationalFocusFailure> planIndependentNationalFocusFailures(
  List<NationalFocusTreeCardNode> cards,
  NationalFocusTreeIndex index,
) {
  final planned = <String, PlannedNationalFocusFailure>{};
  for (final card in cards) {
    if (card.state == NationalFocusCardState.pendingTodayConfirmation) {
      planned[card.id] = PlannedNationalFocusFailure(
        NationalFocusFailureCause.missedConfirmation,
        NationalFocusFailureCause.missedConfirmation.label,
      );
    } else if (card.state == NationalFocusCardState.extinguished &&
        card.maintenanceCycleStarted) {
      if (card.cascadeSourceCardId == null &&
          card.cascadeSourceGroupId == null) {
        planned[card.id] = PlannedNationalFocusFailure(
          NationalFocusFailureCause.activeExtinguish,
          card.failureReason,
        );
      } else if (card.cascadePriorState ==
          NationalFocusCardState.pendingTodayConfirmation) {
        // A parent's manual failure does not erase the child's own missed
        // confirmation obligation.
        planned[card.id] = PlannedNationalFocusFailure(
          NationalFocusFailureCause.missedConfirmation,
          NationalFocusFailureCause.missedConfirmation.label,
        );
      }
    }
  }

  final orphanedCascades =
      cards
          .where(
            (card) =>
                (card.cascadeSourceCardId != null ||
                    card.cascadeSourceGroupId != null) &&
                card.maintenanceCycleStarted &&
                !planned.containsKey(card.id),
          )
          .toList(growable: false)
        ..sort(
          (first, second) => nationalFocusCardDepth(
            first,
            index,
          ).compareTo(nationalFocusCardDepth(second, index)),
        );
  for (final card in orphanedCascades) {
    if (nearestFailingNationalFocusAncestorId(card, index, planned) != null) {
      continue;
    }
    // If the original parent was restored but this node stayed extinguished,
    // the remaining unlit branch now has its own pending failure source.
    planned[card.id] = PlannedNationalFocusFailure(
      NationalFocusFailureCause.activeExtinguish,
      card.failureReason,
    );
  }
  return planned;
}

/// Maps every failing or cascade-affected card to its nearest failure source card.
Map<String, String> computeNationalFocusFailureSourceCardIds(
  List<NationalFocusTreeCardNode> cards,
  NationalFocusTreeIndex index,
  Map<String, PlannedNationalFocusFailure> plannedFailures,
) {
  final sources = <String, String>{};
  for (final card in cards) {
    if (plannedFailures.containsKey(card.id)) {
      sources[card.id] = card.id;
      continue;
    }
    final ancestorId = nearestFailingNationalFocusAncestorId(
      card,
      index,
      plannedFailures,
    );
    if (ancestorId != null) sources[card.id] = ancestorId;
  }
  return sources;
}

/// 沿 `groupId` / `parentId` / `parentGroupId` / `group.parentCardId` /
/// `group.parentGroupId` 向上查找最近的失败祖先卡片，并识别在本次检查点
/// 超出容错的祖先国策组。
String? nearestFailingNationalFocusAncestorId(
  NationalFocusTreeCardNode card,
  NationalFocusTreeIndex index,
  Map<String, PlannedNationalFocusFailure> plannedFailures,
) {
  final visited = <String>{card.id};
  String? nextCardId;
  String? nextGroupId;
  if (card.groupId != null) {
    final ownGroup = index.groupsById[card.groupId!];
    if (ownGroup == null) return null;
    visited.add(ownGroup.id);
    nextCardId = ownGroup.parentCardId;
    nextGroupId = ownGroup.parentGroupId;
  } else {
    nextCardId = card.parentId;
    nextGroupId = card.parentGroupId;
  }
  while (nextCardId != null || nextGroupId != null) {
    final cardId = nextCardId;
    if (cardId != null) {
      if (!visited.add(cardId)) break;
      if (plannedFailures.containsKey(cardId)) return cardId;
      final ancestor = index.cardsById[cardId];
      if (ancestor == null) break;
      if (ancestor.groupId != null) {
        final group = index.groupsById[ancestor.groupId!];
        if (group == null) break;
        visited.add(group.id);
        nextCardId = group.parentCardId;
        nextGroupId = group.parentGroupId;
      } else {
        nextCardId = ancestor.parentId;
        nextGroupId = ancestor.parentGroupId;
      }
    } else {
      final groupId = nextGroupId!;
      if (!visited.add(groupId)) break;
      final group = index.groupsById[groupId];
      if (group == null) break;
      final members = index.membersByGroup[group.id] ?? const [];
      final settledMetrics = index.metricsFor(
        group.id,
        extraMemberStates: {
          for (final member in members)
            if (plannedFailures.containsKey(member.id))
              member.id: NationalFocusCardState.extinguished,
        },
      );
      if (settledMetrics.isExtinguished) {
        final failingMember = _firstFailingMember(members, plannedFailures);
        if (failingMember != null) return failingMember.id;
      }
      nextCardId = group.parentCardId;
      nextGroupId = group.parentGroupId;
    }
  }
  return null;
}

/// 按自顶向下拓扑顺序推导本次检查点结算后的级联归因（卡片与国策组）。
Map<String, PlannedNationalFocusCascade> planSettledNationalFocusCascades(
  NationalFocusTreeIndex index, {
  required Set<String> failedCardIds,
}) {
  final cascades = <String, PlannedNationalFocusCascade>{};

  void recordCascade(
    NationalFocusTreeCardNode target, {
    required String? sourceCardId,
    required String? sourceGroupId,
  }) {
    if (failedCardIds.contains(target.id)) return;
    if (cascades.containsKey(target.id)) return;
    final hasExistingCascade =
        target.cascadeSourceCardId != null ||
        target.cascadeSourceGroupId != null;
    if (target.state == NationalFocusCardState.extinguished &&
        !hasExistingCascade) {
      return;
    }
    final prior = target.cascadePriorState ?? target.state;
    cascades[target.id] = PlannedNationalFocusCascade(
      cascadeSourceCardId: sourceCardId,
      cascadeSourceGroupId: sourceGroupId,
      cascadePriorState: prior,
    );
  }

  for (final card in index.treeCardsInTopologicalOrder()) {
    if (!failedCardIds.contains(card.id)) continue;
    if (card.cascadeSourceCardId != null || card.cascadeSourceGroupId != null) {
      continue;
    }
    for (final descendant in index.descendantCardsOf(
      card.id,
      includeGroupMembers: true,
    )) {
      recordCascade(descendant, sourceCardId: card.id, sourceGroupId: null);
    }
  }

  final touchedGroups =
      [
        for (final group in index.groupsById.values)
          if ((index.membersByGroup[group.id] ?? const []).any(
            (member) => failedCardIds.contains(member.id),
          ))
            group,
      ]..sort(
        (left, right) => nationalFocusGroupDepth(
          left,
          index,
        ).compareTo(nationalFocusGroupDepth(right, index)),
      );
  for (final group in touchedGroups) {
    final members = index.membersByGroup[group.id] ?? const [];
    final settledMetrics = index.metricsFor(
      group.id,
      extraMemberStates: {
        for (final member in members)
          if (failedCardIds.contains(member.id))
            member.id: NationalFocusCardState.extinguished,
      },
    );
    if (!settledMetrics.isExtinguished) continue;
    for (final downstream in index.downstreamCardsOfGroup(group.id)) {
      recordCascade(downstream, sourceCardId: null, sourceGroupId: group.id);
    }
  }

  return cascades;
}

int nationalFocusCardDepth(
  NationalFocusTreeCardNode card,
  NationalFocusTreeIndex index,
) {
  var depth = 0;
  final visited = <String>{card.id};
  String? nextCardId;
  String? nextGroupId;
  if (card.groupId != null) {
    final ownGroup = index.groupsById[card.groupId!];
    if (ownGroup == null) return depth;
    visited.add(ownGroup.id);
    depth++;
    nextCardId = ownGroup.parentCardId;
    nextGroupId = ownGroup.parentGroupId;
  } else {
    nextCardId = card.parentId;
    nextGroupId = card.parentGroupId;
  }
  return depth +
      _ancestorChainDepth(
        index,
        nextCardId: nextCardId,
        nextGroupId: nextGroupId,
        visited: visited,
      );
}

int nationalFocusGroupDepth(
  NationalFocusTreeGroupNode group,
  NationalFocusTreeIndex index,
) => _ancestorChainDepth(
  index,
  nextCardId: group.parentCardId,
  nextGroupId: group.parentGroupId,
  visited: {group.id},
);

int _ancestorChainDepth(
  NationalFocusTreeIndex index, {
  required String? nextCardId,
  required String? nextGroupId,
  required Set<String> visited,
}) {
  var depth = 0;
  var cardId = nextCardId;
  var groupId = nextGroupId;
  while (cardId != null || groupId != null) {
    if (cardId != null) {
      if (!visited.add(cardId)) break;
      final ancestor = index.cardsById[cardId];
      if (ancestor == null) break;
      depth++;
      if (ancestor.groupId != null) {
        final group = index.groupsById[ancestor.groupId!];
        if (group == null) break;
        visited.add(group.id);
        depth++;
        cardId = group.parentCardId;
        groupId = group.parentGroupId;
      } else {
        cardId = ancestor.parentId;
        groupId = ancestor.parentGroupId;
      }
    } else {
      final currentGroupId = groupId!;
      if (!visited.add(currentGroupId)) break;
      final group = index.groupsById[currentGroupId];
      if (group == null) break;
      depth++;
      cardId = group.parentCardId;
      groupId = group.parentGroupId;
    }
  }
  return depth;
}

NationalFocusTreeCardNode? _firstFailingMember(
  List<NationalFocusTreeCardNode> members,
  Map<String, PlannedNationalFocusFailure> plannedFailures,
) {
  final failing =
      [
        for (final member in members)
          if (plannedFailures.containsKey(member.id)) member,
      ]..sort((left, right) {
        final byCreated = left.createdAt.compareTo(right.createdAt);
        return byCreated != 0 ? byCreated : left.id.compareTo(right.id);
      });
  return failing.firstOrNull;
}
