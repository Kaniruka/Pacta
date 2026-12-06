// No external runtime dependencies: this public boundary is tested as HTTP.
import {
  projectNationalFocusMetadata,
  projectNationalFocusSnapshot,
  projectNationalFocusHistory,
  projectNationalFocusCardEdits,
  nationalFocusDateBounds,
  summarizeFailureEvent,
} from './projection.ts';
import { cardEditRowsFromDiff } from './card_edits.ts';
import {
  applyCreateCard,
  applyUpdateCard,
  applyMoveCard,
  applySetCardDeleted,
  applyCreateGroup,
  applyUpdateGroup,
  applySetGroupMembers,
  applyDisbandGroup,
  applyBatchMutations,
  MutationError,
} from './mutations.ts';
import { NATIONAL_FOCUS_LUCIDE_ICONS, SUPPORTED_ICON_PREFIXES } from './icons.ts';
import { BUNDLED_SKILLS } from './skills_bundle.ts';

export const READONLY_SCOPE = 'national_focus:read';
export const READWRITE_SCOPE = 'national_focus:readwrite';

export type McpEndpointMode = 'readonly' | 'readwrite';
export type MemoryAccess = 'none' | 'read' | 'readwrite';

export interface Store {
  rpc(name: string, args: Record<string, unknown>): Promise<unknown>;
}

export interface Config {
  issuer: string;
  store: Store;
  now?: () => Date;
  newCardId?: () => string;
  newGroupId?: () => string;
}

export class StoreError extends Error {
  code: string;
  constructor(code: string) {
    super('Service operation failed');
    this.code = code;
  }
}

const object = (v: unknown): v is Record<string, unknown> =>
  v !== null && typeof v === 'object' && !Array.isArray(v);

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function hash(value: string): Promise<string> {
  return Array.from(
    new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value))),
    (v) => v.toString(16).padStart(2, '0'),
  ).join('');
}

const metadataTool = {
  name: 'get_snapshot_metadata',
  description:
    'Read metadata of your latest cloud upload. Does not upload, settle, or read National Focus content.',
  inputSchema: {
    type: 'object',
    properties: { expected_revision: { type: 'integer', minimum: 1 } },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const treeTool = {
  name: 'get_national_focus_tree',
  description:
    'Read every current National Focus Tree card with stable ids, parent relations (parent_id / group_id / parent_group_id), rules, strengthening levels, custom icon keys (icon_key), state, streaks and internalization progress, plus every National Focus group with its derived lit/pending/extinguished state, member_card_ids, min_required_count and tolerance. For design or structural review, load better-national-focus SKILL.md first via get_skill(name: "better-national-focus"), then fetch needed references on demand.',
  inputSchema: {
    type: 'object',
    properties: { expected_revision: { type: 'integer', minimum: 1 } },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const libraryTool = {
  name: 'get_national_focus_library',
  description:
    'Read every current independent National Focus Library card with stable ids, rules, strengthening levels, custom icon keys (icon_key), state, streaks and internalization progress. Load better-national-focus SKILL.md first via get_skill(name: "better-national-focus") before designing or reorganizing cards.',
  inputSchema: {
    type: 'object',
    properties: { expected_revision: { type: 'integer', minimum: 1 } },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const cardTool = {
  name: 'get_national_focus_card',
  description:
    'Read one current National Focus card by stable card_id at expected_revision.',
  inputSchema: {
    type: 'object',
    properties: {
      card_id: { type: 'string', minLength: 1, maxLength: 200 },
      expected_revision: { type: 'integer', minimum: 1 },
    },
    required: ['card_id', 'expected_revision'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const historyTool = {
  name: 'list_national_focus_failures',
  description:
    'Read independent failure event summaries from the latest cloud upload (omits frozen tree_snapshot by default; use get_national_focus_failure for full frozen trees or pass include_tree_snapshot: true). Dates are inclusive YYYY-MM-DD National Focus days beginning at 04:00 UTC+08:00; maximum 366 days, limit 1–100 (default 30).',
  inputSchema: {
    type: 'object',
    properties: {
      start_date: { type: 'string', format: 'date' },
      end_date: { type: 'string', format: 'date' },
      limit: { type: 'integer', minimum: 1, maximum: 100 },
      cursor: { type: 'string', maxLength: 4096 },
      include_tree_snapshot: { type: 'boolean' },
      expected_revision: { type: 'integer', minimum: 1 },
    },
    required: ['start_date', 'end_date'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const failureTool = {
  name: 'get_national_focus_failure',
  description:
    'Read one independent failure event by stable event_id at expected_revision, including the immutable frozen tree snapshot (frozen cards plus frozen groups), original reason, and editable shared reflection.',
  inputSchema: {
    type: 'object',
    properties: {
      event_id: { type: 'string', minLength: 1, maxLength: 200 },
      expected_revision: { type: 'integer', minimum: 1 },
    },
    required: ['event_id', 'expected_revision'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const listCardEditsTool = {
  name: 'list_national_focus_card_edits',
  description:
    'Read the hidden edit history of National Focus cards: every substantive create/rename/edit/strengthening change, newest first. Use it before proposing substantive changes to guess where the user\'s friction is (which fields they keep rewriting, how actions shrink over time) instead of asking them to restate it. Omit card_id to read across the whole library. Paginate with the returned next_cursor; limit 1–100 (default 20).',
  inputSchema: {
    type: 'object',
    properties: {
      card_id: { type: 'string', minLength: 1, maxLength: 200 },
      since: { type: 'string', format: 'date-time' },
      until: { type: 'string', format: 'date-time' },
      limit: { type: 'integer', minimum: 1, maximum: 100 },
      cursor: { type: 'string', maxLength: 4096 },
      expected_revision: { type: 'integer', minimum: 1 },
    },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const listSkillsTool = {
  name: 'list_skills',
  description:
    'List built-in Pacta skills (including better-national-focus) and their reference paths.',
  inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const getSkillTool = {
  name: 'get_skill',
  description:
    'Read a built-in skill SKILL.md, a specific reference file, or the skill together with all references (include_references: true).',
  inputSchema: {
    type: 'object',
    properties: {
      name: { type: 'string', minLength: 1, maxLength: 100 },
      reference: { type: 'string', minLength: 1, maxLength: 200 },
      include_references: { type: 'boolean' },
    },
    required: ['name'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const listIconsTool = {
  name: 'list_national_focus_icons',
  description:
    'List built-in offline icon keys (53 curated lucide: keys with Chinese labels and categories) and supported icon prefixes (lucide:, tabler:, material:, cupertino:) for icon_key.',
  inputSchema: {
    type: 'object',
    properties: {
      category: { type: 'string', minLength: 1, maxLength: 40 },
    },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const strengtheningLevelSchema = {
  type: 'object',
  properties: {
    level_number: { type: 'integer', minimum: 1, maximum: 5 },
    action_override: { type: ['string', 'null'] },
    trigger_condition_override: { type: ['string', 'null'] },
  },
  required: ['level_number'],
  additionalProperties: false,
};

const createCardTool = {
  name: 'create_national_focus_card',
  description:
    'Create a new National Focus card in the Library (extinguished, zeroed counters) with CAS expected_revision and automatic cloud backup. Align drafts & cloud freshness with the user first; follow better-national-focus and pick icon_key via list_national_focus_icons.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      name: { type: 'string', minLength: 1, maxLength: 120 },
      action: { type: 'string', minLength: 1, maxLength: 2000 },
      exception_notes: { type: ['string', 'null'], maxLength: 2000 },
      icon_key: {
        type: ['string', 'null'],
        maxLength: 100,
        description: 'Built-in icon key (see list_national_focus_icons), e.g. lucide:sunrise.',
      },
      strengthening_levels: { type: 'array', maxItems: 5, items: strengtheningLevelSchema },
      active_strengthening_level: { type: ['integer', 'null'], minimum: 1, maximum: 5 },
    },
    required: ['expected_revision', 'name', 'action'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const updateCardTool = {
  name: 'update_national_focus_card',
  description:
    'Update editable fields of an existing non-deleted National Focus card (name, action, exception_notes, icon_key, strengthening_levels, active_strengthening_level) following better-national-focus. Align drafts & cloud freshness first; never alters state, streaks, or successful_days.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      card_id: { type: 'string', minLength: 1, maxLength: 200 },
      name: { type: 'string', minLength: 1, maxLength: 120 },
      action: { type: 'string', minLength: 1, maxLength: 2000 },
      exception_notes: { type: ['string', 'null'], maxLength: 2000 },
      icon_key: {
        type: ['string', 'null'],
        maxLength: 100,
        description: 'Built-in icon key (see list_national_focus_icons), e.g. lucide:sunrise.',
      },
      strengthening_levels: { type: 'array', maxItems: 5, items: strengtheningLevelSchema },
      active_strengthening_level: { type: ['integer', 'null'], minimum: 1, maximum: 5 },
    },
    required: ['expected_revision', 'card_id'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const moveCardTool = {
  name: 'move_national_focus_card',
  description:
    'Place a card into the National Focus Tree (optional parent_id or parent_group_id, never both) or move a card branch back to the Library, following mounting trade-offs in better-national-focus. Rejects cycles (including mixed card-to-group cycles), placing lit/pending branches under an extinguished parent card or group, and moving a group member card (use set_national_focus_group_members or disband_national_focus_group instead). Moving a branch to the Library also removes any groups inside it and unassigns their members.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      card_id: { type: 'string', minLength: 1, maxLength: 200 },
      is_in_tree: { type: 'boolean' },
      parent_id: { type: ['string', 'null'], maxLength: 200 },
      parent_group_id: { type: ['string', 'null'], maxLength: 200 },
    },
    required: ['expected_revision', 'card_id', 'is_in_tree'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const setCardDeletedTool = {
  name: 'set_national_focus_card_deleted',
  description:
    'Soft-delete a Library card (must not be in tree) or restore a soft-deleted card to the Library. Preserves failure history; never hard-deletes.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      card_id: { type: 'string', minLength: 1, maxLength: 200 },
      deleted: { type: 'boolean' },
    },
    required: ['expected_revision', 'card_id', 'deleted'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: true, idempotentHint: false, openWorldHint: false },
};

const groupParentSchema = {
  parent_card_id: { type: ['string', 'null'], maxLength: 200 },
  parent_group_id: { type: ['string', 'null'], maxLength: 200 },
};

const groupIconSchema = {
  type: ['string', 'null'],
  maxLength: 100,
  description: 'Curated built-in icon key (see list_national_focus_icons), e.g. lucide:target.',
};

const createGroupTool = {
  name: 'create_national_focus_group',
  description:
    'Create a National Focus group (国策组): an N-of-M fault-tolerant container holding 1+ atomic cards. Members must be existing non-deleted cards with no child cards and no child groups, and none may already belong to another group. allowed_failures defaults to 1 and is clamped to 0..max(0, member_count - 1). Never changes any card lighting state, streak or successful_days — members keep the state they already have. Follow better-national-focus references/tree-and-recovery.md before grouping.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      name: { type: 'string', minLength: 1, maxLength: 120 },
      icon_key: groupIconSchema,
      allowed_failures: { type: 'integer', minimum: 0, maximum: 200 },
      ...groupParentSchema,
      member_card_ids: {
        type: 'array',
        minItems: 1,
        maxItems: 40,
        items: { type: 'string', minLength: 1, maxLength: 200 },
      },
    },
    required: ['expected_revision', 'name', 'member_card_ids'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const updateGroupTool = {
  name: 'update_national_focus_group',
  description:
    'Update a group name, icon_key, allowed_failures (clamped to 0..member_count - 1), or position (parent_card_id / parent_group_id, mutually exclusive, or clear_parent). Rejects cycles across the mixed card/group graph and rejects any change that would leave lit or pending cards downstream of an extinguished group (Q10). Never changes membership or card states.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      group_id: { type: 'string', minLength: 1, maxLength: 200 },
      name: { type: 'string', minLength: 1, maxLength: 120 },
      icon_key: groupIconSchema,
      allowed_failures: { type: 'integer', minimum: 0, maximum: 200 },
      ...groupParentSchema,
      clear_parent: { type: 'boolean' },
    },
    required: ['expected_revision', 'group_id'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const setGroupMembersTool = {
  name: 'set_national_focus_group_members',
  description:
    'Replace the full member set of a group (at least 1 card; use disband_national_focus_group to empty it). Removed members are promoted to the group former parent keeping their state; added members join as flat tree cards keeping their existing state. allowed_failures auto-clamps to the new member count. Rejects cards that belong to another group, cards with child cards or child groups, and ancestors of the group.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      group_id: { type: 'string', minLength: 1, maxLength: 200 },
      member_card_ids: {
        type: 'array',
        minItems: 1,
        maxItems: 40,
        items: { type: 'string', minLength: 1, maxLength: 200 },
      },
    },
    required: ['expected_revision', 'group_id', 'member_card_ids'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const disbandGroupTool = {
  name: 'disband_national_focus_group',
  description:
    'Dissolve a group losslessly: every member card and every direct downstream child card and child group is promoted to the group former parent, keeping all states, streaks and successful_days, then the group row is removed.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      group_id: { type: 'string', minLength: 1, maxLength: 200 },
    },
    required: ['expected_revision', 'group_id'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: true, idempotentHint: false, openWorldHint: false },
};
const batchMutateTool = {
  name: 'batch_mutate_national_focus',
  description:
    'Apply 1–40 create/update/move/set_deleted/create_group/update_group/set_group_members/disband_group operations atomically under one expected_revision check, cloud backup, and audit entry. Create and create_group accept a temp_id, and later operations in the same batch may reference that temp_id — so creating a card and mounting or grouping it in one batch is supported. Align drafts and confirm cloud freshness with the user first.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      summary: { type: 'string', minLength: 1, maxLength: 200 },
      operations: {
        type: 'array',
        minItems: 1,
        maxItems: 40,
        items: {
          type: 'object',
          properties: {
            op: {
              type: 'string',
              enum: [
                'create',
                'update',
                'move',
                'set_deleted',
                'create_group',
                'update_group',
                'set_group_members',
                'disband_group',
              ],
            },
            temp_id: {
              type: 'string',
              minLength: 1,
              maxLength: 100,
              description: 'Only on create and create_group. Later operations in the same batch may reference this temp_id instead of a real id.',
            },
            card_id: { type: 'string', minLength: 1, maxLength: 200 },
            group_id: { type: 'string', minLength: 1, maxLength: 200 },
            name: { type: 'string', minLength: 1, maxLength: 120 },
            action: { type: 'string', minLength: 1, maxLength: 2000 },
            exception_notes: { type: ['string', 'null'], maxLength: 2000 },
            icon_key: { type: ['string', 'null'], maxLength: 100 },
            strengthening_levels: { type: 'array', maxItems: 5, items: strengtheningLevelSchema },
            active_strengthening_level: { type: ['integer', 'null'], minimum: 1, maximum: 5 },
            is_in_tree: { type: 'boolean' },
            parent_id: { type: ['string', 'null'], maxLength: 200 },
            parent_card_id: { type: ['string', 'null'], maxLength: 200 },
            parent_group_id: { type: ['string', 'null'], maxLength: 200 },
            allowed_failures: { type: 'integer', minimum: 0, maximum: 200 },
            clear_parent: { type: 'boolean' },
            member_card_ids: {
              type: 'array',
              minItems: 1,
              maxItems: 40,
              items: { type: 'string', minLength: 1, maxLength: 200 },
            },
            deleted: { type: 'boolean' },
          },
          required: ['op'],
          additionalProperties: false,
        },
      },
    },
    required: ['expected_revision', 'operations'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const READONLY_TOOLS = [
  metadataTool,
  treeTool,
  libraryTool,
  cardTool,
  historyTool,
  failureTool,
  listCardEditsTool,
  listIconsTool,
  listSkillsTool,
  getSkillTool,
];

const READWRITE_TOOLS = [
  ...READONLY_TOOLS,
  createCardTool,
  updateCardTool,
  moveCardTool,
  setCardDeletedTool,
  createGroupTool,
  updateGroupTool,
  setGroupMembersTool,
  disbandGroupTool,
  batchMutateTool,
];

const memoryIndexTool = {
  name: 'get_personal_memory_index',
  description:
    'Read the user\'s account-level Personal Memory index: memory_revision, updated_at, the full core summary, a directory of topic entries (id, title, kind, when_to_read, char_count, updated_at — never content), deterministic health_hints and skill guidance. Read this at session start, then fetch only the entries whose when_to_read matches the task via get_personal_memory_entries.',
  inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const memoryEntriesTool = {
  name: 'get_personal_memory_entries',
  description:
    'Read full Personal Memory topic entries. Pass entry_ids (1–30 UUIDs) to batch-fetch only the entries relevant to this task, or omit entry_ids to fetch all entries for review or pruning. Unknown ids are reported in missing_entry_ids. Use the index directory (when_to_read pointers) to choose ids instead of loading everything.',
  inputSchema: {
    type: 'object',
    properties: {
      entry_ids: {
        type: 'array',
        minItems: 1,
        maxItems: 30,
        items: { type: 'string', format: 'uuid' },
      },
    },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

const MEMORY_READ_TOOLS = [memoryIndexTool, memoryEntriesTool];

const memoryMutateTool = {
  name: 'mutate_personal_memory',
  description:
    'Atomically replace the account-level Personal Memory under an expected_memory_revision compare-and-swap. entries is the FULL desired set after this change (0–30 items): an entry whose id matches an existing entry is updated; id: null or an unknown id creates a new entry with a server-assigned UUID (only existing ids are preserved); any existing entry omitted from the array is deleted. Omit core_summary (or pass null) to keep the current summary unchanged; a string replaces the whole summary (≤ 4,000 chars). Every item needs title (1–60 chars), kind (constraint | pattern | phase | preference), when_to_read (1–160 chars) and content (1–4000 chars). change_summary is a short redacted note of what changed, archived with that version for the app history view; the audit log itself records only the action, entry count and the titles actually inserted, updated or deleted. On memory_changed, re-read get_personal_memory_index, merge your change into the new revision, and retry. Identical content is a no-op and does not consume a revision.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_memory_revision: { type: 'integer', minimum: 0 },
      core_summary: { type: ['string', 'null'], maxLength: 4000 },
      change_summary: { type: 'string', minLength: 1, maxLength: 240 },
      entries: {
        type: 'array',
        maxItems: 30,
        items: {
          type: 'object',
          properties: {
            id: { type: ['string', 'null'], format: 'uuid' },
            title: { type: 'string', minLength: 1, maxLength: 60 },
            kind: {
              type: 'string',
              enum: ['constraint', 'pattern', 'phase', 'preference'],
            },
            when_to_read: { type: 'string', minLength: 1, maxLength: 160 },
            content: { type: 'string', minLength: 1, maxLength: 4000 },
          },
          required: ['id', 'title', 'kind', 'when_to_read', 'content'],
          additionalProperties: false,
        },
      },
    },
    required: ['expected_memory_revision', 'entries', 'change_summary'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: true, idempotentHint: false, openWorldHint: false },
};

const MEMORY_TOOLS = [...MEMORY_READ_TOOLS, memoryMutateTool];

const MEMORY_READWRITE_TOOL_NAMES = new Set([memoryMutateTool.name]);

const WRITE_TOOL_NAMES = new Set([
  createCardTool.name,
  updateCardTool.name,
  moveCardTool.name,
  setCardDeletedTool.name,
  createGroupTool.name,
  updateGroupTool.name,
  setGroupMembersTool.name,
  disbandGroupTool.name,
  batchMutateTool.name,
]);

const PROMPTS = [
  {
    name: 'analyze_national_focus_tree',
    description: '读取当前国策树与卡片库，应用 better-national-focus 方法论评估规则清晰度、低谷存活度与挂载结构。',
    arguments: [],
  },
  {
    name: 'review_national_focus_failures',
    description: '基于近 30 个国策日的失败记录与冻结树快照复盘失效原因，区分主动熄灭、漏确认与连带影响。',
    arguments: [
      {
        name: 'days',
        description: '可选回顾天数（1–366，默认 30）',
        required: false,
      },
    ],
  },
  {
    name: 'design_or_optimize_national_focus',
    description: '根据用户困扰或目标设计可直接填入（或在读写模式下写入）Pacta 的国策卡与树结构。',
    arguments: [
      {
        name: 'goal',
        description: '用户希望解决的困扰或拆解的目标',
        required: true,
      },
    ],
  },
  {
    name: 'refine_personal_memory',
    description: '内嵌 personal-memory 技能，一键启动个人记忆的冷启动 grill-me 深度梳理（cold_start）或定期修剪去沉积（cleanup）。',
    arguments: [
      {
        name: 'focus',
        description: '可选重心：cold_start（默认，深度梳理建库）或 cleanup（按 health_hints 与矛盾证据修剪）',
        required: false,
      },
    ],
  },
];

const ICONS_RESOURCE_URI = 'pacta://national-focus/icons';

function buildResources() {
  const resources: Array<{ uri: string; name: string; description: string; mimeType: string }> = [
    {
      uri: ICONS_RESOURCE_URI,
      name: 'National Focus Built-in Icons',
      description: '53 curated Lucide icon keys with Chinese labels/categories and supported icon prefixes.',
      mimeType: 'application/json',
    },
  ];
  for (const skill of BUNDLED_SKILLS) {
    resources.push({
      uri: skill.uri,
      name: `${skill.name} / SKILL.md`,
      description: skill.description,
      mimeType: 'text/markdown',
    });
    for (const ref of skill.references) {
      resources.push({
        uri: ref.uri,
        name: `${skill.name} / ${ref.path}`,
        description: `Reference for ${skill.name}: ${ref.path}`,
        mimeType: 'text/markdown',
      });
    }
  }
  return resources;
}

function readResourceByUri(uri: string): { uri: string; mimeType: string; text: string } | null {
  if (uri === ICONS_RESOURCE_URI) {
    return {
      uri,
      mimeType: 'application/json',
      text: JSON.stringify(
        {
          supported_prefixes: SUPPORTED_ICON_PREFIXES,
          icons: NATIONAL_FOCUS_LUCIDE_ICONS,
        },
        null,
        2,
      ),
    };
  }
  for (const skill of BUNDLED_SKILLS) {
    if (skill.uri === uri) {
      return { uri, mimeType: 'text/markdown', text: skill.skill_md };
    }
    for (const ref of skill.references) {
      if (ref.uri === uri) {
        return { uri, mimeType: 'text/markdown', text: ref.content };
      }
    }
  }
  return null;
}

const SKILL_GUIDANCE = {
  recommended_skill: 'better-national-focus',
  load_via_tool: 'get_skill({ "name": "better-national-focus" })',
  references_on_demand: BUNDLED_SKILLS.flatMap((s) => s.references.map((r) => r.path)),
  resources: BUNDLED_SKILLS.flatMap((s) => [s.uri, ...s.references.map((r) => r.uri)]),
};

// Personal Memory projections: the SQL functions return the authoritative
// payload; the handler only narrows it to the documented contract so an
// unexpected extra key from the database never reaches a client.
function memorySkillPointer(recommendedSkill: unknown) {
  const skill = BUNDLED_SKILLS.find(
    (s) => s.name === recommendedSkill || s.slug === recommendedSkill,
  );
  return skill
    ? { skill_uri: skill.uri, load_via_tool: `get_skill({ "name": "${skill.name}" })` }
    : {};
}

function projectPersonalMemoryIndex(value: unknown): Record<string, unknown> {
  if (!object(value)) throw new StoreError('unavailable');
  const entries = Array.isArray(value.entries) ? value.entries : [];
  return {
    contract_version: 1,
    status: typeof value.status === 'string' ? value.status : 'available',
    memory_revision: Number.isSafeInteger(value.memory_revision) ? value.memory_revision : 0,
    updated_at: typeof value.updated_at === 'string' ? value.updated_at : null,
    core_summary: typeof value.core_summary === 'string' ? value.core_summary : '',
    entries: entries.filter(object).map((entry) => ({
      id: String(entry.id ?? ''),
      title: String(entry.title ?? ''),
      kind: String(entry.kind ?? ''),
      when_to_read: String(entry.when_to_read ?? ''),
      char_count: Number.isSafeInteger(entry.char_count) ? entry.char_count : 0,
      updated_at: typeof entry.updated_at === 'string' ? entry.updated_at : null,
    })),
    health_hints: Array.isArray(value.health_hints)
      ? value.health_hints.filter(object).map((hint) => ({
          code: String(hint.code ?? ''),
          message: String(hint.message ?? ''),
        }))
      : [],
    skill_guidance: object(value.skill_guidance)
      ? {
          recommended_skill: String(value.skill_guidance.recommended_skill ?? ''),
          guidance: String(value.skill_guidance.guidance ?? ''),
          ...memorySkillPointer(value.skill_guidance.recommended_skill),
        }
      : null,
  };
}

function projectPersonalMemoryEntries(value: unknown): Record<string, unknown> {
  if (!object(value)) throw new StoreError('unavailable');
  const entries = Array.isArray(value.entries) ? value.entries : [];
  return {
    contract_version: 1,
    status: typeof value.status === 'string' ? value.status : 'available',
    memory_revision: Number.isSafeInteger(value.memory_revision) ? value.memory_revision : 0,
    updated_at: typeof value.updated_at === 'string' ? value.updated_at : null,
    entries: entries.filter(object).map((entry) => ({
      id: String(entry.id ?? ''),
      title: String(entry.title ?? ''),
      kind: String(entry.kind ?? ''),
      when_to_read: String(entry.when_to_read ?? ''),
      content: String(entry.content ?? ''),
      char_count: Number.isSafeInteger(entry.char_count) ? entry.char_count : 0,
      created_at: typeof entry.created_at === 'string' ? entry.created_at : null,
      updated_at: typeof entry.updated_at === 'string' ? entry.updated_at : null,
    })),
    missing_entry_ids: Array.isArray(value.missing_entry_ids)
      ? value.missing_entry_ids.map((id) => String(id))
      : [],
  };
}

function projectPersonalMemoryMutation(value: unknown): Record<string, unknown> {
  if (!object(value)) throw new StoreError('unavailable');
  const entryIdsByTitle: Record<string, string> = {};
  if (object(value.entry_ids_by_title)) {
    for (const [title, id] of Object.entries(value.entry_ids_by_title)) {
      if (typeof id === 'string') entryIdsByTitle[title] = id;
    }
  }
  return {
    status: typeof value.status === 'string' ? value.status : 'available',
    no_op: value.no_op === true,
    memory_revision: Number.isSafeInteger(value.memory_revision) ? value.memory_revision : 0,
    updated_at: typeof value.updated_at === 'string' ? value.updated_at : null,
    entry_count: Number.isSafeInteger(value.entry_count) ? value.entry_count : 0,
    core_summary_changed: value.core_summary_changed === true,
    entry_ids_by_title: entryIdsByTitle,
  };
}

function buildPromptSkillMessages(referencePath: string, skillName = 'better-national-focus') {
  const skill = BUNDLED_SKILLS.find((s) => s.name === skillName)
    ?? BUNDLED_SKILLS.find((s) => s.name === 'better-national-focus')
    ?? BUNDLED_SKILLS[0];
  if (!skill) return [];
  const messages: Array<{
    role: 'user';
    content: { type: 'resource'; resource: { uri: string; mimeType: string; text: string } };
  }> = [
    {
      role: 'user',
      content: {
        type: 'resource',
        resource: { uri: skill.uri, mimeType: 'text/markdown', text: skill.skill_md },
      },
    },
  ];
  const ref = skill.references.find((r) => r.path === referencePath);
  if (ref) {
    messages.push({
      role: 'user',
      content: {
        type: 'resource',
        resource: { uri: ref.uri, mimeType: 'text/markdown', text: ref.content },
      },
    });
  }
  return messages;
}

function buildInstructions(mode: McpEndpointMode, memoryAccess: MemoryAccess): string {
  const skillsSummary = BUNDLED_SKILLS.filter(
    (s) => memoryAccess !== 'none' || s.name !== 'personal-memory',
  ).map((s) => {
    const refs = s.references.map((r) => r.path).join(', ');
    return `${s.name} (${s.uri}${refs ? `; references: ${refs}` : ''}): ${s.description}`;
  }).join(' | ');
  return [
    'Pacta National Focus MCP v5.',
    `Endpoint mode: ${mode}.`,
    'Snapshots reflect the latest cloud upload (not live offline device state).',
    'Always start with get_snapshot_metadata, then pass its revision as expected_revision to every subsequent call; on snapshot_changed, discard partial results and restart from metadata.',
    `Built-in skills (${skillsSummary}): read SKILL.md first via get_skill({ "name": "<skill>" }) and load only the needed reference file(s) via get_skill({ "name": "<skill>", "reference": "references/..." }).`,
    'list_national_focus_failures returns compact summaries by default; call get_national_focus_failure(event_id, expected_revision) for frozen tree details (frozen cards and frozen groups). Call list_national_focus_icons to pick semantic icon_key values.',
    'National Focus groups (国策组) are N-of-M fault-tolerant containers: members are flat atomic cards, the derived state is lit when lit_count >= min_required_count, pending_today_confirmation when lit + pending reaches it, and extinguished otherwise. Exceeding tolerance cascades to downstream nodes only, never to sibling members.',
    ...(memoryAccess === 'none'
      ? []
      : [
          'Personal Memory is enabled for this connection: read the bundled personal-memory skill once via get_skill({ "name": "personal-memory" }) before your first memory task, then call get_personal_memory_index at session start and get_personal_memory_entries with only the entry_ids whose when_to_read matches the task rather than loading every entry. Personal Memory lives in the user\'s Pacta cloud account and reaches this agent only through this explicitly granted connection; never repeat its content unprompted.',
        ]),
    ...(memoryAccess === 'readwrite'
      ? [
          'Personal Memory is writable for this connection: follow the personal-memory skill\'s confirmation gate — after the user explicitly confirms the exact summary and entry diff in chat, call mutate_personal_memory with expected_memory_revision (0 for the first write) and the full desired entries set; entries omitted from that set are deleted. On memory_changed, re-read get_personal_memory_index, merge your change into the new memory_revision, and retry.',
        ]
      : []),
    mode === 'readwrite'
      ? 'Pre-write gate: align card drafts and verify snapshot freshness (source_device/uploaded_at) with the user before calling any write tool. Prefer batch_mutate_national_focus for multi-card edits (commit new cards to Library in batch 1 before moving or grouping them in batch 2); it also accepts create_group / update_group / set_group_members / disband_group so a structure and its members land in one atomic revision. Writes require expected_revision, create cloud backups, never alter lighting state/streaks/successful_days/failure history — group membership changes keep every card state exactly as it was — and require manual download in Pacta App.'
      : 'This endpoint is strictly read-only; propose edits as card drafts for the user to apply manually.',
  ].join(' ');
}

export function createHandler(config: Config): (request: Request) => Promise<Response> {
  const { store } = config;
  const now = config.now ?? (() => new Date());
  const newCardId = config.newCardId ?? (() => crypto.randomUUID());
  const newGroupId = config.newGroupId ?? (() => crypto.randomUUID());
  const issuer = config.issuer.replace(/\/$/, '');

  const reply = (status: number, body: unknown, extra: Record<string, string> = {}) =>
    new Response(body === undefined ? null : JSON.stringify(body), {
      status,
      headers: {
        'Content-Type': 'application/json',
        'Cache-Control': 'no-store',
        'X-Content-Type-Options': 'nosniff',
        'Referrer-Policy': 'no-referrer',
        ...extra,
      },
    });

  const unauthorized = () =>
    reply(401, {
      error: 'invalid_token',
      recovery: 'Create or renew a connection token in Pacta App: My -> National Focus AI Analysis.',
    });

  const forbiddenScope = () =>
    reply(403, {
      error: 'insufficient_scope',
      recovery: 'This token is read-only. Create a read-write token in Pacta App or connect to /mcp/readonly.',
    });

  const forbiddenMemoryScope = () =>
    reply(403, {
      error: 'insufficient_scope',
      recovery:
        'This connection has no Personal Memory access. Enable memory access (read or readwrite) for it in Pacta App: Open Capabilities.',
    });

  return async (request) => {
    const url = new URL(request.url);
    const origin = request.headers.get('Origin');
    try {
      if (origin) return reply(403, { error: 'origin_denied' });

      const fullPrefix = new URL(issuer).pathname;
      const workerPrefix = `/${fullPrefix.split('/').filter(Boolean).at(-1)}`;
      const prefix = [fullPrefix, workerPrefix].find((p) => url.pathname.startsWith(`${p}/`));
      if (!prefix) return reply(404, { error: 'not_found' });

      const path = url.pathname.slice(prefix.length);
      let mode: McpEndpointMode | null = null;
      if (path === '/mcp' || path === '/mcp/readonly') {
        mode = 'readonly';
      } else if (path === '/mcp/readwrite') {
        mode = 'readwrite';
      } else {
        return reply(404, { error: 'not_found' });
      }

      const token = request.headers
        .get('Authorization')
        ?.match(/^Bearer (pacta_mcp_[a-f0-9]{64})$/)?.[1];
      if (!token) return unauthorized();

      const requiredScope = mode === 'readwrite' ? READWRITE_SCOPE : READONLY_SCOPE;
      const tokenHash = await hash(token);
      const metadata = await store.rpc('read_national_focus_mcp_metadata', {
        p_token_hash: tokenHash,
        p_required_scope: requiredScope,
      });
      // Personal Memory access is orthogonal to the National Focus endpoint
      // mode: it is read from the grant row on every request, so an in-place
      // memory_access change takes effect on the next call.
      const memoryAccessValue = object(metadata) ? metadata.memory_access : undefined;
      const memoryAccess: MemoryAccess =
        memoryAccessValue === 'read' || memoryAccessValue === 'readwrite'
          ? memoryAccessValue
          : 'none';

      if (request.method === 'GET' || request.method === 'DELETE') {
        return reply(405, { error: 'method_not_allowed' }, { Allow: 'POST' });
      }
      if (request.method !== 'POST') {
        return reply(405, { error: 'method_not_allowed' });
      }

      const b = await request.json();
      if (
        !object(b)
        || b.jsonrpc !== '2.0'
        || typeof b.method !== 'string'
        || (b.id !== undefined && typeof b.id !== 'string' && typeof b.id !== 'number')
      ) {
        return reply(400, { jsonrpc: '2.0', id: null, error: { code: -32600, message: 'Invalid request' } });
      }
      if (b.id === undefined) return reply(202, undefined);

      const result = (value: unknown) => reply(200, { jsonrpc: '2.0', id: b.id, result: value });
      const failure = (code: number, message: string) =>
        reply(200, {
          jsonrpc: '2.0',
          id: b.id,
          error: {
            code,
            message,
            data: {
              recovery:
                'Call tools/list for supported tools and schemas. Pass a positive expected_revision for details or mutations.',
            },
          },
        });

      if (b.method === 'initialize') {
        const requested = object(b.params) ? b.params.protocolVersion : undefined;
        const version =
          typeof requested === 'string' && ['2025-03-26', '2025-06-18', '2025-11-25'].includes(requested)
            ? requested
            : '2025-11-25';
        return result({
          protocolVersion: version,
          serverInfo: { name: 'pacta-national-focus', version: '5.0.0' },
          capabilities: { tools: {}, resources: {}, prompts: {} },
          instructions: buildInstructions(mode, memoryAccess),
        });
      }

      if (b.method === 'ping') return result({});

      const endpointTools = mode === 'readwrite' ? READWRITE_TOOLS : READONLY_TOOLS;
      // Memory visibility follows the grant's memory_access only, which is
      // orthogonal to the National Focus endpoint mode.
      const memoryTools =
        memoryAccess === 'none'
          ? []
          : memoryAccess === 'readwrite'
            ? MEMORY_TOOLS
            : MEMORY_READ_TOOLS;
      const activeTools = [...endpointTools, ...memoryTools];
      const activeToolNames = new Set(activeTools.map((item) => item.name));

      if (b.method === 'tools/list') return result({ tools: activeTools });

      if (b.method === 'resources/list') {
        return result({ resources: buildResources() });
      }

      if (b.method === 'resources/read') {
        const uri = object(b.params) ? b.params.uri : undefined;
        if (typeof uri !== 'string' || !uri) return failure(-32602, 'Invalid resource uri');
        const content = readResourceByUri(uri);
        if (!content) return failure(-32602, 'Unknown resource uri');
        return result({ contents: [content] });
      }

      if (b.method === 'prompts/list') {
        return result({ prompts: PROMPTS });
      }

      if (b.method === 'prompts/get') {
        const promptName = object(b.params) ? b.params.name : undefined;
        const promptArgs = object(b.params) && object(b.params.arguments) ? b.params.arguments : {};
        if (promptName === 'analyze_national_focus_tree') {
          return result({
            description: PROMPTS[0].description,
            messages: [
              ...buildPromptSkillMessages('references/tree-and-recovery.md'),
              {
                role: 'user',
                content: {
                  type: 'text',
                  text: [
                    '已附带 better-national-focus 技能与树结构指南。',
                    '请调用 get_snapshot_metadata 获取 revision，并在同一 revision 下读取 get_national_focus_tree 与 get_national_focus_library。',
                    '按「事实 → 可能解释 → 可试行调整」分析规则清晰度、低谷存活度与树挂载结构；引用稳定 card_id，不编造未提供的数据。',
                  ].join('\n'),
                },
              },
            ],
          });
        }
        if (promptName === 'review_national_focus_failures') {
          const daysRaw = promptArgs.days;
          const days = typeof daysRaw === 'string' && /^\d+$/.test(daysRaw) ? Number(daysRaw) : 30;
          const boundedDays = Math.min(366, Math.max(1, days));
          return result({
            description: PROMPTS[1].description,
            messages: [
              ...buildPromptSkillMessages('references/tree-and-recovery.md'),
              {
                role: 'user',
                content: {
                  type: 'text',
                  text: [
                    '已附带 better-national-focus 技能与失败复盘指南。',
                    `请调用 get_snapshot_metadata 获取 revision，读取当前树与卡片库后，结合 maintenance.last_settled_checkpoint_at 锚定近 ${boundedDays} 个国策日窗口，通过 list_national_focus_failures（按 cursor 翻完分页）与 get_national_focus_failure 读取冻结快照。`,
                    '区分主动熄灭、未完成今日确认与级联连带熄灭，分开原始原因与后续反思；输出「事实 → 可能解释 → 可试行调整」。',
                  ].join('\n'),
                },
              },
            ],
          });
        }
        if (promptName === 'design_or_optimize_national_focus') {
          const goal = typeof promptArgs.goal === 'string' && promptArgs.goal.trim()
            ? promptArgs.goal.trim()
            : '（请向用户确认具体困扰或目标）';
          return result({
            description: PROMPTS[2].description,
            messages: [
              ...buildPromptSkillMessages('references/card-design.md'),
              {
                role: 'user',
                content: {
                  type: 'text',
                  text: [
                    '已附带 better-national-focus 技能与卡片设计指南。',
                    `围绕目标「${goal}」，先读取当前国策树与卡片库（如快照可用）评估现有基础，再设计低阻力、可自判、过低谷日的 3 行规范卡片草案与建议挂载方案（可选 icon_key 请调 list_national_focus_icons）。`,
                    mode === 'readwrite'
                      ? '先对齐草案并与用户核对云端快照来源及上传时间，经明确确认后再优先使用 batch_mutate_national_focus（或单卡写工具）写入云端，最后提醒用户在 Pacta App 手动从云端更新本机。'
                      : '当前为只读连接，给出卡片草案供用户在 App 内手动填写。',
                  ].join('\n'),
                },
              },
            ],
          });
        }
        if (promptName === 'refine_personal_memory') {
          const focus = typeof promptArgs.focus === 'string' && promptArgs.focus.trim().toLowerCase() === 'cleanup'
            ? 'cleanup'
            : 'cold_start';
          const memoryGuidance = [
            '已附带 personal-memory 技能全文。先向用户披露：记忆存储在用户的 Pacta 云端账号，并会发送给当前这个第三方 AI。',
            '起手先调用 get_personal_memory_index 读索引与健康提示，再按任务用 get_personal_memory_entries 拉取相关条目正文（修剪时全量读取）。',
            memoryAccess === 'readwrite'
              ? '本连接具备读写权限：按技能的确认门禁，展示精确 diff 并经用户确认后，再调用 mutate_personal_memory 一次原子写入；遇到 memory_changed 时重读索引、合并、用新 revision 重试。'
              : memoryAccess === 'read'
                ? '本连接只有只读权限：可以梳理与拟稿，但无法写入；结束时请用户为连接开启读写权限，或把结论复制到 App 内手动保存。'
                : '本连接尚未开启个人记忆权限：先请用户在 Pacta App 的「开放能力」里为这个连接开启读或读写权限，再继续梳理；本次可以先做与记忆无关的准备。',
            focus === 'cleanup'
              ? '本次重心是修剪去沉积：全量读取条目，按 health_hints、失败记录与卡片编辑历史核对矛盾，逐条给出合并 / 精炼 / 改写 / 删除 / 保留结论与一批 diff，经用户确认后一次写入。'
              : '本次重心是冷启动深度梳理：用 grill-me 的设计树方法，按轮次提出前沿上的分叉问题并附推荐答案，事实自己查，直到与用户达成共同理解，再把结论蒸馏成核心摘要与主题条目。背景越重，越要多轮、多问切开长期结构与表层情绪的问题。',
            '不要只做 token 级确认；在用户明确说「对，就是这样」之前不落库。',
          ].join('\n');
          return result({
            description: PROMPTS[3].description,
            messages: [
              ...buildPromptSkillMessages('', 'personal-memory'),
              {
                role: 'user',
                content: { type: 'text', text: memoryGuidance },
              },
            ],
          });
        }
        return failure(-32602, 'Unknown prompt');
      }

      if (b.method !== 'tools/call') return failure(-32601, 'Method not found');
      const memoryToolNames = new Set(MEMORY_TOOLS.map((item) => item.name));
      if (
        object(b.params)
        && typeof b.params.name === 'string'
        && memoryToolNames.has(b.params.name)
        && (memoryAccess === 'none'
          || (MEMORY_READWRITE_TOOL_NAMES.has(b.params.name)
            && memoryAccess !== 'readwrite'))
      ) {
        // Hidden from tools/list, and rejected server-side even when a client
        // remembers the name from an earlier grant or a wider access level.
        return forbiddenMemoryScope();
      }
      if (
        !object(b.params)
        || typeof b.params.name !== 'string'
        || !activeToolNames.has(b.params.name)
      ) {
        return failure(-32602, 'Unknown tool');
      }

      const name = b.params.name;
      const args = b.params.arguments ?? {};
      if (!object(args)) return failure(-32602, 'Invalid tool arguments');

      const toolResult = (value: unknown, isError = false) =>
        result({
          isError,
          content: [{ type: 'text', text: JSON.stringify(value) }],
          structuredContent: value,
        });

      const auditRead = async (summary: string, rev: unknown) => {
        try {
          await store.rpc('record_national_focus_mcp_audit', {
            p_token_hash: tokenHash,
            p_tool_name: name,
            p_action_kind: 'read',
            p_summary: summary,
            p_snapshot_revision: typeof rev === 'number' && Number.isSafeInteger(rev) ? rev : null,
          });
        } catch {
          // Best-effort read audit never masks successful reads.
        }
      };

      if (name === memoryIndexTool.name) {
        if (Object.keys(args).length > 0) return failure(-32602, 'Invalid tool arguments');
        const raw = await store.rpc('get_personal_memory_index', {
          p_token_hash: tokenHash,
          p_tool_name: name,
        });
        return toolResult(projectPersonalMemoryIndex(raw));
      }

      if (name === memoryEntriesTool.name) {
        const allowed = new Set(['entry_ids']);
        const entryIds = args.entry_ids;
        if (
          Object.keys(args).some((k) => !allowed.has(k))
          || (entryIds !== undefined
            && (!Array.isArray(entryIds)
              || entryIds.length < 1
              || entryIds.length > 30
              || entryIds.some((id) => typeof id !== 'string' || !UUID_PATTERN.test(id))))
        ) {
          return failure(-32602, 'Invalid tool arguments');
        }
        const raw = await store.rpc('get_personal_memory_entries', {
          p_token_hash: tokenHash,
          ...(entryIds === undefined ? {} : { p_entry_ids: entryIds }),
          p_tool_name: name,
        });
        return toolResult(projectPersonalMemoryEntries(raw));
      }

      if (name === memoryMutateTool.name) {
        const allowed = new Set([
          'expected_memory_revision',
          'core_summary',
          'entries',
          'change_summary',
        ]);
        const entryKeys = ['id', 'title', 'kind', 'when_to_read', 'content'];
        const kinds = new Set(['constraint', 'pattern', 'phase', 'preference']);
        const isLength = (value: unknown, minimum: number, maximum: number) =>
          typeof value === 'string'
          && value.length >= minimum
          && value.length <= maximum;
        const entries = args.entries;
        if (
          Object.keys(args).some((k) => !allowed.has(k))
          || !Number.isSafeInteger(args.expected_memory_revision)
          || Number(args.expected_memory_revision) < 0
          || (args.core_summary !== undefined
            && args.core_summary !== null
            && (typeof args.core_summary !== 'string'
              || args.core_summary.length > 4000))
          || !isLength(args.change_summary, 1, 240)
          || !Array.isArray(entries)
          || entries.length > 30
        ) {
          return failure(-32602, 'Invalid memory write arguments');
        }
        const seenIds = new Set<string>();
        for (const entry of entries) {
          if (
            !object(entry)
            || Object.keys(entry).length !== entryKeys.length
            || Object.keys(entry).some((k) => !entryKeys.includes(k))
            || !(entry.id === null
              || (typeof entry.id === 'string' && UUID_PATTERN.test(entry.id)))
            || !isLength(entry.title, 1, 60)
            || typeof entry.kind !== 'string'
            || !kinds.has(entry.kind)
            || !isLength(entry.when_to_read, 1, 160)
            || !isLength(entry.content, 1, 4000)
          ) {
            return failure(-32602, 'Invalid memory write arguments');
          }
          if (entry.id !== null) {
            if (seenIds.has(entry.id)) {
              return failure(-32602, 'Invalid memory write arguments');
            }
            seenIds.add(entry.id);
          }
        }
        try {
          const raw = await store.rpc('mutate_personal_memory', {
            p_token_hash: tokenHash,
            p_expected_memory_revision: args.expected_memory_revision,
            p_core_summary: args.core_summary ?? null,
            p_entries: entries,
            p_tool_name: name,
            p_change_summary: args.change_summary,
          });
          return toolResult(projectPersonalMemoryMutation(raw));
        } catch (e) {
          if (e instanceof StoreError && e.code === 'PT409') {
            return toolResult(
              {
                error: {
                  code: 'memory_changed',
                  recovery:
                    'Call get_personal_memory_index to read the current memory_revision, merge your intended changes into that state, and retry mutate_personal_memory with the new expected_memory_revision.',
                },
              },
              true,
            );
          }
          throw e;
        }
      }

      if (name === listIconsTool.name) {
        const allowed = new Set(['category']);
        if (
          Object.keys(args).some((k) => !allowed.has(k))
          || (args.category !== undefined
            && (typeof args.category !== 'string' || !args.category.trim() || args.category.length > 40))
        ) {
          return failure(-32602, 'Invalid tool arguments');
        }
        const categoryFilter = typeof args.category === 'string' ? args.category.trim() : null;
        const icons = categoryFilter === null
          ? NATIONAL_FOCUS_LUCIDE_ICONS
          : NATIONAL_FOCUS_LUCIDE_ICONS.filter((item) => item.category === categoryFilter);
        return toolResult({
          supported_prefixes: SUPPORTED_ICON_PREFIXES,
          categories: [...new Set(NATIONAL_FOCUS_LUCIDE_ICONS.map((item) => item.category))],
          count: icons.length,
          icons,
        });
      }

      if (name === listSkillsTool.name) {
        if (Object.keys(args).length > 0) return failure(-32602, 'Invalid tool arguments');
        return toolResult({
          skills: BUNDLED_SKILLS.map((s) => ({
            name: s.name,
            description: s.description,
            uri: s.uri,
            references: s.references.map((r) => ({ path: r.path, uri: r.uri })),
          })),
        });
      }

      if (name === getSkillTool.name) {
        const allowed = new Set(['name', 'reference', 'include_references']);
        if (
          Object.keys(args).some((k) => !allowed.has(k))
          || typeof args.name !== 'string'
          || !args.name.trim()
          || (args.reference !== undefined && typeof args.reference !== 'string')
          || (args.include_references !== undefined && typeof args.include_references !== 'boolean')
        ) {
          return failure(-32602, 'Invalid tool arguments');
        }
        const skill = BUNDLED_SKILLS.find((s) => s.name === args.name || s.slug === args.name);
        if (!skill) {
          return toolResult({ error: { code: 'skill_not_found', message: `Skill "${args.name}" not found.` } }, true);
        }
        if (args.reference !== undefined) {
          const ref = skill.references.find((r) => r.path === args.reference || r.uri === args.reference);
          if (!ref) {
            return toolResult({
              error: { code: 'reference_not_found', message: `Reference "${args.reference}" not found.` },
            }, true);
          }
          return toolResult({ name: skill.name, path: ref.path, uri: ref.uri, content: ref.content });
        }
        const includeRefs = args.include_references === true;
        return toolResult({
          name: skill.name,
          description: skill.description,
          uri: skill.uri,
          content: skill.skill_md,
          references: skill.references.map((r) => ({
            path: r.path,
            uri: r.uri,
            ...(includeRefs ? { content: r.content } : {}),
          })),
        });
      }

      try {
        if (WRITE_TOOL_NAMES.has(name)) {
          const cardEditFields = [
            'name',
            'action',
            'exception_notes',
            'icon_key',
            'strengthening_levels',
            'active_strengthening_level',
          ];
          const singleAllowed = new Set(
            name === createCardTool.name
              ? ['expected_revision', ...cardEditFields]
              : name === updateCardTool.name
                ? ['expected_revision', 'card_id', ...cardEditFields]
                : name === moveCardTool.name
                  ? ['expected_revision', 'card_id', 'is_in_tree', 'parent_id', 'parent_group_id']
                  : name === setCardDeletedTool.name
                    ? ['expected_revision', 'card_id', 'deleted']
                    : name === createGroupTool.name
                      ? [
                          'expected_revision',
                          'name',
                          'icon_key',
                          'allowed_failures',
                          'parent_card_id',
                          'parent_group_id',
                          'member_card_ids',
                        ]
                      : name === updateGroupTool.name
                        ? [
                            'expected_revision',
                            'group_id',
                            'name',
                            'icon_key',
                            'allowed_failures',
                            'parent_card_id',
                            'parent_group_id',
                            'clear_parent',
                          ]
                        : name === setGroupMembersTool.name
                          ? ['expected_revision', 'group_id', 'member_card_ids']
                          : ['expected_revision', 'group_id'],
          );
          const batchOpAllowed: Record<string, Set<string>> = {
            create: new Set(['op', 'temp_id', ...cardEditFields]),
            update: new Set(['op', 'card_id', ...cardEditFields]),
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
          if (name === batchMutateTool.name) {
            const batchTopKeys = new Set(['expected_revision', 'operations', 'summary']);
            if (
              Object.keys(args).some((k) => !batchTopKeys.has(k))
              || !Array.isArray(args.operations)
              || args.operations.length === 0
              || args.operations.length > 40
              || (args.summary !== undefined
                && (typeof args.summary !== 'string' || !args.summary.trim() || args.summary.length > 200))
            ) {
              return failure(-32602, 'Invalid or forbidden batch write arguments');
            }
            for (const rawOp of args.operations) {
              if (!object(rawOp) || typeof rawOp.op !== 'string' || !(rawOp.op in batchOpAllowed)) {
                return failure(-32602, 'Invalid or forbidden batch operation');
              }
              const allowedOpKeys = batchOpAllowed[rawOp.op];
              if (Object.keys(rawOp).some((k) => !allowedOpKeys.has(k))) {
                return failure(-32602, 'Invalid or forbidden batch operation field');
              }
            }
          } else if (Object.keys(args).some((k) => !singleAllowed.has(k))) {
            return failure(-32602, 'Invalid or forbidden write arguments');
          }
          if (
            !Number.isSafeInteger(args.expected_revision)
            || Number(args.expected_revision) < 1
          ) {
            return failure(-32602, 'expected_revision is required for write tools');
          }
          const grantInfo = await store.rpc('verify_national_focus_mcp_grant', {
            p_token_hash: tokenHash,
            p_required_scope: READWRITE_SCOPE,
          }) as Record<string, unknown>;
          const ownerId = String(grantInfo.user_id ?? '');
          if (!ownerId) return unauthorized();

          const raw = await store.rpc('read_national_focus_mcp_snapshot', {
            p_token_hash: tokenHash,
            p_expected_revision: args.expected_revision,
          }) as Record<string, unknown>;
          const currentMeta = projectNationalFocusMetadata(raw);
          if (currentMeta.status !== 'available') {
            return toolResult({
              metadata: currentMeta,
              error: {
                code: currentMeta.status,
                recovery: 'Ensure a v5 Cloud Data Snapshot is uploaded in Pacta App before writing.',
              },
            }, true);
          }
          if (currentMeta.revision !== args.expected_revision) {
            return toolResult({
              metadata: currentMeta,
              error: { code: 'snapshot_changed', recovery: 'Read metadata again and retry against the new revision.' },
            }, true);
          }

          const rawTables = raw.tables as Record<string, unknown>;
          const nowEpoch = Math.floor(now().getTime() / 1000);
          if (name === batchMutateTool.name) {
            const batchOutcome = applyBatchMutations(
              rawTables,
              ownerId,
              args.operations,
              args.summary,
              nowEpoch,
              newCardId,
              newGroupId,
            );
            const updatedMetaRaw = await store.rpc('write_national_focus_mcp_snapshot', {
              p_token_hash: tokenHash,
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
            const touchedCards = projected.cards.filter((c) => mutatedSet.has(c.id));
            const mutatedGroupSet = new Set(batchOutcome.mutatedGroupIds);
            const touchedGroups = projected.groups.filter((g) => mutatedGroupSet.has(g.id));
            return toolResult({
              metadata: updatedMeta,
              operations_applied: batchOutcome.operationsApplied,
              created_card_ids: batchOutcome.createdCardIds,
              created_group_ids: batchOutcome.createdGroupIds,
              created_temp_ids: batchOutcome.createdTempIds,
              mutated_card_ids: batchOutcome.mutatedCardIds,
              mutated_group_ids: batchOutcome.mutatedGroupIds,
              cards: touchedCards,
              groups: touchedGroups,
              summary: batchOutcome.summary,
              reminder: 'Cloud snapshot updated with automatic backup. Manually download in Pacta App to apply to a device.',
            });
          }

          const groupContext = { ownerId, nowEpoch, newGroupId };
          let outcome;
          if (name === createCardTool.name) {
            outcome = applyCreateCard(rawTables, ownerId, args, nowEpoch, newCardId);
          } else if (name === updateCardTool.name) {
            outcome = applyUpdateCard(rawTables, ownerId, args, nowEpoch);
          } else if (name === moveCardTool.name) {
            outcome = applyMoveCard(rawTables, args, nowEpoch);
          } else if (name === setCardDeletedTool.name) {
            outcome = applySetCardDeleted(rawTables, args, nowEpoch);
          } else if (name === createGroupTool.name) {
            outcome = applyCreateGroup(rawTables, groupContext, args);
          } else if (name === updateGroupTool.name) {
            outcome = applyUpdateGroup(rawTables, groupContext, args);
          } else if (name === setGroupMembersTool.name) {
            outcome = applySetGroupMembers(rawTables, groupContext, args);
          } else {
            outcome = applyDisbandGroup(rawTables, groupContext, args);
          }

          const updatedMetaRaw = await store.rpc('write_national_focus_mcp_snapshot', {
            p_token_hash: tokenHash,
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
            return toolResult({
              metadata: updatedMeta,
              group: mutatedGroup,
              members: projected.cards.filter((c) => memberSet.has(c.id)),
              summary: outcome.summary,
              reminder: 'Cloud snapshot updated with automatic backup. Manually download in Pacta App to apply to a device.',
            });
          }
          const mutatedCard = projected.cards.find((c) => c.id === outcome.mutatedCardId) ?? null;
          const affectedSet = new Set(outcome.affectedCardIds);
          return toolResult({
            metadata: updatedMeta,
            card: mutatedCard,
            ...(outcome.affectedCardIds.length > 1
              ? { cards: projected.cards.filter((c) => affectedSet.has(c.id)) }
              : {}),
            summary: outcome.summary,
            reminder: 'Cloud snapshot updated with automatic backup. Manually download in Pacta App to apply to a device.',
          });
        }

        if (name === listCardEditsTool.name) {
          const allowedKeys = new Set([
            'card_id',
            'since',
            'until',
            'limit',
            'cursor',
            'expected_revision',
          ]);
          const limit = args.limit === undefined ? 20 : args.limit;
          if (
            Object.keys(args).some((key) => !allowedKeys.has(key))
            || (args.card_id !== undefined
              && (typeof args.card_id !== 'string'
                || !args.card_id.trim()
                || args.card_id.length > 200))
            || (args.since !== undefined && typeof args.since !== 'string')
            || (args.until !== undefined && typeof args.until !== 'string')
            || !Number.isSafeInteger(limit)
            || Number(limit) < 1
            || Number(limit) > 100
            || (args.cursor !== undefined && typeof args.cursor !== 'string')
            || (args.expected_revision !== undefined
              && (!Number.isSafeInteger(args.expected_revision)
                || Number(args.expected_revision) < 1))
          ) {
            return failure(-32602, 'Invalid tool arguments');
          }
          const rawEdits = await store.rpc(
            'read_national_focus_mcp_card_edits_snapshot',
            {
              p_token_hash: tokenHash,
              ...(args.card_id === undefined ? {} : { p_card_id: args.card_id }),
              ...(args.since === undefined ? {} : { p_since: args.since }),
              ...(args.until === undefined ? {} : { p_until: args.until }),
              p_limit: limit,
              ...(args.cursor === undefined ? {} : { p_cursor: args.cursor }),
              ...(args.expected_revision === undefined
                ? {}
                : { p_expected_revision: args.expected_revision }),
            },
          );
          const edits = projectNationalFocusCardEdits(rawEdits);
          if (
            args.expected_revision !== undefined
            && edits.metadata.revision !== args.expected_revision
          ) {
            return toolResult(
              {
                metadata: edits.metadata,
                error: {
                  code: 'snapshot_changed',
                  recovery: 'Read metadata again and restart the edit history query.',
                },
              },
              true,
            );
          }
          await auditRead(
            args.card_id === undefined
              ? '读取国策卡编辑历史'
              : '读取国策卡编辑历史 ' + String(args.card_id),
            edits.metadata.revision,
          );
          return toolResult({
            metadata: edits.metadata,
            card_edits: edits.edits,
            next_cursor: edits.nextCursor,
            truncated: edits.nextCursor !== null,
            limitations:
              'Edit history is capped at the 50 most recent entries per card and only exists once the device uploaded a schema version 6 snapshot. It records substantive field changes; icon-only edits are not recorded. Use it to infer friction, not as a complete audit log.',
          });
        }

        const isHistory = name === historyTool.name || name === failureTool.name;
        const allowedKeys =
          name === historyTool.name
            ? new Set(['start_date', 'end_date', 'limit', 'cursor', 'include_tree_snapshot', 'expected_revision'])
            : name === failureTool.name
              ? new Set(['event_id', 'expected_revision'])
              : name === cardTool.name
                ? new Set(['card_id', 'expected_revision'])
                : new Set(['expected_revision']);
        if (
          Object.keys(args).some((k) => !allowedKeys.has(k))
          || (args.expected_revision !== undefined
            && (!Number.isSafeInteger(args.expected_revision) || Number(args.expected_revision) < 1))
          || (name === cardTool.name
            && (typeof args.card_id !== 'string'
              || !args.card_id.trim()
              || args.card_id.length > 200
              || !Number.isSafeInteger(args.expected_revision)
              || Number(args.expected_revision) < 1))
        ) {
          return failure(-32602, 'Invalid tool arguments');
        }

        if (name === metadataTool.name) {
          let value = metadata;
          if (args.expected_revision !== undefined) {
            value = await store.rpc('read_national_focus_mcp_metadata', {
              p_token_hash: tokenHash,
              p_expected_revision: args.expected_revision,
              p_required_scope: requiredScope,
            });
          }
          const projectedMeta = projectNationalFocusMetadata(value);
          await auditRead('读取云端快照元数据', projectedMeta.revision);
          return toolResult(projectedMeta);
        }

        if (isHistory) {
          const detail = name === failureTool.name;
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
            return failure(-32602, 'Invalid history arguments');
          }
          let after: string | null = null;
          if (args.cursor !== undefined) {
            try {
              const cursor = JSON.parse(
                new TextDecoder('utf-8', { fatal: true }).decode(
                  Uint8Array.from(
                    atob((args.cursor as string).replace(/-/g, '+').replace(/_/g, '/')),
                    (c) => c.charCodeAt(0),
                  ),
                ),
              );
              if (
                !object(cursor)
                || cursor.revision !== args.expected_revision
                || cursor.start_date !== args.start_date
                || cursor.end_date !== args.end_date
                || cursor.limit !== limit
                || (cursor.include_tree_snapshot ?? false) !== includeTreeSnapshot
                || typeof cursor.after_event_id !== 'string'
              ) {
                return failure(-32602, 'Cursor does not match query or revision');
              }
              after = cursor.after_event_id;
            } catch {
              return failure(-32602, 'Invalid cursor');
            }
          }
          const rawHistory = await store.rpc('read_national_focus_mcp_history_snapshot', {
            p_token_hash: tokenHash,
            ...(args.expected_revision === undefined ? {} : { p_expected_revision: args.expected_revision }),
          });
          const history = projectNationalFocusHistory(rawHistory);
          if (args.expected_revision !== undefined && history.metadata.revision !== args.expected_revision) {
            return toolResult(
              {
                metadata: history.metadata,
                error: { code: 'snapshot_changed', recovery: 'Read metadata again and restart history queries.' },
              },
              true,
            );
          }
          const limitations =
            'Only uploaded failure events are available; historical omissions are possible. Cumulative successful days are not daily success logs or a complete audit timeline. Frozen trees and original reasons are separate from editable batch reflections.';
          if (detail) {
            const found = history.events.find((item) => item.id === args.event_id) ?? null;
            const event = found === null ? null : {
              ...found,
              tree_snapshot: found.cards,
              tree_groups: found.groups,
            };
            await auditRead(`读取失败事件 ${String(args.event_id)}`, history.metadata.revision);
            return toolResult(
              {
                metadata: history.metadata,
                event,
                limitations,
                ...(history.metadata.status === 'available' && !event
                  ? {
                      error: {
                        code: 'failure_not_found',
                        recovery: 'List failures at this revision and use a returned event id.',
                      },
                    }
                  : {}),
              },
              history.metadata.status === 'available' && !event,
            );
          }
          const events = history.events.filter(
            (item) => Date.parse(item.checkpoint_at) >= bounds!.start_at && Date.parse(item.checkpoint_at) < bounds!.end_before,
          );
          const offset = after === null ? 0 : events.findIndex((item) => item.id === after) + 1;
          if (after !== null && offset === 0) return failure(-32602, 'Cursor event is outside this query');
          const page = events.slice(offset, offset + Number(limit));
          const truncated = offset + page.length < events.length;
          const nextCursor = truncated
            ? btoa(
                String.fromCharCode(
                  ...new TextEncoder().encode(
                    JSON.stringify({
                      revision: history.metadata.revision,
                      start_date: args.start_date,
                      end_date: args.end_date,
                      limit,
                      include_tree_snapshot: includeTreeSnapshot,
                      after_event_id: page.at(-1)!.id,
                    }),
                  ),
                ),
              )
                .replace(/\+/g, '-')
                .replace(/\//g, '_')
                .replace(/=+$/, '')
            : null;
          await auditRead(
            `查询失败记录（${args.start_date} 至 ${args.end_date}）`,
            history.metadata.revision,
          );
          return toolResult({
            metadata: history.metadata,
            events: includeTreeSnapshot
              ? page.map((item) => ({
                  ...item,
                  tree_snapshot: item.cards,
                  tree_groups: item.groups,
                }))
              : page.map(summarizeFailureEvent),
            limitations,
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

        const raw = await store.rpc('read_national_focus_mcp_snapshot', {
          p_token_hash: tokenHash,
          ...(args.expected_revision === undefined ? {} : { p_expected_revision: args.expected_revision }),
        });
        const projected = projectNationalFocusSnapshot(raw);
        if (args.expected_revision !== undefined && projected.metadata.revision !== args.expected_revision) {
          return toolResult(
            {
              metadata: projectNationalFocusMetadata(metadata),
              error: {
                code: 'snapshot_changed',
                recovery: 'Read metadata again and restart analysis against the new revision.',
              },
            },
            true,
          );
        }
        if (name === treeTool.name) {
          await auditRead('读取国策树', projected.metadata.revision);
          return toolResult({
            metadata: projected.metadata,
            cards: projected.cards.filter((card) => card.is_in_tree),
            groups: projected.groups,
            maintenance: projected.maintenance,
            skill_guidance: SKILL_GUIDANCE,
          });
        }
        if (name === libraryTool.name) {
          await auditRead('读取国策卡片库', projected.metadata.revision);
          return toolResult({
            metadata: projected.metadata,
            cards: projected.cards.filter((card) => !card.is_in_tree),
            maintenance: projected.maintenance,
            skill_guidance: SKILL_GUIDANCE,
          });
        }
        const card = projected.cards.find((item) => item.id === args.card_id) ?? null;
        await auditRead(`读取国策卡 ${String(args.card_id)}`, projected.metadata.revision);
        if (projected.metadata.status !== 'available' || card) {
          return toolResult({
            metadata: projected.metadata,
            card,
            maintenance: projected.maintenance,
          });
        }
        return toolResult(
          {
            metadata: projected.metadata,
            card: null,
            maintenance: projected.maintenance,
            error: { code: 'card_not_found', recovery: 'Check card_id, then read the current tree or library at this revision.' },
          },
          true,
        );
      } catch (e) {
        if (e instanceof MutationError) {
          return toolResult(
            {
              metadata: projectNationalFocusMetadata(metadata),
              error: { code: e.code, message: e.message },
            },
            true,
          );
        }
        if (e instanceof StoreError && e.code === 'PT409') {
          return toolResult(
            {
              metadata: projectNationalFocusMetadata(metadata),
              error: { code: 'snapshot_changed', recovery: 'Read metadata again and restart analysis against the new revision.' },
            },
            true,
          );
        }
        throw e;
      }
    } catch (e) {
      if (e instanceof SyntaxError) return reply(400, { error: 'invalid_request' });
      if (e instanceof StoreError) {
        if (e.code === 'PT429') return reply(429, { error: 'temporarily_unavailable' });
        if (e.code === '28000') return unauthorized();
        if (e.code === 'PT403') return forbiddenMemoryScope();
        if (e.code === '42501') return forbiddenScope();
        if (e.code === 'PT426') {
          return reply(409, {
            error: 'unsupported_snapshot',
            recovery: 'Update Pacta and manually upload a v5 snapshot before using MCP writes.',
          });
        }
        if (e.code === '22023') return reply(400, { error: 'invalid_request' });
      }
      return reply(503, { error: 'service_unavailable', recovery: 'Retry later. No business data was changed.' });
    }
  };
}
