import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHandler, hash, StoreError, type Store } from './handler.ts';
import {
  formatRedactedMemoryAuditSummary,
  projectPersonalMemoryHealthHints,
} from './personal_memory.ts';

const issuer = 'https://example.supabase.co/functions/v1/national-focus-mcp';
const readonlyUrl = `${issuer}/mcp/readonly`;
const readwriteUrl = `${issuer}/mcp/readwrite`;
const noneToken = `pacta_mcp_${'c'.repeat(64)}`;
const readToken = `pacta_mcp_${'d'.repeat(64)}`;
const readwriteNoneToken = `pacta_mcp_${'f'.repeat(64)}`;
const readwriteToken = `pacta_mcp_${'e'.repeat(64)}`;
const ownerId = '22222222-2222-2222-2222-222222222222';
const entryOneId = '11111111-1111-4111-8111-111111111111';
const entryTwoId = '22222222-2222-4222-8222-222222222222';

const INDEX_TOOL = 'get_personal_memory_index';
const ENTRIES_TOOL = 'get_personal_memory_entries';
const MUTATE_TOOL = 'mutate_personal_memory';

function mutationPayload() {
  return {
    status: 'available',
    no_op: false,
    memory_revision: 4,
    updated_at: '2026-12-06T02:00:00Z',
    entry_count: 2,
    core_summary_changed: true,
    entry_ids_by_title: { '新条目': '44444444-4444-4444-8444-444444444444' },
  };
}

function memoryPayload() {
  return {
    contract_version: 1,
    status: 'available',
    memory_revision: 3,
    updated_at: '2026-12-06T01:00:00Z',
    core_summary: 'CORE_SUMMARY_SECRET：作息容易被信息流拖垮。',
    entries: [
      {
        id: entryOneId,
        title: '作息边界',
        kind: 'constraint',
        when_to_read: '设计或调整晨间卡片时',
        char_count: 14,
        updated_at: '2026-12-05T01:00:00Z',
      },
      {
        id: entryTwoId,
        title: '精力低谷',
        kind: 'phase',
        when_to_read: '用户提到最近状态变差时',
        char_count: 18,
        updated_at: '2026-10-01T01:00:00Z',
      },
    ],
    health_hints: [
      {
        code: 'stale_phase_entry',
        message: '存在超过 30 天未更新的阶段条目（phase）：精力低谷。',
      },
    ],
    skill_guidance: {
      recommended_skill: 'personal-memory',
      guidance: '先读索引与 when_to_read 指针，只按需拉取相关条目正文。',
    },
  };
}

function fullEntries() {
  return [
    {
      id: entryOneId,
      title: '作息边界',
      kind: 'constraint',
      when_to_read: '设计或调整晨间卡片时',
      content: 'BODY_SECRET_ONE：23:00 后禁用限制组 App。',
      created_at: '2026-11-01T01:00:00Z',
      updated_at: '2026-12-05T01:00:00Z',
    },
    {
      id: entryTwoId,
      title: '精力低谷',
      kind: 'phase',
      when_to_read: '用户提到最近状态变差时',
      content: 'BODY_SECRET_TWO：最近两周下午精力明显下降。',
      created_at: '2026-10-01T01:00:00Z',
      updated_at: '2026-10-01T01:00:00Z',
    },
  ];
}

function fixture() {
  let denied = false;
  const auditLogs: Array<Record<string, unknown>> = [];
  const mutationCalls: Array<Record<string, unknown>> = [];
  const calls: Array<{ name: string; args: Record<string, unknown> }> = [];
  let nextRpcFailure: StoreError | null = null;
  let currentRevision = 3;

  const grantFor = async (tokenHash: unknown, requiredScope: unknown) => {
    if (denied) throw new StoreError('28000');
    const noneHash = await hash(noneToken);
    const readHash = await hash(readToken);
    const readwriteNoneHash = await hash(readwriteNoneToken);
    const readwriteHash = await hash(readwriteToken);
    if (tokenHash === readwriteHash) {
      return {
        grant_id: 'grant-rw',
        user_id: ownerId,
        label: 'Antigravity RW',
        scope: 'national_focus:readwrite',
        memory_access: 'readwrite',
      };
    }
    if (tokenHash === readwriteNoneHash) {
      return {
        grant_id: 'grant-rw-none',
        user_id: ownerId,
        label: 'Antigravity RW without memory',
        scope: 'national_focus:readwrite',
        memory_access: 'none',
      };
    }
    if (tokenHash === readHash) {
      return {
        grant_id: 'grant-read',
        user_id: ownerId,
        label: 'Claude Read',
        scope: 'national_focus:read',
        memory_access: 'read',
      };
    }
    if (tokenHash === noneHash) {
      if (requiredScope === 'national_focus:readwrite') throw new StoreError('42501');
      return {
        grant_id: 'grant-none',
        user_id: ownerId,
        label: 'Codex No Memory',
        scope: 'national_focus:read',
        memory_access: 'none',
      };
    }
    throw new StoreError('28000');
  };

  const store: Store = {
    async rpc(name, args) {
      calls.push({ name, args });
      if (nextRpcFailure) {
        const failure = nextRpcFailure;
        nextRpcFailure = null;
        throw failure;
      }
      if (name === 'verify_national_focus_mcp_grant') {
        return grantFor(args.p_token_hash, args.p_required_scope);
      }
      if (name === 'read_national_focus_mcp_metadata') {
        const grant = await grantFor(args.p_token_hash, args.p_required_scope);
        return {
          contract_version: 1,
          status: 'available',
          revision: 2,
          source_device: { id: 'phone', name: 'Android' },
          uploaded_at: '2026-10-21T01:00:00Z',
          data_updated_at: '2026-10-20T23:00:00Z',
          freshness: 'latest_manual_upload',
          memory_access: grant.memory_access,
        };
      }
      if (name === 'get_personal_memory_index') {
        const grant = await grantFor(args.p_token_hash, 'national_focus:read');
        if (grant.memory_access === 'none') throw new StoreError('PT403');
        auditLogs.push({
          p_tool_name: args.p_tool_name,
          p_action_kind: 'read',
          p_summary: '读取个人记忆索引（2 条主题）',
        });
        return memoryPayload();
      }
      if (name === 'get_personal_memory_entries') {
        const grant = await grantFor(args.p_token_hash, 'national_focus:read');
        if (grant.memory_access === 'none') throw new StoreError('PT403');
        const requested = args.p_entry_ids;
        const entries = fullEntries();
        if (requested !== undefined) {
          if (!Array.isArray(requested)) throw new StoreError('22023');
          const wanted = new Set(requested as string[]);
          return {
            contract_version: 1,
            status: 'available',
            memory_revision: 3,
            updated_at: '2026-12-06T01:00:00Z',
            entries: entries.filter((entry) => wanted.has(entry.id)),
            missing_entry_ids: entries
              .filter((entry) => !wanted.has(entry.id))
              .map((entry) => entry.id)
              .concat((requested as string[]).filter((id) => !entries.some((entry) => entry.id === id))),
          };
        }
        return {
          contract_version: 1,
          status: 'available',
          memory_revision: 3,
          updated_at: '2026-12-06T01:00:00Z',
          entries,
          missing_entry_ids: [],
        };
      }
      if (name === 'mutate_personal_memory') {
        const grant = await grantFor(args.p_token_hash, 'national_focus:read');
        if (grant.memory_access !== 'readwrite') throw new StoreError('PT403');
        if (args.p_expected_memory_revision !== currentRevision) {
          throw new StoreError('PT409');
        }
        mutationCalls.push(args);
        return mutationPayload();
      }
      throw new Error(`Unexpected RPC ${name}`);
    },
  };

  const handle = createHandler({ issuer, store, now: () => new Date('2026-12-06T02:00:00Z') });

  const post = (endpoint: string, body: unknown, token = readToken) =>
    handle(
      new Request(endpoint, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      }),
    );

  return {
    post,
    calls,
    auditLogs,
    mutationCalls,
    setRevision: (revision: number) => {
      currentRevision = revision;
    },
    setDenied: () => {
      denied = true;
    },
    failNextRpc: (error: StoreError) => {
      nextRpcFailure = error;
    },
  };
}

const rpc = (method: string, params?: unknown) => ({ jsonrpc: '2.0', id: 1, method, params });

const toolNames = (response: { result?: { tools?: Array<{ name: string }> } }) =>
  (response.result?.tools ?? []).map((tool) => tool.name);

test('tools/list hides Personal Memory tools when memory_access is none', async () => {
  const f = fixture();

  const noneReadonly = await (await f.post(readonlyUrl, rpc('tools/list'), noneToken)).json();
  assert.ok(!toolNames(noneReadonly).includes(INDEX_TOOL));
  assert.ok(!toolNames(noneReadonly).includes(ENTRIES_TOOL));
  assert.ok(toolNames(noneReadonly).includes('get_national_focus_tree'));

  // Memory gating is orthogonal to endpoint mode: a readwrite token without
  // memory access still exposes every National Focus write tool.
  const noneReadwrite = await (await f.post(readwriteUrl, rpc('tools/list'), readwriteNoneToken)).json();
  assert.ok(!toolNames(noneReadwrite).includes(INDEX_TOOL));
  assert.ok(!toolNames(noneReadwrite).includes(ENTRIES_TOOL));
  assert.ok(toolNames(noneReadwrite).includes('create_national_focus_card'));

  const readList = await (await f.post(readonlyUrl, rpc('tools/list'), readToken)).json();
  assert.ok(toolNames(readList).includes(INDEX_TOOL));
  assert.ok(toolNames(readList).includes(ENTRIES_TOOL));
  assert.ok(!toolNames(readList).includes('create_national_focus_card'));

  const readwriteList = await (await f.post(readwriteUrl, rpc('tools/list'), readwriteToken)).json();
  assert.ok(toolNames(readwriteList).includes(INDEX_TOOL));
  assert.ok(toolNames(readwriteList).includes(ENTRIES_TOOL));
  assert.ok(toolNames(readwriteList).includes('create_national_focus_card'));
});

test('initialize instructions mention Personal Memory only when the grant allows it', async () => {
  const f = fixture();

  const noneInit = await (await f.post(readonlyUrl, rpc('initialize'), noneToken)).json();
  assert.doesNotMatch(noneInit.result.instructions, /Personal Memory/);
  assert.doesNotMatch(noneInit.result.instructions, /personal-memory/);

  const readInit = await (await f.post(readonlyUrl, rpc('initialize'), readToken)).json();
  assert.match(readInit.result.instructions, /Personal Memory/);
  assert.match(readInit.result.instructions, /get_personal_memory_index/);
  assert.match(readInit.result.instructions, /get_skill\(\{ "name": "personal-memory" \}\)/);
  // Read-only memory guidance stops at index-first loading; it never offers writes.
  assert.doesNotMatch(readInit.result.instructions, /mutate_personal_memory/);
  assert.doesNotMatch(readInit.result.instructions, /writable/i);

  const readwriteInit = await (await f.post(readwriteUrl, rpc('initialize'), readwriteToken)).json();
  assert.match(readwriteInit.result.instructions, /mutate_personal_memory/);
  assert.match(readwriteInit.result.instructions, /confirm|确认/);
  assert.match(readwriteInit.result.instructions, /memory_changed/);

  // The memory prompt adapts to each access level instead of offering writes blindly.
  const promptFor = async (token: string) =>
    (await (await f.post(readonlyUrl, rpc('prompts/get', { name: 'refine_personal_memory' }), token)).json())
      .result.messages.at(-1).content.text as string;
  assert.match(await promptFor(readToken), /只读权限/);
  assert.match(await promptFor(readwriteToken), /mutate_personal_memory/);
  assert.match(await promptFor(noneToken), /尚未开启|开启/);
});

test('get_skill serves the bundled personal-memory skill and its references', async () => {
  const f = fixture();

  const skill = await (
    await f.post(
      readonlyUrl,
      rpc('tools/call', { name: 'get_skill', arguments: { name: 'personal-memory' } }),
      readToken,
    )
  ).json();
  assert.equal(skill.result.isError, false);
  assert.equal(skill.result.structuredContent.uri, 'pacta://skills/personal-memory/SKILL.md');
  assert.match(skill.result.structuredContent.content, /个人记忆/);
  assert.equal(skill.result.structuredContent.references.length, 3);

  const reference = await (
    await f.post(
      readonlyUrl,
      rpc('tools/call', {
        name: 'get_skill',
        arguments: { name: 'personal-memory', reference: 'references/cold-start-grill.md' },
      }),
      readToken,
    )
  ).json();
  assert.equal(reference.result.isError, false);
  assert.match(reference.result.structuredContent.content, /frontier/);

  const listed = await (await f.post(readonlyUrl, rpc('tools/call', { name: 'list_skills', arguments: {} }), readToken)).json();
  assert.ok(
    listed.result.structuredContent.skills.some(
      (s: { name: string; references: Array<{ path: string }> }) =>
        s.name === 'personal-memory'
        && s.references.some((r) => r.path === 'references/anti-sediment.md'),
    ),
  );
});

test('calling a Personal Memory tool without access returns HTTP 403 insufficient_scope', async () => {
  const f = fixture();

  for (const name of [INDEX_TOOL, ENTRIES_TOOL]) {
    const response = await f.post(readonlyUrl, rpc('tools/call', { name, arguments: {} }), noneToken);
    assert.equal(response.status, 403);
    const body = await response.json();
    assert.equal(body.error, 'insufficient_scope');
    assert.match(body.recovery, /Personal Memory/);
  }

  // A grant revoked between the request-level check and the SQL read surfaces
  // the same contract instead of a generic 503.
  f.failNextRpc(new StoreError('PT403'));
  const raced = await f.post(
    readonlyUrl,
    rpc('tools/call', { name: INDEX_TOOL, arguments: {} }),
    readToken,
  );
  assert.equal(raced.status, 403);
  assert.equal((await raced.json()).error, 'insufficient_scope');
});

test('get_personal_memory_index returns the summary, a body-free directory, health hints and guidance', async () => {
  const f = fixture();

  const response = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: INDEX_TOOL, arguments: {} }), readToken)
  ).json();
  assert.equal(response.result.isError, false);
  const index = response.result.structuredContent;
  assert.equal(index.memory_revision, 3);
  assert.equal(index.core_summary, memoryPayload().core_summary);
  assert.equal(index.entries.length, 2);
  assert.equal('content' in index.entries[0], false);
  assert.equal(index.entries[0].title, '作息边界');
  assert.equal(index.entries[0].char_count, 14);
  assert.deepEqual(index.health_hints, memoryPayload().health_hints);
  assert.equal(index.skill_guidance.recommended_skill, 'personal-memory');
  // The guidance points at the bundled skill and its URI so a client can load it directly.
  assert.equal(index.skill_guidance.skill_uri, 'pacta://skills/personal-memory/SKILL.md');
  assert.match(index.skill_guidance.load_via_tool, /get_skill/);
  assert.match(index.skill_guidance.load_via_tool, /personal-memory/);

  // The SQL read receives only the token hash and the tool name.
  const call = f.calls.find((item) => item.name === 'get_personal_memory_index');
  assert.deepEqual(Object.keys(call!.args).sort(), ['p_token_hash', 'p_tool_name']);
  assert.equal(call!.args.p_tool_name, INDEX_TOOL);
});

test('get_personal_memory_entries fetches by entry_ids and fetches all when omitted', async () => {
  const f = fixture();

  const selected = await (
    await f.post(
      readonlyUrl,
      rpc('tools/call', { name: ENTRIES_TOOL, arguments: { entry_ids: [entryTwoId] } }),
      readToken,
    )
  ).json();
  assert.equal(selected.result.isError, false);
  assert.equal(selected.result.structuredContent.entries.length, 1);
  assert.equal(selected.result.structuredContent.entries[0].id, entryTwoId);
  assert.match(selected.result.structuredContent.entries[0].content, /BODY_SECRET_TWO/);

  const all = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: ENTRIES_TOOL, arguments: {} }), readToken)
  ).json();
  assert.equal(all.result.structuredContent.entries.length, 2);

  const forwarded = f.calls.filter((item) => item.name === 'get_personal_memory_entries');
  assert.deepEqual(forwarded[0].args.p_entry_ids, [entryTwoId]);
  assert.equal('p_entry_ids' in forwarded[1].args, false);
});

test('get_personal_memory_entries rejects malformed entry_ids', async () => {
  const f = fixture();
  const tooMany = Array.from({ length: 31 }, (_, index) => `entry-${index}`);

  for (const entryIds of [[], tooMany, 'not-an-array', [42]]) {
    const response = await (
      await f.post(
        readonlyUrl,
        rpc('tools/call', { name: ENTRIES_TOOL, arguments: { entry_ids: entryIds } }),
        readToken,
      )
    ).json();
    assert.equal(response.error.code, -32602);
  }
});

test('MCP resources serve the personal-memory skill files but never memory content', async () => {
  const f = fixture();

  const list = await (await f.post(readonlyUrl, rpc('resources/list'), readToken)).json();
  const uris = list.result.resources.map((resource: { uri: string }) => resource.uri);
  assert.ok(uris.includes('pacta://skills/personal-memory/SKILL.md'));
  assert.ok(uris.includes('pacta://skills/personal-memory/references/anti-sediment.md'));
  assert.ok(uris.every((uri: string) => !uri.startsWith('pacta://personal-memory/')));

  const skillRead = await (
    await f.post(
      readonlyUrl,
      rpc('resources/read', { uri: 'pacta://skills/personal-memory/SKILL.md' }),
      readToken,
    )
  ).json();
  assert.match(skillRead.result.contents[0].text, /个人记忆/);
  // Skill files are static; the user's stored memory never rides along.
  assert.doesNotMatch(skillRead.result.contents[0].text, /BODY_SECRET|CORE_SUMMARY_SECRET|作息边界/);

  const read = await (
    await f.post(
      readonlyUrl,
      rpc('resources/read', { uri: 'pacta://personal-memory/index' }),
      readToken,
    )
  ).json();
  assert.equal(read.error.code, -32602);
});

test('a suspended or revoked token cannot read Personal Memory', async () => {
  const f = fixture();
  f.setDenied();

  const response = await f.post(
    readonlyUrl,
    rpc('tools/call', { name: INDEX_TOOL, arguments: {} }),
    readToken,
  );
  assert.equal(response.status, 401);
  assert.equal((await response.json()).error, 'invalid_token');
});

const mutationArguments = (overrides: Record<string, unknown> = {}) => ({
  expected_memory_revision: 3,
  change_summary: '新增作息边界条目',
  core_summary: '新的核心摘要',
  entries: [
    {
      id: entryOneId,
      title: '作息边界',
      kind: 'constraint',
      when_to_read: '设计或调整晨间卡片时',
      content: '23:00 后禁用限制组 App。',
    },
    {
      id: null,
      title: '新条目',
      kind: 'preference',
      when_to_read: '讨论信息流时',
      content: '偏好单列信息流。',
    },
  ],
  ...overrides,
});

test('tools/list exposes mutate_personal_memory only for readwrite memory access', async () => {
  const f = fixture();

  const noneReadwrite = await (await f.post(readwriteUrl, rpc('tools/list'), readwriteNoneToken)).json();
  assert.ok(!toolNames(noneReadwrite).includes(MUTATE_TOOL));

  const readList = await (await f.post(readonlyUrl, rpc('tools/list'), readToken)).json();
  assert.ok(toolNames(readList).includes(INDEX_TOOL));
  assert.ok(!toolNames(readList).includes(MUTATE_TOOL));

  const readwriteList = await (await f.post(readwriteUrl, rpc('tools/list'), readwriteToken)).json();
  assert.ok(toolNames(readwriteList).includes(MUTATE_TOOL));

  // Memory visibility follows the grant only, so the same token sees the
  // write tool on the readonly endpoint too (memory_access is orthogonal to
  // the National Focus endpoint mode).
  const readwriteAtReadonly = await (await f.post(readonlyUrl, rpc('tools/list'), readwriteToken)).json();
  assert.ok(toolNames(readwriteAtReadonly).includes(MUTATE_TOOL));
});

test('mutate_personal_memory is rejected with 403 for none and read tokens', async () => {
  const f = fixture();

  for (const [url, token] of [
    [readonlyUrl, noneToken],
    [readonlyUrl, readToken],
    [readwriteUrl, readwriteNoneToken],
  ] as const) {
    const response = await f.post(
      url,
      rpc('tools/call', { name: MUTATE_TOOL, arguments: mutationArguments() }),
      token,
    );
    assert.equal(response.status, 403);
    const body = await response.json();
    assert.equal(body.error, 'insufficient_scope');
    assert.match(body.recovery, /Personal Memory/);
  }
  assert.equal(f.mutationCalls.length, 0);
});

test('mutate_personal_memory forwards the full desired entry set and returns a compact result', async () => {
  const f = fixture();

  const response = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', { name: MUTATE_TOOL, arguments: mutationArguments() }),
      readwriteToken,
    )
  ).json();
  assert.equal(response.result.isError, false);
  const result = response.result.structuredContent;
  assert.equal(result.status, 'available');
  assert.equal(result.memory_revision, 4);
  assert.equal(result.no_op, false);
  assert.equal(result.entry_count, 2);
  assert.equal(result.core_summary_changed, true);
  assert.equal(result.entry_ids_by_title['新条目'], '44444444-4444-4444-8444-444444444444');

  assert.equal(f.mutationCalls.length, 1);
  const forwarded = f.mutationCalls[0];
  assert.equal(forwarded.p_token_hash, await hash(readwriteToken));
  assert.equal(forwarded.p_expected_memory_revision, 3);
  assert.equal(forwarded.p_core_summary, '新的核心摘要');
  assert.equal(forwarded.p_tool_name, MUTATE_TOOL);
  assert.equal(forwarded.p_change_summary, '新增作息边界条目');
  const entries = forwarded.p_entries as Array<Record<string, unknown>>;
  assert.equal(entries.length, 2);
  assert.equal(entries[0].id, entryOneId);
  assert.equal(entries[1].id, null);
});

test('mutate_personal_memory keeps the summary when core_summary is omitted or null', async () => {
  const f = fixture();

  const omitted = mutationArguments();
  delete (omitted as Record<string, unknown>).core_summary;
  const omittedResponse = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', { name: MUTATE_TOOL, arguments: omitted }),
      readwriteToken,
    )
  ).json();
  assert.equal(omittedResponse.result.isError, false);

  const explicitNull = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: MUTATE_TOOL,
        arguments: mutationArguments({ core_summary: null }),
      }),
      readwriteToken,
    )
  ).json();
  assert.equal(explicitNull.result.isError, false);

  assert.equal(f.mutationCalls.length, 2);
  assert.equal(f.mutationCalls[0].p_core_summary, null);
  assert.equal(f.mutationCalls[1].p_core_summary, null);
});

test('mutate_personal_memory maps a stale revision to a memory_changed tool error', async () => {
  const f = fixture();
  f.setRevision(9);

  const response = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', { name: MUTATE_TOOL, arguments: mutationArguments() }),
      readwriteToken,
    )
  ).json();
  assert.equal(response.result.isError, true);
  const error = response.result.structuredContent.error;
  assert.equal(error.code, 'memory_changed');
  assert.match(error.recovery, /get_personal_memory_index/);
  assert.match(error.recovery, /merge|合并/);
});

test('mutate_personal_memory rejects invalid arguments before reaching SQL', async () => {
  const f = fixture();
  const validEntry = mutationArguments().entries[0];

  const invalidArguments = [
    { ...mutationArguments(), expected_memory_revision: -1 },
    { ...mutationArguments(), expected_memory_revision: 1.5 },
    { ...mutationArguments(), change_summary: '' },
    { ...mutationArguments(), change_summary: 'x'.repeat(241) },
    { ...mutationArguments(), unexpected: true },
    { ...mutationArguments(), core_summary: 'x'.repeat(4001) },
    { ...mutationArguments(), core_summary: 42 },
    { ...mutationArguments(), entries: 'not-an-array' },
    {
      ...mutationArguments(),
      entries: [{ title: '缺字段', kind: 'pattern', when_to_read: '触发', content: '正文' }],
    },
    {
      ...mutationArguments(),
      entries: Array.from({ length: 31 }, (_, index) => ({
        id: null,
        title: `条目 ${index}`,
        kind: 'pattern',
        when_to_read: '任意触发',
        content: '正文',
      })),
    },
    { ...mutationArguments(), entries: [{ ...validEntry, id: 'not-a-uuid' }] },
    { ...mutationArguments(), entries: [{ ...validEntry, title: '' }] },
    { ...mutationArguments(), entries: [{ ...validEntry, title: 'x'.repeat(61) }] },
    { ...mutationArguments(), entries: [{ ...validEntry, kind: 'diary' }] },
    { ...mutationArguments(), entries: [{ ...validEntry, when_to_read: 'x'.repeat(161) }] },
    { ...mutationArguments(), entries: [{ ...validEntry, content: 'x'.repeat(4001) }] },
    { ...mutationArguments(), entries: [{ ...validEntry, extra: true }] },
    {
      ...mutationArguments(),
      entries: [validEntry, { ...validEntry }],
    },
  ];

  for (const argumentsValue of invalidArguments) {
    const response = await (
      await f.post(
        readwriteUrl,
        rpc('tools/call', { name: MUTATE_TOOL, arguments: argumentsValue }),
        readwriteToken,
      )
    ).json();
    assert.equal(response.error?.code, -32602, JSON.stringify(argumentsValue).slice(0, 120));
  }
  assert.equal(f.mutationCalls.length, 0);
});

test('personal_memory helpers format redacted audit summaries and narrow health hints', () => {
  assert.equal(
    formatRedactedMemoryAuditSummary('read_index', { entryCount: 2 }),
    '读取个人记忆索引（2 条主题）',
  );
  assert.equal(
    formatRedactedMemoryAuditSummary('read_entries', { entryCount: 3 }),
    '读取个人记忆条目（3 条）',
  );
  const mutated = formatRedactedMemoryAuditSummary('mutate', {
    entryCount: 6,
    coreSummaryChanged: true,
    changedTitles: ['作息边界', '精力低谷', '触发锚点', '学习节律', '环境隔离', '补充第六条'],
  });
  assert.equal(
    mutated,
    '更新个人记忆（共 6 条：更新核心摘要；条目：作息边界、精力低谷、触发锚点、学习节律、环境隔离…）',
  );
  assert.deepEqual(
    projectPersonalMemoryHealthHints([
      { code: 'stale_phase_entry', message: '超过 30 天未更新', leaked_secret: 'ignore' },
      'malformed',
    ]),
    [{ code: 'stale_phase_entry', message: '超过 30 天未更新' }],
  );
});
