import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHandler, hash, StoreError, type Store } from './handler.ts';

const issuer = 'https://example.supabase.co/functions/v1/national-focus-mcp';
const readonlyUrl = `${issuer}/mcp/readonly`;
const readwriteUrl = `${issuer}/mcp/readwrite`;
const ownerId = '11111111-1111-1111-1111-111111111111';
const roToken = `pacta_mcp_${'a'.repeat(64)}`;
const rwBusyToken = `pacta_mcp_${'b'.repeat(64)}`;
const rwFullToken = `pacta_mcp_${'c'.repeat(64)}`;
const rwNoScheduleToken = `pacta_mcp_${'d'.repeat(64)}`;

const epoch = (value: string) => Math.floor(Date.parse(value) / 1000);

type Grant = {
  id: string;
  user_id: string;
  label: string;
  scope: string;
  memory_access: string;
  schedule_access: string;
  allow_query_token: boolean;
};

function lightingInstance(overrides: Record<string, unknown> = {}) {
  return {
    user_id: ownerId,
    id: 'lp-1',
    title: '晨读计划',
    notes: '读完第三章',
    starts_at: epoch('2026-12-14T00:30:00Z'),
    ends_at: epoch('2026-12-14T01:00:00Z'),
    all_day: 0,
    all_day_start_date: null,
    all_day_end_date_exclusive: null,
    is_completed: 0,
    completed_at: null,
    task_id: null,
    national_focus_card_id: 'card-a',
    reminder_minutes_before: 10,
    origin: 'owned',
    source_ids: '[]',
    source_names: '[]',
    source_event_id: null,
    occurrence_id: null,
    event_identity: null,
    recurrence_id: null,
    recurrence_series_id: null,
    recurrence_date: null,
    recurrence_time_zone_id: null,
    recurrence_start_minutes: null,
    is_recurrence_exception: 0,
    is_recurrence_cancelled: 0,
    created_at: epoch('2026-12-01T00:00:00Z'),
    updated_at: epoch('2026-12-01T00:00:00Z'),
    ...overrides,
  };
}

function nonLightingInstance(overrides: Record<string, unknown> = {}) {
  return lightingInstance({
    id: 'nl-1',
    title: '私密会议',
    notes: '不要外传',
    national_focus_card_id: null,
    reminder_minutes_before: null,
    ...overrides,
  });
}

function rule(overrides: Record<string, unknown> = {}) {
  return {
    user_id: ownerId,
    id: 'rule-1',
    frequency: 'weekly',
    weekdays: '[1,3]',
    first_date: '2026-12-14',
    end_date: null,
    time_zone_id: 'Asia/Shanghai',
    all_day: 0,
    start_minutes_of_day: 510,
    duration_minutes: 30,
    day_span: 1,
    shift_days: 0,
    title: '晨读规律',
    notes: '',
    task_id: null,
    national_focus_card_id: 'card-a',
    reminder_minutes_before: null,
    created_at: epoch('2026-12-01T00:00:00Z'),
    updated_at: epoch('2026-12-01T00:00:00Z'),
    ...overrides,
  };
}

function failure(overrides: Record<string, unknown> = {}) {
  return {
    user_id: ownerId,
    id: 'failure-1',
    batch_id: 'batch-1',
    card_id: 'card-a',
    checkpoint_at: epoch('2026-12-10T20:00:00Z'),
    cause: 'missed_confirmation',
    failure_reason: '忘了确认',
    shared_explanation: null,
    tree_snapshot: JSON.stringify({
      cards: [{
        id: 'card-a', name: '晨读', triggerCondition: '', action: 'read',
        scope: null, exceptionNotes: null, isInTree: false, parentId: null,
        state: 'extinguished', successfulDays: 3, currentConsecutiveDays: 0,
        bestConsecutiveDays: 3, maintenanceCycleStarted: true,
        failureReason: '忘了确认', cascadeSourceCardId: null, cascadePriorState: null,
        createdAt: 1764547200, updatedAt: 1764547200,
      }],
      groups: [],
    }),
    review_disposition: 'accepted',
    reviewed_at: null,
    ...overrides,
  };
}

function fixtures() {
  const grants = new Map<string, Grant>();
  const auditLogs: Array<Record<string, unknown>> = [];
  let state = {
    revision: 2,
    cards: [{ user_id: ownerId, id: 'card-a', name: '晨读', action: 'read', state: 'lit' }],
    schedules: [
      lightingInstance(),
      nonLightingInstance(),
      lightingInstance({
        id: 'lp-rule-inst-1',
        recurrence_id: 'rule-1',
        recurrence_series_id: 'series-1',
        recurrence_date: '2026-12-14',
        recurrence_time_zone_id: 'Asia/Shanghai',
        recurrence_start_minutes: 510,
      }),
    ],
    rules: [
      rule(),
      rule({
        id: 'other-rule-1',
        title: '私密规律',
        notes: '不要外传',
        national_focus_card_id: null,
      }),
    ],
    failures: [failure()],
  };

  const grantFor = async (tokenHash: unknown): Promise<Grant> => {
    const value = typeof tokenHash === 'string' ? grants.get(tokenHash) : undefined;
    if (!value) throw new StoreError('28000');
    return value;
  };

  const metadata = (grant: Grant) => ({
    contract_version: 1,
    status: 'available',
    revision: state.revision,
    source_device: { id: 'phone', name: 'Android' },
    uploaded_at: '2026-12-12T01:00:00Z',
    data_updated_at: '2026-12-12T00:00:00Z',
    freshness: 'latest_manual_upload',
    memory_access: grant.memory_access,
    schedule_access: grant.schedule_access,
  });

  const store: Store = {
    async rpc(name, args) {
      if (name === 'verify_national_focus_mcp_grant') {
        const grant = await grantFor(args.p_token_hash);
        if (args.p_required_scope === 'national_focus:readwrite' && grant.scope !== 'national_focus:readwrite') {
          throw new StoreError('42501');
        }
        return grant;
      }
      if (name === 'read_national_focus_mcp_metadata') {
        const grant = await grantFor(args.p_token_hash);
        if (args.p_required_scope === 'national_focus:readwrite' && grant.scope !== 'national_focus:readwrite') {
          throw new StoreError('42501');
        }
        return metadata(grant);
      }
      if (name === 'read_national_focus_mcp_snapshot') {
        await grantFor(args.p_token_hash);
        if (args.p_expected_revision !== undefined && args.p_expected_revision !== state.revision) {
          throw new StoreError('PT409');
        }
        return {
          ...metadata(await grantFor(args.p_token_hash)),
          tables: {
            local_national_focus_cards: state.cards,
            local_national_focus_groups: [],
            local_national_focus_strengthening_levels: [],
            local_national_focus_maintenance: [],
          },
        };
      }
      if (name === 'read_national_focus_mcp_history_snapshot') {
        await grantFor(args.p_token_hash);
        if (args.p_expected_revision !== undefined && args.p_expected_revision !== state.revision) {
          throw new StoreError('PT409');
        }
        return {
          ...metadata(await grantFor(args.p_token_hash)),
          tables: { local_national_focus_failures: state.failures },
        };
      }
      if (name === 'read_national_focus_mcp_schedules_snapshot') {
        const grant = await grantFor(args.p_token_hash);
        if (grant.schedule_access === 'none') throw new StoreError('PT432');
        if (args.p_expected_revision !== undefined && args.p_expected_revision !== state.revision) {
          throw new StoreError('PT409');
        }
        const lighting = state.schedules.filter((row) => row.national_focus_card_id !== null);
        const lightingRules = state.rules.filter((row) => row.national_focus_card_id !== null);
        const others = state.schedules.filter((row) => row.national_focus_card_id === null);
        const otherRules = state.rules.filter((row) => row.national_focus_card_id === null);
        const result: Record<string, unknown> = {
          ...metadata(grant),
          lighting_schedules: lighting,
          lighting_plan_rules: lightingRules,
        };
        if (grant.schedule_access === 'lighting_plans_full_read') {
          result.other_schedules = others;
          result.other_schedule_rules = otherRules;
        } else {
          result.other_busy_windows = others.map((row) => ({
            starts_at: row.starts_at,
            ends_at: row.ends_at,
            all_day: row.all_day,
            all_day_start_date: row.all_day_start_date,
            all_day_end_date_exclusive: row.all_day_end_date_exclusive,
          }));
          result.other_rule_busy_windows = otherRules.map((row) => ({
            frequency: row.frequency,
            weekdays: row.weekdays,
            first_date: row.first_date,
            end_date: row.end_date,
            time_zone_id: row.time_zone_id,
            all_day: row.all_day,
            start_minutes_of_day: row.start_minutes_of_day,
            duration_minutes: row.duration_minutes,
            day_span: row.day_span,
            shift_days: row.shift_days,
          }));
        }
        return result;
      }
      if (name === 'write_national_focus_mcp_schedules') {
        const grant = await grantFor(args.p_token_hash);
        if (grant.schedule_access === 'none') throw new StoreError('PT432');
        if (args.p_expected_revision !== state.revision) throw new StoreError('PT409');
        const input = args.p_lighting_schedules as Record<string, unknown>[];
        const inputRules = args.p_lighting_schedule_recurrences as Record<string, unknown>[];
        if (input.some((row) => typeof row.national_focus_card_id !== 'string')) {
          throw new StoreError('42501');
        }
        if (inputRules.some((row) => typeof row.national_focus_card_id !== 'string')) {
          throw new StoreError('42501');
        }
        const nonLightingIds = new Set(
          state.schedules
            .filter((row) => row.national_focus_card_id === null)
            .map((row) => row.id),
        );
        if (input.some((row) => nonLightingIds.has(String(row.id)))) {
          throw new StoreError('42501');
        }
        const kept = state.schedules.filter((row) => row.national_focus_card_id === null);
        const keptRules = state.rules.filter((row) => row.national_focus_card_id === null);
        const nextSchedules = [...kept, ...input];
        const nextRules = [...keptRules, ...inputRules];
        const same = JSON.stringify(nextSchedules) === JSON.stringify(state.schedules)
          && JSON.stringify(nextRules) === JSON.stringify(state.rules);
        if (same) {
          return { ...metadata(grant), no_op: true, revision: state.revision };
        }
        state = { ...state, revision: state.revision + 1, schedules: nextSchedules, rules: nextRules };
        auditLogs.push({
          p_tool_name: args.p_tool_name,
          p_action_kind: 'write',
          p_summary: args.p_summary,
          p_snapshot_revision: state.revision,
        });
        return { ...metadata(grant), no_op: false, revision: state.revision };
      }
      if (name === 'write_national_focus_mcp_failure_review') {
        const grant = await grantFor(args.p_token_hash);
        if (grant.scope !== 'national_focus:readwrite') throw new StoreError('42501');
        if (args.p_expected_revision !== state.revision) throw new StoreError('PT409');
        const updates = args.p_updates as Array<Record<string, unknown>>;
        for (const update of updates) {
          const index = state.failures.findIndex((row) => row.id === update.id);
          if (index < 0) throw new StoreError('22023');
          state.failures[index] = {
            ...state.failures[index],
            shared_explanation: update.shared_explanation,
            failure_reason: update.failure_reason,
            reviewed_at: update.reviewed_at,
          };
        }
        state = { ...state, revision: state.revision + 1 };
        auditLogs.push({
          p_tool_name: args.p_tool_name,
          p_action_kind: 'write',
          p_summary: args.p_summary,
          p_snapshot_revision: state.revision,
        });
        return { ...metadata(grant), no_op: false, revision: state.revision, updated_count: updates.length };
      }
      if (name === 'record_national_focus_mcp_audit') {
        auditLogs.push(args);
        return null;
      }
      throw new Error(`Unexpected RPC ${name}`);
    },
  };

  const handle = createHandler({
    issuer,
    store,
    now: () => new Date('2026-12-13T02:00:00Z'),
  });

  async function post(url: string, token: string, body: unknown) {
    const response = await handle(
      new Request(url, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      }),
    );
    return response;
  }

  return {
    post,
    grants,
    auditLogs,
    getState: () => state,
    setGrants: (map: Map<string, Grant>) => {
      grants.clear();
      for (const [key, value] of map) grants.set(key, value);
    },
  };
}

const rpc = (method: string, params?: Record<string, unknown>, id: string | number = 1) => ({
  jsonrpc: '2.0',
  id,
  method,
  ...(params === undefined ? {} : { params }),
});

const toolCall = (name: string, args: Record<string, unknown>, id: string | number = 1) =>
  rpc('tools/call', { name, arguments: args }, id);

async function baseGrants() {
  return new Map<string, Grant>([
    [
      await hash(roToken),
      {
        id: 'grant-ro',
        user_id: ownerId,
        label: 'Codex Read',
        scope: 'national_focus:read',
        memory_access: 'none',
        schedule_access: 'none',
        allow_query_token: false,
      },
    ],
    [
      await hash(rwBusyToken),
      {
        id: 'grant-rw-busy',
        user_id: ownerId,
        label: 'Claude Busy',
        scope: 'national_focus:readwrite',
        memory_access: 'none',
        schedule_access: 'lighting_plans_busy',
        allow_query_token: false,
      },
    ],
    [
      await hash(rwFullToken),
      {
        id: 'grant-rw-full',
        user_id: ownerId,
        label: 'Claude Full',
        scope: 'national_focus:readwrite',
        memory_access: 'none',
        schedule_access: 'lighting_plans_full_read',
        allow_query_token: false,
      },
    ],
    [
      await hash(rwNoScheduleToken),
      {
        id: 'grant-rw-none',
        user_id: ownerId,
        label: 'Claude No Schedule',
        scope: 'national_focus:readwrite',
        memory_access: 'none',
        schedule_access: 'none',
        allow_query_token: false,
      },
    ],
  ]);
}

const toolNames = (body: any): string[] =>
  (body.result.tools as Array<{ name: string }>).map((tool) => tool.name);

test('schedule tools stay hidden at none, appear per access, and the write tool needs readwrite', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const roNone = await (await f.post(readonlyUrl, roToken, rpc('tools/list'))).json();
  assert.equal(toolNames(roNone).includes('get_national_focus_schedules'), false);
  assert.equal(toolNames(roNone).includes('write_national_focus_lighting_schedules'), false);

  const rwNone = await (await f.post(readwriteUrl, rwNoScheduleToken, rpc('tools/list'))).json();
  assert.equal(toolNames(rwNone).includes('get_national_focus_schedules'), false);

  const rwBusy = await (await f.post(readwriteUrl, rwBusyToken, rpc('tools/list'))).json();
  assert.equal(toolNames(rwBusy).includes('get_national_focus_schedules'), true);
  assert.equal(toolNames(rwBusy).includes('write_national_focus_lighting_schedules'), true);
  assert.equal(toolNames(rwBusy).includes('update_national_focus_failure_review'), true);

  const roBusy = await (await f.post(readonlyUrl, rwBusyToken, rpc('tools/list'))).json();
  assert.equal(toolNames(roBusy).includes('get_national_focus_schedules'), true);
  assert.equal(toolNames(roBusy).includes('write_national_focus_lighting_schedules'), false);
  assert.equal(toolNames(roBusy).includes('update_national_focus_failure_review'), false);
});

test('calling a schedule tool at none returns 403 schedule_access_disabled', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const response = await f.post(
    readwriteUrl,
    rwNoScheduleToken,
    toolCall('get_national_focus_schedules', {}),
  );
  assert.equal(response.status, 403);
  const body = await response.json();
  assert.equal(body.error, 'schedule_access_disabled');
});

test('busy access returns full lighting plans but only anonymized busy windows for other schedules', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const response = await f.post(
    readwriteUrl,
    rwBusyToken,
    toolCall('get_national_focus_schedules', {}),
  );
  const body = await response.json();
  const value = body.result.structuredContent;
  const lighting = value.lighting_schedules as Array<Record<string, unknown>>;
  assert.equal(lighting.length, 2);
  assert.equal(lighting[0].title, '晨读计划');
  assert.equal(lighting[0].starts_at, '2026-12-14T00:30:00.000Z');
  assert.equal(value.other_busy_anonymized, true);
  const busy = value.other_busy_windows as Array<Record<string, unknown>>;
  assert.equal(busy.length, 1);
  assert.equal('title' in busy[0], false);
  assert.equal('notes' in busy[0], false);
  assert.equal(busy[0].starts_at, '2026-12-14T00:30:00.000Z');
  const busyRules = value.other_rule_busy_windows as Array<Record<string, unknown>>;
  assert.equal('title' in busyRules[0], false);
  assert.deepEqual(busyRules[0].weekdays, [1, 3]);
  const serialized = JSON.stringify(value);
  assert.equal(serialized.includes('私密会议'), false);
  assert.equal(serialized.includes('不要外传'), false);
  assert.equal(serialized.includes('私密规律'), false);
});

test('full read access returns full read-only rows for non-lighting schedules', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const body = await (
    await f.post(readwriteUrl, rwFullToken, toolCall('get_national_focus_schedules', {}))
  ).json();
  const value = body.result.structuredContent;
  assert.equal(value.other_read_only, true);
  const other = value.other_schedules as Array<Record<string, unknown>>;
  assert.equal(other[0].title, '私密会议');
  assert.equal(other[0].notes, '不要外传');
  const otherRules = value.other_schedule_rules as Array<Record<string, unknown>>;
  assert.equal(otherRules[0].title, '私密规律');
  assert.equal('task_id' in otherRules[0], false);
});

test('write tool creates lighting plans and recurring rules while preserving non-lighting rows', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const body = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('write_national_focus_lighting_schedules', {
        expected_revision: 2,
        schedules: [
          {
            id: 'lp-1',
            card_id: 'card-a',
            title: '晨读计划',
            notes: '读完第四章',
            starts_at: '2026-12-15T00:30:00Z',
            ends_at: '2026-12-15T01:00:00Z',
            reminder_minutes_before: 5,
          },
          {
            card_id: 'card-a',
            title: '晚间复盘计划',
            starts_at: '2026-12-15T12:00:00Z',
            ends_at: '2026-12-15T12:20:00Z',
          },
        ],
        schedule_recurrences: [
          {
            id: 'rule-1',
            card_id: 'card-a',
            title: '晨读规律',
            frequency: 'weekly',
            weekdays: [3, 1, 1],
            first_date: '2026-12-14',
            time_zone_id: 'Asia/Shanghai',
            start_minutes_of_day: 510,
            duration_minutes: 30,
          },
        ],
        summary: '调整点亮计划',
      }),
    )
  ).json();
  assert.equal(body.result.isError, false);
  const value = body.result.structuredContent;
  assert.equal(value.no_op, false);
  // The unchanged rule keeps its App-managed generated instance.
  assert.equal(value.lighting_schedule_count, 3);
  assert.equal(value.lighting_plan_rule_count, 1);

  const state = f.getState();
  assert.equal(state.revision, 3);
  const nonLighting = state.schedules.find((row) => row.id === 'nl-1')!;
  assert.equal(nonLighting.title, '私密会议');
  assert.equal(nonLighting.notes, '不要外传');
  const newRule = state.rules.find((row) => row.id === 'rule-1')!;
  assert.equal(newRule.weekdays, '[1,3]');
  const created = state.schedules.find((row) => row.title === '晚间复盘计划')!;
  assert.match(String(created.id), /^mcp-schedule-/);
  assert.equal(created.user_id, ownerId);
  assert.equal(created.origin, 'owned');
  // The rule was sent unchanged, so its generated instance is preserved.
  assert.equal(state.schedules.some((row) => row.id === 'lp-rule-inst-1'), true);
  assert.ok(f.auditLogs.some((log) => log.p_action_kind === 'write'));
});

test('write tool rejects converting a non-lighting schedule and unknown lighting ids', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  // The tool layer refuses an id it never exposed as a lighting plan; the SQL
  // function independently refuses converting a non-lighting row (live test).
  const convert = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('write_national_focus_lighting_schedules', {
        expected_revision: 2,
        schedules: [
          {
            id: 'nl-1',
            card_id: 'card-a',
            title: '伪装点亮计划',
            starts_at: '2026-12-15T00:30:00Z',
            ends_at: '2026-12-15T01:00:00Z',
          },
        ],
        schedule_recurrences: [],
        summary: '尝试改写非点亮计划',
      }),
    )
  ).json();
  assert.equal(convert.error.code, -32602);
  assert.match(convert.error.message, /Unknown lighting schedule id/);

  const unknown = await f.post(
    readwriteUrl,
    rwBusyToken,
    toolCall('write_national_focus_lighting_schedules', {
      expected_revision: 2,
      schedules: [
        {
          id: 'missing-id',
          card_id: 'card-a',
          title: '未知',
          starts_at: '2026-12-15T00:30:00Z',
          ends_at: '2026-12-15T01:00:00Z',
        },
      ],
      schedule_recurrences: [],
      summary: '未知 id',
    }),
  );
  const body = await unknown.json();
  assert.equal(body.error.code, -32602);
  assert.match(body.error.message, /Unknown lighting schedule id/);
});

test('weekly lighting schedule rules accept ISO Sunday (7) and reject 0 or 8', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const writeSun = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('write_national_focus_lighting_schedules', {
        expected_revision: 2,
        schedules: [],
        schedule_recurrences: [
          {
            card_id: 'card-a',
            title: '周日复盘规律',
            frequency: 'weekly',
            weekdays: [7, 1],
            first_date: '2026-12-14',
            time_zone_id: 'Asia/Shanghai',
            start_minutes_of_day: 510,
            duration_minutes: 30,
          },
        ],
        summary: '写入周日规律',
      }),
    )
  ).json();
  assert.equal(writeSun.result.isError, false);
  const storedRule = f.getState().rules.find((row) => row.title === '周日复盘规律')!;
  assert.equal(storedRule.weekdays, '[1,7]');

  const readBack = await (
    await f.post(readwriteUrl, rwBusyToken, toolCall('get_national_focus_schedules', {}))
  ).json();
  const readRule = (readBack.result.structuredContent.lighting_plan_rules as Array<Record<string, unknown>>)
    .find((row) => row.id === storedRule.id)!;
  assert.deepEqual(readRule.weekdays, [1, 7]);

  for (const invalidDay of [0, 8]) {
    const badWeekday = await (
      await f.post(
        readwriteUrl,
        rwBusyToken,
        toolCall('write_national_focus_lighting_schedules', {
          expected_revision: 3,
          schedules: [],
          schedule_recurrences: [
            {
              card_id: 'card-a',
              title: '非法星期',
              frequency: 'weekly',
              weekdays: [invalidDay],
              first_date: '2026-12-14',
              time_zone_id: 'Asia/Shanghai',
              start_minutes_of_day: 510,
              duration_minutes: 30,
            },
          ],
          summary: '非法星期测试',
        }),
      )
    ).json();
    assert.equal(badWeekday.error.code, -32602);
    assert.match(badWeekday.error.message, /Invalid lighting schedule rule arguments/);
  }
});

test('write tool returns snapshot_changed on CAS mismatch and rejects unknown cards', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const stale = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('write_national_focus_lighting_schedules', {
        expected_revision: 1,
        schedules: [],
        schedule_recurrences: [],
        summary: '过期 revision',
      }),
    )
  ).json();
  assert.equal(stale.result.isError, true);
  assert.equal(stale.result.structuredContent.error.code, 'snapshot_changed');

  const badCard = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('write_national_focus_lighting_schedules', {
        expected_revision: 2,
        schedules: [
          {
            card_id: 'card-missing',
            title: '错卡',
            starts_at: '2026-12-15T00:30:00Z',
            ends_at: '2026-12-15T01:00:00Z',
          },
        ],
        schedule_recurrences: [],
        summary: '未知卡片',
      }),
    )
  ).json();
  assert.equal(badCard.result.isError, true);
  assert.equal(badCard.result.structuredContent.error.code, 'card_not_found');
});

test('failure review updates only the editable layer and rejects unknown ids', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const body = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('update_national_focus_failure_review', {
        expected_revision: 2,
        updates: [
          {
            id: 'failure-1',
            shared_explanation: '睡前复盘时间不足',
            failure_reason: '手机不在身边',
            reviewed_at: epoch('2026-12-13T00:00:00Z'),
          },
        ],
        summary: '与用户完成失败复盘',
      }),
    )
  ).json();
  assert.equal(body.result.isError, false);
  const value = body.result.structuredContent;
  assert.equal(value.updated_count, 1);
  assert.equal(value.no_op, false);
  assert.deepEqual(value.updated_failure_ids, ['failure-1']);

  const updated = f.getState().failures[0];
  assert.equal(updated.shared_explanation, '睡前复盘时间不足');
  assert.equal(updated.failure_reason, '手机不在身边');
  assert.equal(updated.reviewed_at, epoch('2026-12-13T00:00:00Z'));
  assert.match(String(updated.tree_snapshot), /"id":"card-a"/);
  assert.equal(updated.cause, 'missed_confirmation');
  assert.equal(updated.batch_id, 'batch-1');
  assert.equal(updated.card_id, 'card-a');

  const missing = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('update_national_focus_failure_review', {
        expected_revision: 3,
        updates: [
          {
            id: 'failure-missing',
            shared_explanation: null,
            failure_reason: null,
            reviewed_at: null,
          },
        ],
        summary: '未知记录',
      }),
    )
  ).json();
  assert.equal(missing.result.isError, true);
  assert.equal(missing.result.structuredContent.error.code, 'failure_not_found');
});

test('failure review rejects incomplete rows, extra fields and CAS mismatch', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const incomplete = await f.post(
    readwriteUrl,
    rwBusyToken,
    toolCall('update_national_focus_failure_review', {
      expected_revision: 2,
      updates: [{ id: 'failure-1', shared_explanation: '只改一项' }],
      summary: '缺字段',
    }),
  );
  const incompleteBody = await incomplete.json();
  assert.equal(incompleteBody.error.code, -32602);

  const extra = await f.post(
    readwriteUrl,
    rwBusyToken,
    toolCall('update_national_focus_failure_review', {
      expected_revision: 2,
      updates: [
        {
          id: 'failure-1',
          shared_explanation: null,
          failure_reason: null,
          reviewed_at: null,
          tree_snapshot: '{}',
        },
      ],
      summary: '越权字段',
    }),
  );
  const extraBody = await extra.json();
  assert.equal(extraBody.error.code, -32602);

  const stale = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      toolCall('update_national_focus_failure_review', {
        expected_revision: 1,
        updates: [
          {
            id: 'failure-1',
            shared_explanation: null,
            failure_reason: null,
            reviewed_at: null,
          },
        ],
        summary: '过期 revision',
      }),
    )
  ).json();
  assert.equal(stale.result.isError, true);
  assert.equal(stale.result.structuredContent.error.code, 'snapshot_changed');
});

test('instructions and review prompt guide collaborative review and schedule access per mode/access', async () => {
  const f = fixtures();
  f.setGrants(await baseGrants());

  const busyInit = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      rpc('initialize', { protocolVersion: '2025-11-25' }),
    )
  ).json();
  const busyInstructions = busyInit.result.instructions as string;
  assert.match(busyInstructions, /Lighting Plan schedule access is enabled/);
  assert.match(busyInstructions, /anonymized busy windows/);
  assert.match(busyInstructions, /update_national_focus_failure_review/);

  const fullInit = await (
    await f.post(
      readwriteUrl,
      rwFullToken,
      rpc('initialize', { protocolVersion: '2025-11-25' }),
    )
  ).json();
  assert.match(fullInit.result.instructions as string, /full details \(titles and notes\)/);

  const noScheduleInit = await (
    await f.post(
      readwriteUrl,
      rwNoScheduleToken,
      rpc('initialize', { protocolVersion: '2025-11-25' }),
    )
  ).json();
  assert.equal((noScheduleInit.result.instructions as string).includes('Lighting Plan schedule access'), false);

  const rwPrompt = await (
    await f.post(
      readwriteUrl,
      rwBusyToken,
      rpc('prompts/get', { name: 'review_national_focus_failures', arguments: { days: '30' } }),
    )
  ).json();
  const rwText = JSON.stringify(rwPrompt.result.messages);
  assert.match(rwText, /update_national_focus_failure_review/);

  const roPrompt = await (
    await f.post(
      readonlyUrl,
      roToken,
      rpc('prompts/get', { name: 'review_national_focus_failures', arguments: { days: '30' } }),
    )
  ).json();
  const roText = JSON.stringify(roPrompt.result.messages);
  assert.equal(
    roText.includes('用户明确确认后，调用 update_national_focus_failure_review'),
    false,
  );
  assert.match(roText, /当前为只读连接/);
  assert.match(roText, /由用户在 Pacta App 内填写/);
});