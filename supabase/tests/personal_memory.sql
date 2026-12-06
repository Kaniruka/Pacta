-- Rollback-only checks for Personal Memory (PM-01): account-level storage,
-- per-connection memory_access grants, MCP read RPCs, redacted audit and the
-- account purge path. Run only in an isolated Supabase project after applying
-- 202612060001_personal_memory.sql (and the migrations it builds on):
--   supabase db query --linked -f supabase/tests/personal_memory.sql
-- Creates transaction-local test identities; no ordinary user is selected or
-- modified, and everything below is rolled back.

begin;

do $setup$
declare
  test_user_id uuid := gen_random_uuid();
  other_user_id uuid := gen_random_uuid();
  uninitialized_user_id uuid := gen_random_uuid();
  read_token text := 'pacta_mcp_' || repeat('1', 64);
  readwrite_token text := 'pacta_mcp_' || repeat('2', 64);
  none_token text := 'pacta_mcp_' || repeat('3', 64);
  uninitialized_token text := 'pacta_mcp_' || repeat('4', 64);
  read_grant_id uuid;
  readwrite_grant_id uuid;
  none_grant_id uuid;
  expired_grant_id uuid;
  other_grant_id uuid;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  insert into auth.users(
    instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at
  ) values
    ('00000000-0000-0000-0000-000000000000', test_user_id, 'authenticated',
     'authenticated', 'pm-' || test_user_id || '@probe.invalid', '', now(), now(), now()),
    ('00000000-0000-0000-0000-000000000000', other_user_id, 'authenticated',
     'authenticated', 'pm-' || other_user_id || '@probe.invalid', '', now(), now(), now()),
    ('00000000-0000-0000-0000-000000000000', uninitialized_user_id, 'authenticated',
     'authenticated', 'pm-' || uninitialized_user_id || '@probe.invalid', '', now(), now(), now());

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    test_user_id, 'Personal Memory Read', 'national_focus:read',
    encode(sha256(convert_to(read_token, 'UTF8')), 'hex'),
    'pacta_mcp_1111...', 'read'
  ) returning id into read_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    test_user_id, 'Personal Memory Readwrite', 'national_focus:readwrite',
    encode(sha256(convert_to(readwrite_token, 'UTF8')), 'hex'),
    'pacta_mcp_2222...', 'readwrite'
  ) returning id into readwrite_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix
  ) values (
    test_user_id, 'Personal Memory None', 'national_focus:read',
    encode(sha256(convert_to(none_token, 'UTF8')), 'hex'),
    'pacta_mcp_3333...'
  ) returning id into none_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access, expires_at
  ) values (
    test_user_id, 'Expired Memory Grant', 'national_focus:read',
    encode(sha256(convert_to('expired-token', 'UTF8')), 'hex'),
    'pacta_mcp_exp1...', 'read', now() - interval '1 hour'
  ) returning id into expired_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    other_user_id, 'Other User Memory', 'national_focus:read',
    encode(sha256(convert_to('other-token', 'UTF8')), 'hex'),
    'pacta_mcp_other...', 'read'
  ) returning id into other_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    uninitialized_user_id, 'Uninitialized Memory', 'national_focus:read',
    encode(sha256(convert_to(uninitialized_token, 'UTF8')), 'hex'),
    'pacta_mcp_4444...', 'read'
  );

  -- Seeded memory for the main test user: a short summary and three entries,
  -- one of which is a phase entry older than 30 days.
  insert into public.personal_memory (user_id, revision, core_summary)
  values (test_user_id, 4, 'CORE_BODY_SECRET：作息容易被信息流拖垮。');

  insert into public.personal_memory_entries (
    user_id, id, title, kind, when_to_read, content, created_at, updated_at
  ) values
    (test_user_id, '11111111-1111-4111-8111-111111111111', '作息边界',
     'constraint', '设计或调整晨间卡片时',
     'BODY_ONE_SECRET：23:00 后禁用限制组 App。',
     now() - interval '10 days', now() - interval '2 days'),
    (test_user_id, '22222222-2222-4222-8222-222222222222', '精力低谷',
     'phase', '用户提到最近状态变差时',
     'BODY_TWO_SECRET：最近两周下午精力明显下降。',
     now() - interval '60 days', now() - interval '40 days'),
    (test_user_id, '33333333-3333-4333-8333-333333333333', '信息流灰区',
     'pattern', '讨论限制组 App 边界时',
     'BODY_THREE_SECRET：搜索与推荐流混在同一平台。',
     now() - interval '5 days', now() - interval '5 days');

  -- Other user owns unrelated memory that must never be visible cross-account.
  insert into public.personal_memory (user_id, revision, core_summary)
  values (other_user_id, 2, 'OTHER_CORE_SECRET');
  insert into public.personal_memory_entries (
    user_id, id, title, kind, when_to_read, content
  ) values (
    other_user_id, '99999999-9999-4999-8999-999999999999', '他人条目',
    'preference', '他人触发', 'OTHER_BODY_SECRET'
  );

  -- Two archived versions exist so the purge probe can prove history deletion.
  insert into public.personal_memory_history (
    user_id, revision, core_summary, entries, source, change_summary
  ) values
    (test_user_id, 3, 'OLDER_CORE_SECRET', '[]'::jsonb, 'app', 'app archive'),
    (test_user_id, 4, 'CORE_BODY_SECRET：作息容易被信息流拖垮。',
     jsonb_build_array(jsonb_build_object('id', '11111111-1111-4111-8111-111111111111')),
     'mcp', 'mcp archive');

  perform set_config('pm_test.user_id', test_user_id::text, true);
  perform set_config('pm_test.other_user_id', other_user_id::text, true);
  perform set_config('pm_test.uninitialized_user_id', uninitialized_user_id::text, true);
  perform set_config('pm_test.uninitialized_hash',
    encode(sha256(convert_to(uninitialized_token, 'UTF8')), 'hex'), true);
  perform set_config('pm_test.read_hash',
    encode(sha256(convert_to(read_token, 'UTF8')), 'hex'), true);
  perform set_config('pm_test.readwrite_hash',
    encode(sha256(convert_to(readwrite_token, 'UTF8')), 'hex'), true);
  perform set_config('pm_test.none_hash',
    encode(sha256(convert_to(none_token, 'UTF8')), 'hex'), true);
  perform set_config('pm_test.other_hash',
    encode(sha256(convert_to('other-token', 'UTF8')), 'hex'), true);
  perform set_config('pm_test.read_grant_id', read_grant_id::text, true);
  perform set_config('pm_test.readwrite_grant_id', readwrite_grant_id::text, true);
  perform set_config('pm_test.none_grant_id', none_grant_id::text, true);
  perform set_config('pm_test.expired_grant_id', expired_grant_id::text, true);
  perform set_config('pm_test.other_grant_id', other_grant_id::text, true);
end
$setup$;

-- Grant defaults and the scope/memory_access constraint hold at the table
-- level too, not only inside the RPCs.
do $grant_default_probe$
declare
  stored_access text;
begin
  select memory_access into stored_access
  from public.national_focus_mcp_grants
  where id = current_setting('pm_test.none_grant_id')::uuid;
  if stored_access <> 'none' then
    raise exception 'existing_grant_did_not_default_to_none';
  end if;

  begin
    insert into public.national_focus_mcp_grants(
      user_id, label, scope, token_hash, token_prefix, memory_access
    ) values (
      current_setting('pm_test.user_id')::uuid, 'Illegal Table Insert',
      'national_focus:read', encode(sha256('illegal-table'::bytea), 'hex'),
      'pacta_mcp_bad...', 'readwrite');
    raise exception 'table_check_allowed_read_scope_readwrite';
  exception when sqlstate '23514' then null;
  end;

  begin
    insert into public.national_focus_mcp_grants(
      user_id, label, scope, token_hash, token_prefix, memory_access
    ) values (
      current_setting('pm_test.user_id')::uuid, 'Illegal Memory Value',
      'national_focus:readwrite', encode(sha256('illegal-value'::bytea), 'hex'),
      'pacta_mcp_bad...', 'everything');
    raise exception 'table_check_allowed_unknown_memory_access';
  exception when sqlstate '23514' then null;
  end;
end
$grant_default_probe$;

-- Every new table is RLS protected and closed to client roles; the service
-- functions stay service-role only.
do $privilege_probe$
declare
  table_name text;
begin
  foreach table_name in array array[
    'personal_memory', 'personal_memory_entries', 'personal_memory_history'
  ] loop
    if has_table_privilege('authenticated', 'public.' || table_name, 'SELECT')
      or has_table_privilege('anon', 'public.' || table_name, 'SELECT') then
      raise exception 'client_role_can_select_%', table_name;
    end if;
    if not has_table_privilege('service_role', 'public.' || table_name, 'SELECT') then
      raise exception 'service_role_cannot_select_%', table_name;
    end if;
  end loop;

  if has_function_privilege(
      'authenticated',
      'public.get_personal_memory_index(text, text)',
      'EXECUTE') then
    raise exception 'authenticated_can_execute_memory_index_rpc';
  end if;
  if has_function_privilege(
      'authenticated',
      'public.get_personal_memory_entries(text, uuid[], text)',
      'EXECUTE') then
    raise exception 'authenticated_can_execute_memory_entries_rpc';
  end if;
  if not has_function_privilege(
      'service_role',
      'public.get_personal_memory_index(text, text)',
      'EXECUTE') then
    raise exception 'service_role_cannot_execute_memory_index_rpc';
  end if;
  if not has_function_privilege(
      'service_role',
      'public.get_personal_memory_entries(text, uuid[], text)',
      'EXECUTE') then
    raise exception 'service_role_cannot_execute_memory_entries_rpc';
  end if;
  if not has_function_privilege(
      'authenticated',
      'public.read_personal_memory()',
      'EXECUTE') then
    raise exception 'authenticated_cannot_execute_read_personal_memory';
  end if;
  if has_function_privilege(
      'anon',
      'public.read_personal_memory()',
      'EXECUTE') then
    raise exception 'anon_can_execute_read_personal_memory';
  end if;
end
$privilege_probe$;

-- Direct-table default-deny: the client role may not read Personal Memory even
-- when table privileges are granted; RLS has no policy for it.
grant select, insert, update, delete on
  public.personal_memory,
  public.personal_memory_entries,
  public.personal_memory_history
to authenticated;

set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('pm_test.user_id'), true);

do $rls_probe$
declare
  visible_rows integer;
begin
  select count(*) into visible_rows from public.personal_memory;
  if visible_rows <> 0 then
    raise exception 'rls_leaked_personal_memory';
  end if;
  select count(*) into visible_rows from public.personal_memory_entries;
  if visible_rows <> 0 then
    raise exception 'rls_leaked_personal_memory_entries';
  end if;
  select count(*) into visible_rows from public.personal_memory_history;
  if visible_rows <> 0 then
    raise exception 'rls_leaked_personal_memory_history';
  end if;
end
$rls_probe$;

do $grant_rpc_probe$
declare
  created_none jsonb;
  created_read jsonb;
  updated jsonb;
  listed_memory_access text;
  listed_count integer;
begin
  -- New grants default to memory_access 'none' and never accept a value the
  -- main scope cannot carry.
  created_none := public.create_national_focus_mcp_grant('No Memory', 'national_focus:read');
  if created_none ->> 'memory_access' <> 'none' then
    raise exception 'new_grant_did_not_default_to_none';
  end if;

  created_read := public.create_national_focus_mcp_grant(
    'Read Memory', 'national_focus:read', null, null, 'read');
  if created_read ->> 'memory_access' <> 'read' then
    raise exception 'create_grant_lost_memory_access';
  end if;

  begin
    perform public.create_national_focus_mcp_grant(
      'Illegal Readwrite', 'national_focus:read', null, null, 'readwrite');
    raise exception 'read_scope_received_readwrite_memory_access';
  exception when sqlstate '22023' then null;
  end;

  begin
    perform public.create_national_focus_mcp_grant(
      'Illegal Value', 'national_focus:readwrite', null, null, 'everything');
    raise exception 'invalid_memory_access_value_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- In-place update on an active grant, effective for the next MCP request.
  updated := public.update_national_focus_mcp_grant_memory_access(
    (created_read ->> 'id')::uuid, 'none');
  if updated ->> 'memory_access' <> 'none' then
    raise exception 'in_place_downgrade_failed';
  end if;
  updated := public.update_national_focus_mcp_grant_memory_access(
    (created_read ->> 'id')::uuid, 'read');
  if updated ->> 'memory_access' <> 'read' then
    raise exception 'in_place_upgrade_failed';
  end if;

  -- A read-scope grant can never be raised to readwrite through the update RPC.
  begin
    perform public.update_national_focus_mcp_grant_memory_access(
      (created_read ->> 'id')::uuid, 'readwrite');
    raise exception 'read_scope_updated_to_readwrite';
  exception when sqlstate '22023' then null;
  end;

  -- Foreign and revoked/expired grants are refused.
  begin
    perform public.update_national_focus_mcp_grant_memory_access(
      current_setting('pm_test.other_grant_id')::uuid, 'none');
    raise exception 'foreign_grant_memory_access_updated';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.update_national_focus_mcp_grant_memory_access(
      current_setting('pm_test.expired_grant_id')::uuid, 'read');
    raise exception 'expired_grant_memory_access_updated';
  exception when sqlstate '22023' then null;
  end;

  -- The list RPC carries memory_access and the owner's own grants only.
  select count(*) into listed_count from public.list_national_focus_mcp_grants();
  if listed_count < 3 then
    raise exception 'grant_list_lost_rows';
  end if;
  select g.memory_access into listed_memory_access
  from public.list_national_focus_mcp_grants() as g
  where g.id = (created_read ->> 'id')::uuid;
  if listed_memory_access <> 'read' then
    raise exception 'grant_list_lost_memory_access';
  end if;
  select count(*) into listed_count
  from public.list_national_focus_mcp_grants() as g
  where g.id = current_setting('pm_test.other_grant_id')::uuid;
  if listed_count <> 0 then
    raise exception 'grant_list_leaked_foreign_grant';
  end if;

  -- The App read RPC returns the caller's own memory only.
  if public.read_personal_memory() ->> 'core_summary' <> 'CORE_BODY_SECRET：作息容易被信息流拖垮。' then
    raise exception 'app_read_lost_core_summary';
  end if;
  if jsonb_array_length(public.read_personal_memory() -> 'entries') <> 3 then
    raise exception 'app_read_lost_entries';
  end if;
end
$grant_rpc_probe$;

select set_config('request.jwt.claim.sub', current_setting('pm_test.other_user_id'), true);

do $cross_user_probe$
declare
  payload jsonb;
begin
  payload := public.read_personal_memory();
  if payload ->> 'core_summary' <> 'OTHER_CORE_SECRET' then
    raise exception 'cross_user_memory_leaked';
  end if;
  if jsonb_array_length(payload -> 'entries') <> 1 then
    raise exception 'cross_user_entry_count_wrong';
  end if;
  if exists (
    select 1 from jsonb_array_elements(payload -> 'entries') as entry
    where entry ->> 'content' like '%BODY_ONE_SECRET%'
  ) then
    raise exception 'cross_user_entry_body_leaked';
  end if;
end
$cross_user_probe$;

reset role;
set local role service_role;

do $mcp_read_probe$
declare
  index_payload jsonb;
  entries_payload jsonb;
  selected_payload jsonb;
  hint_codes text[];
begin
  -- memory_access 'none' is rejected server-side with a distinct SQLSTATE.
  begin
    perform public.get_personal_memory_index(
      current_setting('pm_test.none_hash'), 'get_personal_memory_index');
    raise exception 'none_memory_access_read_index';
  exception when sqlstate 'PT403' then null;
  end;
  begin
    perform public.get_personal_memory_entries(
      current_setting('pm_test.none_hash'), null, 'get_personal_memory_entries');
    raise exception 'none_memory_access_read_entries';
  exception when sqlstate 'PT403' then null;
  end;

  -- Read access is enough for both read tools.
  index_payload := public.get_personal_memory_index(
    current_setting('pm_test.read_hash'), 'get_personal_memory_index');
  if (index_payload ->> 'memory_revision')::bigint <> 4 then
    raise exception 'index_lost_memory_revision';
  end if;
  if index_payload ->> 'core_summary' <> 'CORE_BODY_SECRET：作息容易被信息流拖垮。' then
    raise exception 'index_lost_core_summary';
  end if;
  if jsonb_array_length(index_payload -> 'entries') <> 3 then
    raise exception 'index_entry_count_wrong';
  end if;
  if exists (
    select 1 from jsonb_array_elements(index_payload -> 'entries') as entry
    where jsonb_exists(entry, 'content')
  ) then
    raise exception 'index_leaked_entry_content';
  end if;
  if not exists (
    select 1 from jsonb_array_elements(index_payload -> 'entries') as entry
    where entry ->> 'id' = '11111111-1111-4111-8111-111111111111'
      and entry ->> 'title' = '作息边界'
      and entry ->> 'kind' = 'constraint'
      -- Independently counted: 'BODY_ONE_SECRET：23:00 后禁用限制组 App。' is 33 chars.
      and (entry ->> 'char_count')::integer = 33
  ) then
    raise exception 'index_directory_row_malformed';
  end if;
  select coalesce(array_agg(hint ->> 'code' order by hint_order), array[]::text[])
  into hint_codes
  from jsonb_array_elements(index_payload -> 'health_hints')
    with ordinality as hints(hint, hint_order);
  if hint_codes <> array['stale_phase_entry']::text[] then
    raise exception 'unexpected_baseline_health_hints_%', hint_codes;
  end if;
  if index_payload -> 'skill_guidance' ->> 'recommended_skill' <> 'personal-memory' then
    raise exception 'index_lost_skill_guidance';
  end if;

  -- Full entries by ids and fetch-all.
  selected_payload := public.get_personal_memory_entries(
    current_setting('pm_test.read_hash'),
    array['22222222-2222-4222-8222-222222222222'::uuid],
    'get_personal_memory_entries');
  if jsonb_array_length(selected_payload -> 'entries') <> 1 then
    raise exception 'selected_entries_wrong_count';
  end if;
  if selected_payload -> 'entries' -> 0 ->> 'content'
      <> 'BODY_TWO_SECRET：最近两周下午精力明显下降。' then
    raise exception 'selected_entry_lost_content';
  end if;
  if jsonb_array_length(selected_payload -> 'missing_entry_ids') <> 0 then
    raise exception 'selected_entry_reported_missing';
  end if;

  entries_payload := public.get_personal_memory_entries(
    current_setting('pm_test.read_hash'), null, 'get_personal_memory_entries');
  if jsonb_array_length(entries_payload -> 'entries') <> 3 then
    raise exception 'fetch_all_entries_wrong_count';
  end if;
  if not exists (
    select 1 from jsonb_array_elements(entries_payload -> 'entries') as entry
    where entry ->> 'id' = '33333333-3333-4333-8333-333333333333'
      and entry ->> 'content' = 'BODY_THREE_SECRET：搜索与推荐流混在同一平台。'
  ) then
    raise exception 'fetch_all_entries_lost_content';
  end if;

  -- A requested id that does not exist is reported, not silently dropped.
  selected_payload := public.get_personal_memory_entries(
    current_setting('pm_test.read_hash'),
    array['aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'::uuid],
    'get_personal_memory_entries');
  if not (selected_payload -> 'missing_entry_ids') ? 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa' then
    raise exception 'missing_entry_id_not_reported';
  end if;

  -- 1..30 bounds are enforced server-side.
  begin
    perform public.get_personal_memory_entries(
      current_setting('pm_test.read_hash'), array[]::uuid[], 'get_personal_memory_entries');
    raise exception 'empty_entry_ids_was_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.get_personal_memory_entries(
      current_setting('pm_test.read_hash'),
      (select array_agg(gen_random_uuid()) from generate_series(1, 31)),
      'get_personal_memory_entries');
    raise exception 'thirty_one_entry_ids_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- The readwrite grant can read too (readwrite implies read).
  index_payload := public.get_personal_memory_index(
    current_setting('pm_test.readwrite_hash'), 'get_personal_memory_index');
  if (index_payload ->> 'memory_revision')::bigint <> 4 then
    raise exception 'readwrite_grant_cannot_read_index';
  end if;
end
$mcp_read_probe$;

-- A user with no personal_memory row is uninitialized revision 0 with an empty
-- summary and zero entries, both on the App RPC and on the MCP index.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('pm_test.uninitialized_user_id'), true);

do $uninitialized_app_probe$
declare
  payload jsonb;
begin
  payload := public.read_personal_memory();
  if (payload ->> 'memory_revision')::bigint <> 0 then
    raise exception 'uninitialized_memory_revision_not_zero';
  end if;
  if payload ->> 'core_summary' <> '' then
    raise exception 'uninitialized_core_summary_not_empty';
  end if;
  if jsonb_array_length(payload -> 'entries') <> 0 then
    raise exception 'uninitialized_memory_has_entries';
  end if;
end
$uninitialized_app_probe$;

reset role;
set local role service_role;

do $uninitialized_mcp_probe$
declare
  index_payload jsonb;
begin
  index_payload := public.get_personal_memory_index(
    current_setting('pm_test.uninitialized_hash'), 'get_personal_memory_index');
  if (index_payload ->> 'memory_revision')::bigint <> 0 then
    raise exception 'uninitialized_mcp_revision_not_zero';
  end if;
  if jsonb_array_length(index_payload -> 'entries') <> 0 then
    raise exception 'uninitialized_mcp_has_entries';
  end if;
  if index_payload ->> 'core_summary' <> '' then
    raise exception 'uninitialized_mcp_core_summary_not_empty';
  end if;
  if jsonb_array_length(index_payload -> 'health_hints') <> 0 then
    raise exception 'uninitialized_mcp_has_health_hints';
  end if;
end
$uninitialized_mcp_probe$;
do $health_hints_probe$
declare
  index_payload jsonb;
  hint_codes text[];
begin
  update public.personal_memory
  set core_summary = repeat('字', 1201)
  where user_id = current_setting('pm_test.user_id')::uuid;

  insert into public.personal_memory_entries (
    user_id, id, title, kind, when_to_read, content
  )
  select
    current_setting('pm_test.user_id')::uuid,
    gen_random_uuid(),
    '批量条目 ' || series,
    'preference',
    '审计批量条目时',
    '批量正文 ' || series
  from generate_series(1, 21) as series;

  index_payload := public.get_personal_memory_index(
    current_setting('pm_test.read_hash'), 'get_personal_memory_index');
  select coalesce(array_agg(hint ->> 'code' order by hint_order), array[]::text[])
  into hint_codes
  from jsonb_array_elements(index_payload -> 'health_hints')
    with ordinality as hints(hint, hint_order);
  if hint_codes <> array['summary_too_long', 'stale_phase_entry', 'entries_near_capacity']::text[] then
    raise exception 'health_hints_thresholds_wrong_%', hint_codes;
  end if;

  -- Restore the smaller memory for the audit and purge probes.
  delete from public.personal_memory_entries
  where user_id = current_setting('pm_test.user_id')::uuid
    and title like '批量条目 %';
  update public.personal_memory
  set core_summary = 'CORE_BODY_SECRET：作息容易被信息流拖垮。'
  where user_id = current_setting('pm_test.user_id')::uuid;
end
$health_hints_probe$;

-- MCP reads leave a redacted audit entry: action and titles/counts only, never
-- the core summary or entry bodies.
do $audit_probe$
declare
  index_tool_count integer;
  entries_tool_count integer;
begin
  -- Two new reads: index once more and entries fetch-all. Earlier reads in the
  -- hints probe also logged; only the shapes below matter.
  perform public.get_personal_memory_index(
    current_setting('pm_test.read_hash'), 'get_personal_memory_index');
  perform public.get_personal_memory_entries(
    current_setting('pm_test.read_hash'), null, 'get_personal_memory_entries');

  select count(*) into index_tool_count
  from public.national_focus_mcp_audit_logs
  where user_id = current_setting('pm_test.user_id')::uuid
    and tool_name = 'get_personal_memory_index'
    and action_kind = 'read';
  if index_tool_count < 1 then
    raise exception 'index_read_not_audited';
  end if;
  select count(*) into entries_tool_count
  from public.national_focus_mcp_audit_logs
  where user_id = current_setting('pm_test.user_id')::uuid
    and tool_name = 'get_personal_memory_entries'
    and action_kind = 'read';
  if entries_tool_count < 1 then
    raise exception 'entries_read_not_audited';
  end if;

  if exists (
    select 1
    from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pm_test.user_id')::uuid
      and (
        summary like '%CORE_BODY_SECRET%'
        or summary like '%BODY_ONE_SECRET%'
        or summary like '%BODY_TWO_SECRET%'
        or summary like '%BODY_THREE_SECRET%'
      )
  ) then
    raise exception 'audit_summary_leaked_memory_body';
  end if;

  if exists (
    select 1
    from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pm_test.user_id')::uuid
      and tool_name like 'get_personal_memory%'
      and length(summary) > 240
  ) then
    raise exception 'audit_summary_exceeded_trim_limit';
  end if;

  -- A selected-entry read names the entry titles, not their contents.
  perform public.get_personal_memory_entries(
    current_setting('pm_test.read_hash'),
    array['11111111-1111-4111-8111-111111111111'::uuid],
    'get_personal_memory_entries');
  if not exists (
    select 1
    from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pm_test.user_id')::uuid
      and tool_name = 'get_personal_memory_entries'
      and summary like '%作息边界%'
  ) then
    raise exception 'audit_summary_lost_entry_title';
  end if;
end
$audit_probe$;

-- Suspension blocks both the App read RPC and every MCP read path.
reset role;

do $suspend_probe$
begin
  insert into public.user_suspension_periods (user_id)
  values (current_setting('pm_test.user_id')::uuid);
end
$suspend_probe$;

set local role service_role;

do $suspended_mcp_probe$
begin
  begin
    perform public.get_personal_memory_index(
      current_setting('pm_test.read_hash'), 'get_personal_memory_index');
    raise exception 'suspended_user_read_memory_index';
  exception when sqlstate '28000' then null;
  end;
  begin
    perform public.get_personal_memory_entries(
      current_setting('pm_test.read_hash'), null, 'get_personal_memory_entries');
    raise exception 'suspended_user_read_memory_entries';
  exception when sqlstate '28000' then null;
  end;
end
$suspended_mcp_probe$;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('pm_test.user_id'), true);

do $suspended_app_probe$
begin
  begin
    perform public.read_personal_memory();
    raise exception 'suspended_user_called_read_personal_memory';
  exception when sqlstate '42501' then null;
  end;
end
$suspended_app_probe$;

reset role;

-- Account purge physically deletes current memory and all retained history,
-- leaving the other account untouched.
do $purge_seed_probe$
begin
  insert into public.user_purge_receipts (user_id, status)
  values (current_setting('pm_test.user_id')::uuid, 'pending');
end
$purge_seed_probe$;

set local role service_role;

do $purge_probe$
declare
  remaining integer;
begin
  perform public.purge_user_business_data(
    current_setting('pm_test.user_id')::uuid);

  select count(*) into remaining from public.personal_memory
  where user_id = current_setting('pm_test.user_id')::uuid;
  if remaining <> 0 then
    raise exception 'purge_kept_personal_memory';
  end if;
  select count(*) into remaining from public.personal_memory_entries
  where user_id = current_setting('pm_test.user_id')::uuid;
  if remaining <> 0 then
    raise exception 'purge_kept_personal_memory_entries';
  end if;
  select count(*) into remaining from public.personal_memory_history
  where user_id = current_setting('pm_test.user_id')::uuid;
  if remaining <> 0 then
    raise exception 'purge_kept_personal_memory_history';
  end if;

  select count(*) into remaining from public.personal_memory
  where user_id = current_setting('pm_test.other_user_id')::uuid;
  if remaining <> 1 then
    raise exception 'purge_crossed_account_boundary';
  end if;
  select count(*) into remaining from public.personal_memory_entries
  where user_id = current_setting('pm_test.other_user_id')::uuid;
  if remaining <> 1 then
    raise exception 'purge_crossed_entry_boundary';
  end if;

  if (select business_data_deleted from public.user_purge_receipts
      where user_id = current_setting('pm_test.user_id')::uuid) is not true then
    raise exception 'purge_receipt_not_flipped';
  end if;
end
$purge_probe$;

-- Storage bounds are enforced by CHECK constraints, not by callers.
do $bounds_probe$
begin
  begin
    update public.personal_memory
    set core_summary = repeat('字', 4001)
    where user_id = current_setting('pm_test.other_user_id')::uuid;
    raise exception 'overlong_core_summary_accepted';
  exception when sqlstate '23514' then null;
  end;

  begin
    insert into public.personal_memory_entries (
      user_id, title, kind, when_to_read, content
    ) values (
      current_setting('pm_test.other_user_id')::uuid,
      repeat('标', 61), 'constraint', '任意触发', '任意正文');
    raise exception 'overlong_entry_title_accepted';
  exception when sqlstate '23514' then null;
  end;

  begin
    insert into public.personal_memory_entries (
      user_id, title, kind, when_to_read, content
    ) values (
      current_setting('pm_test.other_user_id')::uuid,
      '合法标题', 'diary', '任意触发', '任意正文');
    raise exception 'unknown_entry_kind_accepted';
  exception when sqlstate '23514' then null;
  end;

  begin
    insert into public.personal_memory_entries (
      user_id, title, kind, when_to_read, content
    ) values (
      current_setting('pm_test.other_user_id')::uuid,
      '合法标题', 'constraint', '', '任意正文');
    raise exception 'blank_when_to_read_accepted';
  exception when sqlstate '23514' then null;
  end;

  begin
    insert into public.personal_memory_entries (
      user_id, title, kind, when_to_read, content
    ) values (
      current_setting('pm_test.other_user_id')::uuid,
      '合法标题', 'constraint', '任意触发', '');
    raise exception 'blank_entry_content_accepted';
  exception when sqlstate '23514' then null;
  end;
end
$bounds_probe$;

rollback;
