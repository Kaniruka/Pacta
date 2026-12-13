import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHandler, hash, StoreError, type Store } from './handler.ts';
import { applyBatchMutations, applyMoveCard } from './mutations.ts';
import {
  deriveGroupMetricsFromStates,
  deriveGroupState,
  effectiveAllowedFailures,
} from './national_focus_graph.ts';
import { BUNDLED_SKILLS } from './skills_bundle.ts';

const issuer = 'https://example.supabase.co/functions/v1/national-focus-mcp';
const readonlyUrl = `${issuer}/mcp/readonly`;
const readwriteUrl = `${issuer}/mcp/readwrite`;
const aliasUrl = `${issuer}/mcp`;
const roToken = `pacta_mcp_${'a'.repeat(64)}`;
const rwToken = `pacta_mcp_${'b'.repeat(64)}`;
const urlRoToken = `pacta_mcp_${'c'.repeat(64)}`;
const urlRwToken = `pacta_mcp_${'d'.repeat(64)}`;
const ownerId = '11111111-1111-1111-1111-111111111111';

const epoch = (value: string) => Math.floor(Date.parse(value) / 1000);

function baseSnapshot() {
  return {
    contract_version: 1,
    status: 'available',
    revision: 2,
    source_device: { id: 'phone', name: 'Android' },
    uploaded_at: '2026-10-21T01:00:00Z',
    data_updated_at: '2026-10-20T23:00:00Z',
    freshness: 'latest_manual_upload',
    tables: {
      local_national_focus_cards: [
        {
          user_id: ownerId,
          id: 'tree-a',
          name: 'Shared name',
          trigger_condition: 'before 07:00',
          action: 'read',
          scope: 'home',
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: null,
          parent_group_id: null,
          state: 'lit',
          successful_days: 60,
          current_consecutive_days: 4,
          best_consecutive_days: 9,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: 1,
          icon_key: 'lucide:book-open',
          created_at: epoch('2026-10-01T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'tree-b',
          name: 'Shared name',
          trigger_condition: '',
          action: 'review',
          scope: null,
          exception_notes: 'skip when ill',
          is_in_tree: 1,
          parent_id: 'tree-a',
          group_id: null,
          parent_group_id: null,
          state: 'pending_today_confirmation',
          successful_days: 2,
          current_consecutive_days: 2,
          best_consecutive_days: 2,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-02T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'tree-extinguished',
          name: 'Extinguished root',
          trigger_condition: '',
          action: 'stretch',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: null,
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 1,
          current_consecutive_days: 0,
          best_consecutive_days: 1,
          maintenance_cycle_started: 1,
          failure_reason: 'missed',
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-03T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'library-c',
          name: 'Library card',
          trigger_condition: '',
          action: 'practice',
          scope: null,
          exception_notes: null,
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
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-04T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'deleted-d',
          name: 'Deleted card',
          trigger_condition: '',
          action: 'deleted',
          scope: null,
          exception_notes: null,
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
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-05T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: epoch('2026-10-20T00:00:00Z'),
        },
        {
          user_id: ownerId,
          id: 'member-lit-1',
          name: '晨读',
          trigger_condition: '',
          action: 'group member action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: 'group-lit',
          parent_group_id: null,
          state: 'lit',
          successful_days: 3,
          current_consecutive_days: 0,
          best_consecutive_days: 3,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: 'lucide:book-open',
          created_at: epoch('2026-10-09T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'member-lit-2',
          name: '晨跑',
          trigger_condition: '',
          action: 'group member action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: 'group-lit',
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 3,
          current_consecutive_days: 0,
          best_consecutive_days: 3,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-09T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'member-pending-1',
          name: '晚间复盘',
          trigger_condition: '',
          action: 'group member action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: 'group-pending',
          parent_group_id: null,
          state: 'lit',
          successful_days: 3,
          current_consecutive_days: 0,
          best_consecutive_days: 3,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-09T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'member-pending-2',
          name: '晚间拉伸',
          trigger_condition: '',
          action: 'group member action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: 'group-pending',
          parent_group_id: null,
          state: 'pending_today_confirmation',
          successful_days: 3,
          current_consecutive_days: 0,
          best_consecutive_days: 3,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-09T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'member-ext-1',
          name: '晨间冥想',
          trigger_condition: '',
          action: 'group member action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: 'group-extinguished',
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 3,
          current_consecutive_days: 0,
          best_consecutive_days: 3,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-09T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'member-ext-2',
          name: '晨间写作',
          trigger_condition: '',
          action: 'group member action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: 'group-extinguished',
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 3,
          current_consecutive_days: 0,
          best_consecutive_days: 3,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-09T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'free-1',
          name: '自由点亮',
          trigger_condition: '',
          action: 'free card action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: null,
          parent_group_id: null,
          state: 'lit',
          successful_days: 2,
          current_consecutive_days: 0,
          best_consecutive_days: 2,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: 'lucide:sunrise',
          created_at: epoch('2026-10-10T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'free-2',
          name: '自由熄灭',
          trigger_condition: '',
          action: 'free card action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: null,
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 2,
          current_consecutive_days: 0,
          best_consecutive_days: 2,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-10T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'free-3',
          name: '自由三',
          trigger_condition: '',
          action: 'free card action',
          scope: null,
          exception_notes: null,
          is_in_tree: 1,
          parent_id: null,
          group_id: null,
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 2,
          current_consecutive_days: 0,
          best_consecutive_days: 2,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-10T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
        {
          user_id: ownerId,
          id: 'free-lib',
          name: '库中自由',
          trigger_condition: '',
          action: 'free card action',
          scope: null,
          exception_notes: null,
          is_in_tree: 0,
          parent_id: null,
          group_id: null,
          parent_group_id: null,
          state: 'extinguished',
          successful_days: 2,
          current_consecutive_days: 0,
          best_consecutive_days: 2,
          maintenance_cycle_started: 1,
          failure_reason: null,
          cascade_source_card_id: null,
          cascade_source_group_id: null,
          cascade_prior_state: null,
          review_disposition: 'accepted',
          active_strengthening_level: null,
          icon_key: null,
          created_at: epoch('2026-10-10T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
          deleted_at: null,
        },
      ],
      local_national_focus_strengthening_levels: [
        {
          user_id: ownerId,
          card_id: 'tree-a',
          level_number: 1,
          trigger_condition_override: 'before 06:00',
          action_override: null,
          created_at: epoch('2026-10-01T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
        },
      ],
      local_national_focus_groups: [
        {
          user_id: ownerId,
          id: 'group-lit',
          name: '晨间三选二',
          icon_key: 'lucide:sunrise',
          parent_card_id: null,
          parent_group_id: null,
          allowed_failures: 1,
          created_at: epoch('2026-10-06T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
        },
        {
          user_id: ownerId,
          id: 'group-pending',
          name: '晚间二选一',
          icon_key: null,
          parent_card_id: null,
          parent_group_id: null,
          // 全部成员都必须点亮才达标：一份已点亮、一份待确认 => 待今日确认。
          allowed_failures: 0,
          created_at: epoch('2026-10-07T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
        },
        {
          user_id: ownerId,
          id: 'group-extinguished',
          name: '从严三选三',
          icon_key: 'lucide:target',
          parent_card_id: null,
          parent_group_id: null,
          allowed_failures: 0,
          created_at: epoch('2026-10-08T00:00:00Z'),
          updated_at: epoch('2026-10-20T00:00:00Z'),
        },
      ],
      local_national_focus_maintenance: [
        { user_id: ownerId, last_settled_checkpoint_at: epoch('2026-10-21T20:00:00Z') },
      ],
    },
  };
}

function fixture() {
  let denied = false;
  let unavailable = false;
  let snapshot = baseSnapshot();
  const auditLogs: Array<Record<string, unknown>> = [];
  let nextCardIndex = 1;

  const checkToken = async (
    tokenHash: unknown,
    requiredScope: unknown,
    viaQuery: unknown = false,
  ) => {
    const roHash = await hash(roToken);
    const rwHash = await hash(rwToken);
    const urlRoHash = await hash(urlRoToken);
    const urlRwHash = await hash(urlRwToken);
    if (denied) throw new StoreError('28000');
    const grants = new Map([
      [rwHash, { grant_id: 'grant-rw', user_id: ownerId, label: 'Antigravity RW', scope: 'national_focus:readwrite', allow_query_token: false }],
      [roHash, { grant_id: 'grant-ro', user_id: ownerId, label: 'Codex Read', scope: 'national_focus:read', allow_query_token: false }],
      [urlRwHash, { grant_id: 'grant-url-rw', user_id: ownerId, label: 'URL RW', scope: 'national_focus:readwrite', allow_query_token: true }],
      [urlRoHash, { grant_id: 'grant-url-ro', user_id: ownerId, label: 'URL Read', scope: 'national_focus:read', allow_query_token: true }],
    ]);
    const grant = typeof tokenHash === 'string' ? grants.get(tokenHash) : undefined;
    if (!grant) throw new StoreError('28000');
    if (viaQuery === true && !grant.allow_query_token) throw new StoreError('PT431');
    if (requiredScope === 'national_focus:readwrite' && grant.scope !== 'national_focus:readwrite') {
      throw new StoreError('42501');
    }
    return grant;
  };

  const store: Store = {
    async rpc(name, args) {
      if (unavailable) throw new StoreError('unavailable');
      if (name === 'verify_national_focus_mcp_grant') {
        return checkToken(args.p_token_hash, args.p_required_scope, args.p_via_query);
      }
      if (name === 'read_national_focus_mcp_metadata') {
        await checkToken(args.p_token_hash, args.p_required_scope, args.p_via_query);
        if (args.p_expected_revision !== undefined && args.p_expected_revision !== snapshot.revision) {
          throw new StoreError('PT409');
        }
        return {
          contract_version: snapshot.contract_version,
          status: snapshot.status,
          revision: snapshot.revision,
          source_device: snapshot.source_device,
          uploaded_at: snapshot.uploaded_at,
          data_updated_at: snapshot.data_updated_at,
          freshness: snapshot.freshness,
        };
      }
      if (name === 'read_national_focus_mcp_snapshot') {
        await checkToken(args.p_token_hash, 'national_focus:read');
        if (args.p_expected_revision !== undefined && args.p_expected_revision !== snapshot.revision) {
          throw new StoreError('PT409');
        }
        return snapshot;
      }
      if (name === 'record_national_focus_mcp_audit') {
        auditLogs.push(args);
        return null;
      }
      if (name === 'write_national_focus_mcp_snapshot') {
        // The 7-arg RPC requires p_groups; a write without it would drop the
        // whole group structure, so the store refuses it exactly like SQL does.
        if (!Array.isArray(args.p_groups)) throw new StoreError('22023');
        const grant = await checkToken(args.p_token_hash, 'national_focus:readwrite');
        if (args.p_expected_revision !== snapshot.revision) throw new StoreError('PT409');
        snapshot = {
          ...snapshot,
          revision: snapshot.revision + 1,
          source_device: { id: `mcp:${grant.grant_id}`, name: `${grant.label}（MCP）` },
          uploaded_at: '2026-10-21T02:00:00Z',
          data_updated_at: '2026-10-21T02:00:00Z',
          tables: {
            ...snapshot.tables,
            local_national_focus_cards: args.p_cards as typeof snapshot.tables.local_national_focus_cards,
            local_national_focus_groups:
              args.p_groups as typeof snapshot.tables.local_national_focus_groups,
            local_national_focus_strengthening_levels:
              args.p_strengthening_levels as typeof snapshot.tables.local_national_focus_strengthening_levels,
          },
        };
        auditLogs.push({
          p_tool_name: args.p_tool_name,
          p_action_kind: 'write',
          p_summary: args.p_summary,
          p_snapshot_revision: snapshot.revision,
        });
        return {
          contract_version: snapshot.contract_version,
          status: snapshot.status,
          revision: snapshot.revision,
          source_device: snapshot.source_device,
          uploaded_at: snapshot.uploaded_at,
          data_updated_at: snapshot.data_updated_at,
          freshness: snapshot.freshness,
        };
      }
      throw new Error(`Unexpected RPC ${name}`);
    },
  };

  const handle = createHandler({
    issuer,
    store,
    now: () => new Date('2026-10-21T02:00:00Z'),
    newCardId: () => `new-card-${nextCardIndex++}`,
  });

  const post = (endpoint: string, body: unknown, token = roToken) =>
    handle(
      new Request(endpoint, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      }),
    );

  return {
    handle,
    post,
    auditLogs,
    setDenied: () => {
      denied = true;
    },
    setUnavailable: () => {
      unavailable = true;
    },
    bumpRevision: () => {
      snapshot.revision += 1;
    },
    getSnapshot: () => snapshot,
  };
}

const rpc = (method: string, params?: unknown) => ({ jsonrpc: '2.0', id: 1, method, params });

test('rejects unauthenticated requests and legacy OAuth DCR endpoints', async () => {
  const f = fixture();
  const missingAuth = await f.handle(new Request(readonlyUrl, { method: 'POST', body: '{}' }));
  assert.equal(missingAuth.status, 401);

  const legacyOAuth = await f.handle(new Request(`${issuer}/register`, { method: 'POST', body: '{}' }));
  assert.equal(legacyOAuth.status, 404);
});

test('opt-in URL query token authenticates on /mcp, /mcp/readonly and /mcp/readwrite while header-only grants reject ?token= with 403', async () => {
  const f = fixture();
  const postQuery = (endpoint: string, token: string, body: unknown) =>
    f.handle(
      new Request(`${endpoint}?token=${token}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      }),
    );

  // Opt-in readonly token works on /mcp and /mcp/readonly via ?token=, and is
  // rejected with 403 insufficient_scope on /mcp/readwrite.
  const aliasResp = await postQuery(aliasUrl, urlRoToken, rpc('initialize'));
  assert.equal(aliasResp.status, 200);
  assert.match((await aliasResp.json()).result.instructions, /Endpoint mode: readonly/);

  const roResp = await postQuery(readonlyUrl, urlRoToken, rpc('tools/list'));
  assert.equal(roResp.status, 200);

  const escalated = await postQuery(readwriteUrl, urlRoToken, rpc('tools/list'));
  assert.equal(escalated.status, 403);
  assert.equal((await escalated.json()).error, 'insufficient_scope');

  // Opt-in readwrite token works on /mcp/readwrite via ?token= AND still works
  // via Authorization: Bearer header.
  const rwQueryResp = await postQuery(readwriteUrl, urlRwToken, rpc('initialize'));
  assert.equal(rwQueryResp.status, 200);
  assert.match((await rwQueryResp.json()).result.instructions, /Endpoint mode: readwrite/);

  const rwHeaderResp = await f.post(readwriteUrl, rpc('ping'), urlRwToken);
  assert.equal(rwHeaderResp.status, 200);

  // Header-only grant presented via ?token= is rejected with 403 query_token_not_allowed.
  const headerOnlyViaQuery = await postQuery(readonlyUrl, roToken, rpc('ping'));
  assert.equal(headerOnlyViaQuery.status, 403);
  assert.equal((await headerOnlyViaQuery.json()).error, 'query_token_not_allowed');
});

test('strictly validates ?token= format, rejects conflicts/duplicates/aliases, and keeps Origin blocked', async () => {
  const f = fixture();
  const send = (url: string, headers: Record<string, string> = {}) =>
    f.handle(
      new Request(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', ...headers },
        body: JSON.stringify(rpc('ping')),
      }),
    );

  // Unknown query param alias and malformed token value both fail with 401.
  assert.equal((await send(`${readonlyUrl}?api_key=${urlRoToken}`)).status, 401);
  assert.equal((await send(`${readonlyUrl}?token=not-a-valid-token`)).status, 401);

  // Duplicate token params fail with 401 even when both values match.
  assert.equal(
    (await send(`${readonlyUrl}?token=${urlRoToken}&token=${urlRoToken}`)).status,
    401,
  );

  // Invalid Authorization header never falls back to a valid ?token=.
  assert.equal(
    (await send(`${readonlyUrl}?token=${urlRoToken}`, { Authorization: 'Bearer invalid' })).status,
    401,
  );

  // Conflicting Authorization header and ?token= fail with 401.
  assert.equal(
    (await send(`${readonlyUrl}?token=${urlRoToken}`, { Authorization: `Bearer ${roToken}` })).status,
    401,
  );

  // Matching Authorization header and ?token= succeeds for opt-in URL grants,
  // but still rejects header-only grants with 403 query_token_not_allowed.
  assert.equal(
    (await send(`${readonlyUrl}?token=${urlRoToken}`, { Authorization: `Bearer ${urlRoToken}` })).status,
    200,
  );
  const leakedHeaderOnly = await send(`${readonlyUrl}?token=${roToken}`, {
    Authorization: `Bearer ${roToken}`,
  });
  assert.equal(leakedHeaderOnly.status, 403);
  assert.equal((await leakedHeaderOnly.json()).error, 'query_token_not_allowed');

  // Browser Origin header remains blocked even with an opt-in query token.
  const withOrigin = await send(`${readonlyUrl}?token=${urlRoToken}`, {
    Origin: 'https://gemini.google.com',
  });
  assert.equal(withOrigin.status, 403);
  assert.equal((await withOrigin.json()).error, 'origin_denied');

  // Revoked/suspended opt-in token returns 401 invalid_token, not 403.
  f.setDenied();
  const deniedResp = await send(`${readonlyUrl}?token=${urlRoToken}`);
  assert.equal(deniedResp.status, 401);
  assert.equal((await deniedResp.json()).error, 'invalid_token');
});

test('readonly token works on /mcp and /mcp/readonly, and is rejected with 403 on /mcp/readwrite', async () => {
  const f = fixture();
  const initAlias = await (await f.post(aliasUrl, rpc('initialize'))).json();
  assert.deepEqual(initAlias.result.serverInfo, {
    name: 'Pacta-MCP',
    title: 'Pacta MCP',
    version: '5.0.0',
    websiteUrl: 'https://github.com/Kaniruka/Pacta',
  });
  assert.match(initAlias.result.instructions, /Endpoint mode: readonly/);
  assert.match(initAlias.result.instructions, /better-national-focus/);
  assert.match(initAlias.result.instructions, /list_national_focus_icons/);

  const initRw = await (await f.post(readwriteUrl, rpc('initialize'), rwToken)).json();
  assert.match(initRw.result.instructions, /Endpoint mode: readwrite/);
  assert.match(initRw.result.instructions, /batch_mutate_national_focus/);

  const roTools = await (await f.post(readonlyUrl, rpc('tools/list'))).json();
  const names = roTools.result.tools.map((t: { name: string }) => t.name);
  assert.ok(names.includes('list_skills'));
  assert.ok(names.includes('list_national_focus_icons'));
  assert.ok(!names.includes('create_national_focus_card'));
  assert.ok(!names.includes('batch_mutate_national_focus'));

  const escalated = await f.post(readwriteUrl, rpc('tools/list'), roToken);
  assert.equal(escalated.status, 403);
  assert.equal((await escalated.json()).error, 'insufficient_scope');
});

test('exposes bundled skills and built-in icons via tools, resources, and prompts', async () => {
  const f = fixture();
  assert.equal(BUNDLED_SKILLS.length, 2);
  assert.deepEqual(BUNDLED_SKILLS.map((s) => s.name), ['better-national-focus', 'personal-memory']);
  assert.ok(!BUNDLED_SKILLS.some((s) => s.name === 'better-focus-chain' || s.name === 'pacta-workflow'));

  const listSkills = await (await f.post(readonlyUrl, rpc('tools/call', { name: 'list_skills', arguments: {} }))).json();
  assert.equal(listSkills.result.isError, false);
  assert.equal(listSkills.result.structuredContent.skills.length, 2);
  assert.equal(listSkills.result.structuredContent.skills[0].name, 'better-national-focus');
  assert.equal(listSkills.result.structuredContent.skills[1].name, 'personal-memory');

  const getRef = await (
    await f.post(
      readonlyUrl,
      rpc('tools/call', {
        name: 'get_skill',
        arguments: { name: 'better-national-focus', reference: 'references/card-design.md' },
      }),
    )
  ).json();
  assert.match(getRef.result.structuredContent.content, /国策卡设计法/);

  const getAll = await (
    await f.post(
      readonlyUrl,
      rpc('tools/call', {
        name: 'get_skill',
        arguments: { name: 'better-national-focus', include_references: true },
      }),
    )
  ).json();
  assert.match(getAll.result.structuredContent.content, /更好的国策/);
  assert.equal(getAll.result.structuredContent.references.length, 3);
  assert.match(getAll.result.structuredContent.references[0].content, /国策卡设计法/);
  assert.match(getAll.result.structuredContent.references[1].content, /高存活国策模式库/);
  assert.match(getAll.result.structuredContent.references[2].content, /国策树结构/);

  const iconsList = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: 'list_national_focus_icons', arguments: {} }))
  ).json();
  assert.equal(iconsList.result.isError, false);
  assert.equal(iconsList.result.structuredContent.count, 53);
  assert.ok(iconsList.result.structuredContent.icons.some((i: { key: string }) => i.key === 'lucide:sunrise'));

  const filteredIcons = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: 'list_national_focus_icons', arguments: { category: '晨间与作息' } }))
  ).json();
  assert.ok(filteredIcons.result.structuredContent.count >= 4);
  assert.ok(filteredIcons.result.structuredContent.icons.every((i: { category: string }) => i.category === '晨间与作息'));

  const treeRead = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: 'get_national_focus_tree', arguments: { expected_revision: 2 } }))
  ).json();
  assert.equal(treeRead.result.structuredContent.skill_guidance.recommended_skill, 'better-national-focus');
  assert.equal(treeRead.result.structuredContent.skill_guidance.load_via_tool, 'get_skill({ "name": "better-national-focus" })');
  const treeA = treeRead.result.structuredContent.cards.find((c: { id: string }) => c.id === 'tree-a');
  const treeB = treeRead.result.structuredContent.cards.find((c: { id: string }) => c.id === 'tree-b');
  assert.equal(treeA.effective_requirements.strengthening_level_number, 1);
  assert.equal('scope' in treeA.effective_requirements, false);
  assert.equal('exception_notes' in treeA.effective_requirements, false);
  assert.equal('effective_requirements' in treeB, false);

  const libRead = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: 'get_national_focus_library', arguments: { expected_revision: 2 } }))
  ).json();
  const libC = libRead.result.structuredContent.cards.find((c: { id: string }) => c.id === 'library-c');
  assert.equal('effective_requirements' in libC, false);

  const resList = await (await f.post(readonlyUrl, rpc('resources/list'))).json();
  assert.ok(resList.result.resources.some((r: { uri: string }) => r.uri === 'pacta://skills/better-national-focus/SKILL.md'));
  assert.ok(resList.result.resources.some((r: { uri: string }) => r.uri === 'pacta://national-focus/icons'));

  const resRead = await (
    await f.post(readonlyUrl, rpc('resources/read', { uri: 'pacta://skills/better-national-focus/SKILL.md' }))
  ).json();
  assert.match(resRead.result.contents[0].text, /更好的国策/);

  const iconsResource = await (
    await f.post(readonlyUrl, rpc('resources/read', { uri: 'pacta://national-focus/icons' }))
  ).json();
  assert.match(iconsResource.result.contents[0].text, /lucide:sunrise/);

  const promptList = await (await f.post(readonlyUrl, rpc('prompts/list'))).json();
  assert.equal(promptList.result.prompts.length, 4);
  assert.ok(promptList.result.prompts.some((p: { name: string }) => p.name === 'refine_personal_memory'));

  const promptGet = await (
    await f.post(readonlyUrl, rpc('prompts/get', { name: 'design_or_optimize_national_focus', arguments: { goal: '早睡' } }))
  ).json();
  assert.equal(promptGet.result.messages[0].content.type, 'resource');
  assert.match(promptGet.result.messages[0].content.resource.text, /更好的国策/);
  assert.equal(promptGet.result.messages[1].content.type, 'resource');
  assert.match(promptGet.result.messages[1].content.resource.text, /国策卡设计法/);
  assert.match(promptGet.result.messages[2].content.text, /早睡/);
});

test('refine_personal_memory embeds the whole personal-memory skill for cold start and cleanup', async () => {
  const f = fixture();

  const coldStart = await (
    await f.post(
      readonlyUrl,
      rpc('prompts/get', { name: 'refine_personal_memory', arguments: { focus: 'cold_start' } }),
    )
  ).json();
  assert.match(coldStart.result.description, /个人记忆|personal-memory/);
  assert.equal(coldStart.result.messages[0].content.type, 'resource');
  assert.equal(coldStart.result.messages[0].content.resource.uri, 'pacta://skills/personal-memory/SKILL.md');
  assert.match(coldStart.result.messages[0].content.resource.text, /个人记忆/);
  const coldText = coldStart.result.messages.at(-1).content.text;
  assert.match(coldText, /get_personal_memory_index/);
  assert.match(coldText, /grill|分叉|共同理解/);

  const cleanup = await (
    await f.post(
      readonlyUrl,
      rpc('prompts/get', { name: 'refine_personal_memory', arguments: { focus: 'cleanup' } }),
    )
  ).json();
  assert.match(cleanup.result.messages.at(-1).content.text, /health_hints|修剪|合并/);

  // The optional focus argument defaults to the cold-start emphasis.
  const omitted = await (
    await f.post(readonlyUrl, rpc('prompts/get', { name: 'refine_personal_memory' }))
  ).json();
  assert.equal(omitted.result.messages[0].content.resource.uri, 'pacta://skills/personal-memory/SKILL.md');
  assert.match(omitted.result.messages.at(-1).content.text, /get_personal_memory_index/);
});

test('readwrite creates, updates, moves, soft-deletes and restores cards with CAS and audit logs', async () => {
  const f = fixture();

  // 1. Create card in library
  const created = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_card',
        arguments: {
          expected_revision: 2,
          name: '先发制人',
          action: '起床后 30 分钟内禁用娱乐 App；仅做洗漱与早餐',
          icon_key: 'lucide:sunrise',
          strengthening_levels: [{ level_number: 1, action_override: '起床后 45 分钟内禁用娱乐 App' }],
          active_strengthening_level: 1,
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(created.result.isError, false);
  assert.equal(created.result.structuredContent.metadata.revision, 3);
  // 服务端来源标签与设备标签同形：`连接名（MCP）`，不再保留旧的中圆点。
  assert.equal(
    created.result.structuredContent.metadata.source_device.name,
    'Antigravity RW（MCP）',
  );
  assert.ok(!created.result.structuredContent.metadata.source_device.name.includes('·'));
  assert.equal(created.result.structuredContent.card.id, 'new-card-1');
  assert.equal(created.result.structuredContent.card.is_in_tree, false);
  assert.equal(created.result.structuredContent.card.state, 'extinguished');
  assert.equal(created.result.structuredContent.card.icon_key, 'lucide:sunrise');
  assert.equal(created.result.structuredContent.card.effective_requirements.action, '起床后 45 分钟内禁用娱乐 App');

  // 2. Stale CAS revision is rejected with snapshot_changed
  const stale = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_card',
        arguments: { expected_revision: 2, card_id: 'new-card-1', name: '过时版本' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(stale.result.isError, true);
  assert.equal(stale.result.structuredContent.error.code, 'snapshot_changed');

  // 3. Forbidden runtime field is rejected
  const forbidden = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'tree-a', state: 'lit' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(forbidden.error.code, -32602);

  // 4. Reject placing lit/pending branch under extinguished parent
  const badMove = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'tree-a', is_in_tree: true, parent_id: 'tree-extinguished' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(badMove.result.isError, true);
  assert.equal(badMove.result.structuredContent.error.code, 'invalid_tree_placement');

  // 5. Move new card into tree under tree-a
  const movedIn = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'new-card-1', is_in_tree: true, parent_id: 'tree-a' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(movedIn.result.isError, false);
  assert.equal(movedIn.result.structuredContent.metadata.revision, 4);
  assert.equal(movedIn.result.structuredContent.card.is_in_tree, true);
  assert.equal(movedIn.result.structuredContent.card.parent_id, 'tree-a');

  // 6. Move lit tree-a branch back to library transitions lit/pending nodes to pending_today_confirmation
  const movedOut = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 4, card_id: 'tree-a', is_in_tree: false },
      }),
      rwToken,
    )
  ).json();
  assert.equal(movedOut.result.isError, false);
  assert.equal(movedOut.result.structuredContent.metadata.revision, 5);
  assert.equal(movedOut.result.structuredContent.card.state, 'pending_today_confirmation');

  // 7. Soft-delete and restore library-c
  const softDeleted = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'set_national_focus_card_deleted',
        arguments: { expected_revision: 5, card_id: 'library-c', deleted: true },
      }),
      rwToken,
    )
  ).json();
  assert.equal(softDeleted.result.isError, false);
  assert.equal(softDeleted.result.structuredContent.metadata.revision, 6);

  const restored = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'set_national_focus_card_deleted',
        arguments: { expected_revision: 6, card_id: 'library-c', deleted: false },
      }),
      rwToken,
    )
  ).json();
  assert.equal(restored.result.isError, false);
  assert.equal(restored.result.structuredContent.metadata.revision, 7);
  assert.ok(f.auditLogs.some((entry) => entry.p_action_kind === 'write' && entry.p_snapshot_revision === 7));
});

test('batch_mutate_national_focus applies multiple operations atomically and enforces DB invariants', async () => {
  const f = fixture();
  const writeLogsBefore = f.auditLogs.filter((entry) => entry.p_action_kind === 'write').length;

  // Rejects empty operations
  const emptyOps = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: { expected_revision: 2, operations: [] },
      }),
      rwToken,
    )
  ).json();
  assert.equal(emptyOps.error.code, -32602);

  // Rejects >40 operations
  const tooMany = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 2,
          operations: Array.from({ length: 41 }, (_, i) => ({
            op: 'create',
            name: `Card ${i}`,
            action: 'action',
          })),
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(tooMany.error.code, -32602);

  // Rejects moving a lit card to library and back into tree in the same batch

  // Rejects moving a lit card to library and back into tree in the same batch
  const bounceLit = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 2,
          operations: [
            { op: 'move', card_id: 'tree-a', is_in_tree: false },
            { op: 'move', card_id: 'tree-a', is_in_tree: true, parent_id: null },
          ],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(bounceLit.result.isError, true);
  assert.equal(bounceLit.result.structuredContent.error.code, 'invalid_batch_operation');
  assert.equal(f.getSnapshot().revision, 2);

  // Happy path: create + update + move existing + soft-delete existing library card in 1 atomic revision
  const batchOk = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 2,
          summary: '批量调整规则并新增卡片',
          operations: [
            { op: 'create', name: '先发制人', action: '起床 30 分钟内禁限制组 App', icon_key: 'lucide:sunrise' },
            { op: 'update', card_id: 'tree-b', action: '晚饭后散步 10 分钟', icon_key: 'lucide:footprints' },
            { op: 'move', card_id: 'tree-extinguished', is_in_tree: true, parent_id: 'tree-a' },
            { op: 'set_deleted', card_id: 'library-c', deleted: true },
          ],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(batchOk.result.isError, false);
  assert.equal(batchOk.result.structuredContent.metadata.revision, 3);
  assert.equal(batchOk.result.structuredContent.operations_applied, 4);
  assert.deepEqual(batchOk.result.structuredContent.created_card_ids, ['new-card-1']);
  assert.equal(batchOk.result.structuredContent.summary, '批量调整规则并新增卡片');
  const writeLogsAfter = f.auditLogs.filter((entry) => entry.p_action_kind === 'write');
  assert.equal(writeLogsAfter.length, writeLogsBefore + 1);
  assert.equal(writeLogsAfter.at(-1)?.p_tool_name, 'batch_mutate_national_focus');

  // Stale expected_revision returns snapshot_changed
  const staleBatch = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 2,
          operations: [{ op: 'update', card_id: 'tree-b', name: 'stale' }],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(staleBatch.result.isError, true);
  assert.equal(staleBatch.result.structuredContent.error.code, 'snapshot_changed');
});

test('get_national_focus_tree projects groups with lit, pending and extinguished derived states', async () => {
  const f = fixture();
  const read = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: 'get_national_focus_tree', arguments: { expected_revision: 2 } }))
  ).json();
  assert.equal(read.result.isError, false);
  const groups: any[] = read.result.structuredContent.groups;
  assert.deepEqual(groups.map((g) => g.id), ['group-extinguished', 'group-lit', 'group-pending']);

  const lit = groups.find((g) => g.id === 'group-lit');
  assert.equal(lit.derived_state, 'lit');
  assert.equal(lit.allowed_failures, 1);
  assert.equal(lit.effective_allowed_failures, 1);
  assert.equal(lit.min_required_count, 1);
  assert.equal(lit.lit_count, 1);
  assert.equal(lit.pending_count, 0);
  assert.equal(lit.extinguished_count, 1);
  assert.deepEqual(lit.member_card_ids, ['member-lit-1', 'member-lit-2']);
  assert.equal(lit.icon_key, 'lucide:sunrise');
  assert.equal(lit.created_at, '2026-10-06T00:00:00.000Z');

  const pending = groups.find((g) => g.id === 'group-pending');
  assert.equal(pending.derived_state, 'pending_today_confirmation');
  assert.equal(pending.min_required_count, 2);
  assert.equal(pending.lit_count, 1);
  assert.equal(pending.pending_count, 1);
  assert.equal(pending.extinguished_count, 0);

  const extinguished = groups.find((g) => g.id === 'group-extinguished');
  assert.equal(extinguished.derived_state, 'extinguished');
  assert.equal(extinguished.allowed_failures, 0);
  assert.equal(extinguished.effective_allowed_failures, 0);
  assert.equal(extinguished.min_required_count, 2);
  assert.equal(extinguished.extinguished_count, 2);

  const member = read.result.structuredContent.cards.find((c: any) => c.id === 'member-lit-1');
  assert.equal(member.group_id, 'group-lit');
  assert.equal(member.parent_group_id, null);
  assert.equal(member.cascade_source_group_id, null);
  assert.equal(member.is_in_tree, true);

  // Library read stays card-only: groups only exist in the tree.
  const library = await (
    await f.post(readonlyUrl, rpc('tools/call', { name: 'get_national_focus_library', arguments: { expected_revision: 2 } }))
  ).json();
  assert.equal(library.result.structuredContent.groups, undefined);
  assert.equal(library.result.structuredContent.cards.some((c: any) => c.group_id !== null), false);
});

test('group write tools create, update, re-member and disband groups without touching card state', async () => {
  const f = fixture();

  // 1. create: two tree cards plus one library card become flat members.
  const created = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: {
          expected_revision: 2,
          name: '晨间三选二',
          icon_key: 'lucide:sunrise',
          allowed_failures: 1,
          member_card_ids: ['free-1', 'free-2', 'free-lib'],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(created.result.isError, false, JSON.stringify(created.result.structuredContent?.error));
  assert.equal(created.result.structuredContent.metadata.revision, 3);
  const newGroup = created.result.structuredContent.group;
  assert.equal(newGroup.name, '晨间三选二');
  assert.equal(newGroup.icon_key, 'lucide:sunrise');
  assert.equal(newGroup.member_card_ids.length, 3);
  assert.equal(newGroup.allowed_failures, 1);
  assert.equal(newGroup.effective_allowed_failures, 1);
  assert.equal(newGroup.min_required_count, 2);
  assert.equal(newGroup.lit_count, 1);
  assert.equal(newGroup.extinguished_count, 2);
  // 3 members with tolerance 1 need 2 lit; only one member is lit.
  assert.equal(newGroup.derived_state, 'extinguished');
  const promoted = created.result.structuredContent.members.find((c: any) => c.id === 'free-lib');
  assert.equal(promoted.is_in_tree, true);
  assert.equal(promoted.group_id, newGroup.id);
  // MCP never lights anything: a library card keeps its extinguished state.
  assert.equal(promoted.state, 'extinguished');
  assert.equal(promoted.parent_id, null);
  assert.equal(promoted.parent_group_id, null);

  // 2. Update metadata/tolerance, then re-member and auto-clamp.
  const updated = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_group',
        arguments: {
          expected_revision: 3,
          group_id: newGroup.id,
          name: '晨间全勤',
          allowed_failures: 1,
          icon_key: 'lucide:target',
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(updated.result.isError, false);
  assert.equal(updated.result.structuredContent.group.name, '晨间全勤');
  assert.equal(updated.result.structuredContent.group.allowed_failures, 1);
  assert.equal(updated.result.structuredContent.group.icon_key, 'lucide:target');
  assert.equal(updated.result.structuredContent.metadata.revision, 4);

  const clamped = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'set_national_focus_group_members',
        arguments: { expected_revision: 4, group_id: newGroup.id, member_card_ids: ['free-1', 'free-3'] },
      }),
      rwToken,
    )
  ).json();
  assert.equal(clamped.result.isError, false, JSON.stringify(clamped.result.structuredContent?.error));
  assert.equal(clamped.result.structuredContent.metadata.revision, 5);
  assert.deepEqual(
    clamped.result.structuredContent.group.member_card_ids.slice().sort(),
    ['free-1', 'free-3'],
  );
  // Tolerance auto-clamps to member_count - 1 (2 members -> max 1).
  assert.equal(clamped.result.structuredContent.group.allowed_failures, 1);
  assert.equal(clamped.result.structuredContent.group.min_required_count, 1);
  // Removed members are promoted to the group former parent, states untouched.
  const promoted1 = clamped.result.structuredContent.members.find((c: any) => c.id === 'free-2');
  assert.equal(promoted1.group_id, null);
  assert.equal(promoted1.parent_group_id, null);
  assert.equal(promoted1.is_in_tree, true);
  assert.equal(promoted1.state, 'extinguished');
  const promoted2 = clamped.result.structuredContent.members.find((c: any) => c.id === 'free-lib');
  assert.equal(promoted2.group_id, null);
  assert.equal(promoted2.state, 'extinguished');

  // 3. Disband promotes remaining members and removes the row.
  const disbanded = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'disband_national_focus_group',
        arguments: { expected_revision: 5, group_id: newGroup.id },
      }),
      rwToken,
    )
  ).json();
  assert.equal(disbanded.result.isError, false);
  assert.equal(disbanded.result.structuredContent.metadata.revision, 6);
  assert.equal(disbanded.result.structuredContent.group, null);
  assert.ok(!f.getSnapshot().tables.local_national_focus_groups.some((g) => g.id === newGroup.id));
  const survivor = f.getSnapshot().tables.local_national_focus_cards.find((c) => c.id === 'free-1');
  assert.equal(survivor.group_id, null);
  assert.equal(survivor.is_in_tree, 1);
  assert.equal(survivor.state, 'lit');
});

test('move_national_focus_card supports parent_group_id and rejects member moves and mixed card-group cycles', async () => {
  const f = fixture();

  // 1. A tree card hangs under a group.
  const underGroup = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 2, card_id: 'tree-extinguished', is_in_tree: true, parent_group_id: 'group-lit' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(underGroup.result.isError, false, JSON.stringify(underGroup.result.structuredContent?.error));
  const moved = f.getSnapshot().tables.local_national_focus_cards.find((c) => c.id === 'tree-extinguished');
  assert.equal(moved.parent_group_id, 'group-lit');
  assert.equal(moved.parent_id, null);

  // 2. A group member cannot be moved directly; the group tools own membership.
  const memberMove = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'member-lit-1', is_in_tree: false },
      }),
      rwToken,
    )
  ).json();
  assert.equal(memberMove.result.isError, true);
  assert.equal(memberMove.result.structuredContent.error.code, 'invalid_group_member');

  // 3. parent_id and parent_group_id are mutually exclusive.
  const both = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: {
          expected_revision: 3,
          card_id: 'tree-b',
          is_in_tree: true,
          parent_id: 'tree-a',
          parent_group_id: 'group-lit',
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(both.result.isError, true);
  assert.equal(both.result.structuredContent.error.code, 'invalid_argument');

  // 4. A group member card cannot act as a parent.
  const underMember = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'free-2', is_in_tree: true, parent_id: 'member-lit-1' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(underMember.result.isError, true);
  assert.equal(underMember.result.structuredContent.error.code, 'invalid_group_member');

  // 5. Mixed cycle: group under card tree-b, then tree-b under that group.
  const created = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: {
          expected_revision: 3,
          name: '前置小组',
          parent_card_id: 'tree-b',
          member_card_ids: ['free-1', 'free-2'],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(created.result.isError, false, JSON.stringify(created.result.structuredContent?.error));
  const cycleGroupId = created.result.structuredContent.group.id;

  const cycle = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 4, card_id: 'tree-b', is_in_tree: true, parent_group_id: cycleGroupId },
      }),
      rwToken,
    )
  ).json();
  assert.equal(cycle.result.isError, true);
  assert.equal(cycle.result.structuredContent.error.code, 'invalid_tree_placement');
  assert.equal(f.getSnapshot().revision, 4);
});

test('move_national_focus_card takes a branch with its descendant groups to the library', async () => {
  const f = fixture();
  // tree-a currently holds tree-b; add a child group under tree-b first.
  const withGroup = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: {
          expected_revision: 2,
          name: '前置小组',
          member_card_ids: ['library-c'],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(withGroup.result.isError, false);
  const groupId = withGroup.result.structuredContent.group.id;
  const reparented = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_group',
        arguments: { expected_revision: 3, group_id: groupId, parent_card_id: 'tree-a' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(reparented.result.isError, false);

  const toLibrary = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 4, card_id: 'tree-a', is_in_tree: false },
      }),
      rwToken,
    )
  ).json();
  assert.equal(toLibrary.result.isError, false);
  const snapshot = f.getSnapshot();
  assert.equal(snapshot.tables.local_national_focus_groups.some((g) => g.id === groupId), false);
  const formerMember = snapshot.tables.local_national_focus_cards.find((c) => c.id === 'library-c');
  assert.equal(formerMember.group_id, null);
  assert.equal(formerMember.parent_id, null);
  assert.equal(formerMember.parent_group_id, null);
  assert.equal(formerMember.is_in_tree, 0);
  // Descendant cards of the branch survive as library cards with their own state.
  const child = snapshot.tables.local_national_focus_cards.find((c) => c.id === 'tree-b');
  assert.equal(child.is_in_tree, 0);
  assert.equal(child.group_id, null);
});

test('group tools reject members with children, foreign members, nested ancestors, bad icons and Q10 violations', async () => {
  const f = fixture();

  // A card with downstream children cannot join a group.
  const withChildren = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: { expected_revision: 2, name: '带下游', member_card_ids: ['tree-a'] },
      }),
      rwToken,
    )
  ).json();
  assert.equal(withChildren.result.isError, true);
  assert.equal(withChildren.result.structuredContent.error.code, 'invalid_group_member');

  // An existing member of another group cannot join a second group.
  const foreign = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: { expected_revision: 2, name: '重复成员', member_card_ids: ['member-lit-1'] },
      }),
      rwToken,
    )
  ).json();
  assert.equal(foreign.result.isError, true);
  assert.equal(foreign.result.structuredContent.error.code, 'invalid_group_member');

  // Unknown icon keys are refused before any write happens.
  const badIcon = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: {
          expected_revision: 2,
          name: '怪图标',
          icon_key: 'lucide:not-a-real-icon',
          member_card_ids: ['library-c'],
        },
      }),
      rwToken,
    )
  ).json();

  assert.equal(badIcon.result.isError, true);
  assert.equal(badIcon.result.structuredContent.error.code, 'invalid_argument');

  // Negative tolerance is refused instead of being clamped.
  const negative = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: { expected_revision: 2, name: '负容错', allowed_failures: -1, member_card_ids: ['free-lib'] },
      }),
      rwToken,
    )
  ).json();
  assert.equal(negative.result.isError, true);
  assert.equal(negative.result.structuredContent.error.code, 'invalid_argument');

  // An empty member list is refused: use disband_national_focus_group instead.
  const emptyMembers = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'set_national_focus_group_members',
        arguments: { expected_revision: 2, group_id: 'group-lit', member_card_ids: [] },
      }),
      rwToken,
    )
  ).json();
  assert.equal(emptyMembers.result.isError, true);

  // A group cannot be its own parent.
  const selfParent = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_group',
        arguments: { expected_revision: 2, group_id: 'group-lit', parent_group_id: 'group-lit' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(selfParent.result.isError, true);
  assert.equal(selfParent.result.structuredContent.error.code, 'invalid_tree_placement');

  // No write reached the cloud snapshot.
  assert.equal(f.getSnapshot().revision, 2);
});

test('Q10: an extinguished group cannot keep lit downstream cards, but surviving lit siblings stay legal', async () => {
  const f = fixture();

  // group-lit derives 'lit' with member-lit-2 extinguished (tolerance 1).
  // Tightening tolerance to 0 makes it extinguished; member-lit-1 stays lit.
  const tightened = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_group',
        arguments: { expected_revision: 2, group_id: 'group-lit', allowed_failures: 0 },
      }),
      rwToken,
    )
  ).json();
  assert.equal(tightened.result.isError, false, JSON.stringify(tightened.result.structuredContent?.error));
  assert.equal(tightened.result.structuredContent.group.derived_state, 'extinguished');
  assert.equal(tightened.result.structuredContent.group.min_required_count, 2);
  // The surviving lit sibling is untouched: no sibling cascade exists.
  const survivor = f.getSnapshot().tables.local_national_focus_cards.find((c) => c.id === 'member-lit-1');
  assert.equal(survivor.state, 'lit');

  // Attaching a lit card downstream of that extinguished group is refused (Q10).
  const downstreamLit = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'tree-a', is_in_tree: true, parent_group_id: 'group-lit' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(downstreamLit.result.isError, true);
  assert.equal(downstreamLit.result.structuredContent.error.code, 'invalid_tree_placement');

  // An extinguished downstream card is legal under an extinguished group.
  const downstreamDead = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'move_national_focus_card',
        arguments: { expected_revision: 3, card_id: 'tree-extinguished', is_in_tree: true, parent_group_id: 'group-lit' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(downstreamDead.result.isError, false, JSON.stringify(downstreamDead.result.structuredContent?.error));
  assert.equal(downstreamDead.result.structuredContent.metadata.revision, 4);
});

test('Q10 crosses nested groups: a lit child group cannot move under an extinguished parent group', async () => {
  const f = fixture();
  const parentGroup = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'create_national_focus_group',
        arguments: {
          expected_revision: 2,
          name: '外层严格组',
          allowed_failures: 0,
          member_card_ids: ['free-2'],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(parentGroup.result.isError, false, JSON.stringify(parentGroup.result.structuredContent?.error));
  const parentGroupId = parentGroup.result.structuredContent.group.id;
  assert.equal(parentGroup.result.structuredContent.group.derived_state, 'extinguished');

  // group-lit holds member-lit-1 (lit): nesting it under the extinguished parent is refused.
  const nested = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_group',
        arguments: { expected_revision: 3, group_id: 'group-lit', parent_group_id: parentGroupId },
      }),
      rwToken,
    )
  ).json();
  assert.equal(nested.result.isError, true);
  assert.equal(nested.result.structuredContent.error.code, 'invalid_group_state');
  assert.equal(f.getSnapshot().revision, 3);

  // An all-extinguished group may nest: nothing lit lives below it.
  const nestedDead = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'update_national_focus_group',
        arguments: { expected_revision: 3, group_id: 'group-extinguished', parent_group_id: parentGroupId },
      }),
      rwToken,
    )
  ).json();
  assert.equal(nestedDead.result.isError, false, JSON.stringify(nestedDead.result.structuredContent?.error));
  assert.equal(f.getSnapshot().revision, 4);
});

test('batch_mutate_national_focus combines card creation with group creation in one atomic revision', async () => {
  const f = fixture();
  const batch = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 2,
          summary: '整理晨间组',
          operations: [
            { op: 'create', name: '晨间拉伸', action: '起床后先拉伸 2 分钟', icon_key: 'lucide:footprints' },
            { op: 'update', card_id: 'free-2', action: '起床后 30 分钟内不碰限制组 App' },
            { op: 'create_group', name: '晨间三条', allowed_failures: 1, member_card_ids: ['free-1', 'free-2'] },
          ],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(batch.result.isError, false, JSON.stringify(batch.result.structuredContent?.error));
  const body = batch.result.structuredContent;
  assert.equal(body.metadata.revision, 3);
  assert.equal(body.operations_applied, 3);
  assert.deepEqual(body.created_card_ids, ['new-card-1']);
  assert.equal(body.created_group_ids.length, 1);
  assert.equal(body.groups.length, 1);
  assert.equal(body.groups[0].member_card_ids.length, 2);
  assert.ok(body.mutated_card_ids.includes('free-1'));
  assert.ok(body.mutated_card_ids.includes('free-2'));
  assert.equal(f.getSnapshot().tables.local_national_focus_groups.length, 4);
  const created = f.getSnapshot().tables.local_national_focus_cards.find((c) => c.id === 'new-card-1');
  assert.equal(created.is_in_tree, 0);
  assert.equal(created.group_id, null);

  // C9：同一批里先建卡再用 temp_id 挂进树是允许的（单批语义）。
  const createAndMove = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 3,
          operations: [
            { op: 'create', temp_id: 'draft-a', name: '新卡', action: '起床 30 分钟内不用限制组 App' },
            { op: 'move', card_id: 'draft-a', is_in_tree: true, parent_id: null },
          ],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(
    createAndMove.result.isError,
    false,
    JSON.stringify(createAndMove.result.structuredContent?.error),
  );
  const movedBody = createAndMove.result.structuredContent;
  assert.equal(movedBody.metadata.revision, 4);
  // temp_id 解析成真实 id 后回传，客户端不必再猜。
  const resolvedId = movedBody.created_temp_ids['draft-a'];
  assert.equal(typeof resolvedId, 'string');
  assert.equal(movedBody.created_card_ids.length, 1);
  assert.equal(movedBody.created_card_ids[0], resolvedId);
  const mounted = f.getSnapshot().tables.local_national_focus_cards.find((c) => c.id === resolvedId);
  assert.equal(mounted.is_in_tree, 1);

  // 反复复用同一个 temp_id 被拒绝：一个 temp_id 在一批里只能指向一张卡。
  const duplicateTempId = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 4,
          operations: [
            { op: 'create', temp_id: 'same', name: '卡一', action: '动作一' },
            { op: 'create', temp_id: 'same', name: '卡二', action: '动作二' },
          ],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(duplicateTempId.result.isError, true);
  assert.equal(duplicateTempId.result.structuredContent.error.code, 'invalid_argument');

  // temp_id 只允许用在 create / create_group 上；放在 move 上会被参数白名单
  // 提前拒绝（JSON-RPC 层，不是工具层），因此断言顶层 error。
  const tempIdOnMove = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 4,
          operations: [{ op: 'move', temp_id: 'x', card_id: 'free-1', is_in_tree: false }],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(tempIdOnMove.error.code, -32602);

  // Group ops accept only allowlisted fields.
  const forbiddenOp = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'batch_mutate_national_focus',
        arguments: {
          expected_revision: 4,
          operations: [{ op: 'update_group', group_id: 'group-pending', state: 'lit' }],
        },
      }),
      rwToken,
    )
  ).json();
  assert.equal(forbiddenOp.error.code, -32602);
  assert.equal(f.getSnapshot().revision, 4);
});

test('group write tools require the readwrite scope and hide from the readonly surface', async () => {
  const f = fixture();
  const readonlyCall = await f.post(
    readwriteUrl,
    rpc('tools/call', {
      name: 'create_national_focus_group',
      arguments: { expected_revision: 2, name: '越权', member_card_ids: ['free-lib'] },
    }),
    roToken,
  );
  assert.equal(readonlyCall.status, 403);

  const stale = await (
    await f.post(
      readwriteUrl,
      rpc('tools/call', {
        name: 'disband_national_focus_group',
        arguments: { expected_revision: 1, group_id: 'group-lit' },
      }),
      rwToken,
    )
  ).json();
  assert.equal(stale.result.isError, true);
  assert.equal(stale.result.structuredContent.error.code, 'snapshot_changed');

  const roTools = await (await f.post(readonlyUrl, rpc('tools/list'))).json();
  const names = roTools.result.tools.map((t: { name: string }) => t.name);
  assert.ok(!names.includes('create_national_focus_group'));
  assert.ok(!names.includes('disband_national_focus_group'));
  const rwTools = await (await f.post(readwriteUrl, rpc('tools/list'), rwToken)).json();
  const rwNames = rwTools.result.tools.map((t: { name: string }) => t.name);
  for (const tool of [
    'create_national_focus_group',
    'update_national_focus_group',
    'set_national_focus_group_members',
    'disband_national_focus_group',
  ]) {
    assert.ok(rwNames.includes(tool), tool);
  }
});

function summaryCard(overrides: Record<string, unknown>): Record<string, unknown> {
  return {
    user_id: ownerId,
    id: 'card',
    name: 'Card',
    trigger_condition: '',
    action: 'action',
    scope: null,
    exception_notes: null,
    is_in_tree: 1,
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
    active_strengthening_level: 0,
    icon_key: null,
    created_at: 1,
    updated_at: 1,
    deleted_at: null,
    ...overrides,
  };
}

test('MCP write summaries use compact action-object phrasing', () => {
  const createThenRoot = applyBatchMutations(
    {
      local_national_focus_cards: [],
      local_national_focus_groups: [],
      local_national_focus_strengthening_levels: [],
    },
    ownerId,
    [
      { op: 'create', temp_id: 'a', name: 'A', action: 'action' },
      { op: 'move', card_id: 'a', is_in_tree: true, parent_id: null },
    ],
    undefined,
    100,
    () => 'created-a',
    () => 'group-a',
  );
  assert.equal(
    createThenRoot.summary,
    '批量修改国策（2 项）：创建国策卡「A」；设为根节点「A」',
  );

  const treeMove = applyMoveCard(
    {
      local_national_focus_cards: [
        summaryCard({ id: 'parent', name: '父卡' }),
        summaryCard({ id: 'child', name: '子卡', is_in_tree: 0 }),
      ],
      local_national_focus_groups: [],
      local_national_focus_strengthening_levels: [],
    },
    { card_id: 'child', is_in_tree: true, parent_id: 'parent' },
    101,
  );
  assert.equal(treeMove.summary, '移入国策树「子卡」');

  const libraryMove = applyMoveCard(
    {
      local_national_focus_cards: [summaryCard({ id: 'child', name: '子卡' })],
      local_national_focus_groups: [],
      local_national_focus_strengthening_levels: [],
    },
    { card_id: 'child', is_in_tree: false },
    102,
  );
  assert.equal(libraryMove.summary, '移回卡片库「子卡」');

  const groupFlow = applyBatchMutations(
    {
      local_national_focus_cards: [
        summaryCard({ id: 'group-member', name: '成员', group_id: 'group-1' }),
        summaryCard({ id: 'card-a', name: 'A' }),
      ],
      local_national_focus_groups: [
        {
          user_id: ownerId,
          id: 'group-1',
          name: '晨间组',
          icon_key: null,
          parent_card_id: null,
          parent_group_id: null,
          allowed_failures: 0,
          created_at: 1,
          updated_at: 1,
        },
      ],
      local_national_focus_strengthening_levels: [],
    },
    ownerId,
    [
      { op: 'move', card_id: 'card-a', is_in_tree: true, parent_group_id: 'group-1' },
      { op: 'disband_group', group_id: 'group-1' },
    ],
    undefined,
    103,
  );
  assert.equal(
    groupFlow.summary,
    '批量修改国策（2 项）：挂到国策组「晨间组」；解散国策组「晨间组」',
  );
});

test('national_focus_graph unifies N-of-M derivation and nested-group branch moves', () => {
  assert.equal(effectiveAllowedFailures(5, 3), 2);
  assert.equal(effectiveAllowedFailures(-2, 3), 0);
  assert.equal(effectiveAllowedFailures(1, 1), 0);

  assert.deepEqual(deriveGroupState(2, 0, 3, 1), {
    effectiveAllowedFailures: 1,
    minRequiredCount: 2,
    derivedState: 'lit',
  });
  assert.deepEqual(deriveGroupState(1, 1, 3, 1), {
    effectiveAllowedFailures: 1,
    minRequiredCount: 2,
    derivedState: 'pending_today_confirmation',
  });
  assert.deepEqual(deriveGroupState(1, 0, 3, 1), {
    effectiveAllowedFailures: 1,
    minRequiredCount: 2,
    derivedState: 'extinguished',
  });
  assert.deepEqual(
    deriveGroupMetricsFromStates(['lit', 'pending_today_confirmation', 'extinguished'], 9),
    {
      memberCount: 3,
      litCount: 1,
      pendingCount: 1,
      extinguishedCount: 1,
      effectiveAllowedFailures: 2,
      minRequiredCount: 1,
      derivedState: 'lit',
    },
  );

  // Moving a card branch to library also detaches nested child groups and cards
  // hanging under a direct child group so no dangling parent_group_id survives.
  const moved = applyMoveCard(
    {
      local_national_focus_cards: [
        summaryCard({ id: 'root', name: '根卡', state: 'lit' }),
        summaryCard({ id: 'g1-m1', name: '成员一', group_id: 'g1', state: 'lit' }),
        summaryCard({ id: 'g1-child', name: '组下游卡', parent_group_id: 'g1', state: 'extinguished' }),
        summaryCard({ id: 'g2-m1', name: '嵌套成员', group_id: 'g2', state: 'extinguished' }),
      ],
      local_national_focus_groups: [
        {
          user_id: ownerId,
          id: 'g1',
          name: '外组',
          icon_key: null,
          parent_card_id: 'root',
          parent_group_id: null,
          allowed_failures: 0,
          created_at: 1,
          updated_at: 1,
        },
        {
          user_id: ownerId,
          id: 'g2',
          name: '内组',
          icon_key: null,
          parent_card_id: null,
          parent_group_id: 'g1',
          allowed_failures: 0,
          created_at: 1,
          updated_at: 1,
        },
      ],
      local_national_focus_strengthening_levels: [],
    },
    { card_id: 'root', is_in_tree: false },
    200,
  );
  assert.deepEqual(moved.groups, []);
  for (const card of moved.cards) {
    assert.equal(card.is_in_tree, 0);
    assert.equal(card.group_id, null);
    assert.equal(card.parent_id, null);
    assert.equal(card.parent_group_id, null);
  }
});
