type JsonObject = Record<string, unknown>;

const object = (value: unknown): value is JsonObject =>
  value !== null && typeof value === 'object' && !Array.isArray(value);

const SNAPSHOT_RECOVERY = 'Update Pacta and manually upload a whole-data snapshot.';
const STATUS_VALUES = new Set([
  'available', 'no_snapshot', 'legacy_snapshot', 'unsupported_snapshot',
]);
const CARD_STATES = new Set(['lit', 'pending_today_confirmation', 'extinguished']);
const ISO_TIMESTAMP = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/i;

export type GroupDerivedState = 'lit' | 'pending_today_confirmation' | 'extinguished';

export interface NationalFocusMetadata extends JsonObject {
  contract_version: 1;
  status: 'available' | 'no_snapshot' | 'legacy_snapshot' | 'unsupported_snapshot';
  revision: number | null;
}

export interface ProjectedNationalFocusCard extends JsonObject {
  id: string;
  name: string;
  trigger_condition: string;
  action: string;
  scope: string | null;
  exception_notes: string | null;
  is_in_tree: boolean;
  parent_id: string | null;
  group_id: string | null;
  parent_group_id: string | null;
  state: string;
  successful_days: number;
  current_consecutive_days: number;
  best_consecutive_days: number;
  maintenance_cycle_started: boolean;
  failure_reason: string | null;
  cascade_source_card_id: string | null;
  cascade_source_group_id: string | null;
  cascade_prior_state: string | null;
  active_strengthening_level: number | null;
  icon_key: string | null;
  internalization_progress_percent: number;
  effective_requirements?: JsonObject;
  strengthening_levels: JsonObject[];
}

/**
 * A National Focus group is a pure container: it stores structure and
 * tolerance only. Every counter below is derived from its member cards on each
 * projection, so a group can never drift from the tree it describes.
 */
export interface ProjectedNationalFocusGroup extends JsonObject {
  id: string;
  name: string;
  icon_key: string | null;
  parent_card_id: string | null;
  parent_group_id: string | null;
  allowed_failures: number;
  effective_allowed_failures: number;
  min_required_count: number;
  member_card_ids: string[];
  lit_count: number;
  pending_count: number;
  extinguished_count: number;
  derived_state: GroupDerivedState;
  created_at: string;
  updated_at: string;
}

export interface NationalFocusProjection {
  metadata: NationalFocusMetadata;
  cards: ProjectedNationalFocusCard[];
  groups: ProjectedNationalFocusGroup[];
  maintenance: { last_settled_checkpoint_at: string } | null;
}

interface CardRecord {
  id: string;
  name: string;
  trigger_condition: string;
  action: string;
  scope: string | null;
  exception_notes: string | null;
  is_in_tree: boolean;
  parent_id: string | null;
  group_id: string | null;
  parent_group_id: string | null;
  state: string;
  successful_days: number;
  current_consecutive_days: number;
  best_consecutive_days: number;
  maintenance_cycle_started: boolean;
  failure_reason: string | null;
  cascade_source_card_id: string | null;
  cascade_source_group_id: string | null;
  cascade_prior_state: string | null;
  active_strengthening_level: number | null;
  icon_key: string | null;
  deleted_at: string | null;
}

/** Snapshot group rows carry structure and stored tolerance only. */
interface GroupRecord {
  id: string;
  name: string;
  icon_key: string | null;
  parent_card_id: string | null;
  parent_group_id: string | null;
  allowed_failures: number;
  created_at: string;
  updated_at: string;
}

interface StrengtheningLevel {
  card_id: string;
  level_number: number;
  trigger_condition_override: string | null;
  action_override: string | null;
}

function fail(): never {
  throw new TypeError('Unsupported National Focus snapshot');
}

function nonEmptyString(value: unknown): value is string {
  return typeof value === 'string' && value.trim().length > 0;
}

function requiredString(row: JsonObject, key: string, allowEmpty = false): string {
  const value = row[key];
  if (typeof value !== 'string' || (!allowEmpty && value.trim().length === 0)) return fail();
  return value;
}

function nullableString(row: JsonObject, key: string): string | null {
  const value = row[key];
  if (value === null) return null;
  if (typeof value !== 'string') return fail();
  return value;
}

function nullableTrimmedString(row: JsonObject, key: string): string | null {
  const value = row[key];
  if (value === null) return null;
  if (typeof value !== 'string' || value.trim().length === 0 || value !== value.trim()) return fail();
  return value;
}

/** v5 adds the group link columns; pre-v5 snapshot rows simply do not carry them. */
function optionalTrimmedLink(row: JsonObject, key: string): string | null {
  return key in row ? nullableTrimmedString(row, key) : null;
}

function requiredBoolean(row: JsonObject, key: string): boolean {
  const value = row[key];
  if (typeof value === 'boolean') return value;
  if (Number.isSafeInteger(value) && (value === 0 || value === 1)) return value === 1;
  return fail();
}

function integer(row: JsonObject, key: string, min = 0, max = Number.MAX_SAFE_INTEGER): number {
  const value = row[key];
  if (!Number.isSafeInteger(value) || Number(value) < min || Number(value) > max) return fail();
  return Number(value);
}

function nullableInteger(row: JsonObject, key: string, min: number, max: number): number | null {
  const value = row[key];
  if (value === null) return null;
  if (!Number.isSafeInteger(value) || Number(value) < min || Number(value) > max) return fail();
  return Number(value);
}

function timestamp(value: unknown, optional: boolean): string | null {
  if (optional && value === null) return null;
  // CloudSnapshotRepository serializes DateTime columns to epoch seconds.
  // Convert that stored value for MCP display without deriving any new time.
  if (Number.isSafeInteger(value)) {
    const date = new Date(Number(value) * 1000);
    if (Number.isNaN(date.getTime())) return fail();
    return date.toISOString();
  }
  if (typeof value !== 'string' || !ISO_TIMESTAMP.test(value) || Number.isNaN(Date.parse(value))) return fail();
  return value;
}

function timestampField(row: JsonObject, key: string, optional = false): string | null {
  return timestamp(row[key], optional);
}

function recordArray(tables: JsonObject, key: string): JsonObject[] {
  const value = tables[key];
  if (!Array.isArray(value) || !value.every(object)) return fail();
  return value;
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
): { effectiveAllowedFailures: number; minRequiredCount: number; derivedState: GroupDerivedState } {
  const effective = effectiveAllowedFailures(allowedFailures, memberCount);
  const minRequiredCount = memberCount === 0 ? 0 : Math.max(1, memberCount - effective);
  if (litCount >= minRequiredCount) {
    return { effectiveAllowedFailures: effective, minRequiredCount, derivedState: 'lit' };
  }
  if (litCount + pendingCount >= minRequiredCount) {
    return { effectiveAllowedFailures: effective, minRequiredCount, derivedState: 'pending_today_confirmation' };
  }
  return { effectiveAllowedFailures: effective, minRequiredCount, derivedState: 'extinguished' };
}

function projectMetadata(value: unknown): NationalFocusMetadata {
  if (!object(value)) return fail();
  const status = value.status;
  if (value.contract_version !== 1 || typeof status !== 'string' || !STATUS_VALUES.has(status)) return fail();
  const revision = value.revision;
  if (revision !== null && (!Number.isSafeInteger(revision) || Number(revision) < 1)) return fail();

  const metadata: JsonObject = { contract_version: 1, status, revision };
  if ('source_device' in value) {
    const source = value.source_device;
    if (source === null) metadata.source_device = null;
    else {
      if (!object(source) || !nonEmptyString(source.id) || !nonEmptyString(source.name)) return fail();
      metadata.source_device = { id: source.id, name: source.name };
    }
  }
  for (const key of ['uploaded_at', 'data_updated_at'] as const) {
    if (key in value) metadata[key] = timestamp(value[key], true);
  }
  if ('freshness' in value) {
    if (!nonEmptyString(value.freshness)) return fail();
    metadata.freshness = value.freshness;
  }
  if ('recovery' in value) {
    if (!nonEmptyString(value.recovery)) return fail();
    metadata.recovery = value.recovery;
  }
  return metadata as NationalFocusMetadata;
}

function safeUnsupportedMetadata(value: unknown): NationalFocusMetadata {
  const fallback: JsonObject = {
    contract_version: 1,
    status: 'unsupported_snapshot',
    revision: null,
    source_device: null,
    uploaded_at: null,
    recovery: SNAPSHOT_RECOVERY,
  };
  if (object(value)) {
    if (Number.isSafeInteger(value.revision) && Number(value.revision) >= 1) fallback.revision = value.revision;
    if (value.source_device === null) fallback.source_device = null;
    else if (object(value.source_device) && nonEmptyString(value.source_device.id)
      && nonEmptyString(value.source_device.name)) {
      fallback.source_device = { id: value.source_device.id, name: value.source_device.name };
    }
    for (const key of ['uploaded_at', 'data_updated_at'] as const) {
      if (value[key] === null) fallback[key] = null;
      else if (typeof value[key] === 'string' && ISO_TIMESTAMP.test(value[key])
        && !Number.isNaN(Date.parse(value[key]))) fallback[key] = value[key];
    }
    if (nonEmptyString(value.freshness)) fallback.freshness = value.freshness;
  }
  return fallback as NationalFocusMetadata;
}

export function projectNationalFocusMetadata(value: unknown): NationalFocusMetadata {
  try {
    return projectMetadata(value);
  } catch {
    return safeUnsupportedMetadata(value);
  }
}

function projectCard(value: JsonObject): CardRecord {
  const state = requiredString(value, 'state');
  const cascadePriorState = nullableString(value, 'cascade_prior_state');
  if (!CARD_STATES.has(state) || (cascadePriorState !== null && !CARD_STATES.has(cascadePriorState))) return fail();
  const card: CardRecord = {
    id: requiredString(value, 'id'),
    name: requiredString(value, 'name'),
    trigger_condition: requiredString(value, 'trigger_condition', true),
    action: requiredString(value, 'action'),
    scope: nullableString(value, 'scope'),
    exception_notes: nullableString(value, 'exception_notes'),
    is_in_tree: requiredBoolean(value, 'is_in_tree'),
    parent_id: nullableString(value, 'parent_id'),
    // v5 快照带组链接三列；v1–v4 快照没有这些列，投影回落 null。
    group_id: optionalTrimmedLink(value, 'group_id'),
    parent_group_id: optionalTrimmedLink(value, 'parent_group_id'),
    state,
    successful_days: integer(value, 'successful_days'),
    current_consecutive_days: integer(value, 'current_consecutive_days'),
    best_consecutive_days: integer(value, 'best_consecutive_days'),
    maintenance_cycle_started: requiredBoolean(value, 'maintenance_cycle_started'),
    failure_reason: nullableString(value, 'failure_reason'),
    cascade_source_card_id: nullableString(value, 'cascade_source_card_id'),
    cascade_source_group_id: optionalTrimmedLink(value, 'cascade_source_group_id'),
    cascade_prior_state: cascadePriorState,
    active_strengthening_level: nullableInteger(value, 'active_strengthening_level', 1, 5),
    // v4 快照带自定义图标键；v1–v3 快照没有这一列，投影回落 null。
    icon_key: 'icon_key' in value ? nullableTrimmedString(value, 'icon_key') : null,
    deleted_at: timestampField(value, 'deleted_at', true),
  };
  if (card.current_consecutive_days > card.best_consecutive_days) return fail();
  return card;
}

function projectGroup(value: JsonObject): GroupRecord {
  return {
    id: requiredString(value, 'id'),
    name: requiredString(value, 'name'),
    icon_key: 'icon_key' in value ? nullableTrimmedString(value, 'icon_key') : null,
    parent_card_id: optionalTrimmedLink(value, 'parent_card_id'),
    parent_group_id: optionalTrimmedLink(value, 'parent_group_id'),
    allowed_failures: integer(value, 'allowed_failures'),
    created_at: timestampField(value, 'created_at')!,
    updated_at: timestampField(value, 'updated_at')!,
  };
}

function projectStrengtheningLevel(value: JsonObject): StrengtheningLevel {
  const level: StrengtheningLevel = {
    card_id: requiredString(value, 'card_id'),
    level_number: integer(value, 'level_number', 1, 5),
    trigger_condition_override: nullableString(value, 'trigger_condition_override'),
    action_override: nullableString(value, 'action_override'),
  };
  if (level.trigger_condition_override === null && level.action_override === null) return fail();
  return level;
}

/**
 * Card and group parent links form one graph. Every edge is validated together
 * so a mixed cycle (card -> parent_group_id -> ... -> card) fails closed even
 * though no single node kind closes it on its own.
 */
function ensureTreeRelations(
  cards: Map<string, CardRecord>,
  groups: Map<string, GroupRecord>,
): void {
  const treeCards = [...cards.values()].filter((card) => card.deleted_at === null && card.is_in_tree);

  for (const card of cards.values()) {
    if (card.parent_id !== null && card.parent_group_id !== null) return fail();
    if (card.cascade_source_card_id !== null && card.cascade_source_group_id !== null) return fail();
    if (card.group_id !== null) {
      // Q1: members are single-layer atomic tree nodes.
      if (card.deleted_at !== null) return fail();
      if (!card.is_in_tree || card.parent_id !== null || card.parent_group_id !== null) return fail();
      if (!groups.has(card.group_id)) return fail();
    }
    if (card.deleted_at === null && !card.is_in_tree && card.parent_id !== null) return fail();
    if (card.deleted_at === null && !card.is_in_tree && card.parent_group_id !== null) return fail();
  }

  for (const group of groups.values()) {
    if (group.parent_card_id !== null && group.parent_group_id !== null) return fail();
    if (group.parent_card_id !== null) {
      const parent = cards.get(group.parent_card_id);
      if (!parent || parent.deleted_at !== null || !parent.is_in_tree || parent.group_id !== null) return fail();
    }
    if (group.parent_group_id !== null && !groups.has(group.parent_group_id)) return fail();
  }

  for (const card of treeCards) {
    if (card.parent_id !== null) {
      const parent = cards.get(card.parent_id);
      if (!parent || parent.deleted_at !== null || !parent.is_in_tree || parent.id === card.id) return fail();
      if (parent.group_id !== null) return fail();
    }
    if (card.parent_group_id !== null && !groups.has(card.parent_group_id)) return fail();
  }

  // Members are leaves: nothing may point at a member card as its parent, and
  // every group keeps at least one member card.
  const memberGroupIds = new Map<string, string>();
  for (const card of cards.values()) {
    if (card.deleted_at === null && card.group_id !== null) memberGroupIds.set(card.id, card.group_id);
  }
  for (const card of cards.values()) {
    if (card.deleted_at !== null || card.parent_id === null) continue;
    if (memberGroupIds.has(card.parent_id)) return fail();
  }
  for (const group of groups.values()) {
    if (group.parent_card_id !== null && memberGroupIds.has(group.parent_card_id)) return fail();
  }
  const memberCount = new Map<string, number>();
  for (const groupId of memberGroupIds.values()) {
    memberCount.set(groupId, (memberCount.get(groupId) ?? 0) + 1);
  }
  for (const group of groups.values()) {
    if ((memberCount.get(group.id) ?? 0) < 1) return fail();
  }

  const settled = new Set<string>();
  const walk = (kind: 'card' | 'group', id: string, path: Set<string>): void => {
    const key = kind + ':' + id;
    if (settled.has(key)) return;
    if (path.has(key)) return fail();
    path.add(key);
    if (kind === 'card') {
      const card = cards.get(id)!;
      if (card.parent_id !== null) walk('card', card.parent_id, path);
      if (card.parent_group_id !== null) walk('group', card.parent_group_id, path);
    } else {
      const group = groups.get(id)!;
      if (group.parent_card_id !== null) walk('card', group.parent_card_id, path);
      if (group.parent_group_id !== null) walk('group', group.parent_group_id, path);
    }
    path.delete(key);
    settled.add(key);
  };
  for (const card of cards.values()) walk('card', card.id, new Set());
  for (const group of groups.values()) walk('group', group.id, new Set());
}

function projectAvailableSnapshot(raw: JsonObject, metadata: NationalFocusMetadata): NationalFocusProjection {
  if (!object(raw.tables)) return fail();
  const tables = raw.tables;
  const rawCards = recordArray(tables, 'local_national_focus_cards').map(projectCard);
  const allCards = new Map<string, CardRecord>();
  for (const card of rawCards) {
    if (allCards.has(card.id)) return fail();
    allCards.set(card.id, card);
  }

  // pre-v5 快照没有国策组表；缺失按空集合投影，出现时必须是对象数组。
  const rawGroups = 'local_national_focus_groups' in tables
    ? recordArray(tables, 'local_national_focus_groups')
    : [];
  const allGroups = new Map<string, GroupRecord>();
  for (const rawGroup of rawGroups) {
    const group = projectGroup(rawGroup);
    if (allGroups.has(group.id)) return fail();
    allGroups.set(group.id, group);
  }
  ensureTreeRelations(allCards, allGroups);

  const levelsByCard = new Map<string, StrengtheningLevel[]>();
  const seenLevels = new Set<string>();
  for (const rawLevel of recordArray(tables, 'local_national_focus_strengthening_levels')) {
    const level = projectStrengtheningLevel(rawLevel);
    if (!allCards.has(level.card_id)) return fail();
    const key = level.card_id + '\u0000' + level.level_number;
    if (seenLevels.has(key)) return fail();
    seenLevels.add(key);
    const levels = levelsByCard.get(level.card_id) ?? [];
    levels.push(level);
    levelsByCard.set(level.card_id, levels);
  }
  for (const card of allCards.values()) {
    const levels = levelsByCard.get(card.id) ?? [];
    if (card.active_strengthening_level !== null
      && !levels.some((level) => level.level_number === card.active_strengthening_level)) return fail();
    levels.sort((a, b) => a.level_number - b.level_number);
  }

  const rawMaintenance = recordArray(tables, 'local_national_focus_maintenance');
  if (rawMaintenance.length > 1) return fail();
  const maintenance = rawMaintenance.length === 0 ? null : {
    last_settled_checkpoint_at: timestampField(rawMaintenance[0], 'last_settled_checkpoint_at')!,
  };

  const cards = [...allCards.values()]
    .filter((card) => card.deleted_at === null)
    .sort((a, b) => a.id.localeCompare(b.id))
    .map((card): ProjectedNationalFocusCard => {
      const activeLevel = card.active_strengthening_level === null ? null
        : (levelsByCard.get(card.id) ?? []).find(
          (level) => level.level_number === card.active_strengthening_level,
        );
      return {
      id: card.id,
      name: card.name,
      trigger_condition: card.trigger_condition,
      action: card.action,
      scope: card.scope,
      exception_notes: card.exception_notes,
      is_in_tree: card.is_in_tree,
      parent_id: card.parent_id,
      group_id: card.group_id,
      parent_group_id: card.parent_group_id,
      state: card.state,
      successful_days: card.successful_days,
      current_consecutive_days: card.current_consecutive_days,
      best_consecutive_days: card.best_consecutive_days,
      maintenance_cycle_started: card.maintenance_cycle_started,
      failure_reason: card.failure_reason,
      cascade_source_card_id: card.cascade_source_card_id,
      cascade_source_group_id: card.cascade_source_group_id,
      cascade_prior_state: card.cascade_prior_state,
      active_strengthening_level: card.active_strengthening_level,
      icon_key: card.icon_key,
      internalization_progress_percent: 100 * (1 - Math.exp(-card.successful_days / 60)),
      // 仅在启用强化档位时返回覆盖后的生效要求，避免未强化卡片重复冗余字段。
      ...(card.active_strengthening_level === null
        ? {}
        : {
            effective_requirements: {
              strengthening_level_number: card.active_strengthening_level,
              trigger_condition: activeLevel?.trigger_condition_override ?? card.trigger_condition,
              action: activeLevel?.action_override ?? card.action,
            },
          }),
      strengthening_levels: (levelsByCard.get(card.id) ?? []).map((level) => ({
        level_number: level.level_number,
        trigger_condition_override: level.trigger_condition_override,
        action_override: level.action_override,
      })),
    };
    });

  const membersByGroup = new Map<string, CardRecord[]>();
  for (const card of allCards.values()) {
    if (card.deleted_at !== null || card.group_id === null) continue;
    const members = membersByGroup.get(card.group_id) ?? [];
    members.push(card);
    membersByGroup.set(card.group_id, members);
  }

  const groups = [...allGroups.values()]
    .sort((a, b) => a.id.localeCompare(b.id))
    .map((group): ProjectedNationalFocusGroup => {
      const members = membersByGroup.get(group.id) ?? [];
      if (members.length === 0) return fail();
      let litCount = 0;
      let pendingCount = 0;
      let extinguishedCount = 0;
      for (const member of members) {
        if (member.state === 'lit') litCount += 1;
        else if (member.state === 'pending_today_confirmation') pendingCount += 1;
        else extinguishedCount += 1;
      }
      const derived = deriveGroupState(litCount, pendingCount, members.length, group.allowed_failures);
      return {
        id: group.id,
        name: group.name,
        icon_key: group.icon_key,
        parent_card_id: group.parent_card_id,
        parent_group_id: group.parent_group_id,
        allowed_failures: group.allowed_failures,
        effective_allowed_failures: derived.effectiveAllowedFailures,
        min_required_count: derived.minRequiredCount,
        member_card_ids: members.map((member) => member.id).sort((a, b) => a.localeCompare(b)),
        lit_count: litCount,
        pending_count: pendingCount,
        extinguished_count: extinguishedCount,
        derived_state: derived.derivedState,
        created_at: group.created_at,
        updated_at: group.updated_at,
      };
    });

  return { metadata, cards, groups, maintenance };
}

/**
 * Projects the service-only SQL snapshot into the MCP contract. Only the
 * National Focus fields listed here can cross the public HTTP boundary.
 */
export function projectNationalFocusSnapshot(value: unknown): NationalFocusProjection {
  const raw = object(value) ? value : {};
  try {
    const metadata = projectMetadata(raw);
    if (metadata.status !== 'available') return { metadata, cards: [], groups: [], maintenance: null };
    return projectAvailableSnapshot(raw, metadata);
  } catch {
    return { metadata: safeUnsupportedMetadata(raw), cards: [], groups: [], maintenance: null };
  }
}

export interface ProjectedNationalFocusFailure extends JsonObject {
  id: string;
  batch_id: string;
  card_id: string;
  checkpoint_at: string;
  national_focus_date: string;
  cause: string;
  failure_reason: string | null;
  shared_explanation: string | null;
  review_disposition: string;
  /** v5 frozen tree: the cards exactly as they were at failure time. */
  cards: JsonObject[];
  /** v5 frozen tree: the groups exactly as they were at failure time. */
  groups: JsonObject[];
}

export interface ProjectedNationalFocusFailureSummary extends JsonObject {
  id: string;
  batch_id: string;
  card_id: string;
  checkpoint_at: string;
  national_focus_date: string;
  cause: string;
  failure_reason: string | null;
  shared_explanation: string | null;
  review_disposition: string;
  card_name: string | null;
  card_effective_action: string | null;
  card_active_strengthening_level: number | null;
  card_icon_key: string | null;
  cascaded_card_ids: string[];
  cascaded_group_ids: string[];
  frozen_tree_card_count: number;
  frozen_tree_group_count: number;
}

export function summarizeFailureEvent(
  event: ProjectedNationalFocusFailure,
): ProjectedNationalFocusFailureSummary {
  const sourceCard = event.cards.find((item) => item.id === event.card_id);
  const cascadedCardIds = event.cards
    .filter((item) => item.cascade_source_card_id === event.card_id && item.id !== event.card_id)
    .map((item) => String(item.id));
  // Q9: a group cascade is attributed to the group id, not to a sibling card.
  const cascadedGroupIds = event.cards
    .filter((item) => item.cascade_source_group_id !== null && item.id !== event.card_id)
    .map((item) => String(item.cascade_source_group_id));
  const effectiveAction =
    (sourceCard?.effective_action as string | null | undefined)
    ?? (sourceCard?.action as string | undefined)
    ?? null;
  return {
    id: event.id,
    batch_id: event.batch_id,
    card_id: event.card_id,
    checkpoint_at: event.checkpoint_at,
    national_focus_date: event.national_focus_date,
    cause: event.cause,
    failure_reason: event.failure_reason,
    shared_explanation: event.shared_explanation,
    review_disposition: event.review_disposition,
    card_name: (sourceCard?.name as string | undefined) ?? null,
    card_effective_action: effectiveAction,
    card_active_strengthening_level:
      (sourceCard?.active_strengthening_level as number | null | undefined) ?? null,
    card_icon_key: (sourceCard?.icon_key as string | null | undefined) ?? null,
    cascaded_card_ids: cascadedCardIds,
    cascaded_group_ids: [...new Set(cascadedGroupIds)],
    frozen_tree_card_count: event.cards.length,
    frozen_tree_group_count: event.groups.length,
  };
}

export interface NationalFocusHistoryProjection {
  metadata: NationalFocusMetadata;
  events: ProjectedNationalFocusFailure[];
}

const DAY_MS = 86_400_000;
// Beijing 04:00 is the previous UTC calendar date at 20:00. No device clock
// or settlement is involved: these bounds only classify stored event instants.
export function nationalFocusDateBounds(start: unknown, end: unknown):
  { start_at: number; end_before: number } | null {
  const parse = (value: unknown): number | null => {
    if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
    const instant = Date.parse(value + 'T00:00:00.000Z');
    if (!Number.isFinite(instant) || new Date(instant).toISOString().slice(0, 10) !== value) return null;
    return instant;
  };
  const first = parse(start), last = parse(end);
  if (first === null || last === null || last < first || last - first >= 366 * DAY_MS) return null;
  return { start_at: first - 4 * 3_600_000, end_before: last + DAY_MS - 4 * 3_600_000 };
}

function compareCodePoints(a: string, b: string): number {
  const left = Array.from(a), right = Array.from(b);
  for (let i = 0; i < Math.min(left.length, right.length); i++) {
    const difference = left[i].codePointAt(0)! - right[i].codePointAt(0)!;
    if (difference !== 0) return difference;
  }
  return left.length - right.length;
}

function validateFrozenTree(cards: JsonObject[], sourceId: string): void {
  const byId = new Map(cards.map((card) => [card.id as string, card]));
  if (byId.size !== cards.length || !byId.has(sourceId)) return fail();
  for (const edge of ['parent_id', 'cascade_source_card_id', 'failure_source_card_id']) {
    const settled = new Set<string>();
    for (const card of cards) {
      const path = new Set<string>();
      let current: JsonObject | undefined = card;
      while (current) {
        const id = current.id as string;
        if (settled.has(id)) break;
        if (path.has(id)) return fail();
        path.add(id);
        const target = current[edge] as string | null;
        if (target === null) break;
        if (!byId.has(target)) return fail();
        // Independent failure sources point to themselves, unlike tree/cascade edges.
        if (edge === 'failure_source_card_id' && target === id) break;
        current = byId.get(target);
      }
      for (const id of path) settled.add(id);
    }
  }
}

function frozenCard(value: JsonObject): JsonObject {
  const state = requiredString(value, 'state');
  const prior = nullableString(value, 'cascadePriorState');
  if (!CARD_STATES.has(state) || (prior !== null && !CARD_STATES.has(prior))) return fail();
  const result: JsonObject = { state };
  const strings: Record<string, string> = {
    id: 'id', name: 'name', triggerCondition: 'trigger_condition', action: 'action',
  };
  for (const [source, target] of Object.entries(strings)) {
    result[target] = requiredString(value, source, source === 'triggerCondition');
  }
  const nullable: Record<string, string> = {
    scope: 'scope', exceptionNotes: 'exception_notes', parentId: 'parent_id',
    failureReason: 'failure_reason', cascadeSourceCardId: 'cascade_source_card_id',
  };
  for (const [source, target] of Object.entries(nullable)) result[target] = nullableString(value, source);
  // Older frozen snapshots lack these rule-version/failure-source fields.
  for (const [source, target] of Object.entries({
    effectiveTriggerCondition: 'effective_trigger_condition', effectiveAction: 'effective_action',
    failureSourceCardId: 'failure_source_card_id',
  })) result[target] = source in value ? nullableString(value, source) : null;
  // v5 冻结快照带组链接三列；v4 的裸数组快照没有，回落 null。
  for (const [source, target] of Object.entries({
    groupId: 'group_id', parentGroupId: 'parent_group_id',
    cascadeSourceGroupId: 'cascade_source_group_id',
  })) result[target] = source in value ? nullableString(value, source) : null;
  result.cascade_prior_state = prior;
  result.is_in_tree = requiredBoolean(value, 'isInTree');
  result.maintenance_cycle_started = requiredBoolean(value, 'maintenanceCycleStarted');
  for (const [source, target] of Object.entries({
    successfulDays: 'successful_days', currentConsecutiveDays: 'current_consecutive_days',
    bestConsecutiveDays: 'best_consecutive_days',
  })) result[target] = integer(value, source);
  result.active_strengthening_level = 'activeStrengtheningLevel' in value
    ? nullableInteger(value, 'activeStrengtheningLevel', 1, 5) : null;
  // v4 冻结快照带卡片图标键；更早的快照没有这一项，回落 null。
  result.icon_key = 'iconKey' in value ? nullableTrimmedString(value, 'iconKey') : null;
  result.created_at = timestampField(value, 'createdAt');
  result.updated_at = timestampField(value, 'updatedAt');
  return result;
}

/**
 * A frozen group keeps structure and the stored tolerance only — the pure
 * container rule again, so a failure record never carries counters the
 * original tree could not have produced.
 */
function frozenGroup(value: JsonObject): JsonObject {
  const result: JsonObject = {
    id: requiredString(value, 'id'),
    name: requiredString(value, 'name'),
    icon_key: 'iconKey' in value ? nullableTrimmedString(value, 'iconKey') : null,
    allowed_failures: integer(value, 'allowedFailures'),
    created_at: timestampField(value, 'createdAt'),
    updated_at: timestampField(value, 'updatedAt'),
  };
  for (const [source, target] of Object.entries({
    parentCardId: 'parent_card_id', parentGroupId: 'parent_group_id',
  })) result[target] = source in value ? nullableString(value, source) : null;
  return result;
}

/**
 * v5 freezes {"cards": [...], "groups": [...]}. Historical backups written
 * before v5 carry a bare array of cards; those stay readable as cards with no
 * groups so an old event can still explain itself.
 */
function decodeFrozenTree(encoded: unknown): { cards: JsonObject[]; groups: JsonObject[] } {
  if (typeof encoded !== 'string') return fail();
  const tree: unknown = JSON.parse(encoded);
  if (Array.isArray(tree)) {
    if (!tree.every(object)) return fail();
    return { cards: tree.map(frozenCard), groups: [] };
  }
  if (!object(tree) || !Array.isArray(tree.cards) || !tree.cards.every(object)) return fail();
  const groups = tree.groups === undefined || tree.groups === null
    ? []
    : Array.isArray(tree.groups) && tree.groups.every(object) ? tree.groups : fail();
  return { cards: tree.cards.map(frozenCard), groups: groups.map(frozenGroup) };
}

function validateFrozenGroups(cards: JsonObject[], groups: JsonObject[]): void {
  const groupIds = new Set<string>();
  for (const group of groups) {
    const id = String(group.id);
    if (groupIds.has(id)) return fail();
    groupIds.add(id);
    if (typeof group.parent_card_id === 'string' && typeof group.parent_group_id === 'string') return fail();
  }
  for (const card of cards) {
    for (const link of ['group_id', 'parent_group_id', 'cascade_source_group_id']) {
      const value = card[link];
      if (typeof value === 'string' && !groupIds.has(value)) return fail();
    }
  }
  for (const group of groups) {
    const parentGroupId = group.parent_group_id;
    if (typeof parentGroupId === 'string' && !groupIds.has(parentGroupId)) return fail();
    const parentCardId = group.parent_card_id;
    if (typeof parentCardId === 'string' && !cards.some((card) => card.id === parentCardId)) return fail();
  }
}

/** Whitelist only persisted failure facts; never merge with today's tree. */
export function projectNationalFocusHistory(value: unknown): NationalFocusHistoryProjection {
  const raw = object(value) ? value : {};
  try {
    const metadata = projectMetadata(raw);
    if (metadata.status !== 'available') return { metadata, events: [] };
    if (!object(raw.tables)) return fail();
    const seen = new Set<string>();
    const events = recordArray(raw.tables, 'local_national_focus_failures').map((row): ProjectedNationalFocusFailure => {
      const id = requiredString(row, 'id');
      if (seen.has(id)) return fail();
      seen.add(id);
      const cause = requiredString(row, 'cause');
      if (!['missed_confirmation', 'active_extinguish'].includes(cause)) return fail();
      const review = 'review_disposition' in row ? requiredString(row, 'review_disposition') : 'accepted';
      if (!['accepted', 'pending_review'].includes(review)) return fail();
      const checkpoint = timestampField(row, 'checkpoint_at')!;
      const frozen = decodeFrozenTree(row.tree_snapshot);
      const cardId = requiredString(row, 'card_id');
      validateFrozenTree(frozen.cards, cardId);
      validateFrozenGroups(frozen.cards, frozen.groups);
      return {
        id, batch_id: requiredString(row, 'batch_id'), card_id: cardId,
        checkpoint_at: checkpoint,
        national_focus_date: new Date(Date.parse(checkpoint) + 4 * 3_600_000).toISOString().slice(0, 10),
        cause, failure_reason: nullableString(row, 'failure_reason'),
        shared_explanation: nullableString(row, 'shared_explanation'),
        review_disposition: review, cards: frozen.cards, groups: frozen.groups,
      };
    });
    events.sort((a, b) => Date.parse(a.checkpoint_at) - Date.parse(b.checkpoint_at)
      || compareCodePoints(a.id, b.id));
    return { metadata, events };
  } catch {
    return { metadata: safeUnsupportedMetadata(raw), events: [] };
  }
}

/**
 * 卡片编辑历史投影。
 *
 * 每行都来自 `local_national_focus_card_edits`：一条只读的、由 App 或 MCP 写入
 * 的实质改动记录。这里额外算出 `action_length_delta` 这类容易被忽略的信号——
 * 同一个动作越写越短通常意味着用户在收缩承诺，而界面上看不出来。
 */
export interface ProjectedNationalFocusCardEdit extends JsonObject {
  id: string;
  card_id: string;
  edited_at: string;
  source: string;
  operation: string;
  name: string;
  action: string;
  exception_notes: string | null;
  active_strengthening_level: number | null;
  strengthening_levels: JsonObject[];
  changed_fields: string[];
  action_length: number;
}

export interface NationalFocusCardEditProjection {
  metadata: NationalFocusMetadata;
  edits: ProjectedNationalFocusCardEdit[];
  nextCursor: string | null;
}

export function projectNationalFocusCardEdits(
  value: unknown,
): NationalFocusCardEditProjection {
  const raw = object(value) ? value : {};
  try {
    const metadata = projectMetadata(raw);
    if (metadata.status !== 'available') {
      return { metadata, edits: [], nextCursor: null };
    }
    const rows = Array.isArray(raw.card_edits) ? raw.card_edits : [];
    const edits = rows.map((row): ProjectedNationalFocusCardEdit => {
      if (!object(row)) throw new Error('malformed edit row');
      const editedAtRaw = row.edited_at;
      if (typeof editedAtRaw !== 'number' || !Number.isFinite(editedAtRaw)) {
        throw new Error('malformed edit timestamp');
      }
      // 线上存的是 epoch 秒（handler 传 Math.floor(now()/1000)，迁移里也用
      // to_timestamp(...::double precision)），而 new Date() 要毫秒。不做换算
      // 会把每条历史都投影到 1970 年。用 1e11 作分界：毫秒时间戳已远大于它，
      // 秒时间戳要等到公元 5138 年才会越过。
      const editedAtMs = editedAtRaw > 1e11 ? editedAtRaw : editedAtRaw * 1000;
      const operation = requiredString(row, 'operation');
      if (![
        'create_card', 'edit_card', 'rename_card',
        'edit_strengthening_level', 'select_strengthening_level',
      ].includes(operation)) {
        throw new Error('unknown edit operation');
      }
      const source = requiredString(row, 'source');
      if (source !== 'app' && source !== 'mcp') {
        throw new Error('unknown edit source');
      }
      const action = requiredString(row, 'action');
      const activeLevel = row.active_strengthening_level;
      const decodedChanged = decodeJsonArray(row.changed_fields_json);
      return {
        id: requiredString(row, 'id'),
        card_id: requiredString(row, 'card_id'),
        edited_at: new Date(editedAtMs).toISOString(),
        source,
        operation,
        name: requiredString(row, 'name'),
        action,
        exception_notes: nullableString(row, 'exception_notes'),
        active_strengthening_level:
          typeof activeLevel === 'number' ? activeLevel : null,
        strengthening_levels: decodeJsonArray(row.strengthening_levels_json),
        changed_fields: decodedChanged.map((item) => String(item)),
        action_length: Array.from(action).length,
      };
    });
    const cursor = typeof raw.next_cursor === 'string' && raw.next_cursor !== ''
      ? raw.next_cursor
      : null;
    return { metadata, edits, nextCursor: cursor };
  } catch {
    return { metadata: safeUnsupportedMetadata(raw), edits: [], nextCursor: null };
  }
}

/**
 * 解析一个以 JSON 文本存放的数组列。
 *
 * 客户端把这两个字段写成 TEXT 列里的 JSON，读回时可能是字符串，也可能在
 * 老数据里已经是数组；两种都接受，畸形一律当成空数组，不让一条坏行把整页
 * 历史变成不可读。
 */
function decodeJsonArray(value: unknown): unknown[] {
  if (Array.isArray(value)) return value;
  if (typeof value !== 'string' || value.trim() === '') return [];
  try {
    const parsed = JSON.parse(value);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}
