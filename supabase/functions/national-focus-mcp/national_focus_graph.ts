/**
 * Single source of truth for National Focus Group N-of-M state derivation and
 * mixed card/group tree graph invariants.
 *
 * Consumed by both read projections (`projection.ts`) and write validations
 * (`mutations.ts`) so derived group state, tolerance clamping, cycle checks,
 * ancestor walks, and downstream traversal can never drift between read and
 * write paths.
 */

export type GroupDerivedState = 'lit' | 'pending_today_confirmation' | 'extinguished';

export type GraphNodeKind = 'card' | 'group';

export interface GraphCardNode {
  readonly id: string;
  readonly isInTree: boolean;
  readonly isDeleted: boolean;
  readonly parentId: string | null;
  readonly groupId: string | null;
  readonly parentGroupId: string | null;
  readonly state: string;
}

export interface GraphGroupNode {
  readonly id: string;
  readonly parentCardId: string | null;
  readonly parentGroupId: string | null;
  readonly allowedFailures: number;
}

export interface NationalFocusGraph<
  TCard extends GraphCardNode = GraphCardNode,
  TGroup extends GraphGroupNode = GraphGroupNode,
> {
  readonly cards: ReadonlyMap<string, TCard>;
  readonly groups: ReadonlyMap<string, TGroup>;
}

export type GraphNodeRef<
  TCard extends GraphCardNode = GraphCardNode,
  TGroup extends GraphGroupNode = GraphGroupNode,
> =
  | { readonly kind: 'card'; readonly node: TCard }
  | { readonly kind: 'group'; readonly node: TGroup };

export interface GroupStateDerivation {
  readonly effectiveAllowedFailures: number;
  readonly minRequiredCount: number;
  readonly derivedState: GroupDerivedState;
}

export interface GroupMemberMetrics extends GroupStateDerivation {
  readonly memberCount: number;
  readonly litCount: number;
  readonly pendingCount: number;
  readonly extinguishedCount: number;
}

export interface AncestorWalk<
  TCard extends GraphCardNode = GraphCardNode,
  TGroup extends GraphGroupNode = GraphGroupNode,
> {
  readonly chain: Array<GraphNodeRef<TCard, TGroup>>;
  readonly broken: boolean;
}

export type GraphViolationCode =
  | 'invalid_group_member'
  | 'group_not_found'
  | 'invalid_tree_placement'
  | 'invalid_group_state';

export interface GraphViolation {
  readonly code: GraphViolationCode;
  readonly message: string;
}

export interface GraphValidationOptions {
  /** Reject groups whose stored `allowed_failures` exceeds `memberCount - 1`. */
  readonly checkToleranceBounds?: boolean;
  /** Enforce Q10: an extinguished group cannot keep lit/pending downstream cards. */
  readonly checkExtinguishedDownstream?: boolean;
  /** Reject live library cards that still carry `parent_id` or `parent_group_id`. */
  readonly checkNonTreeParents?: boolean;
  /** Validate every live tree card's `parent_id` points to a live non-member tree card. */
  readonly checkTreeCardParents?: boolean;
}

export function isActiveCardState(state: unknown): boolean {
  return state === 'lit' || state === 'pending_today_confirmation';
}

/**
 * Group tolerance always collapses into the members it can actually absorb:
 * 0 .. max(0, M - 1). A stored value outside that window is clamped on read
 * instead of being reported as if it were in force.
 */
export function effectiveAllowedFailures(allowedFailures: number, memberCount: number): number {
  return Math.min(Math.max(0, allowedFailures), Math.max(0, memberCount - 1));
}

/**
 * Q3/Q4: the group three-state is a pure function of member states. Exceeding
 * tolerance cascades downstream only, never to siblings inside the group.
 */
export function deriveGroupState(
  litCount: number,
  pendingCount: number,
  memberCount: number,
  allowedFailures: number,
): GroupStateDerivation {
  const effective = effectiveAllowedFailures(allowedFailures, memberCount);
  const minRequiredCount = memberCount === 0 ? 0 : Math.max(1, memberCount - effective);
  if (litCount >= minRequiredCount) {
    return { effectiveAllowedFailures: effective, minRequiredCount, derivedState: 'lit' };
  }
  if (litCount + pendingCount >= minRequiredCount) {
    return {
      effectiveAllowedFailures: effective,
      minRequiredCount,
      derivedState: 'pending_today_confirmation',
    };
  }
  return { effectiveAllowedFailures: effective, minRequiredCount, derivedState: 'extinguished' };
}

export function deriveGroupMetricsFromStates(
  memberStates: Iterable<string>,
  allowedFailures: number,
): GroupMemberMetrics {
  let litCount = 0;
  let pendingCount = 0;
  let extinguishedCount = 0;
  for (const state of memberStates) {
    if (state === 'lit') litCount += 1;
    else if (state === 'pending_today_confirmation') pendingCount += 1;
    else extinguishedCount += 1;
  }
  const memberCount = litCount + pendingCount + extinguishedCount;
  const derived = deriveGroupState(litCount, pendingCount, memberCount, allowedFailures);
  return {
    memberCount,
    litCount,
    pendingCount,
    extinguishedCount,
    ...derived,
  };
}

export function membersOfGroup<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  groupId: string,
): TCard[] {
  const members: TCard[] = [];
  for (const card of graph.cards.values()) {
    if (!card.isDeleted && card.groupId === groupId) members.push(card);
  }
  return members;
}

export function deriveGroupMetrics<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  group: TGroup,
): GroupMemberMetrics {
  const members = membersOfGroup(graph, group.id);
  return deriveGroupMetricsFromStates(
    members.map((member) => member.state),
    group.allowedFailures,
  );
}

export function childCardsOfGroup<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  groupId: string,
): TCard[] {
  const result: TCard[] = [];
  for (const card of graph.cards.values()) {
    if (!card.isDeleted && card.isInTree && card.parentGroupId === groupId) result.push(card);
  }
  return result;
}

export function childGroupsOfGroup<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  groupId: string,
): TGroup[] {
  const result: TGroup[] = [];
  for (const group of graph.groups.values()) {
    if (group.parentGroupId === groupId) result.push(group);
  }
  return result;
}

export function childCardsOfCard<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  cardId: string,
): TCard[] {
  const result: TCard[] = [];
  for (const card of graph.cards.values()) {
    if (!card.isDeleted && card.isInTree && card.parentId === cardId) result.push(card);
  }
  return result;
}

export function childGroupsOfCard<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  cardId: string,
): TGroup[] {
  const result: TGroup[] = [];
  for (const group of graph.groups.values()) {
    if (group.parentCardId === cardId) result.push(group);
  }
  return result;
}

/** A card may not be a group member and a parent at the same time (Q1). */
export function hasDirectChildren<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  cardId: string,
): boolean {
  return childCardsOfCard(graph, cardId).length > 0 || childGroupsOfCard(graph, cardId).length > 0;
}

/** Walk every parent edge upward, mixing card and group nodes. */
export function ancestorsOf<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  start: GraphNodeRef<TCard, TGroup>,
  stopAtNodeId?: string,
): AncestorWalk<TCard, TGroup> {
  const chain: Array<GraphNodeRef<TCard, TGroup>> = [];
  const visited = new Set<string>();
  let current: GraphNodeRef<TCard, TGroup> | null = start;
  while (current) {
    const id = current.node.id;
    if (stopAtNodeId !== undefined && id === stopAtNodeId) return { chain, broken: true };
    const key = current.kind + ':' + id;
    if (visited.has(key)) return { chain, broken: true };
    visited.add(key);
    chain.push(current);
    if (current.kind === 'card') {
      if (current.node.parentGroupId !== null) {
        const group = graph.groups.get(current.node.parentGroupId);
        if (!group) return { chain, broken: true };
        current = { kind: 'group', node: group };
        continue;
      }
      if (current.node.parentId === null) break;
      const parent = graph.cards.get(current.node.parentId);
      if (!parent) return { chain, broken: true };
      current = { kind: 'card', node: parent };
      continue;
    }
    if (current.node.parentGroupId !== null) {
      const parent = graph.groups.get(current.node.parentGroupId);
      if (!parent) return { chain, broken: true };
      current = { kind: 'group', node: parent };
      continue;
    }
    if (current.node.parentCardId === null) break;
    const parent = graph.cards.get(current.node.parentCardId);
    if (!parent) return { chain, broken: true };
    current = { kind: 'card', node: parent };
  }
  return { chain, broken: false };
}

/**
 * Everything below a group except its own members: downstream cards, downstream
 * groups, and the members of every downstream child group (Q9/Q10 — a group's
 * cascade crosses nested containers, but never its own siblings).
 */
export function downstreamOfGroup<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  groupId: string,
): { cards: TCard[]; groups: TGroup[] } {
  const seenCards = new Set<string>();
  const seenGroups = new Set<string>();
  const resultCards: TCard[] = [];
  const resultGroups: TGroup[] = [];
  const queue: Array<{ kind: GraphNodeKind; id: string; isStart: boolean }> = [
    { kind: 'group', id: groupId, isStart: true },
  ];
  const visited = new Set<string>();
  while (queue.length > 0) {
    const node = queue.pop()!;
    const key = node.kind + ':' + node.id;
    if (visited.has(key)) continue;
    visited.add(key);
    if (node.kind === 'group') {
      for (const child of childGroupsOfGroup(graph, node.id)) {
        if (!seenGroups.has(child.id)) {
          seenGroups.add(child.id);
          resultGroups.push(child);
        }
        queue.push({ kind: 'group', id: child.id, isStart: false });
      }
      for (const child of childCardsOfGroup(graph, node.id)) {
        if (!seenCards.has(child.id)) {
          seenCards.add(child.id);
          resultCards.push(child);
        }
        queue.push({ kind: 'card', id: child.id, isStart: false });
      }
      if (!node.isStart) {
        for (const member of membersOfGroup(graph, node.id)) {
          if (!seenCards.has(member.id)) {
            seenCards.add(member.id);
            resultCards.push(member);
          }
          queue.push({ kind: 'card', id: member.id, isStart: false });
        }
      }
    } else {
      for (const child of childGroupsOfCard(graph, node.id)) {
        if (!seenGroups.has(child.id)) {
          seenGroups.add(child.id);
          resultGroups.push(child);
        }
        queue.push({ kind: 'group', id: child.id, isStart: false });
      }
      for (const child of childCardsOfCard(graph, node.id)) {
        if (!seenCards.has(child.id)) {
          seenCards.add(child.id);
          resultCards.push(child);
        }
        queue.push({ kind: 'card', id: child.id, isStart: false });
      }
    }
  }
  return { cards: resultCards, groups: resultGroups };
}

/** A card plus everything below it, crossing group containers. */
export function branchOfCard<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  cardId: string,
): { cards: TCard[]; groups: TGroup[] } {
  const root = graph.cards.get(cardId);
  if (!root) return { cards: [], groups: [] };
  const resultCards: TCard[] = [root];
  const seenCards = new Set<string>([cardId]);
  const resultGroups: TGroup[] = [];
  const seenGroups = new Set<string>();
  const queue: Array<{ kind: GraphNodeKind; id: string }> = [{ kind: 'card', id: cardId }];
  const visited = new Set<string>();
  while (queue.length > 0) {
    const node = queue.pop()!;
    const key = node.kind + ':' + node.id;
    if (visited.has(key)) continue;
    visited.add(key);
    if (node.kind === 'card') {
      for (const child of childCardsOfCard(graph, node.id)) {
        if (!seenCards.has(child.id)) {
          seenCards.add(child.id);
          resultCards.push(child);
        }
        queue.push({ kind: 'card', id: child.id });
      }
      for (const child of childGroupsOfCard(graph, node.id)) {
        if (!seenGroups.has(child.id)) {
          seenGroups.add(child.id);
          resultGroups.push(child);
        }
        queue.push({ kind: 'group', id: child.id });
      }
    } else {
      for (const member of membersOfGroup(graph, node.id)) {
        if (!seenCards.has(member.id)) {
          seenCards.add(member.id);
          resultCards.push(member);
        }
        queue.push({ kind: 'card', id: member.id });
      }
      for (const child of childCardsOfGroup(graph, node.id)) {
        if (!seenCards.has(child.id)) {
          seenCards.add(child.id);
          resultCards.push(child);
        }
        queue.push({ kind: 'card', id: child.id });
      }
      for (const child of childGroupsOfGroup(graph, node.id)) {
        if (!seenGroups.has(child.id)) {
          seenGroups.add(child.id);
          resultGroups.push(child);
        }
        queue.push({ kind: 'group', id: child.id });
      }
    }
  }
  return { cards: resultCards, groups: resultGroups };
}

export function isNodeExtinguished<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  ref: GraphNodeRef<TCard, TGroup>,
): boolean {
  if (ref.kind === 'card') return ref.node.state === 'extinguished';
  return deriveGroupMetrics(graph, ref.node).derivedState === 'extinguished';
}

/**
 * A parent that already cascaded onto everything below it cannot later adopt a
 * lit/pending node: the runtime only ever reaches that state by extinguishing
 * downstream, so MCP refuses to invent the opposite ordering.
 */
export function hasExtinguishedAncestor<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  parent: GraphNodeRef<TCard, TGroup>,
): boolean {
  const walk = ancestorsOf(graph, parent);
  if (walk.broken) return true;
  return walk.chain.some((node) => isNodeExtinguished(graph, node));
}

export function hasActiveDownstream<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  groupId: string,
): boolean {
  const downstream = downstreamOfGroup(graph, groupId);
  return downstream.cards.some((card) => isActiveCardState(card.state));
}

/** Detect any cycle across the mixed card/group parent graph. */
export function hasMixedParentCycle<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
): boolean {
  const settled = new Set<string>();
  const walk = (kind: GraphNodeKind, id: string, path: Set<string>): boolean => {
    const key = kind + ':' + id;
    if (settled.has(key)) return false;
    if (path.has(key)) return true;
    path.add(key);
    if (kind === 'card') {
      const card = graph.cards.get(id);
      if (card) {
        if (card.parentGroupId !== null && graph.groups.has(card.parentGroupId)) {
          if (walk('group', card.parentGroupId, path)) return true;
        }
        if (card.parentId !== null && graph.cards.has(card.parentId)) {
          if (walk('card', card.parentId, path)) return true;
        }
      }
    } else {
      const group = graph.groups.get(id);
      if (group) {
        if (group.parentGroupId !== null && graph.groups.has(group.parentGroupId)) {
          if (walk('group', group.parentGroupId, path)) return true;
        }
        if (group.parentCardId !== null && graph.cards.has(group.parentCardId)) {
          if (walk('card', group.parentCardId, path)) return true;
        }
      }
    }
    path.delete(key);
    settled.add(key);
    return false;
  };
  for (const id of graph.cards.keys()) {
    if (walk('card', id, new Set())) return true;
  }
  for (const id of graph.groups.keys()) {
    if (walk('group', id, new Set())) return true;
  }
  return false;
}

/**
 * Full mixed card/group graph invariant pass shared by snapshot projection and
 * write validation. Returns the first violated invariant, or null when valid.
 */
export function validateMixedGraph<TCard extends GraphCardNode, TGroup extends GraphGroupNode>(
  graph: NationalFocusGraph<TCard, TGroup>,
  options: GraphValidationOptions = {},
): GraphViolation | null {
  const memberIds = new Set<string>();
  for (const card of graph.cards.values()) {
    if (card.parentId !== null && card.parentGroupId !== null) {
      return {
        code: 'invalid_tree_placement',
        message: 'A card cannot hang under a card and a group at once.',
      };
    }
    if (card.groupId !== null) {
      // Q1: members are single-layer atomic tree nodes.
      if (card.isDeleted) {
        return {
          code: 'invalid_group_member',
          message: 'A soft-deleted card cannot belong to a group.',
        };
      }
      if (!card.isInTree || card.parentId !== null || card.parentGroupId !== null) {
        return {
          code: 'invalid_group_member',
          message: 'A group member must be an atomic tree card with no private parent.',
        };
      }
      if (!graph.groups.has(card.groupId)) {
        return {
          code: 'group_not_found',
          message: 'Group "' + card.groupId + '" does not exist.',
        };
      }
      memberIds.add(card.id);
    }
    if (card.isDeleted) continue;
    if (options.checkNonTreeParents && !card.isInTree && (card.parentId !== null || card.parentGroupId !== null)) {
      return {
        code: 'invalid_tree_placement',
        message: 'A library card cannot carry a tree parent.',
      };
    }
    if (card.parentGroupId !== null && !graph.groups.has(card.parentGroupId)) {
      return {
        code: 'group_not_found',
        message: 'Parent group "' + card.parentGroupId + '" does not exist.',
      };
    }
  }

  for (const card of graph.cards.values()) {
    if (card.isDeleted || card.parentId === null) continue;
    if (options.checkTreeCardParents && card.isInTree) {
      const parent = graph.cards.get(card.parentId);
      if (!parent || parent.isDeleted || !parent.isInTree || parent.id === card.id) {
        return {
          code: 'invalid_tree_placement',
          message: 'Card "' + card.id + '" points to an invalid parent card.',
        };
      }
    }
    if (memberIds.has(card.parentId)) {
      return {
        code: 'invalid_group_member',
        message: 'A group member card cannot have children.',
      };
    }
  }

  for (const group of graph.groups.values()) {
    if (group.parentCardId !== null && group.parentGroupId !== null) {
      return {
        code: 'invalid_tree_placement',
        message: 'A group cannot hang under a card and a group at once.',
      };
    }
    if (group.parentCardId !== null) {
      const parent = graph.cards.get(group.parentCardId);
      if (!parent || parent.isDeleted || !parent.isInTree || parent.groupId !== null) {
        return {
          code: 'invalid_tree_placement',
          message: 'Group "' + group.id + '" must hang under a tree card that is not itself a group member.',
        };
      }
      if (memberIds.has(group.parentCardId)) {
        return {
          code: 'invalid_group_member',
          message: 'A group member card cannot have children.',
        };
      }
    }
    if (group.parentGroupId !== null && !graph.groups.has(group.parentGroupId)) {
      return {
        code: 'group_not_found',
        message: 'Parent group "' + group.parentGroupId + '" does not exist.',
      };
    }
    const metrics = deriveGroupMetrics(graph, group);
    if (metrics.memberCount < 1) {
      return {
        code: 'invalid_group_member',
        message: 'Group "' + group.id + '" requires at least one member card; use disband_national_focus_group instead.',
      };
    }
    if (options.checkToleranceBounds && group.allowedFailures > metrics.memberCount - 1) {
      return {
        code: 'invalid_group_state',
        message: 'Group "' + group.id + '" tolerance exceeds its member count.',
      };
    }
    if (
      options.checkExtinguishedDownstream
      && metrics.derivedState === 'extinguished'
      && hasActiveDownstream(graph, group.id)
    ) {
      return {
        code: 'invalid_group_state',
        message:
          'Group "' + group.id + '" would be extinguished while lit or pending cards stay downstream; '
          + 'light the members first or detach the downstream branch.',
      };
    }
  }

  if (hasMixedParentCycle(graph)) {
    return {
      code: 'invalid_tree_placement',
      message: 'The National Focus tree would contain a cycle.',
    };
  }
  return null;
}
