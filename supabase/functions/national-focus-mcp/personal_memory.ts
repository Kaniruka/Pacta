/**
 * Cohesive Personal Memory MCP module.
 *
 * Owns tool schemas, access gating, input validation, deterministic health hint
 * and payload projections, redacted audit summary formatting, instructions,
 * `refine_personal_memory` prompt assembly, and tool execution.
 */
import { BUNDLED_SKILLS } from './skills_bundle.ts';
import {
  isObject,
  StoreError,
  type JsonObject,
  type MemoryAccess,
  type Store,
  type ToolDispatchResult,
} from './mcp_types.ts';

export type { MemoryAccess };

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const PERSONAL_MEMORY_KINDS = new Set(['constraint', 'pattern', 'phase', 'preference']);
const MUTATE_TOP_KEYS = new Set([
  'expected_memory_revision',
  'core_summary',
  'entries',
  'change_summary',
]);
const MUTATE_ENTRY_KEYS = ['id', 'title', 'kind', 'when_to_read', 'content'] as const;

export type PersonalMemoryKind = 'constraint' | 'pattern' | 'phase' | 'preference';

export interface PersonalMemoryEntryInput {
  readonly id: string | null;
  readonly title: string;
  readonly kind: PersonalMemoryKind;
  readonly when_to_read: string;
  readonly content: string;
}

export interface PersonalMemoryHealthHint {
  readonly code: string;
  readonly message: string;
}

export const MEMORY_INDEX_TOOL = {
  name: 'get_personal_memory_index',
  description:
    'Read the user\'s account-level Personal Memory index: memory_revision, updated_at, the full core summary, a directory of topic entries (id, title, kind, when_to_read, char_count, updated_at — never content), deterministic health_hints and skill guidance. Read this at session start, then fetch only the entries whose when_to_read matches the task via get_personal_memory_entries.',
  inputSchema: { type: 'object', properties: {}, additionalProperties: false },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

export const MEMORY_ENTRIES_TOOL = {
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

export const MEMORY_MUTATE_TOOL = {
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

export const MEMORY_READ_TOOLS = [MEMORY_INDEX_TOOL, MEMORY_ENTRIES_TOOL];
export const MEMORY_TOOLS = [...MEMORY_READ_TOOLS, MEMORY_MUTATE_TOOL];

const MEMORY_TOOL_NAMES = new Set(MEMORY_TOOLS.map((item) => item.name));
const MEMORY_READWRITE_TOOL_NAMES = new Set([MEMORY_MUTATE_TOOL.name]);

export const PERSONAL_MEMORY_PROMPT = {
  name: 'refine_personal_memory',
  description:
    '内嵌 personal-memory 技能，一键启动个人记忆的冷启动 grill-me 深度梳理（cold_start）或定期修剪去沉积（cleanup）。',
  arguments: [
    {
      name: 'focus',
      description: '可选重心：cold_start（默认，深度梳理建库）或 cleanup（按 health_hints 与矛盾证据修剪）',
      required: false,
    },
  ],
};

/**
 * Personal Memory access is orthogonal to the National Focus endpoint mode:
 * it is read from the grant row on every request, so an in-place change takes
 * effect on the next call.
 */
export function parseMemoryAccess(metadata: unknown): MemoryAccess {
  const value = isObject(metadata) ? metadata.memory_access : undefined;
  return value === 'read' || value === 'readwrite' ? value : 'none';
}

export function memoryToolsForAccess(access: MemoryAccess) {
  if (access === 'none') return [];
  return access === 'readwrite' ? MEMORY_TOOLS : MEMORY_READ_TOOLS;
}

export function isPersonalMemoryTool(name: string): boolean {
  return MEMORY_TOOL_NAMES.has(name);
}

export function hasPersonalMemoryAccess(toolName: string, access: MemoryAccess): boolean {
  if (!MEMORY_TOOL_NAMES.has(toolName)) return true;
  if (access === 'none') return false;
  if (MEMORY_READWRITE_TOOL_NAMES.has(toolName) && access !== 'readwrite') return false;
  return true;
}

export function buildPersonalMemoryInstructions(access: MemoryAccess): string[] {
  if (access === 'none') return [];
  const lines = [
    'Personal Memory is enabled for this connection: read the bundled personal-memory skill once via get_skill({ "name": "personal-memory" }) before your first memory task, then call get_personal_memory_index at session start and get_personal_memory_entries with only the entry_ids whose when_to_read matches the task rather than loading every entry. Personal Memory lives in the user\'s Pacta cloud account and reaches this agent only through this explicitly granted connection; never repeat its content unprompted.',
  ];
  if (access === 'readwrite') {
    lines.push(
      'Personal Memory is writable for this connection: follow the personal-memory skill\'s confirmation gate — after the user explicitly confirms the exact summary and entry diff in chat, call mutate_personal_memory with expected_memory_revision (0 for the first write) and the full desired entries set; entries omitted from that set are deleted. On memory_changed, re-read get_personal_memory_index, merge your change into the new memory_revision, and retry.',
    );
  }
  return lines;
}

export function buildRefinePersonalMemoryPrompt(
  promptArgs: JsonObject,
  memoryAccess: MemoryAccess,
  skillMessages: ReadonlyArray<unknown>,
) {
  const focus =
    typeof promptArgs.focus === 'string' && promptArgs.focus.trim().toLowerCase() === 'cleanup'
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
  return {
    description: PERSONAL_MEMORY_PROMPT.description,
    messages: [
      ...skillMessages,
      {
        role: 'user',
        content: { type: 'text', text: memoryGuidance },
      },
    ],
  };
}

// Personal Memory projections: the SQL functions return the authoritative
// payload; this module narrows it to the documented contract so an unexpected
// extra key from the database never reaches a client.
function memorySkillPointer(recommendedSkill: unknown): JsonObject {
  const skill = BUNDLED_SKILLS.find(
    (s) => s.name === recommendedSkill || s.slug === recommendedSkill,
  );
  return skill
    ? { skill_uri: skill.uri, load_via_tool: `get_skill({ "name": "${skill.name}" })` }
    : {};
}

export function projectPersonalMemoryHealthHints(rawHints: unknown): PersonalMemoryHealthHint[] {
  if (!Array.isArray(rawHints)) return [];
  return rawHints.filter(isObject).map((hint) => ({
    code: String(hint.code ?? ''),
    message: String(hint.message ?? ''),
  }));
}

export function projectPersonalMemoryIndex(value: unknown): JsonObject {
  if (!isObject(value)) throw new StoreError('unavailable');
  const entries = Array.isArray(value.entries) ? value.entries : [];
  return {
    contract_version: 1,
    status: typeof value.status === 'string' ? value.status : 'available',
    memory_revision: Number.isSafeInteger(value.memory_revision) ? value.memory_revision : 0,
    updated_at: typeof value.updated_at === 'string' ? value.updated_at : null,
    core_summary: typeof value.core_summary === 'string' ? value.core_summary : '',
    entries: entries.filter(isObject).map((entry) => ({
      id: String(entry.id ?? ''),
      title: String(entry.title ?? ''),
      kind: String(entry.kind ?? ''),
      when_to_read: String(entry.when_to_read ?? ''),
      char_count: Number.isSafeInteger(entry.char_count) ? entry.char_count : 0,
      updated_at: typeof entry.updated_at === 'string' ? entry.updated_at : null,
    })),
    health_hints: projectPersonalMemoryHealthHints(value.health_hints),
    skill_guidance: isObject(value.skill_guidance)
      ? {
          recommended_skill: String(value.skill_guidance.recommended_skill ?? ''),
          guidance: String(value.skill_guidance.guidance ?? ''),
          ...memorySkillPointer(value.skill_guidance.recommended_skill),
        }
      : null,
  };
}

export function projectPersonalMemoryEntries(value: unknown): JsonObject {
  if (!isObject(value)) throw new StoreError('unavailable');
  const entries = Array.isArray(value.entries) ? value.entries : [];
  return {
    contract_version: 1,
    status: typeof value.status === 'string' ? value.status : 'available',
    memory_revision: Number.isSafeInteger(value.memory_revision) ? value.memory_revision : 0,
    updated_at: typeof value.updated_at === 'string' ? value.updated_at : null,
    entries: entries.filter(isObject).map((entry) => ({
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

export function projectPersonalMemoryMutation(value: unknown): JsonObject {
  if (!isObject(value)) throw new StoreError('unavailable');
  const entryIdsByTitle: Record<string, string> = {};
  if (isObject(value.entry_ids_by_title)) {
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

/**
 * Formats a redacted Personal Memory audit summary containing only the action,
 * entry count, and changed titles — never entry content or core summary text.
 */
export function formatRedactedMemoryAuditSummary(
  action: 'read_index' | 'read_entries' | 'mutate',
  options: {
    readonly entryCount: number;
    readonly changedTitles?: ReadonlyArray<string>;
    readonly coreSummaryChanged?: boolean;
  },
): string {
  if (action === 'read_index') {
    return `读取个人记忆索引（${options.entryCount} 条主题）`;
  }
  if (action === 'read_entries') {
    return `读取个人记忆条目（${options.entryCount} 条）`;
  }
  const parts: string[] = [];
  if (options.coreSummaryChanged) parts.push('更新核心摘要');
  const titles = (options.changedTitles ?? [])
    .map((title) => title.trim())
    .filter((title) => title.length > 0);
  if (titles.length > 0) {
    const shown = titles.slice(0, 5).join('、');
    parts.push(`条目：${shown}${titles.length > 5 ? '…' : ''}`);
  }
  const detail = parts.length > 0 ? `：${parts.join('；')}` : '';
  return `更新个人记忆（共 ${options.entryCount} 条${detail}）`;
}

function isStringLength(value: unknown, minimum: number, maximum: number): value is string {
  return typeof value === 'string' && value.length >= minimum && value.length <= maximum;
}

export function validateMemoryEntriesArgs(
  args: JsonObject,
): { ok: true; entryIds?: string[] } | { ok: false; message: string } {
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
    return { ok: false, message: 'Invalid tool arguments' };
  }
  return entryIds === undefined ? { ok: true } : { ok: true, entryIds: entryIds as string[] };
}

export function validateMemoryMutateArgs(
  args: JsonObject,
):
  | {
      ok: true;
      expectedRevision: number;
      coreSummary: string | null;
      changeSummary: string;
      entries: PersonalMemoryEntryInput[];
    }
  | { ok: false; message: string } {
  const entries = args.entries;
  if (
    Object.keys(args).some((k) => !MUTATE_TOP_KEYS.has(k))
    || !Number.isSafeInteger(args.expected_memory_revision)
    || Number(args.expected_memory_revision) < 0
    || (args.core_summary !== undefined
      && args.core_summary !== null
      && (typeof args.core_summary !== 'string' || args.core_summary.length > 4000))
    || !isStringLength(args.change_summary, 1, 240)
    || !Array.isArray(entries)
    || entries.length > 30
  ) {
    return { ok: false, message: 'Invalid memory write arguments' };
  }
  const seenIds = new Set<string>();
  const validatedEntries: PersonalMemoryEntryInput[] = [];
  for (const entry of entries) {
    if (
      !isObject(entry)
      || Object.keys(entry).length !== MUTATE_ENTRY_KEYS.length
      || Object.keys(entry).some((k) => !(MUTATE_ENTRY_KEYS as readonly string[]).includes(k))
      || !(entry.id === null || (typeof entry.id === 'string' && UUID_PATTERN.test(entry.id)))
      || !isStringLength(entry.title, 1, 60)
      || typeof entry.kind !== 'string'
      || !PERSONAL_MEMORY_KINDS.has(entry.kind)
      || !isStringLength(entry.when_to_read, 1, 160)
      || !isStringLength(entry.content, 1, 4000)
    ) {
      return { ok: false, message: 'Invalid memory write arguments' };
    }
    if (entry.id !== null) {
      if (seenIds.has(entry.id)) {
        return { ok: false, message: 'Invalid memory write arguments' };
      }
      seenIds.add(entry.id);
    }
    validatedEntries.push({
      id: entry.id,
      title: entry.title,
      kind: entry.kind as PersonalMemoryKind,
      when_to_read: entry.when_to_read,
      content: entry.content,
    });
  }
  return {
    ok: true,
    expectedRevision: Number(args.expected_memory_revision),
    coreSummary: (args.core_summary as string | null | undefined) ?? null,
    changeSummary: args.change_summary,
    entries: validatedEntries,
  };
}

export async function handlePersonalMemoryToolCall(params: {
  readonly name: string;
  readonly args: JsonObject;
  readonly tokenHash: string;
  readonly store: Store;
}): Promise<ToolDispatchResult> {
  const { name, args, tokenHash, store } = params;

  if (name === MEMORY_INDEX_TOOL.name) {
    if (Object.keys(args).length > 0) {
      return { kind: 'invalid_params', message: 'Invalid tool arguments' };
    }
    const raw = await store.rpc('get_personal_memory_index', {
      p_token_hash: tokenHash,
      p_tool_name: name,
    });
    return { kind: 'tool_result', value: projectPersonalMemoryIndex(raw), isError: false };
  }

  if (name === MEMORY_ENTRIES_TOOL.name) {
    const parsed = validateMemoryEntriesArgs(args);
    if (!parsed.ok) return { kind: 'invalid_params', message: parsed.message };
    const raw = await store.rpc('get_personal_memory_entries', {
      p_token_hash: tokenHash,
      ...(parsed.entryIds === undefined ? {} : { p_entry_ids: parsed.entryIds }),
      p_tool_name: name,
    });
    return { kind: 'tool_result', value: projectPersonalMemoryEntries(raw), isError: false };
  }

  const parsed = validateMemoryMutateArgs(args);
  if (!parsed.ok) return { kind: 'invalid_params', message: parsed.message };
  try {
    const raw = await store.rpc('mutate_personal_memory', {
      p_token_hash: tokenHash,
      p_expected_memory_revision: parsed.expectedRevision,
      p_core_summary: parsed.coreSummary,
      p_entries: parsed.entries,
      p_tool_name: name,
      p_change_summary: parsed.changeSummary,
    });
    return { kind: 'tool_result', value: projectPersonalMemoryMutation(raw), isError: false };
  } catch (e) {
    if (e instanceof StoreError && e.code === 'PT409') {
      return {
        kind: 'tool_result',
        value: {
          error: {
            code: 'memory_changed',
            recovery:
              'Call get_personal_memory_index to read the current memory_revision, merge your intended changes into that state, and retry mutate_personal_memory with the new expected_memory_revision.',
          },
        },
        isError: true,
      };
    }
    throw e;
  }
}
