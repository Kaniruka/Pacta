/**
 * Focused National Focus MCP tool execution handlers (metadata, tree/library/card
 * reads, failure history pagination, card edit history, and constrained writes).
 */
import { cardEditRowsFromDiff } from './card_edits.ts';
import {
  BATCH_MUTATE_TOOL,
  CARD_TOOL,
  CREATE_CARD_TOOL,
  CREATE_GROUP_TOOL,
  DISBAND_GROUP_TOOL,
  FAILURE_TOOL,
  HISTORY_TOOL,
  LIBRARY_TOOL,
  LIST_CARD_EDITS_TOOL,
  METADATA_TOOL,
  MOVE_CARD_TOOL,
  SET_CARD_DELETED_TOOL,
  SET_GROUP_MEMBERS_TOOL,
  SKILL_GUIDANCE,
  TREE_TOOL,
  UPDATE_CARD_TOOL,
  UPDATE_GROUP_TOOL,
  WRITE_TOOL_NAMES,
} from './mcp_catalog.ts';
import {
  isObject,
  READWRITE_SCOPE,
  StoreError,
  type JsonObject,
  type Store,
  type ToolDispatchResult,
} from './mcp_types.ts';
import {
  applyBatchMutations,
  applyCreateCard,
  applyCreateGroup,
  applyDisbandGroup,
  applyMoveCard,
  applySetCardDeleted,
  applySetGroupMembers,
  applyUpdateCard,
  applyUpdateGroup,
  MutationError,
  type MutationOutcome,
} from './mutations.ts';
import {
  nationalFocusDateBounds,
  projectNationalFocusCardEdits,
  projectNationalFocusHistory,
  projectNationalFocusMetadata,
  projectNationalFocusSnapshot,
  summarizeFailureEvent,
} from './projection.ts';

export interface NationalFocusToolContext {
  readonly store: Store;
  readonly tokenHash: string;
  readonly requiredScope: string;
  readonly metadata: unknown;
  readonly now: () => Date;
  readonly newCardId: () => string;
  readonly newGroupId: () => string;
}

const CARD_EDIT_FIELDS = [
  'name',
  'action',
  'exception_notes',
  'icon_key',
  'strengthening_levels',
  'active_strengthening_level',
] as const;

const SINGLE_WRITE_ALLOWED_KEYS: Record<string, ReadonlySet<string>> = {
  [CREATE_CARD_TOOL.name]: new Set(['expected_revision', ...CARD_EDIT_FIELDS]),
  [UPDATE_CARD_TOOL.name]: new Set(['expected_revision', 'card_id', ...CARD_EDIT_FIELDS]),
  [MOVE_CARD_TOOL.name]: new Set(['expected_revision', 'card_id', 'is_in_tree', 'parent_id', 'parent_group_id']),
  [SET_CARD_DELETED_TOOL.name]: new Set(['expected_revision', 'card_id', 'deleted']),
  [CREATE_GROUP_TOOL.name]: new Set([
    'expected_revision',
    'name',
    'icon_key',
    'allowed_failures',
    'parent_card_id',
    'parent_group_id',
    'member_card_ids',
  ]),
  [UPDATE_GROUP_TOOL.name]: new Set([
    'expected_revision',
    'group_id',
    'name',
    'icon_key',
    'allowed_failures',
    'parent_card_id',
    'parent_group_id',
    'clear_parent',
  ]),
  [SET_GROUP_MEMBERS_TOOL.name]: new Set(['expected_revision', 'group_id', 'member_card_ids']),
  [DISBAND_GROUP_TOOL.name]: new Set(['expected_revision', 'group_id']),
};

const BATCH_OP_ALLOWED_KEYS: Record<string, ReadonlySet<string>> = {
  create: new Set(['op', 'temp_id', ...CARD_EDIT_FIELDS]),
  update: new Set(['op', 'card_id', ...CARD_EDIT_FIELDS]),
  move: new Set(['op', 'card_id', 'is_in_tree', 'parent_id', 'parent_group_id']),
  set_deleted: new Set(['op', 'card_id', 'deleted']),
  create_group: new Set([
    'op',
    'temp_id',
    'name',
    'icon_key',
    'allowed_failures',
    'parent_card_id',
    'parent_group_id',
    'member_card_ids',
  ]),
  update_group: new Set([
    'op',
    'group_id',
    'name',
    'icon_key',
    'allowed_failures',
    'parent_card_id',
    'parent_group_id',
    'clear_parent',
  ]),
  set_group_members: new Set(['op', 'group_id', 'member_card_ids']),
  disband_group: new Set(['op', 'group_id']),
};

const BATCH_TOP_KEYS = new Set(['expected_revision', 'operations', 'summary']);
const CARD_EDIT_QUERY_KEYS = new Set(['card_id', 'since', 'until', 'limit', 'cursor', 'expected_revision']);

const WRITE_REMINDER =
  'Cloud snapshot updated with automatic backup. Manually download in Pacta App to apply to a device.';

const HISTORY_LIMITATIONS =
  'Only uploaded failure events are available; historical omissions are possible. Cumulative successful days are not daily success logs or a complete audit timeline. Frozen trees and original reasons are separate from editable batch reflections.';

const CARD_EDITS_LIMITATIONS =
  'Edit history is capped at the 50 most recent entries per card and only exists once the device uploaded a schema version 6 snapshot. It records substantive field changes; icon-only edits are not recorded. Use it to infer friction, not as a complete audit log.';

const okResult = (value: unknown): ToolDispatchResult => ({ kind: 'tool_result', value, isError: false });
const errResult = (value: unknown): ToolDispatchResult => ({ kind: 'tool_result', value, isError: true });
const invalidParams = (message: string): ToolDispatchResult => ({ kind: 'invalid_params', message });

async function auditRead(
  ctx: NationalFocusToolContext,
  toolName: string,
  summary: string,
  rev: unknown,
): Promise<void> {
  try {
    await ctx.store.rpc('record_national_focus_mcp_audit', {
      p_token_hash: ctx.tokenHash,
      p_tool_name: toolName,
      p_action_kind: 'read',
      p_summary: summary,
      p_snapshot_revision: typeof rev === 'number' && Number.isSafeInteger(rev) ? rev : null,
    });
  } catch {
    // Best-effort read audit never masks successful reads.
  }
}

function validateWriteArgs(name: string, args: JsonObject): string | null {
  if (name === BATCH_MUTATE_TOOL.name) {
    if (
      Object.keys(args).some((k) => !BATCH_TOP_KEYS.has(k))
      || !Array.isArray(args.operations)
      || args.operations.length === 0
      || args.operations.length > 40
      || (args.summary !== undefined
        && (typeof args.summary !== 'string' || !args.summary.trim() || args.summary.length > 200))
    ) {
      return 'Invalid or forbidden batch write arguments';
    }
    for (const rawOp of args.operations) {
      if (!isObject(rawOp) || typeof rawOp.op !== 'string' || !(rawOp.op in BATCH_OP_ALLOWED_KEYS)) {
        return 'Invalid or forbidden batch operation';
      }
      const allowedOpKeys = BATCH_OP_ALLOWED_KEYS[rawOp.op];
      if (Object.keys(rawOp).some((k) => !allowedOpKeys.has(k))) {
        return 'Invalid or forbidden batch operation field';
      }
    }
  } else {
    const allowed = SINGLE_WRITE_ALLOWED_KEYS[name];
    if (!allowed || Object.keys(args).some((k) => !allowed.has(k))) {
      return 'Invalid or forbidden write arguments';
    }
  }
  if (!Number.isSafeInteger(args.expected_revision) || Number(args.expected_revision) < 1) {
    return 'expected_revision is required for write tools';
  }
  return null;
}

async function handleWriteTool(
  ctx: NationalFocusToolContext,
  name: string,
  args: JsonObject,
): Promise<ToolDispatchResult> {
  const argError = validateWriteArgs(name, args);
  if (argError !== null) return invalidParams(argError);

  const grantInfo = (await ctx.store.rpc('verify_national_focus_mcp_grant', {
    p_token_hash: ctx.tokenHash,
    p_required_scope: READWRITE_SCOPE,
  })) as JsonObject;
  const ownerId = String(grantInfo.user_id ?? '');
  if (!ownerId) throw new StoreError('28000');

  const raw = (await ctx.store.rpc('read_national_focus_mcp_snapshot', {
    p_token_hash: ctx.tokenHash,
    p_expected_revision: args.expected_revision,
  })) as JsonObject;
  const currentMeta = projectNationalFocusMetadata(raw);
  if (currentMeta.status !== 'available') {
    return errResult({
      metadata: currentMeta,
      error: {
        code: currentMeta.status,
        recovery: 'Ensure a v5 Cloud Data Snapshot is uploaded in Pacta App before writing.',
      },
    });
  }
  if (currentMeta.revision !== args.expected_revision) {
    return errResult({
      metadata: currentMeta,
      error: {
        code: 'snapshot_changed',
        recovery: 'Read metadata again and retry against the new revision.',
      },
    });
  }

  const rawTables = raw.tables as JsonObject;
  const nowEpoch = Math.floor(ctx.now().getTime() / 1000);

  if (name === BATCH_MUTATE_TOOL.name) {
    const batchOutcome = applyBatchMutations(
      rawTables,
      ownerId,
      args.operations,
      args.summary,
      nowEpoch,
      ctx.newCardId,
      ctx.newGroupId,
    );
    const updatedMetaRaw = await ctx.store.rpc('write_national_focus_mcp_snapshot', {
      p_token_hash: ctx.tokenHash,
      p_expected_revision: args.expected_revision,
      p_cards: batchOutcome.cards,
      p_groups: batchOutcome.groups,
      p_strengthening_levels: batchOutcome.strengtheningLevels,
      p_tool_name: name,
      p_summary: batchOutcome.summary,
      p_card_edits: cardEditRowsFromDiff(
        rawTables.local_national_focus_cards,
        batchOutcome.cards,
        ownerId,
        nowEpoch,
      ),
    });
    const updatedMeta = projectNationalFocusMetadata(updatedMetaRaw);
    const projected = projectNationalFocusSnapshot({
      ...updatedMeta,
      tables: {
        local_national_focus_cards: batchOutcome.cards,
        local_national_focus_groups: batchOutcome.groups,
        local_national_focus_strengthening_levels: batchOutcome.strengtheningLevels,
        local_national_focus_maintenance: rawTables.local_national_focus_maintenance ?? [],
      },
    });
    const mutatedSet = new Set(batchOutcome.mutatedCardIds);
    const mutatedGroupSet = new Set(batchOutcome.mutatedGroupIds);
    return okResult({
      metadata: updatedMeta,
      operations_applied: batchOutcome.operationsApplied,
      created_card_ids: batchOutcome.createdCardIds,
      created_group_ids: batchOutcome.createdGroupIds,
      created_temp_ids: batchOutcome.createdTempIds,
      mutated_card_ids: batchOutcome.mutatedCardIds,
      mutated_group_ids: batchOutcome.mutatedGroupIds,
      cards: projected.cards.filter((c) => mutatedSet.has(c.id)),
      groups: projected.groups.filter((g) => mutatedGroupSet.has(g.id)),
      summary: batchOutcome.summary,
      reminder: WRITE_REMINDER,
    });
  }

  const groupContext = { ownerId, nowEpoch, newGroupId: ctx.newGroupId };
  let outcome: MutationOutcome;
  if (name === CREATE_CARD_TOOL.name) {
    outcome = applyCreateCard(rawTables, ownerId, args, nowEpoch, ctx.newCardId);
  } else if (name === UPDATE_CARD_TOOL.name) {
    outcome = applyUpdateCard(rawTables, ownerId, args, nowEpoch);
  } else if (name === MOVE_CARD_TOOL.name) {
    outcome = applyMoveCard(rawTables, args, nowEpoch);
  } else if (name === SET_CARD_DELETED_TOOL.name) {
    outcome = applySetCardDeleted(rawTables, args, nowEpoch);
  } else if (name === CREATE_GROUP_TOOL.name) {
    outcome = applyCreateGroup(rawTables, groupContext, args);
  } else if (name === UPDATE_GROUP_TOOL.name) {
    outcome = applyUpdateGroup(rawTables, groupContext, args);
  } else if (name === SET_GROUP_MEMBERS_TOOL.name) {
    outcome = applySetGroupMembers(rawTables, groupContext, args);
  } else {
    outcome = applyDisbandGroup(rawTables, groupContext, args);
  }

  const updatedMetaRaw = await ctx.store.rpc('write_national_focus_mcp_snapshot', {
    p_token_hash: ctx.tokenHash,
    p_expected_revision: args.expected_revision,
    p_cards: outcome.cards,
    p_groups: outcome.groups,
    p_strengthening_levels: outcome.strengtheningLevels,
    p_tool_name: name,
    p_summary: outcome.summary,
    p_card_edits: cardEditRowsFromDiff(
      rawTables.local_national_focus_cards,
      outcome.cards,
      ownerId,
      nowEpoch,
    ),
  });
  const updatedMeta = projectNationalFocusMetadata(updatedMetaRaw);
  const projected = projectNationalFocusSnapshot({
    ...updatedMeta,
    tables: {
      local_national_focus_cards: outcome.cards,
      local_national_focus_groups: outcome.groups,
      local_national_focus_strengthening_levels: outcome.strengtheningLevels,
      local_national_focus_maintenance: rawTables.local_national_focus_maintenance ?? [],
    },
  });
  if (outcome.mutatedGroupId !== null) {
    const mutatedGroup = projected.groups.find((g) => g.id === outcome.mutatedGroupId) ?? null;
    const memberSet = new Set(outcome.affectedCardIds);
    return okResult({
      metadata: updatedMeta,
      group: mutatedGroup,
      members: projected.cards.filter((c) => memberSet.has(c.id)),
      summary: outcome.summary,
      reminder: WRITE_REMINDER,
    });
  }
  const mutatedCard = projected.cards.find((c) => c.id === outcome.mutatedCardId) ?? null;
  const affectedSet = new Set(outcome.affectedCardIds);
  return okResult({
    metadata: updatedMeta,
    card: mutatedCard,
    ...(outcome.affectedCardIds.length > 1
      ? { cards: projected.cards.filter((c) => affectedSet.has(c.id)) }
      : {}),
    summary: outcome.summary,
    reminder: WRITE_REMINDER,
  });
}

async function handleListCardEdits(
  ctx: NationalFocusToolContext,
  args: JsonObject,
): Promise<ToolDispatchResult> {
  const limit = args.limit === undefined ? 20 : args.limit;
  if (
    Object.keys(args).some((key) => !CARD_EDIT_QUERY_KEYS.has(key))
    || (args.card_id !== undefined
      && (typeof args.card_id !== 'string' || !args.card_id.trim() || args.card_id.length > 200))
    || (args.since !== undefined && typeof args.since !== 'string')
    || (args.until !== undefined && typeof args.until !== 'string')
    || !Number.isSafeInteger(limit)
    || Number(limit) < 1
    || Number(limit) > 100
    || (args.cursor !== undefined && typeof args.cursor !== 'string')
    || (args.expected_revision !== undefined
      && (!Number.isSafeInteger(args.expected_revision) || Number(args.expected_revision) < 1))
  ) {
    return invalidParams('Invalid tool arguments');
  }
  const rawEdits = await ctx.store.rpc('read_national_focus_mcp_card_edits_snapshot', {
    p_token_hash: ctx.tokenHash,
    ...(args.card_id === undefined ? {} : { p_card_id: args.card_id }),
    ...(args.since === undefined ? {} : { p_since: args.since }),
    ...(args.until === undefined ? {} : { p_until: args.until }),
    p_limit: limit,
    ...(args.cursor === undefined ? {} : { p_cursor: args.cursor }),
    ...(args.expected_revision === undefined ? {} : { p_expected_revision: args.expected_revision }),
  });
  const edits = projectNationalFocusCardEdits(rawEdits);
  if (args.expected_revision !== undefined && edits.metadata.revision !== args.expected_revision) {
    return errResult({
      metadata: edits.metadata,
      error: {
        code: 'snapshot_changed',
        recovery: 'Read metadata again and restart the edit history query.',
      },
    });
  }
  await auditRead(
    ctx,
    LIST_CARD_EDITS_TOOL.name,
    args.card_id === undefined ? '读取国策卡编辑历史' : '读取国策卡编辑历史 ' + String(args.card_id),
    edits.metadata.revision,
  );
  return okResult({
    metadata: edits.metadata,
    card_edits: edits.edits,
    next_cursor: edits.nextCursor,
    truncated: edits.nextCursor !== null,
    limitations: CARD_EDITS_LIMITATIONS,
  });
}

function decodeHistoryCursor(
  rawCursor: string,
  expected: {
    revision: unknown;
    start_date: unknown;
    end_date: unknown;
    limit: unknown;
    include_tree_snapshot: boolean;
  },
): { ok: true; afterEventId: string } | { ok: false; message: string } {
  try {
    const cursor = JSON.parse(
      new TextDecoder('utf-8', { fatal: true }).decode(
        Uint8Array.from(
          atob(rawCursor.replace(/-/g, '+').replace(/_/g, '/')),
          (c) => c.charCodeAt(0),
        ),
      ),
    );
    if (
      !isObject(cursor)
      || cursor.revision !== expected.revision
      || cursor.start_date !== expected.start_date
      || cursor.end_date !== expected.end_date
      || cursor.limit !== expected.limit
      || (cursor.include_tree_snapshot ?? false) !== expected.include_tree_snapshot
      || typeof cursor.after_event_id !== 'string'
    ) {
      return { ok: false, message: 'Cursor does not match query or revision' };
    }
    return { ok: true, afterEventId: cursor.after_event_id };
  } catch {
    return { ok: false, message: 'Invalid cursor' };
  }
}

function encodeHistoryCursor(payload: JsonObject): string {
  return btoa(String.fromCharCode(...new TextEncoder().encode(JSON.stringify(payload))))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
}

async function handleHistoryTool(
  ctx: NationalFocusToolContext,
  name: string,
  args: JsonObject,
): Promise<ToolDispatchResult> {
  const detail = name === FAILURE_TOOL.name;
  const includeTreeSnapshot = args.include_tree_snapshot === true;
  const limit = args.limit === undefined ? 30 : args.limit;
  const bounds = detail
    ? null
    : nationalFocusDateBounds(args.start_date as string, args.end_date as string);
  if (
    (detail
      && (typeof args.event_id !== 'string'
        || !args.event_id.trim()
        || args.event_id.length > 200
        || args.expected_revision === undefined))
    || (!detail
      && (!bounds
        || !Number.isSafeInteger(limit)
        || Number(limit) < 1
        || Number(limit) > 100
        || (args.include_tree_snapshot !== undefined && typeof args.include_tree_snapshot !== 'boolean')))
    || (args.cursor !== undefined
      && (typeof args.cursor !== 'string'
        || !args.cursor
        || args.cursor.length > 4096
        || args.expected_revision === undefined))
  ) {
    return invalidParams('Invalid history arguments');
  }

  let after: string | null = null;
  if (args.cursor !== undefined) {
    const decoded = decodeHistoryCursor(args.cursor as string, {
      revision: args.expected_revision,
      start_date: args.start_date,
      end_date: args.end_date,
      limit,
      include_tree_snapshot: includeTreeSnapshot,
    });
    if (!decoded.ok) return invalidParams(decoded.message);
    after = decoded.afterEventId;
  }

  const rawHistory = await ctx.store.rpc('read_national_focus_mcp_history_snapshot', {
    p_token_hash: ctx.tokenHash,
    ...(args.expected_revision === undefined ? {} : { p_expected_revision: args.expected_revision }),
  });
  const history = projectNationalFocusHistory(rawHistory);
  if (args.expected_revision !== undefined && history.metadata.revision !== args.expected_revision) {
    return errResult({
      metadata: history.metadata,
      error: {
        code: 'snapshot_changed',
        recovery: 'Read metadata again and restart history queries.',
      },
    });
  }

  if (detail) {
    const found = history.events.find((item) => item.id === args.event_id) ?? null;
    const event = found === null
      ? null
      : { ...found, tree_snapshot: found.cards, tree_groups: found.groups };
    await auditRead(ctx, name, `读取失败事件 ${String(args.event_id)}`, history.metadata.revision);
    const missing = history.metadata.status === 'available' && !event;
    return {
      kind: 'tool_result',
      isError: missing,
      value: {
        metadata: history.metadata,
        event,
        limitations: HISTORY_LIMITATIONS,
        ...(missing
          ? {
              error: {
                code: 'failure_not_found',
                recovery: 'List failures at this revision and use a returned event id.',
              },
            }
          : {}),
      },
    };
  }

  const events = history.events.filter(
    (item) => Date.parse(item.checkpoint_at) >= bounds!.start_at && Date.parse(item.checkpoint_at) < bounds!.end_before,
  );
  const offset = after === null ? 0 : events.findIndex((item) => item.id === after) + 1;
  if (after !== null && offset === 0) return invalidParams('Cursor event is outside this query');
  const page = events.slice(offset, offset + Number(limit));
  const truncated = offset + page.length < events.length;
  const nextCursor = truncated
    ? encodeHistoryCursor({
        revision: history.metadata.revision,
        start_date: args.start_date,
        end_date: args.end_date,
        limit,
        include_tree_snapshot: includeTreeSnapshot,
        after_event_id: page.at(-1)!.id,
      })
    : null;
  await auditRead(
    ctx,
    name,
    `查询失败记录（${args.start_date} 至 ${args.end_date}）`,
    history.metadata.revision,
  );
  return okResult({
    metadata: history.metadata,
    events: includeTreeSnapshot
      ? page.map((item) => ({
          ...item,
          tree_snapshot: item.cards,
          tree_groups: item.groups,
        }))
      : page.map(summarizeFailureEvent),
    limitations: HISTORY_LIMITATIONS,
    coverage: {
      start_date: args.start_date,
      end_date: args.end_date,
      start_at: new Date(bounds!.start_at).toISOString(),
      end_before: new Date(bounds!.end_before).toISOString(),
      timezone: 'UTC+08:00',
      checkpoint: '04:00',
      ordering: 'checkpoint_at ASC, id ASC (code-point)',
    },
    next_cursor: nextCursor,
    truncated,
  });
}

async function handleReadTool(
  ctx: NationalFocusToolContext,
  name: string,
  args: JsonObject,
): Promise<ToolDispatchResult> {
  const isHistory = name === HISTORY_TOOL.name || name === FAILURE_TOOL.name;
  const allowedKeys =
    name === HISTORY_TOOL.name
      ? new Set(['start_date', 'end_date', 'limit', 'cursor', 'include_tree_snapshot', 'expected_revision'])
      : name === FAILURE_TOOL.name
        ? new Set(['event_id', 'expected_revision'])
        : name === CARD_TOOL.name
          ? new Set(['card_id', 'expected_revision'])
          : new Set(['expected_revision']);

  if (
    Object.keys(args).some((k) => !allowedKeys.has(k))
    || (args.expected_revision !== undefined
      && (!Number.isSafeInteger(args.expected_revision) || Number(args.expected_revision) < 1))
    || (name === CARD_TOOL.name
      && (typeof args.card_id !== 'string'
        || !args.card_id.trim()
        || args.card_id.length > 200
        || !Number.isSafeInteger(args.expected_revision)
        || Number(args.expected_revision) < 1))
  ) {
    return invalidParams('Invalid tool arguments');
  }

  if (name === METADATA_TOOL.name) {
    let value = ctx.metadata;
    if (args.expected_revision !== undefined) {
      value = await ctx.store.rpc('read_national_focus_mcp_metadata', {
        p_token_hash: ctx.tokenHash,
        p_expected_revision: args.expected_revision,
        p_required_scope: ctx.requiredScope,
      });
    }
    const projectedMeta = projectNationalFocusMetadata(value);
    await auditRead(ctx, name, '读取云端快照元数据', projectedMeta.revision);
    return okResult(projectedMeta);
  }

  if (isHistory) {
    return handleHistoryTool(ctx, name, args);
  }

  const raw = await ctx.store.rpc('read_national_focus_mcp_snapshot', {
    p_token_hash: ctx.tokenHash,
    ...(args.expected_revision === undefined ? {} : { p_expected_revision: args.expected_revision }),
  });
  const projected = projectNationalFocusSnapshot(raw);
  if (args.expected_revision !== undefined && projected.metadata.revision !== args.expected_revision) {
    return errResult({
      metadata: projectNationalFocusMetadata(ctx.metadata),
      error: {
        code: 'snapshot_changed',
        recovery: 'Read metadata again and restart analysis against the new revision.',
      },
    });
  }
  if (name === TREE_TOOL.name) {
    await auditRead(ctx, name, '读取国策树', projected.metadata.revision);
    return okResult({
      metadata: projected.metadata,
      cards: projected.cards.filter((card) => card.is_in_tree),
      groups: projected.groups,
      maintenance: projected.maintenance,
      skill_guidance: SKILL_GUIDANCE,
    });
  }
  if (name === LIBRARY_TOOL.name) {
    await auditRead(ctx, name, '读取国策卡片库', projected.metadata.revision);
    return okResult({
      metadata: projected.metadata,
      cards: projected.cards.filter((card) => !card.is_in_tree),
      maintenance: projected.maintenance,
      skill_guidance: SKILL_GUIDANCE,
    });
  }
  const card = projected.cards.find((item) => item.id === args.card_id) ?? null;
  await auditRead(ctx, name, `读取国策卡 ${String(args.card_id)}`, projected.metadata.revision);
  if (projected.metadata.status !== 'available' || card) {
    return okResult({
      metadata: projected.metadata,
      card,
      maintenance: projected.maintenance,
    });
  }
  return errResult({
    metadata: projected.metadata,
    card: null,
    maintenance: projected.maintenance,
    error: {
      code: 'card_not_found',
      recovery: 'Check card_id, then read the current tree or library at this revision.',
    },
  });
}

export async function dispatchNationalFocusTool(
  ctx: NationalFocusToolContext,
  name: string,
  args: JsonObject,
): Promise<ToolDispatchResult> {
  try {
    if (WRITE_TOOL_NAMES.has(name)) {
      return await handleWriteTool(ctx, name, args);
    }
    if (name === LIST_CARD_EDITS_TOOL.name) {
      return await handleListCardEdits(ctx, args);
    }
    return await handleReadTool(ctx, name, args);
  } catch (e) {
    if (e instanceof MutationError) {
      return errResult({
        metadata: projectNationalFocusMetadata(ctx.metadata),
        error: { code: e.code, message: e.message },
      });
    }
    if (e instanceof StoreError && e.code === 'PT409') {
      return errResult({
        metadata: projectNationalFocusMetadata(ctx.metadata),
        error: {
          code: 'snapshot_changed',
          recovery: 'Read metadata again and restart analysis against the new revision.',
        },
      });
    }
    throw e;
  }
}
