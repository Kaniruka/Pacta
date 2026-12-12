/**
 * Cohesive Lighting Plan schedule MCP module (R5).
 *
 * Owns tool schemas, access gating, argument validation, the full-set
 * normalization that turns friendly drafts into v7 snapshot rows, conflict
 * projections (busy-only vs full read), audit summaries and tool execution.
 *
 * Non-lighting schedules never cross this boundary as rows: the SQL read
 * function returns only anonymized busy windows for busy-only connections and
 * the SQL write function keeps every non-lighting row byte-preserved.
 */
import {
  isObject,
  StoreError,
  type JsonObject,
  type ScheduleAccess,
  type Store,
  type ToolDispatchResult,
} from './mcp_types.ts';
import { projectNationalFocusMetadata } from './projection.ts';

export const SCHEDULE_READ_TOOL = {
  name: 'get_national_focus_schedules',
  description:
    'Read the Lighting Plan schedules linked to National Focus cards (title, notes, time window, recurrence rule, reminder) so you can inspect or adjust them before a write. With schedule access "lighting_plans_busy" other schedules appear only as anonymized busy windows (start/end/all-day, no titles or notes) for conflict avoidance; with "lighting_plans_full_read" they appear as full read-only rows. Pass an optional ISO window to bound the busy-window scan. This tool never touches task, focus or goal data.',
  inputSchema: {
    type: 'object',
    properties: {
      window_start_at: { type: 'string', description: 'Optional ISO 8601 start of the busy-window scan.' },
      window_end_at: { type: 'string', description: 'Optional ISO 8601 end of the busy-window scan.' },
      expected_revision: { type: 'integer', minimum: 1 },
    },
    additionalProperties: false,
  },
  annotations: { readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

export const SCHEDULE_WRITE_TOOL = {
  name: 'write_national_focus_lighting_schedules',
  description:
    'Replace the complete desired set of Lighting Plan schedules and recurring rules under expected_revision CAS. Only schedules linked to an existing National Focus card (card_id) can be sent; omitting an existing lighting-plan schedule or rule deletes it (its generated recurring instances are re-derived by the App). Non-lighting schedules are preserved byte-for-byte server-side and can never be edited, deleted or converted here. Read get_national_focus_schedules first, then send the full desired set. Starting or completing a schedule and the card lighting state itself are never changed by this tool.',
  inputSchema: {
    type: 'object',
    properties: {
      expected_revision: { type: 'integer', minimum: 1 },
      schedules: {
        type: 'array',
        maxItems: 400,
        items: {
          type: 'object',
          properties: {
            id: { type: 'string', minLength: 1, maxLength: 200 },
            card_id: { type: 'string', minLength: 1, maxLength: 200 },
            title: { type: 'string', minLength: 1, maxLength: 120 },
            notes: { type: 'string', maxLength: 4000 },
            starts_at: { type: 'string' },
            ends_at: { type: 'string' },
            all_day: { type: 'boolean' },
            all_day_start_date: { type: ['string', 'null'] },
            all_day_end_date_exclusive: { type: ['string', 'null'] },
            reminder_minutes_before: { type: ['integer', 'null'], minimum: 0, maximum: 10080 },
          },
          required: ['card_id', 'title', 'starts_at', 'ends_at'],
          additionalProperties: false,
        },
      },
      schedule_recurrences: {
        type: 'array',
        maxItems: 200,
        items: {
          type: 'object',
          properties: {
            id: { type: 'string', minLength: 1, maxLength: 200 },
            card_id: { type: 'string', minLength: 1, maxLength: 200 },
            title: { type: 'string', minLength: 1, maxLength: 120 },
            notes: { type: 'string', maxLength: 4000 },
            frequency: { type: 'string', enum: ['daily', 'weekly'] },
            weekdays: { type: 'array', maxItems: 7, items: { type: 'integer', minimum: 0, maximum: 6 } },
            first_date: { type: 'string' },
            end_date: { type: ['string', 'null'] },
            time_zone_id: { type: 'string', minLength: 1, maxLength: 64 },
            all_day: { type: 'boolean' },
            start_minutes_of_day: { type: 'integer', minimum: 0, maximum: 1439 },
            duration_minutes: { type: 'integer', minimum: 1 },
            day_span: { type: 'integer', minimum: 1 },
            shift_days: { type: 'integer', minimum: -3660, maximum: 3660 },
            reminder_minutes_before: { type: ['integer', 'null'], minimum: 0, maximum: 10080 },
          },
          required: [
            'card_id',
            'title',
            'frequency',
            'weekdays',
            'first_date',
            'time_zone_id',
            'start_minutes_of_day',
            'duration_minutes',
          ],
          additionalProperties: false,
        },
      },
      summary: { type: 'string', minLength: 1, maxLength: 200 },
    },
    required: ['expected_revision', 'schedules', 'schedule_recurrences', 'summary'],
    additionalProperties: false,
  },
  annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const SCHEDULE_READ_KEYS = new Set(['window_start_at', 'window_end_at', 'expected_revision']);
const SCHEDULE_WRITE_KEYS = new Set(['expected_revision', 'schedules', 'schedule_recurrences', 'summary']);
const SCHEDULE_INPUT_KEYS = new Set([
  'id', 'card_id', 'title', 'notes', 'starts_at', 'ends_at', 'all_day',
  'all_day_start_date', 'all_day_end_date_exclusive', 'reminder_minutes_before',
]);
const RULE_INPUT_KEYS = new Set([
  'id', 'card_id', 'title', 'notes', 'frequency', 'weekdays', 'first_date',
  'end_date', 'time_zone_id', 'all_day', 'start_minutes_of_day',
  'duration_minutes', 'day_span', 'shift_days', 'reminder_minutes_before',
]);

export const SCHEDULE_TOOL_NAMES = new Set([SCHEDULE_READ_TOOL.name, SCHEDULE_WRITE_TOOL.name]);

const SCHEDULE_LIMITATIONS =
  'Lighting Plans are passive one-way links to National Focus cards: creating, moving or deleting a plan never lights or extinguishes a card. Recurring rules are materialized lazily by the App; instances generated by a rule are managed by the App, not by MCP. Schedules reflect the latest uploaded cloud snapshot until the user downloads again.';

export function parseScheduleAccess(metadata: unknown): ScheduleAccess {
  const value = isObject(metadata) ? metadata.schedule_access : undefined;
  return value === 'lighting_plans_busy' || value === 'lighting_plans_full_read'
    ? value
    : 'none';
}

export function scheduleToolsForAccess(access: ScheduleAccess) {
  return access === 'none' ? [] : [SCHEDULE_READ_TOOL];
}

export function isScheduleTool(name: string): boolean {
  return SCHEDULE_TOOL_NAMES.has(name);
}

export function isScheduleWriteTool(name: string): boolean {
  return name === SCHEDULE_WRITE_TOOL.name;
}

export function hasScheduleAccess(name: string, access: ScheduleAccess): boolean {
  return access !== 'none' && SCHEDULE_TOOL_NAMES.has(name);
}

export function buildScheduleInstructions(access: ScheduleAccess, mode: string): string[] {
  if (access === 'none') return [];
  const lines = [
    'Lighting Plan schedule access is enabled for this connection: use get_national_focus_schedules before proposing schedule changes. These schedules are passive one-way links to National Focus cards; never treat a schedule as lighting a card and never edit task, focus, goal or quick-note data.',
  ];
  if (access === 'lighting_plans_busy') {
    lines.push(
      'Other schedules are exposed only as anonymized busy windows for conflict avoidance: they have starts, ends and all-day flags but no titles or notes, and they are strictly read-only.',
    );
  } else {
    lines.push(
      'This connection may also read full details (titles and notes) of non-lighting schedules as scheduling reference. They remain strictly read-only: never modify or delete them.',
    );
  }
  if (mode === 'readwrite') {
    lines.push(
      'Pre-write gate: show the exact lighting-plan schedule diff (times, titles, recurrence) and get explicit user confirmation before calling write_national_focus_lighting_schedules with expected_revision and the full desired lighting-plan set; omitted lighting plans are deleted.',
    );
  } else {
    lines.push('This endpoint is read-only; propose lighting-plan changes for the user to apply in Pacta App.');
  }
  return lines;
}

function epochToIso(value: unknown): string | null {
  if (typeof value !== 'number' || !Number.isFinite(value)) return null;
  return new Date(value * 1000).toISOString();
}

function isoToEpoch(value: string): number | null {
  const parsed = Date.parse(value);
  return Number.isFinite(parsed) ? Math.floor(parsed / 1000) : null;
}

function dateText(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return /^\d{4}-\d{2}-\d{2}$/.test(trimmed) ? trimmed : null;
}

function weekdayList(value: unknown): number[] | null {
  if (typeof value !== 'string') return null;
  try {
    const parsed = JSON.parse(value) as unknown;
    if (!Array.isArray(parsed)) return null;
    const days = parsed.filter((item) => Number.isSafeInteger(item) && item >= 0 && item <= 6);
    return days.length === parsed.length ? days : null;
  } catch {
    return null;
  }
}

function projectInstance(row: JsonObject): JsonObject {
  return {
    id: row.id,
    card_id: row.national_focus_card_id,
    title: row.title,
    notes: row.notes,
    starts_at: epochToIso(row.starts_at),
    ends_at: epochToIso(row.ends_at),
    all_day: row.all_day === 1 || row.all_day === true,
    all_day_start_date: row.all_day_start_date ?? null,
    all_day_end_date_exclusive: row.all_day_end_date_exclusive ?? null,
    reminder_minutes_before:
      Number.isSafeInteger(row.reminder_minutes_before) ? row.reminder_minutes_before : null,
    recurrence_id: row.recurrence_id ?? null,
    recurrence_series_id: row.recurrence_series_id ?? null,
    recurrence_date: row.recurrence_date ?? null,
    recurrence_time_zone_id: row.recurrence_time_zone_id ?? null,
    recurrence_start_minutes:
      Number.isSafeInteger(row.recurrence_start_minutes) ? row.recurrence_start_minutes : null,
  };
}

function projectRule(row: JsonObject): JsonObject {
  const days = weekdayList(row.weekdays);
  return {
    id: row.id,
    card_id: row.national_focus_card_id,
    title: row.title,
    notes: row.notes,
    frequency: row.frequency,
    weekdays: days ?? [],
    first_date: row.first_date,
    end_date: row.end_date ?? null,
    time_zone_id: row.time_zone_id,
    all_day: row.all_day === 1 || row.all_day === true,
    start_minutes_of_day: row.start_minutes_of_day,
    duration_minutes: row.duration_minutes,
    day_span: row.day_span,
    shift_days: row.shift_days,
    reminder_minutes_before:
      Number.isSafeInteger(row.reminder_minutes_before) ? row.reminder_minutes_before : null,
  };
}

function projectBusyWindow(row: JsonObject): JsonObject {
  return {
    starts_at: epochToIso(row.starts_at),
    ends_at: epochToIso(row.ends_at),
    all_day: row.all_day === 1 || row.all_day === true,
    all_day_start_date: row.all_day_start_date ?? null,
    all_day_end_date_exclusive: row.all_day_end_date_exclusive ?? null,
  };
}

function projectBusyRule(row: JsonObject): JsonObject {
  const days = weekdayList(row.weekdays);
  return {
    frequency: row.frequency,
    weekdays: days ?? [],
    first_date: row.first_date,
    end_date: row.end_date ?? null,
    time_zone_id: row.time_zone_id,
    all_day: row.all_day === 1 || row.all_day === true,
    start_minutes_of_day: row.start_minutes_of_day,
    duration_minutes: row.duration_minutes,
    day_span: row.day_span,
    shift_days: row.shift_days,
  };
}

export function projectScheduleSnapshot(raw: unknown): JsonObject {
  if (!isObject(raw)) throw new StoreError('unavailable');
  const metadata = projectNationalFocusMetadata(raw);
  const access = parseScheduleAccess(raw);
  const result: JsonObject = { metadata, schedule_access: access };
  if (metadata.status !== 'available') return result;
  const lighting = Array.isArray(raw.lighting_schedules) ? raw.lighting_schedules : [];
  const rules = Array.isArray(raw.lighting_plan_rules) ? raw.lighting_plan_rules : [];
  result.lighting_schedules = lighting.filter(isObject).map(projectInstance);
  result.lighting_plan_rules = rules.filter(isObject).map(projectRule);
  if (access === 'lighting_plans_full_read') {
    const other = Array.isArray(raw.other_schedules) ? raw.other_schedules : [];
    const otherRules = Array.isArray(raw.other_schedule_rules) ? raw.other_schedule_rules : [];
    result.other_schedules = other.filter(isObject).map((row) => ({
      ...projectInstance(row),
      title: row.title,
      notes: row.notes,
    }));
    result.other_schedule_rules = otherRules.filter(isObject).map(projectRule);
    result.other_read_only = true;
  } else {
    const busy = Array.isArray(raw.other_busy_windows) ? raw.other_busy_windows : [];
    const busyRules = Array.isArray(raw.other_rule_busy_windows)
      ? raw.other_rule_busy_windows
      : [];
    result.other_busy_windows = busy.filter(isObject).map(projectBusyWindow);
    result.other_rule_busy_windows = busyRules.filter(isObject).map(projectBusyRule);
    result.other_busy_anonymized = true;
  }
  return result;
}

async function auditRead(
  store: Store,
  tokenHash: string,
  toolName: string,
  summary: string,
  revision: unknown,
): Promise<void> {
  try {
    await store.rpc('record_national_focus_mcp_audit', {
      p_token_hash: tokenHash,
      p_tool_name: toolName,
      p_action_kind: 'read',
      p_summary: summary,
      p_snapshot_revision:
        typeof revision === 'number' && Number.isSafeInteger(revision) ? revision : null,
    });
  } catch {
    // Best-effort read audit never masks successful reads.
  }
}

async function handleScheduleRead(
  store: Store,
  tokenHash: string,
  args: JsonObject,
): Promise<ToolDispatchResult> {
  const start = args.window_start_at;
  const end = args.window_end_at;
  if (
    Object.keys(args).some((key) => !SCHEDULE_READ_KEYS.has(key))
    || (start !== undefined && (typeof start !== 'string' || isoToEpoch(start) === null))
    || (end !== undefined && (typeof end !== 'string' || isoToEpoch(end) === null))
    || ((start === undefined) !== (end === undefined))
    || (args.expected_revision !== undefined
      && (!Number.isSafeInteger(args.expected_revision) || Number(args.expected_revision) < 1))
  ) {
    return { kind: 'invalid_params', message: 'Invalid schedule query arguments' };
  }

  const raw = await store.rpc('read_national_focus_mcp_schedules_snapshot', {
    p_token_hash: tokenHash,
    ...(start === undefined ? {} : { p_window_start_at: start }),
    ...(end === undefined ? {} : { p_window_end_at: end }),
    ...(args.expected_revision === undefined ? {} : { p_expected_revision: args.expected_revision }),
  });
  const projected = projectScheduleSnapshot(raw);
  const metadata = projected.metadata as JsonObject;
  if (args.expected_revision !== undefined && metadata.revision !== args.expected_revision) {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata,
        error: {
          code: 'snapshot_changed',
          recovery: 'Read metadata again and restart the schedule query.',
        },
      },
    };
  }
  const lightingCount = Array.isArray(projected.lighting_schedules)
    ? projected.lighting_schedules.length
    : 0;
  await auditRead(
    store,
    tokenHash,
    SCHEDULE_READ_TOOL.name,
    `读取点亮计划日程（${lightingCount} 条）`,
    metadata.revision,
  );
  return {
    kind: 'tool_result',
    isError: false,
    value: { ...projected, limitations: SCHEDULE_LIMITATIONS },
  };
}

function isStringLength(value: unknown, minimum: number, maximum: number): value is string {
  return typeof value === 'string' && value.length >= minimum && value.length <= maximum;
}

function validateInstanceInput(value: unknown): string | null {
  if (!isObject(value) || Object.keys(value).some((key) => !SCHEDULE_INPUT_KEYS.has(key))) {
    return 'Invalid lighting schedule arguments';
  }
  if (
    !isStringLength(value.card_id, 1, 200)
    || !isStringLength(value.title, 1, 120)
    || (value.notes !== undefined && (!isStringLength(value.notes, 0, 4000)))
    || typeof value.starts_at !== 'string'
    || typeof value.ends_at !== 'string'
    || (value.id !== undefined && !isStringLength(value.id, 1, 200))
    || (value.all_day !== undefined && typeof value.all_day !== 'boolean')
    || (value.all_day_start_date !== undefined
      && value.all_day_start_date !== null
      && dateText(value.all_day_start_date) === null)
    || (value.all_day_end_date_exclusive !== undefined
      && value.all_day_end_date_exclusive !== null
      && dateText(value.all_day_end_date_exclusive) === null)
    || (value.reminder_minutes_before !== undefined
      && value.reminder_minutes_before !== null
      && (!Number.isSafeInteger(value.reminder_minutes_before)
        || Number(value.reminder_minutes_before) < 0
        || Number(value.reminder_minutes_before) > 10080))
  ) {
    return 'Invalid lighting schedule arguments';
  }
  const starts = isoToEpoch(value.starts_at);
  const ends = isoToEpoch(value.ends_at);
  if (starts === null || ends === null || ends <= starts) {
    return 'Lighting schedule window is invalid';
  }
  return null;
}

function validateRuleInput(value: unknown): string | null {
  if (!isObject(value) || Object.keys(value).some((key) => !RULE_INPUT_KEYS.has(key))) {
    return 'Invalid lighting schedule rule arguments';
  }
  if (
    !isStringLength(value.card_id, 1, 200)
    || !isStringLength(value.title, 1, 120)
    || (value.notes !== undefined && !isStringLength(value.notes, 0, 4000))
    || (value.id !== undefined && !isStringLength(value.id, 1, 200))
    || (value.frequency !== 'daily' && value.frequency !== 'weekly')
    || !Array.isArray(value.weekdays)
    || value.weekdays.length > 7
    || value.weekdays.some((day) => !Number.isSafeInteger(day) || Number(day) < 0 || Number(day) > 6)
    || dateText(value.first_date) === null
    || (value.end_date !== undefined
      && value.end_date !== null
      && dateText(value.end_date) === null)
    || !isStringLength(value.time_zone_id, 1, 64)
    || (value.all_day !== undefined && typeof value.all_day !== 'boolean')
    || !Number.isSafeInteger(value.start_minutes_of_day)
    || Number(value.start_minutes_of_day) < 0
    || Number(value.start_minutes_of_day) > 1439
    || !Number.isSafeInteger(value.duration_minutes)
    || Number(value.duration_minutes) < 1
    || (value.day_span !== undefined
      && (!Number.isSafeInteger(value.day_span) || Number(value.day_span) < 1))
    || (value.shift_days !== undefined
      && (!Number.isSafeInteger(value.shift_days)
        || Number(value.shift_days) < -3660
        || Number(value.shift_days) > 3660))
    || (value.reminder_minutes_before !== undefined
      && value.reminder_minutes_before !== null
      && (!Number.isSafeInteger(value.reminder_minutes_before)
        || Number(value.reminder_minutes_before) < 0
        || Number(value.reminder_minutes_before) > 10080))
  ) {
    return 'Invalid lighting schedule rule arguments';
  }
  if (value.frequency === 'daily' && value.weekdays.length > 0) {
    return 'A daily lighting plan rule must not list weekdays';
  }
  if (value.frequency === 'weekly' && value.weekdays.length === 0) {
    return 'A weekly lighting plan rule needs at least one weekday';
  }
  if (value.end_date != null && value.end_date !== null && value.end_date < value.first_date) {
    return 'A lighting plan rule cannot end before it starts';
  }
  return null;
}

function normalizeInstance(
  input: JsonObject,
  existing: JsonObject | null,
  ownerId: string,
  nowEpoch: number,
): JsonObject {
  const allDay = input.all_day === true;
  return {
    user_id: ownerId,
    id: typeof input.id === 'string' ? input.id : `mcp-schedule-${crypto.randomUUID()}`,
    title: input.title,
    notes: typeof input.notes === 'string' ? input.notes : '',
    starts_at: isoToEpoch(input.starts_at as string),
    ends_at: isoToEpoch(input.ends_at as string),
    all_day: allDay ? 1 : 0,
    all_day_start_date: allDay ? dateText(input.all_day_start_date) : null,
    all_day_end_date_exclusive: allDay ? dateText(input.all_day_end_date_exclusive) : null,
    is_completed: existing?.is_completed ?? 0,
    completed_at: existing?.completed_at ?? null,
    task_id: null,
    national_focus_card_id: input.card_id,
    reminder_minutes_before:
      Number.isSafeInteger(input.reminder_minutes_before) ? input.reminder_minutes_before : null,
    origin: existing?.origin ?? 'owned',
    source_ids: existing?.source_ids ?? '[]',
    source_names: existing?.source_names ?? '[]',
    source_event_id: existing?.source_event_id ?? null,
    occurrence_id: existing?.occurrence_id ?? null,
    event_identity: existing?.event_identity ?? null,
    recurrence_id: null,
    recurrence_series_id: null,
    recurrence_date: null,
    recurrence_time_zone_id: null,
    recurrence_start_minutes: null,
    is_recurrence_exception: 0,
    is_recurrence_cancelled: 0,
    created_at: existing?.created_at ?? nowEpoch,
    updated_at: nowEpoch,
  };
}

function normalizeRule(
  input: JsonObject,
  existing: JsonObject | null,
  ownerId: string,
  nowEpoch: number,
): JsonObject {
  const weekdays = [...new Set(input.weekdays as number[])].sort((a, b) => a - b);
  const id = typeof input.id === 'string' ? input.id : `mcp-rule-${crypto.randomUUID()}`;
  return {
    user_id: ownerId,
    id,
    frequency: input.frequency,
    weekdays: JSON.stringify(weekdays),
    first_date: input.first_date,
    end_date: input.end_date ?? null,
    time_zone_id: input.time_zone_id,
    all_day: input.all_day === true ? 1 : 0,
    start_minutes_of_day: input.start_minutes_of_day,
    duration_minutes: input.duration_minutes,
    day_span: Number.isSafeInteger(input.day_span) ? input.day_span : 1,
    shift_days: Number.isSafeInteger(input.shift_days) ? input.shift_days : 0,
    title: input.title,
    notes: typeof input.notes === 'string' ? input.notes : '',
    task_id: null,
    national_focus_card_id: input.card_id,
    reminder_minutes_before:
      Number.isSafeInteger(input.reminder_minutes_before) ? input.reminder_minutes_before : null,
    created_at: existing?.created_at ?? nowEpoch,
    updated_at: nowEpoch,
  };
}

function ruleKey(row: JsonObject): string {
  const days = weekdayList(row.weekdays) ?? [];
  return stableStringify({
    id: row.id,
    user_id: row.user_id,
    national_focus_card_id: row.national_focus_card_id,
    title: row.title,
    notes: row.notes,
    frequency: row.frequency,
    weekdays: [...new Set(days)].sort((a, b) => a - b),
    first_date: row.first_date,
    end_date: row.end_date ?? null,
    time_zone_id: row.time_zone_id,
    all_day: row.all_day,
    start_minutes_of_day: row.start_minutes_of_day,
    duration_minutes: row.duration_minutes,
    day_span: row.day_span,
    shift_days: row.shift_days,
    task_id: row.task_id ?? null,
    reminder_minutes_before: row.reminder_minutes_before ?? null,
  });
}

function stableStringify(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(',')}]`;
  if (isObject(value)) {
    return `{${Object.keys(value)
      .sort()
      .map((key) => `${JSON.stringify(key)}:${stableStringify(value[key])}`)
      .join(',')}}`;
  }
  return JSON.stringify(value) ?? 'null';
}

async function handleScheduleWrite(
  store: Store,
  tokenHash: string,
  args: JsonObject,
  now: () => Date,
): Promise<ToolDispatchResult> {
  if (
    Object.keys(args).some((key) => !SCHEDULE_WRITE_KEYS.has(key))
    || !Number.isSafeInteger(args.expected_revision)
    || Number(args.expected_revision) < 1
    || !Array.isArray(args.schedules)
    || args.schedules.length > 400
    || !Array.isArray(args.schedule_recurrences)
    || args.schedule_recurrences.length > 200
    || !isStringLength(args.summary, 1, 200)
  ) {
    return { kind: 'invalid_params', message: 'Invalid lighting schedule write arguments' };
  }
  for (const item of args.schedules) {
    const error = validateInstanceInput(item);
    if (error !== null) return { kind: 'invalid_params', message: error };
  }
  for (const item of args.schedule_recurrences) {
    const error = validateRuleInput(item);
    if (error !== null) return { kind: 'invalid_params', message: error };
  }

  const grantInfo = (await store.rpc('verify_national_focus_mcp_grant', {
    p_token_hash: tokenHash,
    p_required_scope: 'national_focus:readwrite',
  })) as JsonObject;
  const ownerId = String(grantInfo.user_id ?? '');
  if (!ownerId) throw new StoreError('28000');

  const snapshotRaw = (await store.rpc('read_national_focus_mcp_snapshot', {
    p_token_hash: tokenHash,
    p_expected_revision: args.expected_revision,
  })) as JsonObject;
  const metadata = projectNationalFocusMetadata(snapshotRaw);
  if (metadata.status !== 'available') {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata,
        error: {
          code: metadata.status,
          recovery: 'Ensure a v7 Cloud Data Snapshot is uploaded in Pacta App before writing.',
        },
      },
    };
  }
  if (metadata.revision !== args.expected_revision) {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata,
        error: {
          code: 'snapshot_changed',
          recovery: 'Read metadata again and retry against the new revision.',
        },
      },
    };
  }
  const snapshotTables = isObject(snapshotRaw.tables) ? snapshotRaw.tables : {};
  const cards = Array.isArray(snapshotTables.local_national_focus_cards)
    ? snapshotTables.local_national_focus_cards
    : [];
  const cardIds = new Set(
    cards.filter(isObject).map((card) => String(card.id)),
  );

  const schedulesRaw = (await store.rpc('read_national_focus_mcp_schedules_snapshot', {
    p_token_hash: tokenHash,
    p_expected_revision: args.expected_revision,
  })) as JsonObject;
  if (schedulesRaw.status !== 'available') {
    return {
      kind: 'tool_result',
      isError: true,
      value: {
        metadata: projectNationalFocusMetadata(schedulesRaw),
        error: {
          code: 'schedule_unavailable',
          recovery: 'Read get_national_focus_schedules again before writing.',
        },
      },
    };
  }
  const rawInstances = Array.isArray(schedulesRaw.lighting_schedules)
    ? schedulesRaw.lighting_schedules.filter(isObject)
    : [];
  const rawRules = Array.isArray(schedulesRaw.lighting_plan_rules)
    ? schedulesRaw.lighting_plan_rules.filter(isObject)
    : [];
  const instancesById = new Map(rawInstances.map((row) => [String(row.id), row]));
  const rulesById = new Map(rawRules.map((row) => [String(row.id), row]));

  for (const input of args.schedules) {
    if (!cardIds.has(String(input.card_id))) {
      return {
        kind: 'tool_result',
        isError: true,
        value: {
          metadata,
          error: {
            code: 'card_not_found',
            recovery: 'Lighting plans must link to an existing National Focus card id from the current tree or library.',
          },
        },
      };
    }
    if (typeof input.id === 'string') {
      const existing = instancesById.get(input.id);
      if (!existing) {
        return {
          kind: 'invalid_params',
          message: `Unknown lighting schedule id: ${input.id}`,
        };
      }
      if (existing.recurrence_id !== null && existing.recurrence_id !== undefined) {
        return {
          kind: 'invalid_params',
          message:
            'Recurring lighting-plan instances are managed by their rule; update or delete the rule instead.',
        };
      }
    }
  }
  for (const input of args.schedule_recurrences) {
    if (!cardIds.has(String(input.card_id))) {
      return {
        kind: 'tool_result',
        isError: true,
        value: {
          metadata,
          error: {
            code: 'card_not_found',
            recovery: 'Lighting plan rules must link to an existing National Focus card id.',
          },
        },
      };
    }
    if (typeof input.id === 'string' && !rulesById.has(input.id)) {
      return {
        kind: 'invalid_params',
        message: `Unknown lighting schedule rule id: ${input.id}`,
      };
    }
  }

  const nowEpoch = Math.floor(now().getTime() / 1000);
  const nextInstances = (args.schedules as JsonObject[]).map((input) =>
    normalizeInstance(
      input,
      typeof input.id === 'string' ? instancesById.get(input.id) ?? null : null,
      ownerId,
      nowEpoch,
    )
  );
  const nextRules = (args.schedule_recurrences as JsonObject[]).map((input) =>
    normalizeRule(
      input,
      typeof input.id === 'string' ? rulesById.get(input.id) ?? null : null,
      ownerId,
      nowEpoch,
    )
  );

  // Generated instances are App-managed: drop them only when their rule set
  // changes; an unchanged rule keeps its materialized instances untouched.
  const sortedKey = (rows: JsonObject[]) =>
    [...rows].map(ruleKey).sort().join('|');
  const rulesChanged = sortedKey(nextRules) !== sortedKey(rawRules);
  const preservedInstances = rulesChanged
    ? []
    : rawInstances.filter(
        (row) => row.recurrence_id !== null && row.recurrence_id !== undefined,
      );
  const finalInstances = [...preservedInstances, ...nextInstances].sort((a, b) =>
    String(a.id).localeCompare(String(b.id))
  );

  const writeRaw = (await store.rpc('write_national_focus_mcp_schedules', {
    p_token_hash: tokenHash,
    p_expected_revision: args.expected_revision,
    p_lighting_schedules: finalInstances,
    p_lighting_schedule_recurrences: nextRules,
    p_tool_name: SCHEDULE_WRITE_TOOL.name,
    p_summary: args.summary,
  })) as JsonObject;
  const writeMeta = projectNationalFocusMetadata(writeRaw);
  return {
    kind: 'tool_result',
    isError: false,
    value: {
      metadata: writeMeta,
      no_op: writeRaw.no_op === true,
      lighting_schedule_count: finalInstances.length,
      lighting_plan_rule_count: nextRules.length,
      summary: args.summary,
      reminder:
        'Cloud snapshot updated with automatic backup. Manually download in Pacta App to apply to a device. Lighting state and streak data were not touched.',
    },
  };
}

export async function handleScheduleToolCall(params: {
  readonly name: string;
  readonly args: JsonObject;
  readonly tokenHash: string;
  readonly store: Store;
  readonly now: () => Date;
}): Promise<ToolDispatchResult> {
  const { name, args, tokenHash, store, now } = params;
  if (name === SCHEDULE_READ_TOOL.name) {
    return handleScheduleRead(store, tokenHash, args);
  }
  if (name === SCHEDULE_WRITE_TOOL.name) {
    return handleScheduleWrite(store, tokenHash, args, now);
  }
  return { kind: 'invalid_params', message: 'Unknown schedule tool' };
}