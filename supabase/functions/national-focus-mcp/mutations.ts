import { isValidNationalFocusIconKey } from './icons.ts';

type JsonObject = Record<string, unknown>;

export class MutationError extends Error {
  code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

export interface StrengtheningLevelInput {
  level_number: number;
  action_override?: string | null;
  trigger_condition_override?: string | null;
}

export interface MutationOutcome {
  cards: JsonObject[];
  groups: JsonObject[];
  strengtheningLevels: JsonObject[];
  mutatedCardId: string;
  mutatedGroupId: string | null;
  affectedCardIds: string[];
  summary: string;
}

export interface BatchMutationOutcome {
  cards: JsonObject[];
  groups: JsonObject[];
  strengtheningLevels: JsonObject[];
  mutatedCardIds: string[];
  mutatedGroupIds: string[];
  createdCardIds: string[];
  createdGroupIds: string[];
  operationsApplied: number;
  summary: string;

  /// 本批次用 temp_id 创建的卡与组，映射到它们落库后的真实 id。
  ///
  /// 单批语义：调用方可以在同一批里先用 temp_id 建卡，再用 temp_id 把它挂进
  /// 树或组。返回这张表是为了让客户端把本地临时引用换成真实 id，避免它拿着
  /// 一个从未存在的 id 去请求后续操作。
  createdTempIds: Record<string, string>;
}

interface Tables {
  cards: JsonObject[];
  groups: JsonObject[];
  levels: JsonObject[];
}

const MAX_STRENGTHENING_LEVELS = 5;
const GROUP_DOC_HINT =
  'Use set_national_focus_group_members to change membership, or disband_national_focus_group to dissolve the container.';
// 卡片运行期记录与组归因一律只读：MCP 永远不能伪造点亮状态、连胜或级联来源。
const FORBIDDEN_READWRITE_KEYS = new Set([
  'state',
  'successful_days',
  'current_consecutive_days',
  'best_consecutive_days',
  'maintenance_cycle_started',
  'failure_reason',
  'cascade_source_card_id',
  'cascade_source_group_id',
  'cascade_prior_state',
  'review_disposition',
  'created_at',
  'user_id',
]);

const isObject = (value: unknown): value is JsonObject =>
  value !== null && typeof value === 'object' && !Array.isArray(value);

const isTruthyBool = (value: unknown): boolean =>
  value === true || value === 1;

const isLiveTreeCard = (row: JsonObject): boolean =>
  row.deleted_at === null && isTruthyBool(row.is_in_tree);

function requiredTrimmed(value: unknown, field: string): string {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new MutationError('invalid_argument', field + ' must be a non-empty string.');
  }
  return value.trim();
}

function optionalTrimmed(value: unknown, field: string): string | null {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') {
    throw new MutationError('invalid_argument', field + ' must be a string or null.');
  }
  const trimmed = value.trim();
  return trimmed.length === 0 ? null : trimmed;
}

function requiredIdList(value: unknown, field: string, minLength: number): string[] {
  if (!Array.isArray(value)) {
    throw new MutationError('invalid_argument', field + ' must be an array of card ids.');
  }
  if (value.length < minLength) {
    throw new MutationError(
      'invalid_argument',
      field + ' must contain at least ' + minLength + ' card id(s).',
    );
  }
  const ids: string[] = [];
  for (const item of value) {
    ids.push(requiredTrimmed(item, field + ' item'));
  }
  if (new Set(ids).size !== ids.length) {
    throw new MutationError('invalid_argument', field + ' must not repeat a card id.');
  }
  return ids;
}

/**
 * Group tolerance is only meaningful inside 0 .. max(0, M - 1): a group can
 * never tolerate every member failing. Negative input is refused instead of
 * being silently coerced, so a caller cannot believe it disabled the group.
 */
function groupAllowedFailures(value: unknown, memberCount: number): number {
  if (value === undefined || value === null) return Math.min(1, Math.max(0, memberCount - 1));
  if (!Number.isSafeInteger(value)) {
    throw new MutationError('invalid_argument', 'allowed_failures must be an integer.');
  }
  if (Number(value) < 0) {
    throw new MutationError('invalid_argument', 'allowed_failures must not be negative.');
  }
  return Math.min(Number(value), Math.max(0, memberCount - 1));
}

function groupIconKey(value: unknown): string | null {
  const iconKey = optionalTrimmed(value, 'icon_key');
  if (iconKey !== null && !isValidNationalFocusIconKey(iconKey)) {
    throw new MutationError(
      'invalid_argument',
      'icon_key "' + iconKey + '" is not a curated icon key; call list_national_focus_icons and pick a lucide: key.',
    );
  }
  return iconKey;
}

function nextEpochSeconds(previousUpdatedAt: unknown, nowEpoch: number): number {
  const prev = typeof previousUpdatedAt === 'number' && Number.isSafeInteger(previousUpdatedAt)
    ? previousUpdatedAt
    : 0;
  return Math.max(nowEpoch, prev + 1);
}

function normalizeStrengtheningLevels(rawLevels: unknown): StrengtheningLevelInput[] {
  if (!Array.isArray(rawLevels)) {
    throw new MutationError('invalid_argument', 'strengthening_levels must be an array.');
  }
  if (rawLevels.length > MAX_STRENGTHENING_LEVELS) {
    throw new MutationError(
      'invalid_argument',
      'At most ' + MAX_STRENGTHENING_LEVELS + ' strengthening levels are allowed.',
    );
  }
  const parsed: StrengtheningLevelInput[] = rawLevels.map((item) => {
    if (!isObject(item)) {
      throw new MutationError('invalid_argument', 'Each strengthening level must be an object.');
    }
    const levelNumber = item.level_number;
    if (!Number.isSafeInteger(levelNumber) || Number(levelNumber) < 1 || Number(levelNumber) > MAX_STRENGTHENING_LEVELS) {
      throw new MutationError('invalid_argument', 'level_number must be an integer between 1 and 5.');
    }
    const actionOverride = optionalTrimmed(item.action_override, 'action_override');
    const triggerOverride = optionalTrimmed(item.trigger_condition_override, 'trigger_condition_override');
    if (actionOverride === null && triggerOverride === null) {
      throw new MutationError(
        'invalid_argument',
        'Strengthening level ' + levelNumber + ' must provide action_override or trigger_condition_override.',
      );
    }
    return {
      level_number: Number(levelNumber),
      action_override: actionOverride,
      trigger_condition_override: triggerOverride,
    };
  });
  parsed.sort((a, b) => a.level_number - b.level_number);
  for (let i = 0; i < parsed.length; i++) {
    if (parsed[i].level_number !== i + 1) {
      throw new MutationError('invalid_argument', 'Strengthening level numbers must be contiguous starting at 1.');
    }
  }
  return parsed;
}

function validateActiveLevel(active: unknown, levels: StrengtheningLevelInput[]): number | null {
  if (active === undefined || active === null) return null;
  if (!Number.isSafeInteger(active) || Number(active) < 1 || Number(active) > MAX_STRENGTHENING_LEVELS) {
    throw new MutationError('invalid_argument', 'active_strengthening_level must be null or 1..5.');
  }
  if (!levels.some((lvl) => lvl.level_number === active)) {
    throw new MutationError('invalid_argument', 'active_strengthening_level does not exist in strengthening_levels.');
  }
  return Number(active);
}

function rejectForbiddenArgs(args: JsonObject): void {
  for (const key of Object.keys(args)) {
    if (FORBIDDEN_READWRITE_KEYS.has(key)) {
      throw new MutationError('forbidden_field', 'Field "' + key + '" cannot be mutated via MCP.');
    }
  }
}

/** Snapshot rows carry the v5 group link columns; pre-v5 rows are normalized to null. */
function normalizeCardRow(row: JsonObject): JsonObject {
  const card = { ...row };
  for (const key of ['group_id', 'parent_group_id', 'cascade_source_group_id']) {
    if (!(key in card)) card[key] = null;
  }
  return card;
}

function cloneTables(rawTables: JsonObject): Tables {
  const rawCards = rawTables.local_national_focus_cards;
  const rawLevels = rawTables.local_national_focus_strengthening_levels;
  if (!Array.isArray(rawCards) || !Array.isArray(rawLevels)) {
    throw new MutationError('unsupported_snapshot', 'Snapshot tables are malformed.');
  }
  const rawGroups = rawTables.local_national_focus_groups;
  if (rawGroups !== undefined && !Array.isArray(rawGroups)) {
    throw new MutationError('unsupported_snapshot', 'Snapshot group table is malformed.');
  }
  return {
    cards: rawCards.map((row) => normalizeCardRow(row as JsonObject)),
    groups: (rawGroups ?? []).map((row) => ({ ...(row as JsonObject) })),
    levels: rawLevels.map((row) => ({ ...(row as JsonObject) })),
  };
}

function findCard(cards: JsonObject[], cardId: string): JsonObject {
  const card = cards.find((row) => row.id === cardId);
  if (!card) {
    throw new MutationError('card_not_found', 'National Focus card "' + cardId + '" was not found.');
  }
  return card;
}

function findGroup(groups: JsonObject[], groupId: string): JsonObject {
  const group = groups.find((row) => row.id === groupId);
  if (!group) {
    throw new MutationError('group_not_found', 'National Focus group "' + groupId + '" was not found.');
  }
  return group;
}

function cardGroupId(card: JsonObject): string | null {
  return typeof card.group_id === 'string' ? card.group_id : null;
}

function cardParentGroupId(card: JsonObject): string | null {
  return typeof card.parent_group_id === 'string' ? card.parent_group_id : null;
}

function groupParentCardId(group: JsonObject): string | null {
  return typeof group.parent_card_id === 'string' ? group.parent_card_id : null;
}

function groupParentGroupId(group: JsonObject): string | null {
  return typeof group.parent_group_id === 'string' ? group.parent_group_id : null;
}

function membersOf(groups: JsonObject[], cards: JsonObject[], groupId: string): JsonObject[] {
  return cards.filter((card) => card.deleted_at === null && cardGroupId(card) === groupId);
}

function childCardsOfGroup(cards: JsonObject[], groupId: string): JsonObject[] {
  return cards.filter((card) => isLiveTreeCard(card) && cardParentGroupId(card) === groupId);
}

function childGroupsOfGroup(groups: JsonObject[], groupId: string): JsonObject[] {
  return groups.filter((group) => groupParentGroupId(group) === groupId);
}

function childCardsOfCard(cards: JsonObject[], cardId: string): JsonObject[] {
  return cards.filter((card) => isLiveTreeCard(card) && card.parent_id === cardId);
}

function childGroupsOfCard(groups: JsonObject[], cardId: string): JsonObject[] {
  return groups.filter((group) => groupParentCardId(group) === cardId);
}

/** A card may not be a member and a parent at the same time (Q1). */
function hasDirectChildren(cards: JsonObject[], groups: JsonObject[], cardId: string): boolean {
  return childCardsOfCard(cards, cardId).length > 0 || childGroupsOfCard(groups, cardId).length > 0;
}

interface GroupMetrics {
  memberCount: number;
  litCount: number;
  pendingCount: number;
  extinguishedCount: number;
  effectiveAllowedFailures: number;
  minRequiredCount: number;
  derivedState: 'lit' | 'pending_today_confirmation' | 'extinguished';
}

function groupMetrics(cards: JsonObject[], group: JsonObject): GroupMetrics {
  const members = membersOf([group], cards, String(group.id));
  let litCount = 0;
  let pendingCount = 0;
  let extinguishedCount = 0;
  for (const member of members) {
    if (member.state === 'lit') litCount += 1;
    else if (member.state === 'pending_today_confirmation') pendingCount += 1;
    else extinguishedCount += 1;
  }
  const memberCount = members.length;
  const stored = typeof group.allowed_failures === 'number' && Number.isSafeInteger(group.allowed_failures)
    ? Number(group.allowed_failures)
    : 0;
  const effectiveAllowedFailures = Math.min(Math.max(0, stored), Math.max(0, memberCount - 1));
  const minRequiredCount = memberCount === 0 ? 0 : Math.max(1, memberCount - effectiveAllowedFailures);
  let derivedState: GroupMetrics['derivedState'] = 'extinguished';
  if (litCount >= minRequiredCount) derivedState = 'lit';
  else if (litCount + pendingCount >= minRequiredCount) derivedState = 'pending_today_confirmation';
  return {
    memberCount,
    litCount,
    pendingCount,
    extinguishedCount,
    effectiveAllowedFailures,
    minRequiredCount,
    derivedState,
  };
}

/**
 * Everything below a group except its own members: downstream cards, downstream
 * groups, and the members of every downstream child group (Q9/Q10 — a group's
 * cascade crosses nested containers, but never its own siblings).
 */
function downstreamOfGroup(
  cards: JsonObject[],
  groups: JsonObject[],
  groupId: string,
): { cards: JsonObject[]; groups: JsonObject[] } {
  const seenCards = new Set<string>();
  const seenGroups = new Set<string>();
  const resultCards: JsonObject[] = [];
  const resultGroups: JsonObject[] = [];
  const queue: Array<{ kind: 'card' | 'group'; id: string; isStart: boolean }> = [
    { kind: 'group', id: groupId, isStart: true },
  ];
  const visited = new Set<string>();
  while (queue.length > 0) {
    const node = queue.pop()!;
    const key = node.kind + ':' + node.id;
    if (visited.has(key)) continue;
    visited.add(key);
    if (node.kind === 'group') {
      for (const child of childGroupsOfGroup(groups, node.id)) {
        const id = String(child.id);
        if (!seenGroups.has(id)) {
          seenGroups.add(id);
          resultGroups.push(child);
        }
        queue.push({ kind: 'group', id, isStart: false });
      }
      for (const child of childCardsOfGroup(cards, node.id)) {
        const id = String(child.id);
        if (!seenCards.has(id)) {
          seenCards.add(id);
          resultCards.push(child);
        }
        queue.push({ kind: 'card', id, isStart: false });
      }
      if (!node.isStart) {
        for (const member of membersOf(groups, cards, node.id)) {
          const id = String(member.id);
          if (!seenCards.has(id)) {
            seenCards.add(id);
            resultCards.push(member);
          }
          queue.push({ kind: 'card', id, isStart: false });
        }
      }
    } else {
      for (const child of childGroupsOfCard(groups, node.id)) {
        const id = String(child.id);
        if (!seenGroups.has(id)) {
          seenGroups.add(id);
          resultGroups.push(child);
        }
        queue.push({ kind: 'group', id, isStart: false });
      }
      for (const child of childCardsOfCard(cards, node.id)) {
        const id = String(child.id);
        if (!seenCards.has(id)) {
          seenCards.add(id);
          resultCards.push(child);
        }
        queue.push({ kind: 'card', id, isStart: false });
      }
    }
  }
  return { cards: resultCards, groups: resultGroups };
}

/** A card plus everything below it, crossing group containers. */
function branchOfCard(
  cards: JsonObject[],
  groups: JsonObject[],
  cardId: string,
): { cards: JsonObject[]; groups: JsonObject[] } {
  const root = cards.find((card) => card.id === cardId);
  const resultCards: JsonObject[] = root ? [root] : [];
  const seenCards = new Set<string>(root ? [cardId] : []);
  const resultGroups: JsonObject[] = [];
  const seenGroups = new Set<string>();
  const queue: JsonObject[] = root ? [root] : [];
  while (queue.length > 0) {
    const node = queue.pop()!;
    const id = String(node.id);
    for (const child of childCardsOfCard(cards, id)) {
      const childId = String(child.id);
      if (seenCards.has(childId)) continue;
      seenCards.add(childId);
      resultCards.push(child);
      queue.push(child);
    }
    for (const child of childGroupsOfCard(groups, id)) {
      const childId = String(child.id);
      if (seenGroups.has(childId)) continue;
      seenGroups.add(childId);
      resultGroups.push(child);
      for (const member of membersOf(groups, cards, childId)) {
        const memberId = String(member.id);
        if (seenCards.has(memberId)) continue;
        seenCards.add(memberId);
        resultCards.push(member);
        queue.push(member);
      }
    }
  }
  return { cards: resultCards, groups: resultGroups };
}

interface AncestorWalk {
  chain: Array<{ kind: 'card' | 'group'; node: JsonObject }>;
  broken: boolean;
}

/** Walk every parent edge upward, mixing card and group nodes. */
function ancestorsOf(
  cards: JsonObject[],
  groups: JsonObject[],
  start: { kind: 'card' | 'group'; node: JsonObject },
  stopAtNode?: string,
): AncestorWalk {
  const chain: AncestorWalk['chain'] = [];
  const visited = new Set<string>();
  let current: { kind: 'card' | 'group'; node: JsonObject } | null = start;
  while (current) {
    const id = String(current.node.id);
    if (stopAtNode !== undefined && id === stopAtNode) return { chain, broken: true };
    const key = current.kind + ':' + id;
    if (visited.has(key)) return { chain, broken: true };
    visited.add(key);
    chain.push(current);
    if (current.kind === 'card') {
      const parentGroup = cardParentGroupId(current.node);
      if (parentGroup !== null) {
        const group = groups.find((row) => row.id === parentGroup);
        if (!group) return { chain, broken: true };
        current = { kind: 'group', node: group };
        continue;
      }
      const parentId = typeof current.node.parent_id === 'string' ? current.node.parent_id : null;
      if (parentId === null) break;
      const parent = cards.find((row) => row.id === parentId);
      if (!parent) return { chain, broken: true };
      current = { kind: 'card', node: parent };
      continue;
    }
    const parentGroupId = groupParentGroupId(current.node);
    if (parentGroupId !== null) {
      const parent = groups.find((row) => row.id === parentGroupId);
      if (!parent) return { chain, broken: true };
      current = { kind: 'group', node: parent };
      continue;
    }
    const parentCardId = groupParentCardId(current.node);
    if (parentCardId === null) break;
    const parent = cards.find((row) => row.id === parentCardId);
    if (!parent) return { chain, broken: true };
    current = { kind: 'card', node: parent };
  }
  return { chain, broken: false };
}

function isExtinguishedNode(cards: JsonObject[], node: { kind: 'card' | 'group'; node: JsonObject }): boolean {
  if (node.kind === 'card') return node.node.state === 'extinguished';
  return groupMetrics(cards, node.node).derivedState === 'extinguished';
}

function hasActiveDownstream(cards: JsonObject[], groups: JsonObject[], groupId: string): boolean {
  const downstream = downstreamOfGroup(cards, groups, groupId);
  return downstream.cards.some(
    (card) => card.state === 'lit' || card.state === 'pending_today_confirmation',
  );
}

/**
 * A parent that already cascaded onto everything below it cannot later adopt a
 * lit/pending node: the runtime only ever reaches that state by extinguishing
 * downstream, so MCP refuses to invent the opposite ordering.
 */
function hasExtinguishedAncestor(
  cards: JsonObject[],
  groups: JsonObject[],
  parent: { kind: 'card' | 'group'; node: JsonObject },
): boolean {
  const walk = ancestorsOf(cards, groups, parent);
  if (walk.broken) return true;
  return walk.chain.some((node) => isExtinguishedNode(cards, node));
}

function isActiveCard(card: JsonObject): boolean {
  return card.state === 'lit' || card.state === 'pending_today_confirmation';
}

/**
 * Full-tree invariant pass. PostgreSQL enforces the same rules on write, so
 * running them here keeps a rejected mutation from ever leaving the client.
 */
function validateGroupTree(cards: JsonObject[], groups: JsonObject[]): void {
  const liveCards = cards.filter((card) => card.deleted_at === null);
  const memberIds = new Set<string>();
  for (const card of liveCards) {
    const groupId = cardGroupId(card);
    if (groupId !== null) {
      if (!isTruthyBool(card.is_in_tree) || card.parent_id !== null || cardParentGroupId(card) !== null) {
        throw new MutationError(
          'invalid_group_member',
          'A group member must be an atomic tree card with no private parent.',
        );
      }
      if (!groups.some((group) => group.id === groupId)) {
        throw new MutationError('group_not_found', 'Group "' + groupId + '" does not exist.');
      }
      memberIds.add(String(card.id));
    }
    if (typeof card.parent_id === 'string' && typeof card.parent_group_id === 'string') {
      throw new MutationError('invalid_tree_placement', 'A card cannot hang under a card and a group at once.');
    }
    if (typeof card.parent_group_id === 'string'
      && !groups.some((group) => group.id === card.parent_group_id)) {
      throw new MutationError('group_not_found', 'Parent group "' + card.parent_group_id + '" does not exist.');
    }
  }
  for (const card of liveCards) {
    if (typeof card.parent_id === 'string' && memberIds.has(card.parent_id)) {
      throw new MutationError('invalid_group_member', 'A group member card cannot have children.');
    }
  }
  for (const group of groups) {
    const id = String(group.id);
    const parentCardId = groupParentCardId(group);
    const parentGroupId = groupParentGroupId(group);
    if (parentCardId !== null && parentGroupId !== null) {
      throw new MutationError('invalid_tree_placement', 'A group cannot hang under a card and a group at once.');
    }
    if (parentCardId !== null) {
      const parent = liveCards.find((card) => card.id === parentCardId);
      if (!parent || !isTruthyBool(parent.is_in_tree) || cardGroupId(parent) !== null) {
        throw new MutationError(
          'invalid_tree_placement',
          'Group "' + id + '" must hang under a tree card that is not itself a group member.',
        );
      }
      if (memberIds.has(parentCardId)) {
        throw new MutationError('invalid_group_member', 'A group member card cannot have children.');
      }
    }
    if (parentGroupId !== null && !groups.some((row) => row.id === parentGroupId)) {
      throw new MutationError('group_not_found', 'Parent group "' + parentGroupId + '" does not exist.');
    }
    const metrics = groupMetrics(cards, group);
    if (metrics.memberCount < 1) {
      throw new MutationError(
        'invalid_group_member',
        'Group "' + id + '" requires at least one member card; use disband_national_focus_group instead.',
      );
    }
    if (Number(group.allowed_failures) > metrics.memberCount - 1) {
      throw new MutationError(
        'invalid_group_state',
        'Group "' + id + '" tolerance exceeds its member count.',
      );
    }
    // Q10: an extinguished group never keeps lit/pending downstream cards.
    if (metrics.derivedState === 'extinguished' && hasActiveDownstream(cards, groups, id)) {
      throw new MutationError(
        'invalid_group_state',
        'Group "' + id + '" would be extinguished while lit or pending cards stay downstream; '
        + 'light the members first or detach the downstream branch.',
      );
    }
  }
  // Acyclic over the mixed card/group parent graph.
  const settled = new Set<string>();
  const walk = (kind: 'card' | 'group', node: JsonObject, path: Set<string>): void => {
    const key = kind + ':' + String(node.id);
    if (settled.has(key)) return;
    if (path.has(key)) {
      throw new MutationError('invalid_tree_placement', 'The National Focus tree would contain a cycle.');
    }
    path.add(key);
    const next: Array<{ kind: 'card' | 'group'; node: JsonObject }> = [];
    if (kind === 'card') {
      const parentGroup = cardParentGroupId(node);
      if (parentGroup !== null) {
        const group = groups.find((row) => row.id === parentGroup);
        if (group) next.push({ kind: 'group', node: group });
      }
      const parentId = typeof node.parent_id === 'string' ? node.parent_id : null;
      if (parentId !== null) {
        const parent = cards.find((row) => row.id === parentId);
        if (parent) next.push({ kind: 'card', node: parent });
      }
    } else {
      const parentGroupId = groupParentGroupId(node);
      if (parentGroupId !== null) {
        const group = groups.find((row) => row.id === parentGroupId);
        if (group) next.push({ kind: 'group', node: group });
      }
      const parentCardId = groupParentCardId(node);
      if (parentCardId !== null) {
        const parent = cards.find((row) => row.id === parentCardId);
        if (parent) next.push({ kind: 'card', node: parent });
      }
    }
    for (const item of next) walk(item.kind, item.node, path);
    path.delete(key);
    settled.add(key);
  };
  for (const card of cards) walk('card', card, new Set());
  for (const group of groups) walk('group', group, new Set());
}

function groupRow(
  ownerId: string,
  id: string,
  name: string,
  iconKey: string | null,
  parentCardId: string | null,
  parentGroupId: string | null,
  allowedFailures: number,
  createdAt: number,
  updatedAt: number,
): JsonObject {
  // Exactly the nine columns of local_national_focus_groups; anything else is
  // refused by the snapshot writer.
  return {
    user_id: ownerId,
    id,
    name,
    icon_key: iconKey,
    parent_card_id: parentCardId,
    parent_group_id: parentGroupId,
    allowed_failures: allowedFailures,
    created_at: createdAt,
    updated_at: updatedAt,
  };
}

export function applyCreateCard(
  rawTables: JsonObject,
  ownerId: string,
  args: JsonObject,
  nowEpoch: number,
  newId: () => string = () => crypto.randomUUID(),
): MutationOutcome {
  rejectForbiddenArgs(args);
  const name = requiredTrimmed(args.name, 'name');
  const action = requiredTrimmed(args.action, 'action');
  const exceptionNotes = optionalTrimmed(args.exception_notes, 'exception_notes');
  const iconKey = optionalTrimmed(args.icon_key, 'icon_key');
  const normalizedLevels = args.strengthening_levels === undefined
    ? []
    : normalizeStrengtheningLevels(args.strengthening_levels);
  const activeLevel = validateActiveLevel(args.active_strengthening_level, normalizedLevels);

  const { cards, groups, levels } = cloneTables(rawTables);
  const id = newId();
  cards.push({
    user_id: ownerId,
    id,
    name,
    trigger_condition: '',
    action,
    scope: null,
    exception_notes: exceptionNotes,
    is_in_tree: 0,
    parent_id: null,
    group_id: null,
    parent_group_id: null,
    state: 'extinguished',
    successful_days: 0,
    current_consecutive_days: 0,
    best_consecutive_days: 0,
    maintenance_cycle_started: 0,
    failure_reason: null,
    cascade_source_card_id: null,
    cascade_source_group_id: null,
    cascade_prior_state: null,
    review_disposition: 'accepted',
    active_strengthening_level: activeLevel,
    icon_key: iconKey,
    created_at: nowEpoch,
    updated_at: nowEpoch,
    deleted_at: null,
  });
  for (const level of normalizedLevels) {
    levels.push({
      user_id: ownerId,
      card_id: id,
      level_number: level.level_number,
      trigger_condition_override: level.trigger_condition_override ?? null,
      action_override: level.action_override ?? null,
      created_at: nowEpoch,
      updated_at: nowEpoch,
    });
  }
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: id,
    mutatedGroupId: null,
    affectedCardIds: [id],
    summary: '创建国策卡「' + name + '」',
  };
}

export function applyUpdateCard(
  rawTables: JsonObject,
  ownerId: string,
  args: JsonObject,
  nowEpoch: number,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const cardId = requiredTrimmed(args.card_id, 'card_id');
  const { cards, groups, levels } = cloneTables(rawTables);
  const card = findCard(cards, cardId);
  if (card.deleted_at !== null) {
    throw new MutationError('card_deleted', 'Soft-deleted card must be restored before editing.');
  }

  const nextName = args.name !== undefined ? requiredTrimmed(args.name, 'name') : String(card.name);
  const nextAction = args.action !== undefined ? requiredTrimmed(args.action, 'action') : String(card.action);
  const nextExceptionNotes = args.exception_notes !== undefined
    ? optionalTrimmed(args.exception_notes, 'exception_notes')
    : (card.exception_notes as string | null);
  const nextIconKey = args.icon_key !== undefined
    ? optionalTrimmed(args.icon_key, 'icon_key')
    : (('icon_key' in card ? card.icon_key : null) as string | null);

  const existingCardLevels = levels
    .filter((lvl) => lvl.card_id === cardId)
    .sort((a, b) => Number(a.level_number) - Number(b.level_number));

  const nextLevelsInput: StrengtheningLevelInput[] = args.strengthening_levels !== undefined
    ? normalizeStrengtheningLevels(args.strengthening_levels)
    : existingCardLevels.map((lvl) => ({
        level_number: Number(lvl.level_number),
        action_override: (lvl.action_override as string | null) ?? null,
        trigger_condition_override: (lvl.trigger_condition_override as string | null) ?? null,
      }));

  const targetActive = args.active_strengthening_level !== undefined
    ? args.active_strengthening_level
    : card.active_strengthening_level;
  const nextActiveLevel = validateActiveLevel(targetActive, nextLevelsInput);
  const updatedAt = nextEpochSeconds(card.updated_at, nowEpoch);

  card.name = nextName;
  card.action = nextAction;
  card.exception_notes = nextExceptionNotes;
  card.icon_key = nextIconKey;
  card.active_strengthening_level = nextActiveLevel;
  card.updated_at = updatedAt;

  let finalLevels = levels;
  if (args.strengthening_levels !== undefined) {
    const createdAtByLevel = new Map<number, unknown>(
      existingCardLevels.map((lvl) => [Number(lvl.level_number), lvl.created_at]),
    );
    finalLevels = levels.filter((lvl) => lvl.card_id !== cardId);
    for (const lvl of nextLevelsInput) {
      finalLevels.push({
        user_id: ownerId,
        card_id: cardId,
        level_number: lvl.level_number,
        trigger_condition_override: lvl.trigger_condition_override ?? null,
        action_override: lvl.action_override ?? null,
        created_at: createdAtByLevel.get(lvl.level_number) ?? updatedAt,
        updated_at: updatedAt,
      });
    }
  }

  return {
    cards,
    groups,
    strengtheningLevels: finalLevels,
    mutatedCardId: cardId,
    mutatedGroupId: null,
    affectedCardIds: [cardId],
    summary: '更新国策卡「' + nextName + '」',
  };
}

export function applyMoveCard(
  rawTables: JsonObject,
  args: JsonObject,
  nowEpoch: number,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const cardId = requiredTrimmed(args.card_id, 'card_id');
  if (typeof args.is_in_tree !== 'boolean') {
    throw new MutationError('invalid_argument', 'is_in_tree must be a boolean.');
  }
  const { cards, groups, levels } = cloneTables(rawTables);
  const card = findCard(cards, cardId);
  if (card.deleted_at !== null) {
    throw new MutationError('card_deleted', 'Soft-deleted card must be restored before moving.');
  }
  // 组成员只能经 set_national_focus_group_members / disband_national_focus_group
  // 离开，直接移库会绕过容错收敛与 Q10 检查。
  if (cardGroupId(card) !== null) {
    throw new MutationError(
      'invalid_group_member',
      'This card is a group member. ' + GROUP_DOC_HINT,
    );
  }

  if (args.is_in_tree) {
    const parentId = optionalTrimmed(args.parent_id, 'parent_id');
    const parentGroupId = optionalTrimmed(args.parent_group_id, 'parent_group_id');
    if (parentId !== null && parentGroupId !== null) {
      throw new MutationError('invalid_argument', 'parent_id and parent_group_id are mutually exclusive.');
    }
    const byId = new Map(cards.map((row) => [String(row.id), row]));
    let hasExtinguishedAncestor = false;
    let parentGroupName: string | null = null;
    let startNode: { kind: 'card' | 'group'; node: JsonObject } | null = null;
    if (parentId !== null) {
      if (parentId === cardId) {
        throw new MutationError('invalid_tree_placement', 'A card cannot be its own parent.');
      }
      const parent = byId.get(parentId);
      if (!parent || parent.deleted_at !== null || !isTruthyBool(parent.is_in_tree)) {
        throw new MutationError('invalid_tree_placement', 'Target parent must exist in the current tree.');
      }
      if (cardGroupId(parent) !== null) {
        throw new MutationError(
          'invalid_group_member',
          'A group member card cannot be a parent; attach under the group instead.',
        );
      }
      startNode = { kind: 'card', node: parent };
    } else if (parentGroupId !== null) {
      const parentGroup = groups.find((row) => row.id === parentGroupId);
      if (!parentGroup) {
        throw new MutationError('invalid_tree_placement', 'Target parent group must exist in the current tree.');
      }
      parentGroupName = String(parentGroup.name);
      startNode = { kind: 'group', node: parentGroup };
    }

    if (startNode !== null) {
      // 卡片与组混排的父链一起走：card -> parent_group_id -> ... -> card 也是环。
      const walk = ancestorsOf(cards, groups, startNode, cardId);
      if (walk.broken) {
        throw new MutationError('invalid_tree_placement', 'Cannot place a card under its own descendant.');
      }
      for (const node of walk.chain) {
        if (node.kind === 'card' && !isTruthyBool(node.node.is_in_tree)) {
          throw new MutationError('invalid_tree_placement', 'Target ancestor chain is invalid.');
        }
        if (node.kind === 'card' && node.node.deleted_at !== null) {
          throw new MutationError('invalid_tree_placement', 'Target ancestor chain is invalid.');
        }
        if (isExtinguishedNode(cards, node)) hasExtinguishedAncestor = true;
      }
    }

    if (hasExtinguishedAncestor) {
      // Q10: 熄灭父节点下不能出现点亮的整支（含沿途子组成员）。
      const branch = branchOfCard(cards, groups, cardId);
      if (branch.cards.some((node) => node.state === 'lit' || node.state === 'pending_today_confirmation')) {
        throw new MutationError(
          'invalid_tree_placement',
          'Cannot move a lit or pending branch under an extinguished parent.',
        );
      }
    }

    card.is_in_tree = 1;
    card.parent_id = parentId;
    card.parent_group_id = parentGroupId;
    card.updated_at = nextEpochSeconds(card.updated_at, nowEpoch);
    validateGroupTree(cards, groups);
    const summary = parentGroupId !== null
      ? '挂到国策组「' + (parentGroupName ?? parentGroupId) + '」'
      : parentId === null
        ? '设为根节点「' + card.name + '」'
        : '移入国策树「' + card.name + '」';
    return {
      cards,
      groups,
      strengtheningLevels: levels,
      mutatedCardId: cardId,
      mutatedGroupId: null,
      affectedCardIds: [cardId],
      summary,
    };
  }

  // Move card branch back to library: the branch takes its downstream groups
  // with it and every member of those groups comes along, so no card is left
  // pointing at a group row that no longer exists.
  const affected: string[] = [];
  if (isTruthyBool(card.is_in_tree) || card.parent_id !== null || cardParentGroupId(card) !== null) {
    const branch = branchOfCard(cards, groups, cardId);
    const removedGroupIds = new Set(branch.groups.map((group) => String(group.id)));
    for (const node of branch.cards) {
      const needsRelight =
        node.state === 'lit'
        || node.state === 'pending_today_confirmation'
        || node.cascade_prior_state === 'lit'
        || node.cascade_prior_state === 'pending_today_confirmation';
      node.is_in_tree = 0;
      node.parent_id = null;
      node.parent_group_id = null;
      node.group_id = null;
      if (needsRelight) {
        node.state = 'pending_today_confirmation';
      }
      node.cascade_source_card_id = null;
      node.cascade_source_group_id = null;
      node.cascade_prior_state = null;
      node.updated_at = nextEpochSeconds(node.updated_at, nowEpoch);
      affected.push(String(node.id));
    }
    for (let i = groups.length - 1; i >= 0; i -= 1) {
      if (removedGroupIds.has(String(groups[i].id))) groups.splice(i, 1);
    }
  }
  validateGroupTree(cards, groups);
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: cardId,
    mutatedGroupId: null,
    affectedCardIds: affected.length > 0 ? affected : [cardId],
    summary: '移回卡片库「' + card.name + '」',
  };
}

export function applySetCardDeleted(
  rawTables: JsonObject,
  args: JsonObject,
  nowEpoch: number,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const cardId = requiredTrimmed(args.card_id, 'card_id');
  if (typeof args.deleted !== 'boolean') {
    throw new MutationError('invalid_argument', 'deleted must be a boolean.');
  }
  const { cards, groups, levels } = cloneTables(rawTables);
  const card = findCard(cards, cardId);

  if (args.deleted) {
    if (cardGroupId(card) !== null) {
      throw new MutationError(
        'invalid_card_state',
        'This card is a group member. ' + GROUP_DOC_HINT,
      );
    }
    if (isTruthyBool(card.is_in_tree)) {
      throw new MutationError('invalid_card_state', 'Move the card to library before deleting.');
    }
    if (childCardsOfCard(cards, cardId).length > 0 || childGroupsOfCard(groups, cardId).length > 0) {
      throw new MutationError('invalid_card_state', 'Move child branch to library before deleting.');
    }
    if (card.deleted_at === null) {
      const ts = nextEpochSeconds(card.updated_at, nowEpoch);
      card.deleted_at = ts;
      card.updated_at = ts;
    }
    return {
      cards,
      groups,
      strengtheningLevels: levels,
      mutatedCardId: cardId,
      mutatedGroupId: null,
      affectedCardIds: [cardId],
      summary: '软删除国策卡「' + card.name + '」',
    };
  }

  if (card.deleted_at === null) {
    throw new MutationError('invalid_card_state', 'Card is not deleted.');
  }
  card.deleted_at = null;
  card.is_in_tree = 0;
  card.parent_id = null;
  card.group_id = null;
  card.parent_group_id = null;
  card.updated_at = nextEpochSeconds(card.updated_at, nowEpoch);
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: cardId,
    mutatedGroupId: null,
    affectedCardIds: [cardId],
    summary: '恢复国策卡「' + card.name + '」到卡片库',
  };
}

export interface GroupMutationContext {
  ownerId: string;
  nowEpoch: number;
  newGroupId?: () => string;
}

/**
 * Create a National Focus group from existing atomic cards.
 *
 * MCP never lights anything: members keep whatever state they already had.
 * Only structure changes — the cards enter the tree as flat members of the new
 * container, and tolerance is clamped to the members it can absorb.
 */
export function applyCreateGroup(
  rawTables: JsonObject,
  ctx: GroupMutationContext,
  args: JsonObject,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const newGroupId = ctx.newGroupId ?? (() => crypto.randomUUID());
  const name = requiredTrimmed(args.name, 'name');
  const iconKey = groupIconKey(args.icon_key);
  const memberCardIds = requiredIdList(args.member_card_ids, 'member_card_ids', 1);
  const parentCardId = optionalTrimmed(args.parent_card_id, 'parent_card_id');
  const parentGroupId = optionalTrimmed(args.parent_group_id, 'parent_group_id');
  if (parentCardId !== null && parentGroupId !== null) {
    throw new MutationError('invalid_argument', 'parent_card_id and parent_group_id are mutually exclusive.');
  }
  const allowedFailures = groupAllowedFailures(args.allowed_failures, memberCardIds.length);

  const { cards, groups, levels } = cloneTables(rawTables);
  const memberSet = new Set(memberCardIds);
  for (const memberId of memberCardIds) {
    const member = findCard(cards, memberId);
    if (member.deleted_at !== null) {
      throw new MutationError('invalid_group_member', 'Card "' + memberId + '" is soft-deleted.');
    }
    if (cardGroupId(member) !== null) {
      throw new MutationError('invalid_group_member', 'Card "' + memberId + '" already belongs to another group.');
    }
    if (hasDirectChildren(cards, groups, memberId)) {
      throw new MutationError(
        'invalid_group_member',
        'Card "' + memberId + '" still has downstream nodes; move them out first or upgrade the card to a group.',
      );
    }
  }
  if (parentCardId !== null && memberSet.has(parentCardId)) {
    throw new MutationError('invalid_group_member', 'A member card cannot also be the group parent.');
  }
  if (parentCardId !== null) {
    const parent = cards.find((row) => row.id === parentCardId);
    if (!parent || parent.deleted_at !== null || !isTruthyBool(parent.is_in_tree)) {
      throw new MutationError('invalid_tree_placement', 'Parent card must exist in the current tree.');
    }
    if (cardGroupId(parent) !== null) {
      throw new MutationError('invalid_tree_placement', 'A group member card cannot be a group parent.');
    }
  }
  if (parentGroupId !== null && !groups.some((row) => row.id === parentGroupId)) {
    throw new MutationError('invalid_tree_placement', 'Parent group does not exist.');
  }
  const parentNode = parentGroupId !== null
    ? { kind: 'group' as const, node: groups.find((row) => row.id === parentGroupId)! }
    : parentCardId !== null
      ? { kind: 'card' as const, node: cards.find((row) => row.id === parentCardId)! }
      : null;
  const activeMembers = memberCardIds
    .map((memberId) => cards.find((row) => row.id === memberId)!)
    .filter(isActiveCard);
  if (parentNode !== null && activeMembers.length > 0 && hasExtinguishedAncestor(cards, groups, parentNode)) {
    throw new MutationError(
      'invalid_group_state',
      'Cannot place lit or pending members under an extinguished parent; light the ancestors first.',
    );
  }

  const groupId = newGroupId();
  groups.push(groupRow(
    ctx.ownerId,
    groupId,
    name,
    iconKey,
    parentCardId,
    parentGroupId,
    allowedFailures,
    ctx.nowEpoch,
    ctx.nowEpoch,
  ));
  for (const memberId of memberCardIds) {
    const member = cards.find((row) => row.id === memberId)!;
    member.is_in_tree = 1;
    member.parent_id = null;
    member.parent_group_id = null;
    member.group_id = groupId;
    // 状态一律保持：MCP 从不点亮或熄灭已存在的卡片。
    member.updated_at = nextEpochSeconds(member.updated_at, ctx.nowEpoch);
  }
  validateGroupTree(cards, groups);
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: groupId,
    mutatedGroupId: groupId,
    affectedCardIds: memberCardIds,
    summary: '创建国策组「' + name + '」（' + memberCardIds.length + ' 张成员卡）',
  };
}

/** Update a group's metadata, tolerance or position; membership stays untouched. */
export function applyUpdateGroup(
  rawTables: JsonObject,
  ctx: GroupMutationContext,
  args: JsonObject,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const groupId = requiredTrimmed(args.group_id, 'group_id');
  const { cards, groups, levels } = cloneTables(rawTables);
  const group = findGroup(groups, groupId);
  const members = membersOf(groups, cards, groupId);
  if (members.length === 0) {
    throw new MutationError('invalid_group_state', 'Group "' + groupId + '" has no member card left.');
  }

  const nextName = args.name !== undefined ? requiredTrimmed(args.name, 'name') : String(group.name);
  const nextIconKey = args.icon_key !== undefined
    ? groupIconKey(args.icon_key)
    : (group.icon_key as string | null);
  const nextAllowedFailures = args.allowed_failures !== undefined
    ? groupAllowedFailures(args.allowed_failures, members.length)
    : Math.min(
        Number(group.allowed_failures),
        Math.max(0, members.length - 1),
      );

  const clearParent = args.clear_parent === true;
  if (args.clear_parent !== undefined && typeof args.clear_parent !== 'boolean') {
    throw new MutationError('invalid_argument', 'clear_parent must be a boolean.');
  }
  const rawParentCardId = optionalTrimmed(args.parent_card_id, 'parent_card_id');
  const rawParentGroupId = optionalTrimmed(args.parent_group_id, 'parent_group_id');
  if (rawParentCardId !== null && rawParentGroupId !== null) {
    throw new MutationError('invalid_argument', 'parent_card_id and parent_group_id are mutually exclusive.');
  }
  if (clearParent && (rawParentCardId !== null || rawParentGroupId !== null)) {
    throw new MutationError('invalid_argument', 'clear_parent cannot be combined with a new parent.');
  }

  let nextParentCardId = groupParentCardId(group);
  let nextParentGroupId = groupParentGroupId(group);
  let reparented = false;
  if (clearParent) {
    reparented = nextParentCardId !== null || nextParentGroupId !== null;
    nextParentCardId = null;
    nextParentGroupId = null;
  } else if (rawParentCardId !== null || rawParentGroupId !== null) {
    if (rawParentCardId !== null) {
      const parent = cards.find((row) => row.id === rawParentCardId);
      if (!parent || parent.deleted_at !== null || !isTruthyBool(parent.is_in_tree)) {
        throw new MutationError('invalid_tree_placement', 'Parent card must exist in the current tree.');
      }
      if (cardGroupId(parent) !== null) {
        throw new MutationError('invalid_tree_placement', 'A group member card cannot be a group parent.');
      }
      if (members.some((member) => member.id === rawParentCardId)) {
        throw new MutationError('invalid_group_member', 'A member card cannot also be the group parent.');
      }
    }
    if (rawParentGroupId !== null) {
      if (rawParentGroupId === groupId) {
        throw new MutationError('invalid_tree_placement', 'A group cannot be its own parent.');
      }
      if (!groups.some((row) => row.id === rawParentGroupId)) {
        throw new MutationError('invalid_tree_placement', 'Parent group does not exist.');
      }
    }
    reparented = nextParentCardId !== rawParentCardId || nextParentGroupId !== rawParentGroupId;
    nextParentCardId = rawParentCardId;
    nextParentGroupId = rawParentGroupId;
    if (reparented) {
      const start = nextParentGroupId !== null
        ? { kind: 'group' as const, node: groups.find((row) => row.id === nextParentGroupId)! }
        : { kind: 'card' as const, node: cards.find((row) => row.id === nextParentCardId)! };
      const walk = ancestorsOf(cards, groups, start, groupId);
      if (walk.broken) {
        throw new MutationError(
          'invalid_tree_placement',
          'Cannot place a group under itself or one of its own descendants.',
        );
      }
      group.parent_card_id = nextParentCardId;
      group.parent_group_id = nextParentGroupId;
      // 重新挂载后父链变了，Q10 必须按新位置重判。
      if (members.some(isActiveCard) && hasExtinguishedAncestor(cards, groups, { kind: 'group', node: group })) {
        throw new MutationError(
          'invalid_group_state',
          'Cannot place a group holding lit or pending members under an extinguished parent.',
        );
      }
    }
  }

  group.name = nextName;
  group.icon_key = nextIconKey;
  group.parent_card_id = nextParentCardId;
  group.parent_group_id = nextParentGroupId;
  group.allowed_failures = nextAllowedFailures;
  group.updated_at = nextEpochSeconds(group.updated_at, ctx.nowEpoch);

  // Q10 在整棵树上复核：熄灭的组不得留下点亮/待确认的下游（含子组成员）。
  validateGroupTree(cards, groups);
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: groupId,
    mutatedGroupId: groupId,
    affectedCardIds: members.map((member) => String(member.id)),
    summary: '更新国策组「' + nextName + '」',
  };
}

/**
 * Replace a group's member set.
 *
 * Removed members are promoted to the group's former parent (never silently
 * dropped); added members join as flat tree nodes; every card keeps its own
 * lighting state. Tolerance auto-clamps to the new member count.
 */
export function applySetGroupMembers(
  rawTables: JsonObject,
  ctx: GroupMutationContext,
  args: JsonObject,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const groupId = requiredTrimmed(args.group_id, 'group_id');
  const memberCardIds = requiredIdList(args.member_card_ids, 'member_card_ids', 1);
  const { cards, groups, levels } = cloneTables(rawTables);
  const group = findGroup(groups, groupId);
  const previousMembers = membersOf(groups, cards, groupId);
  const nextMemberSet = new Set(memberCardIds);

  const ancestorWalk = ancestorsOf(cards, groups, { kind: 'group', node: group });
  const ancestorCardIds = new Set(
    ancestorWalk.chain.filter((node) => node.kind === 'card').map((node) => String(node.node.id)),
  );

  for (const memberId of memberCardIds) {
    const card = findCard(cards, memberId);
    if (card.deleted_at !== null) {
      throw new MutationError('invalid_group_member', 'Card "' + memberId + '" is soft-deleted.');
    }
    const currentGroupId = cardGroupId(card);
    if (currentGroupId !== null && currentGroupId !== groupId) {
      throw new MutationError('invalid_group_member', 'Card "' + memberId + '" already belongs to another group.');
    }
    if (hasDirectChildren(cards, groups, memberId)) {
      throw new MutationError(
        'invalid_group_member',
        'Card "' + memberId + '" still has downstream nodes; move them out first or upgrade the card to a group.',
      );
    }
    if (ancestorCardIds.has(memberId)) {
      throw new MutationError(
        'invalid_group_member',
        'Card "' + memberId + '" is an ancestor of this group and cannot join it.',
      );
    }
  }

  const addingActive = memberCardIds.some((memberId) => {
    const card = cards.find((row) => row.id === memberId)!;
    return cardGroupId(card) !== groupId
      && (card.state === 'lit' || card.state === 'pending_today_confirmation');
  });
  if (addingActive && hasExtinguishedAncestor(cards, groups, { kind: 'group', node: group })) {
    throw new MutationError(
      'invalid_group_state',
      'Cannot add a lit or pending card to a group under an extinguished ancestor.',
    );
  }

  const parentCardId = groupParentCardId(group);
  const parentGroupId = groupParentGroupId(group);
  // Both the members that leave and the members that join changed position, so
  // the outcome reports the union: a caller can verify what was promoted.
  const affected: string[] = [];
  for (const member of previousMembers) {
    const memberId = String(member.id);
    if (nextMemberSet.has(memberId)) continue;
    member.group_id = null;
    member.parent_id = parentCardId;
    member.parent_group_id = parentGroupId;
    member.updated_at = nextEpochSeconds(member.updated_at, ctx.nowEpoch);
    affected.push(memberId);
  }
  for (const memberId of memberCardIds) {
    const card = cards.find((row) => row.id === memberId)!;
    if (cardGroupId(card) === groupId) continue;
    card.is_in_tree = 1;
    card.parent_id = null;
    card.parent_group_id = null;
    card.group_id = groupId;
    card.updated_at = nextEpochSeconds(card.updated_at, ctx.nowEpoch);
  }
  group.allowed_failures = Math.min(
    Number(group.allowed_failures),
    Math.max(0, memberCardIds.length - 1),
  );
  group.updated_at = nextEpochSeconds(group.updated_at, ctx.nowEpoch);
  for (const memberId of memberCardIds) {
    if (!affected.includes(memberId)) affected.push(memberId);
  }

  validateGroupTree(cards, groups);
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: groupId,
    mutatedGroupId: groupId,
    affectedCardIds: affected,
    summary: '调整国策组成员「' + String(group.name) + '」（' + memberCardIds.length + ' 张）',
  };
}

/**
 * Dissolve a group without losing anything: members and every direct downstream
 * card and child group move up to the group's former parent, keeping their own
 * states and streaks.
 */
export function applyDisbandGroup(
  rawTables: JsonObject,
  ctx: GroupMutationContext,
  args: JsonObject,
): MutationOutcome {
  rejectForbiddenArgs(args);
  const groupId = requiredTrimmed(args.group_id, 'group_id');
  const { cards, groups, levels } = cloneTables(rawTables);
  const group = findGroup(groups, groupId);
  const name = String(group.name);
  const parentCardId = groupParentCardId(group);
  const parentGroupId = groupParentGroupId(group);
  const affected: string[] = [];

  for (const member of membersOf(groups, cards, groupId)) {
    member.group_id = null;
    member.parent_id = parentCardId;
    member.parent_group_id = parentGroupId;
    member.updated_at = nextEpochSeconds(member.updated_at, ctx.nowEpoch);
    affected.push(String(member.id));
  }
  for (const child of childCardsOfGroup(cards, groupId)) {
    child.parent_group_id = parentGroupId;
    child.parent_id = parentCardId;
    child.updated_at = nextEpochSeconds(child.updated_at, ctx.nowEpoch);
    affected.push(String(child.id));
  }
  for (const childGroup of childGroupsOfGroup(groups, groupId)) {
    childGroup.parent_card_id = parentCardId;
    childGroup.parent_group_id = parentGroupId;
    childGroup.updated_at = nextEpochSeconds(childGroup.updated_at, ctx.nowEpoch);
  }
  const index = groups.findIndex((row) => row.id === groupId);
  if (index >= 0) groups.splice(index, 1);

  validateGroupTree(cards, groups);
  return {
    cards,
    groups,
    strengtheningLevels: levels,
    mutatedCardId: groupId,
    mutatedGroupId: groupId,
    affectedCardIds: affected,
    summary: '解散国策组「' + name + '」',
  };
}

const MAX_BATCH_OPERATIONS = 40;

export function applyBatchMutations(
  rawTables: JsonObject,
  ownerId: string,
  operations: unknown,
  customSummary: unknown,
  nowEpoch: number,
  newId: () => string = () => crypto.randomUUID(),
  newGroupId: () => string = () => crypto.randomUUID(),
): BatchMutationOutcome {
  if (!Array.isArray(operations) || operations.length === 0 || operations.length > MAX_BATCH_OPERATIONS) {
    throw new MutationError(
      'invalid_argument',
      'operations must be an array with 1 to ' + MAX_BATCH_OPERATIONS + ' items.',
    );
  }
  const initialTables = cloneTables(rawTables);
  const initialById = new Map<string, { isInTree: boolean; state: string }>(
    initialTables.cards.map((row) => [
      String(row.id),
      { isInTree: isTruthyBool(row.is_in_tree), state: String(row.state) },
    ]),
  );
  const initialGroupsById = new Map<string, JsonObject>(
    initialTables.groups.map((row) => [String(row.id), row]),
  );

  const ctx: GroupMutationContext = { ownerId, nowEpoch, newGroupId };
  let currentTables: JsonObject = {
    local_national_focus_cards: initialTables.cards,
    local_national_focus_groups: initialTables.groups,
    local_national_focus_strengthening_levels: initialTables.levels,
  };
  const createdSet = new Set<string>();
  const createdCardIds: string[] = [];
  const createdGroupSet = new Set<string>();
  const createdGroupIds: string[] = [];
  const mutatedSet = new Set<string>();
  const mutatedCardIds: string[] = [];
  const mutatedGroupSet = new Set<string>();
  const mutatedGroupIds: string[] = [];
  const stepSummaries: string[] = [];

  /// 本批次里 temp_id → 真实 id 的映射。
  ///
  /// 只接受本批次自己创建的 temp_id：跨批次复用同一个 temp_id 会让"这个引用
  /// 到底指向哪张卡"取决于批次的边界，比让调用方换一个真实 id 更难排查。
  const tempIds = new Map<string, string>();

  /// 把参数里的引用从 temp_id 换成真实 id。
  ///
  /// 只替换本批次已经创建的 temp_id；其余字符串原样返回，让后续的正常查找
  /// 报出"卡片不存在"，而不是在这里凭空造一个 id。
  const resolveRef = (value: unknown): unknown =>
    typeof value === 'string' && tempIds.has(value) ? tempIds.get(value) : value;

  /// 递归替换一个参数对象里的所有字符串引用。
  const resolveArgs = (args: JsonObject): JsonObject => {
    const resolved: JsonObject = {};
    for (const [key, value] of Object.entries(args)) {
      if (typeof value === 'string') {
        resolved[key] = resolveRef(value) as string;
      } else if (Array.isArray(value)) {
        resolved[key] = value.map((item) =>
          typeof item === 'string' ? resolveRef(item) : item,
        );
      } else {
        resolved[key] = value;
      }
    }
    return resolved;
  };

  for (const rawOp of operations) {
    if (!isObject(rawOp) || typeof rawOp.op !== 'string') {
      throw new MutationError('invalid_argument', 'Each batch operation must be an object with an op field.');
    }
    const { op, temp_id: rawTempId, ...rawOpArgs } = rawOp;
    if (rawTempId !== undefined) {
      if (typeof rawTempId !== 'string' || rawTempId.trim() === '') {
        throw new MutationError('invalid_argument', 'temp_id must be a non-empty string.');
      }
      if (op !== 'create' && op !== 'create_group') {
        throw new MutationError(
          'invalid_argument',
          'temp_id is only valid on create and create_group operations.',
        );
      }
      if (tempIds.has(String(rawTempId))) {
        throw new MutationError(
          'invalid_argument',
          'temp_id "' + String(rawTempId) + '" is used twice in the same batch.',
        );
      }
    }
    const opArgs = resolveArgs(rawOpArgs as JsonObject);
    let outcome: MutationOutcome;
    if (op === 'create') {
      outcome = applyCreateCard(currentTables, ownerId, opArgs, nowEpoch, newId);
      if (!createdSet.has(outcome.mutatedCardId)) {
        createdSet.add(outcome.mutatedCardId);
        createdCardIds.push(outcome.mutatedCardId);
      }
      if (rawTempId !== undefined) {
        tempIds.set(String(rawTempId), outcome.mutatedCardId);
      }
    } else if (op === 'update') {
      outcome = applyUpdateCard(currentTables, ownerId, opArgs, nowEpoch);
    } else if (op === 'move') {
      outcome = applyMoveCard(currentTables, opArgs, nowEpoch);
    } else if (op === 'set_deleted') {
      outcome = applySetCardDeleted(currentTables, opArgs, nowEpoch);
    } else if (op === 'create_group') {
      outcome = applyCreateGroup(currentTables, ctx, opArgs);
      if (!createdGroupSet.has(String(outcome.mutatedGroupId))) {
        createdGroupSet.add(String(outcome.mutatedGroupId));
        createdGroupIds.push(String(outcome.mutatedGroupId));
      }
      if (rawTempId !== undefined) {
        tempIds.set(String(rawTempId), String(outcome.mutatedGroupId));
      }
    } else if (op === 'update_group') {
      outcome = applyUpdateGroup(currentTables, ctx, opArgs);
    } else if (op === 'set_group_members') {
      outcome = applySetGroupMembers(currentTables, ctx, opArgs);
    } else if (op === 'disband_group') {
      outcome = applyDisbandGroup(currentTables, ctx, opArgs);
    } else {
      throw new MutationError('invalid_argument', 'Unsupported batch op "' + op + '".');
    }
    currentTables = {
      local_national_focus_cards: outcome.cards,
      local_national_focus_groups: outcome.groups,
      local_national_focus_strengthening_levels: outcome.strengtheningLevels,
    };
    for (const cardId of outcome.affectedCardIds) {
      if (!mutatedSet.has(cardId)) {
        mutatedSet.add(cardId);
        mutatedCardIds.push(cardId);
      }
    }
    if (outcome.mutatedGroupId !== null) {
      const groupId = outcome.mutatedGroupId;
      if (!mutatedGroupSet.has(groupId)) {
        mutatedGroupSet.add(groupId);
        mutatedGroupIds.push(groupId);
      }
    }
    stepSummaries.push(outcome.summary);
  }

  const finalCards = currentTables.local_national_focus_cards as JsonObject[];
  const finalGroups = currentTables.local_national_focus_groups as JsonObject[];
  const finalLevels = currentTables.local_national_focus_strengthening_levels as JsonObject[];
  for (const card of finalCards) {
    const id = String(card.id);
    if (createdSet.has(id)) {
      // C9：新建卡片允许在同一批里直接挂进树或组（temp_id 单批语义）。
      // 仍保留的安全不变量：不能一建就软删、不能带熄灭归因或运行期技变。
      if (card.deleted_at !== null
        || card.cascade_source_group_id !== null
        || card.cascade_source_card_id !== null) {
        throw new MutationError(
          'invalid_batch_operation',
          'Newly created cards cannot be soft-deleted in the same batch, and cannot carry cascade attribution.',
        );
      }
      continue;
    }
    const initial = initialById.get(id);
    if (!initial) continue;
    const finalInTree = isTruthyBool(card.is_in_tree);
    if (String(card.state) !== initial.state) {
      const allowedTransition =
        initial.isInTree
        && !finalInTree
        && (initial.state === 'lit' || initial.state === 'pending_today_confirmation')
        && card.state === 'pending_today_confirmation';
      if (!allowedTransition) {
        throw new MutationError(
          'invalid_batch_operation',
          'Cannot move a lit/pending card out to library and back into the tree in the same batch; reparent it directly with is_in_tree: true.',
        );
      }
    }
  }
  for (const groupId of createdGroupSet) {
    if (!finalGroups.some((group) => group.id === groupId)) {
      throw new MutationError(
        'invalid_batch_operation',
        'A group created in this batch cannot be disbanded in the same batch.',
      );
    }
  }
  for (const group of finalGroups) {
    const initial = initialGroupsById.get(String(group.id));
    if (!initial) continue;
    if (initial.created_at !== group.created_at) {
      throw new MutationError('invalid_batch_operation', 'A group creation timestamp cannot be rewritten.');
    }
  }
  // Post-batch invariants use PostgreSQL's own rules so a batch can never hand
  // the writer a payload it would reject.
  validateGroupTree(finalCards, finalGroups);

  const normalizedSummary = optionalTrimmed(customSummary, 'summary');
  const autoSummary = '批量修改国策（' + operations.length + ' 项）：'
    + stepSummaries.slice(0, 3).join('；')
    + (stepSummaries.length > 3 ? '…' : '');
  const finalSummary = Array.from(normalizedSummary ?? autoSummary).slice(0, 240).join('');

  return {
    cards: finalCards,
    groups: finalGroups,
    strengtheningLevels: finalLevels,
    mutatedCardIds,
    mutatedGroupIds,
    createdCardIds,
    createdGroupIds,
    operationsApplied: operations.length,
    summary: finalSummary,
    createdTempIds: Object.fromEntries(tempIds),
  };
}
