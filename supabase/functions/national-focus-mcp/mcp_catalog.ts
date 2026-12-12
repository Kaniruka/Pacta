/**
 * Static MCP catalog for National Focus: tool schemas, resources, prompts,
 * initialize instructions, and local read-only icon/skill tool handlers.
 */
import { NATIONAL_FOCUS_LUCIDE_ICONS, SUPPORTED_ICON_PREFIXES } from './icons.ts';
import { BUNDLED_SKILLS } from './skills_bundle.ts';
import {
  type JsonObject,
  type McpEndpointMode,
  type MemoryAccess,
  type ScheduleAccess,
  type ToolDispatchResult,
} from './mcp_types.ts';
import {
  buildPersonalMemoryInstructions,
  buildRefinePersonalMemoryPrompt,
  PERSONAL_MEMORY_PROMPT,
} from './personal_memory.ts';
import { FAILURE_REVIEW_TOOL, buildFailureReviewInstructions } from './failure_review.ts';
import {
  buildScheduleInstructions,
  SCHEDULE_READ_TOOL,
  SCHEDULE_WRITE_TOOL,
} from './schedule_access.ts';

export const METADATA_TOOL = {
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

export const TREE_TOOL = {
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

export const LIBRARY_TOOL = {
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

export const CARD_TOOL = {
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

export const HISTORY_TOOL = {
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

export const FAILURE_TOOL = {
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

export const LIST_CARD_EDITS_TOOL = {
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

export const LIST_SKILLS_TOOL = {
  name: 'list_skills',
  description:
    'List built-in Pacta skills (including better-national-focus) and their reference paths.',
  inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

export const GET_SKILL_TOOL = {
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

export const LIST_ICONS_TOOL = {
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

export const CREATE_CARD_TOOL = {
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

export const UPDATE_CARD_TOOL = {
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

export const MOVE_CARD_TOOL = {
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

export const SET_CARD_DELETED_TOOL = {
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

export const CREATE_GROUP_TOOL = {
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

export const UPDATE_GROUP_TOOL = {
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

export const SET_GROUP_MEMBERS_TOOL = {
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

export const DISBAND_GROUP_TOOL = {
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

export const BATCH_MUTATE_TOOL = {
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
              description:
                'Only on create and create_group. Later operations in the same batch may reference this temp_id instead of a real id.',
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

export const READONLY_TOOLS = [
  METADATA_TOOL,
  TREE_TOOL,
  LIBRARY_TOOL,
  CARD_TOOL,
  HISTORY_TOOL,
  FAILURE_TOOL,
  LIST_CARD_EDITS_TOOL,
  LIST_ICONS_TOOL,
  LIST_SKILLS_TOOL,
  GET_SKILL_TOOL,
];

export const READWRITE_TOOLS = [
  ...READONLY_TOOLS,
  CREATE_CARD_TOOL,
  UPDATE_CARD_TOOL,
  MOVE_CARD_TOOL,
  SET_CARD_DELETED_TOOL,
  CREATE_GROUP_TOOL,
  UPDATE_GROUP_TOOL,
  SET_GROUP_MEMBERS_TOOL,
  DISBAND_GROUP_TOOL,
  BATCH_MUTATE_TOOL,
  FAILURE_REVIEW_TOOL,
];

export const WRITE_TOOL_NAMES = new Set([
  CREATE_CARD_TOOL.name,
  UPDATE_CARD_TOOL.name,
  MOVE_CARD_TOOL.name,
  SET_CARD_DELETED_TOOL.name,
  CREATE_GROUP_TOOL.name,
  UPDATE_GROUP_TOOL.name,
  SET_GROUP_MEMBERS_TOOL.name,
  DISBAND_GROUP_TOOL.name,
  BATCH_MUTATE_TOOL.name,
]);

export const PROMPTS = [
  {
    name: 'analyze_national_focus_tree',
    description: '读取当前国策树与卡片库，应用 better-national-focus 方法论评估规则清晰度、低谷存活度与挂载结构。',
    arguments: [],
  },
  {
    name: 'review_national_focus_failures',
    description:
      '基于近 30 个国策日的失败记录与冻结树快照复盘失效原因，区分主动熄灭、漏确认与连带影响；读写连接可在用户确认后把联合回顾结论写回批次说明、单卡原因与回顾标记。',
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
  PERSONAL_MEMORY_PROMPT,
];

const ICONS_RESOURCE_URI = 'pacta://national-focus/icons';

export const SKILL_GUIDANCE = {
  recommended_skill: 'better-national-focus',
  load_via_tool: 'get_skill({ "name": "better-national-focus" })',
  references_on_demand: BUNDLED_SKILLS.flatMap((s) => s.references.map((r) => r.path)),
  resources: BUNDLED_SKILLS.flatMap((s) => [s.uri, ...s.references.map((r) => r.uri)]),
};

export function buildResources() {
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

export function readResourceByUri(uri: string): { uri: string; mimeType: string; text: string } | null {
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

export function buildPromptSkillMessages(referencePath: string, skillName = 'better-national-focus') {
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

export function getPromptResult(
  promptName: unknown,
  promptArgs: JsonObject,
  mode: McpEndpointMode,
  memoryAccess: MemoryAccess,
): { description: string; messages: unknown[] } | null {
  if (promptName === 'analyze_national_focus_tree') {
    return {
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
    };
  }
  if (promptName === 'review_national_focus_failures') {
    const daysRaw = promptArgs.days;
    const days = typeof daysRaw === 'string' && /^\d+$/.test(daysRaw) ? Number(daysRaw) : 30;
    const boundedDays = Math.min(366, Math.max(1, days));
    return {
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
              '把复盘做成联合回顾：先逐条与用户核对事实与可能解释，再询问其认可的原因与下一步，不要替用户编造理由。',
              mode === 'readwrite'
                ? '用户明确确认后，调用 update_national_focus_failure_review，用当前 revision、失败记录 id、批次 shared_explanation、单卡 failure_reason（用户未填就保持 null）与 reviewed_at（epoch 秒）写回；该工具只碰这三个字段，冻结树、原因类型、连击与点亮状态不可修改，也不允许删除失败记录。'
                : '当前为只读连接：把确认后的说明与原因整理成可直接粘贴的文本，由用户在 Pacta App 内填写；写回与删除仅在读写连接与 App 内可用。',
            ].join('\n'),
          },
        },
      ],
    };
  }
  if (promptName === 'design_or_optimize_national_focus') {
    const goal =
      typeof promptArgs.goal === 'string' && promptArgs.goal.trim()
        ? promptArgs.goal.trim()
        : '（请向用户确认具体困扰或目标）';
    return {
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
    };
  }
  if (promptName === PERSONAL_MEMORY_PROMPT.name) {
    return buildRefinePersonalMemoryPrompt(
      promptArgs,
      memoryAccess,
      buildPromptSkillMessages('', 'personal-memory'),
    );
  }
  return null;
}

export function buildInstructions(
  mode: McpEndpointMode,
  memoryAccess: MemoryAccess,
  scheduleAccess: ScheduleAccess = 'none',
): string {
  const skillsSummary = BUNDLED_SKILLS.filter(
    (s) => memoryAccess !== 'none' || s.name !== 'personal-memory',
  )
    .map((s) => {
      const refs = s.references.map((r) => r.path).join(', ');
      return `${s.name} (${s.uri}${refs ? `; references: ${refs}` : ''}): ${s.description}`;
    })
    .join(' | ');
  return [
    'Pacta National Focus MCP v5.',
    `Endpoint mode: ${mode}.`,
    'Snapshots reflect the latest cloud upload (not live offline device state).',
    'Always start with get_snapshot_metadata, then pass its revision as expected_revision to every subsequent call; on snapshot_changed, discard partial results and restart from metadata.',
    `Built-in skills (${skillsSummary}): read SKILL.md first via get_skill({ "name": "<skill>" }) and load only the needed reference file(s) via get_skill({ "name": "<skill>", "reference": "references/..." }).`,
    'list_national_focus_failures returns compact summaries by default; call get_national_focus_failure(event_id, expected_revision) for frozen tree details (frozen cards and frozen groups). Call list_national_focus_icons to pick semantic icon_key values.',
    'National Focus groups (国策组) are N-of-M fault-tolerant containers: members are flat atomic cards, the derived state is lit when lit_count >= min_required_count, pending_today_confirmation when lit + pending reaches it, and extinguished otherwise. Exceeding tolerance cascades to downstream nodes only, never to sibling members.',
    ...buildPersonalMemoryInstructions(memoryAccess),
    ...buildScheduleInstructions(scheduleAccess, mode),
    ...buildFailureReviewInstructions(mode),
    mode === 'readwrite'
      ? 'Pre-write gate: align card drafts and verify snapshot freshness (source_device/uploaded_at) with the user before calling any write tool. Prefer batch_mutate_national_focus for multi-card edits (commit new cards to Library in batch 1 before moving or grouping them in batch 2); it also accepts create_group / update_group / set_group_members / disband_group so a structure and its members land in one atomic revision. Writes require expected_revision, create cloud backups, never alter lighting state/streaks/successful_days/failure history — group membership changes keep every card state exactly as it was — and require manual download in Pacta App.'
      : 'This endpoint is strictly read-only; propose edits as card drafts for the user to apply manually.',
  ].join(' ');
}

export function handleStaticCatalogTool(name: string, args: JsonObject): ToolDispatchResult | null {
  if (name === LIST_ICONS_TOOL.name) {
    const allowed = new Set(['category']);
    if (
      Object.keys(args).some((k) => !allowed.has(k))
      || (args.category !== undefined
        && (typeof args.category !== 'string' || !args.category.trim() || args.category.length > 40))
    ) {
      return { kind: 'invalid_params', message: 'Invalid tool arguments' };
    }
    const categoryFilter = typeof args.category === 'string' ? args.category.trim() : null;
    const icons = categoryFilter === null
      ? NATIONAL_FOCUS_LUCIDE_ICONS
      : NATIONAL_FOCUS_LUCIDE_ICONS.filter((item) => item.category === categoryFilter);
    return {
      kind: 'tool_result',
      isError: false,
      value: {
        supported_prefixes: SUPPORTED_ICON_PREFIXES,
        categories: [...new Set(NATIONAL_FOCUS_LUCIDE_ICONS.map((item) => item.category))],
        count: icons.length,
        icons,
      },
    };
  }

  if (name === LIST_SKILLS_TOOL.name) {
    if (Object.keys(args).length > 0) {
      return { kind: 'invalid_params', message: 'Invalid tool arguments' };
    }
    return {
      kind: 'tool_result',
      isError: false,
      value: {
        skills: BUNDLED_SKILLS.map((s) => ({
          name: s.name,
          description: s.description,
          uri: s.uri,
          references: s.references.map((r) => ({ path: r.path, uri: r.uri })),
        })),
      },
    };
  }

  if (name === GET_SKILL_TOOL.name) {
    const allowed = new Set(['name', 'reference', 'include_references']);
    if (
      Object.keys(args).some((k) => !allowed.has(k))
      || typeof args.name !== 'string'
      || !args.name.trim()
      || (args.reference !== undefined && typeof args.reference !== 'string')
      || (args.include_references !== undefined && typeof args.include_references !== 'boolean')
    ) {
      return { kind: 'invalid_params', message: 'Invalid tool arguments' };
    }
    const skill = BUNDLED_SKILLS.find((s) => s.name === args.name || s.slug === args.name);
    if (!skill) {
      return {
        kind: 'tool_result',
        isError: true,
        value: { error: { code: 'skill_not_found', message: `Skill "${args.name}" not found.` } },
      };
    }
    if (args.reference !== undefined) {
      const ref = skill.references.find((r) => r.path === args.reference || r.uri === args.reference);
      if (!ref) {
        return {
          kind: 'tool_result',
          isError: true,
          value: {
            error: {
              code: 'reference_not_found',
              message: `Reference "${args.reference}" not found.`,
            },
          },
        };
      }
      return {
        kind: 'tool_result',
        isError: false,
        value: { name: skill.name, path: ref.path, uri: ref.uri, content: ref.content },
      };
    }
    const includeRefs = args.include_references === true;
    return {
      kind: 'tool_result',
      isError: false,
      value: {
        name: skill.name,
        description: skill.description,
        uri: skill.uri,
        content: skill.skill_md,
        references: skill.references.map((r) => ({
          path: r.path,
          uri: r.uri,
          ...(includeRefs ? { content: r.content } : {}),
        })),
      },
    };
  }

  return null;
}
