-- Rollback-only checks for Personal Memory writes (PM-02): the MCP atomic
-- mutation with revision CAS, the shared write core, the App write / history /
-- rollback / clear RPCs, 15-version retention and redacted write audit.
-- Run only in an isolated Supabase project after applying
-- 202612060002_personal_memory_writes.sql (and the migrations it builds on):
--   supabase db query --linked -f supabase/tests/personal_memory_writes.sql
-- Creates transaction-local test identities; no ordinary user is selected or
-- modified, and everything below is rolled back.

begin;

do $setup$
declare
  test_user_id uuid := gen_random_uuid();
  other_user_id uuid := gen_random_uuid();
  fresh_user_id uuid := gen_random_uuid();
  mcp_fresh_user_id uuid := gen_random_uuid();
  read_token text := 'pacta_mcp_' || repeat('5', 64);
  readwrite_token text := 'pacta_mcp_' || repeat('6', 64);
  none_token text := 'pacta_mcp_' || repeat('7', 64);
  readwrite_other_token text := 'pacta_mcp_' || repeat('8', 64);
  readwrite_fresh_token text := 'pacta_mcp_' || repeat('9', 64);
  readwrite_grant_id uuid;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  insert into auth.users(
    instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at
  ) values
    ('00000000-0000-0000-0000-000000000000', test_user_id, 'authenticated',
     'authenticated', 'pmw-' || test_user_id || '@probe.invalid', '', now(), now(), now()),
    ('00000000-0000-0000-0000-000000000000', other_user_id, 'authenticated',
     'authenticated', 'pmw-' || other_user_id || '@probe.invalid', '', now(), now(), now()),
    ('00000000-0000-0000-0000-000000000000', fresh_user_id, 'authenticated',
     'authenticated', 'pmw-' || fresh_user_id || '@probe.invalid', '', now(), now(), now()),
    ('00000000-0000-0000-0000-000000000000', mcp_fresh_user_id, 'authenticated',
     'authenticated', 'pmw-' || mcp_fresh_user_id || '@probe.invalid', '', now(), now(), now());

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    test_user_id, 'Write Probe Read', 'national_focus:read',
    encode(sha256(convert_to(read_token, 'UTF8')), 'hex'),
    'pacta_mcp_5555...', 'read'
  );

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    test_user_id, 'Write Probe Readwrite', 'national_focus:readwrite',
    encode(sha256(convert_to(readwrite_token, 'UTF8')), 'hex'),
    'pacta_mcp_6666...', 'readwrite'
  ) returning id into readwrite_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    test_user_id, 'Write Probe None', 'national_focus:read',
    encode(sha256(convert_to(none_token, 'UTF8')), 'hex'),
    'pacta_mcp_7777...', 'none'
  );

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    other_user_id, 'Other Write Probe', 'national_focus:readwrite',
    encode(sha256(convert_to(readwrite_other_token, 'UTF8')), 'hex'),
    'pacta_mcp_8888...', 'readwrite'
  );

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, memory_access
  ) values (
    mcp_fresh_user_id, 'Fresh Write Probe', 'national_focus:readwrite',
    encode(sha256(convert_to(readwrite_fresh_token, 'UTF8')), 'hex'),
    'pacta_mcp_9999...', 'readwrite'
  );

  -- The main test user starts at revision 2 with two entries (one of them a
  -- legacy row this probe will touch through the write path).
  insert into public.personal_memory (user_id, revision, core_summary)
  values (test_user_id, 2, 'WRITE_CORE_SECRET：初始摘要。');

  insert into public.personal_memory_entries (
    user_id, id, title, kind, when_to_read, content, created_at, updated_at
  ) values
    (test_user_id, '11111111-1111-4111-8111-111111111111', '作息边界',
     'constraint', '设计或调整晨间卡片时',
     'WRITE_BODY_ONE：23:00 后禁用限制组 App。',
     now() - interval '10 days', now() - interval '2 days'),
    (test_user_id, '22222222-2222-4222-8222-222222222222', '精力低谷',
     'phase', '用户提到最近状态变差时',
     'WRITE_BODY_TWO：最近两周下午精力明显下降。',
     now() - interval '20 days', now() - interval '20 days');

  -- Other account owns unrelated memory that must never be writable.
  insert into public.personal_memory (user_id, revision, core_summary)
  values (other_user_id, 7, 'OTHER_WRITE_CORE_SECRET');
  insert into public.personal_memory_entries (
    user_id, id, title, kind, when_to_read, content
  ) values (
    other_user_id, '99999999-9999-4999-8999-999999999999', '他人条目',
    'preference', '他人触发', 'OTHER_WRITE_BODY_SECRET'
  );

  perform set_config('pmw_test.user_id', test_user_id::text, true);
  perform set_config('pmw_test.other_user_id', other_user_id::text, true);
  perform set_config('pmw_test.fresh_user_id', fresh_user_id::text, true);
  perform set_config('pmw_test.read_hash',
    encode(sha256(convert_to(read_token, 'UTF8')), 'hex'), true);
  perform set_config('pmw_test.readwrite_hash',
    encode(sha256(convert_to(readwrite_token, 'UTF8')), 'hex'), true);
  perform set_config('pmw_test.none_hash',
    encode(sha256(convert_to(none_token, 'UTF8')), 'hex'), true);
  perform set_config('pmw_test.other_hash',
    encode(sha256(convert_to(readwrite_other_token, 'UTF8')), 'hex'), true);
  perform set_config('pmw_test.mcp_fresh_hash',
    encode(sha256(convert_to(readwrite_fresh_token, 'UTF8')), 'hex'), true);
  perform set_config('pmw_test.mcp_fresh_user_id', mcp_fresh_user_id::text, true);
  perform set_config('pmw_test.readwrite_grant_id', readwrite_grant_id::text, true);
end
$setup$;

-- The write core is service-role only and never executable by client roles.
do $privilege_probe$
begin
  if has_function_privilege(
      'authenticated',
      'public.apply_personal_memory_write(uuid, bigint, text, jsonb, text, text)',
      'EXECUTE')
    or has_function_privilege(
      'anon',
      'public.apply_personal_memory_write(uuid, bigint, text, jsonb, text, text)',
      'EXECUTE') then
    raise exception 'client_role_can_execute_write_core';
  end if;
  if has_function_privilege(
      'authenticated',
      'public.mutate_personal_memory(text, bigint, text, jsonb, text, text)',
      'EXECUTE')
    or has_function_privilege(
      'anon',
      'public.mutate_personal_memory(text, bigint, text, jsonb, text, text)',
      'EXECUTE') then
    raise exception 'client_role_can_execute_mcp_mutation';
  end if;
  if not has_function_privilege(
      'service_role',
      'public.mutate_personal_memory(text, bigint, text, jsonb, text, text)',
      'EXECUTE') then
    raise exception 'service_role_cannot_execute_mcp_mutation';
  end if;
  if not has_function_privilege(
      'authenticated',
      'public.write_personal_memory(bigint, text, jsonb)',
      'EXECUTE')
    or not has_function_privilege(
      'authenticated',
      'public.rollback_personal_memory(bigint, bigint)',
      'EXECUTE')
    or not has_function_privilege(
      'authenticated',
      'public.clear_personal_memory(bigint)',
      'EXECUTE')
    or not has_function_privilege(
      'authenticated',
      'public.read_personal_memory_history(integer)',
      'EXECUTE')
    or not has_function_privilege(
      'authenticated',
      'public.read_personal_memory_history_version(bigint)',
      'EXECUTE') then
    raise exception 'authenticated_lost_app_write_rpc';
  end if;
  if has_function_privilege(
      'anon',
      'public.write_personal_memory(bigint, text, jsonb)',
      'EXECUTE') then
    raise exception 'anon_can_execute_app_write_rpc';
  end if;
end
$privilege_probe$;

-- MCP mutation scope, validation and CAS.
set local role service_role;

do $mcp_scope_probe$
begin
  -- none and read tokens are refused (read only reads; readwrite writes).
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.none_hash'), 2, 'x', '[]'::jsonb,
      'mutate_personal_memory', '写入');
    raise exception 'none_memory_access_mutated';
  exception when sqlstate 'PT403' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.read_hash'), 2, 'x', '[]'::jsonb,
      'mutate_personal_memory', '写入');
    raise exception 'read_memory_access_mutated';
  exception when sqlstate 'PT403' then null;
  end;
end
$mcp_scope_probe$;

do $mcp_validation_probe$
declare
  valid_entries jsonb := jsonb_build_array(
    jsonb_build_object(
      'id', '11111111-1111-4111-8111-111111111111',
      'title', '作息边界', 'kind', 'constraint',
      'when_to_read', '设计或调整晨间卡片时',
      'content', 'WRITE_BODY_ONE：23:00 后禁用限制组 App。'),
    jsonb_build_object(
      'id', null, 'title', '新条目', 'kind', 'preference',
      'when_to_read', '讨论信息流时', 'content', '单列信息流。')
  );
begin
  -- expected revision must be a non-negative bigint.
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), -1, 'x', valid_entries,
      'mutate_personal_memory', '写入');
    raise exception 'negative_expected_revision_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), null, 'x', valid_entries,
      'mutate_personal_memory', '写入');
    raise exception 'null_expected_revision_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- entries must be a jsonb array of objects.
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x', '"nope"'::jsonb,
      'mutate_personal_memory', '写入');
    raise exception 'non_array_entries_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- Field bounds are rejected before locking.
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, repeat('字', 4001),
      valid_entries, 'mutate_personal_memory', '写入');
    raise exception 'overlong_core_summary_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x',
      jsonb_build_array(jsonb_build_object(
        'id', null, 'title', repeat('标', 61), 'kind', 'constraint',
        'when_to_read', '任意触发', 'content', '正文')),
      'mutate_personal_memory', '写入');
    raise exception 'overlong_title_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x',
      jsonb_build_array(jsonb_build_object(
        'id', null, 'title', '合法标题', 'kind', 'diary',
        'when_to_read', '任意触发', 'content', '正文')),
      'mutate_personal_memory', '写入');
    raise exception 'unknown_kind_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x',
      jsonb_build_array(jsonb_build_object(
        'id', null, 'title', '合法标题', 'kind', 'constraint',
        'when_to_read', repeat('触', 161), 'content', '正文')),
      'mutate_personal_memory', '写入');
    raise exception 'overlong_when_to_read_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x',
      jsonb_build_array(jsonb_build_object(
        'id', null, 'title', '合法标题', 'kind', 'constraint',
        'when_to_read', '任意触发', 'content', repeat('文', 4001))),
      'mutate_personal_memory', '写入');
    raise exception 'overlong_content_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x',
      (select jsonb_agg(jsonb_build_object(
        'id', null, 'title', '条目 ' || series, 'kind', 'pattern',
        'when_to_read', '任意触发', 'content', '正文'))
       from generate_series(1, 31) as series),
      'mutate_personal_memory', '写入');
    raise exception 'thirty_one_entries_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x',
      jsonb_build_array(
        jsonb_build_object(
          'id', '11111111-1111-4111-8111-111111111111',
          'title', '甲', 'kind', 'constraint', 'when_to_read', '甲', 'content', '甲'),
        jsonb_build_object(
          'id', '11111111-1111-4111-8111-111111111111',
          'title', '乙', 'kind', 'constraint', 'when_to_read', '乙', 'content', '乙')),
      'mutate_personal_memory', '写入');
    raise exception 'duplicate_entry_ids_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x', valid_entries,
      'mutate_personal_memory', '');
    raise exception 'blank_change_summary_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x', valid_entries,
      '', '写入');
    raise exception 'blank_tool_name_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 2, 'x', valid_entries,
      'mutate_personal_memory', repeat('摘', 241));
    raise exception 'overlong_change_summary_accepted';
  exception when sqlstate '22023' then null;
  end;
end
$mcp_validation_probe$;

do $mcp_cas_probe$
declare
  entries jsonb := jsonb_build_array(
    jsonb_build_object(
      'id', '11111111-1111-4111-8111-111111111111',
      'title', '作息边界', 'kind', 'constraint',
      'when_to_read', '设计或调整晨间卡片时',
      'content', 'WRITE_BODY_ONE：23:00 后禁用限制组 App。'),
    jsonb_build_object(
      'id', null, 'title', '新条目', 'kind', 'preference',
      'when_to_read', '讨论信息流时', 'content', '单列信息流。')
  );
  summary_before text;
  revision_before bigint;
  entry_count_before integer;
  history_before integer;
  audit_before integer;
  payload jsonb;
begin
  select core_summary, revision into summary_before, revision_before
  from public.personal_memory
  where user_id = current_setting('pmw_test.user_id')::uuid;

  -- A stale expected revision is a PT409 and writes nothing.
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 1, 'WRITE_CORE_SECRET：改写。',
      entries, 'mutate_personal_memory', '尝试写入');
    raise exception 'stale_revision_mutated';
  exception when sqlstate 'PT409' then null;
  end;

  if (select revision from public.personal_memory
      where user_id = current_setting('pmw_test.user_id')::uuid) <> revision_before then
    raise exception 'cas_mismatch_incremented_revision';
  end if;
  if (select core_summary from public.personal_memory
      where user_id = current_setting('pmw_test.user_id')::uuid) <> summary_before then
    raise exception 'cas_mismatch_changed_summary';
  end if;
  select count(*) into entry_count_before
  from public.personal_memory_entries
  where user_id = current_setting('pmw_test.user_id')::uuid;
  if entry_count_before <> 2 then
    raise exception 'cas_mismatch_changed_entry_count';
  end if;
  select count(*) into history_before
  from public.personal_memory_history
  where user_id = current_setting('pmw_test.user_id')::uuid;
  if history_before <> 0 then
    raise exception 'cas_mismatch_archived_history';
  end if;
  select count(*) into audit_before
  from public.national_focus_mcp_audit_logs
  where user_id = current_setting('pmw_test.user_id')::uuid
    and action_kind = 'write';
  if audit_before <> 0 then
    raise exception 'cas_mismatch_wrote_audit';
  end if;

  -- The matching revision applies a full-set upsert+delete atomically and
  -- assigns a server UUID to the new entry.
  payload := public.mutate_personal_memory(
    current_setting('pmw_test.readwrite_hash'), 2, 'WRITE_CORE_SECRET：改写。',
    entries, 'mutate_personal_memory', '更新摘要并新增条目');
  if not exists (
    select 1
    from jsonb_each(payload -> 'entry_ids_by_title') as assigned
    where assigned.key = '新条目'
      and assigned.value::text ~ '^"[0-9a-f-]{36}"$'
  ) then
    raise exception 'new_entry_id_not_assigned';
  end if;

  -- affected_titles lists only the entries this write actually inserted,
  -- updated or deleted; the untouched 作息边界 title must not appear.
  if not exists (
    select 1 from jsonb_array_elements_text(payload -> 'affected_titles') as title
    where title.value = '新条目'
  ) then
    raise exception 'inserted_title_missing_from_affected';
  end if;
  if not exists (
    select 1 from jsonb_array_elements_text(payload -> 'affected_titles') as title
    where title.value = '精力低谷'
  ) then
    raise exception 'deleted_title_missing_from_affected';
  end if;
  if exists (
    select 1 from jsonb_array_elements_text(payload -> 'affected_titles') as title
    where title.value = '作息边界'
  ) then
    raise exception 'unchanged_title_listed_as_affected';
  end if;

  if (select revision from public.personal_memory
      where user_id = current_setting('pmw_test.user_id')::uuid) <> 3 then
    raise exception 'mcp_write_did_not_increment_revision';
  end if;
  select count(*) into entry_count_before
  from public.personal_memory_entries
  where user_id = current_setting('pmw_test.user_id')::uuid;
  if entry_count_before <> 2 then
    raise exception 'mcp_write_did_not_delete_omitted_entry';
  end if;
  if exists (
    select 1 from public.personal_memory_entries
    where user_id = current_setting('pmw_test.user_id')::uuid
      and id = '22222222-2222-4222-8222-222222222222'
  ) then
    raise exception 'mcp_write_kept_deleted_entry';
  end if;
  if (select core_summary from public.personal_memory
      where user_id = current_setting('pmw_test.user_id')::uuid)
      <> 'WRITE_CORE_SECRET：改写。' then
    raise exception 'mcp_write_lost_summary';
  end if;

  -- The full new state is archived with source mcp.
  if not exists (
    select 1 from public.personal_memory_history
    where user_id = current_setting('pmw_test.user_id')::uuid
      and revision = 3
      and source = 'mcp'
      and change_summary = '更新摘要并新增条目'
      and core_summary = 'WRITE_CORE_SECRET：改写。'
      and jsonb_array_length(public.personal_memory_history.entries) = 2
  ) then
    raise exception 'mcp_write_history_not_archived';
  end if;

  -- The audit row is a server-built redacted summary: action, entry count and
  -- the titles this write actually affected — never the requested change
  -- summary, core summary or any body text. An unchanged entry title must not
  -- be listed.
  -- Titles are joined with the full-width semicolon so a title containing the
  -- Chinese enumeration comma stays one item instead of being split apart.
  if not exists (
    select 1 from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pmw_test.user_id')::uuid
      and tool_name = 'mutate_personal_memory'
      and action_kind = 'write'
      and summary like '写入个人记忆（条目 2 条：%'
      and summary like '%新条目%'
      and summary like '%精力低谷%'
      and summary like '%；%'
      and summary not like '%、%'
      and summary not like '%作息边界%'
      and summary not like '%更新摘要并新增条目%'
  ) then
    raise exception 'mcp_write_not_audited_or_summary_wrong';
  end if;
end
$mcp_cas_probe$;

do $mcp_no_op_probe$
declare
  current_revision bigint;
  current_entries jsonb;
  history_before integer;
  audit_before integer;
  payload jsonb;
begin
  select revision into current_revision
  from public.personal_memory
  where user_id = current_setting('pmw_test.user_id')::uuid;

  select jsonb_agg(jsonb_build_object(
    'id', entry.id,
    'title', entry.title,
    'kind', entry.kind,
    'when_to_read', entry.when_to_read,
    'content', entry.content
  ) order by entry.id)
  into current_entries
  from public.personal_memory_entries as entry
  where entry.user_id = current_setting('pmw_test.user_id')::uuid;

  select count(*) into history_before
  from public.personal_memory_history
  where user_id = current_setting('pmw_test.user_id')::uuid;
  select count(*) into audit_before
  from public.national_focus_mcp_audit_logs
  where user_id = current_setting('pmw_test.user_id')::uuid
    and action_kind = 'write';

  payload := public.mutate_personal_memory(
    current_setting('pmw_test.readwrite_hash'), current_revision,
    'WRITE_CORE_SECRET：改写。', current_entries,
    'mutate_personal_memory', '重复提交');

  if (payload ->> 'no_op')::boolean is not true then
    raise exception 'identical_write_not_reported_as_no_op';
  end if;
  if (payload ->> 'memory_revision')::bigint <> current_revision then
    raise exception 'no_op_changed_revision_payload';
  end if;
  if (select revision from public.personal_memory
      where user_id = current_setting('pmw_test.user_id')::uuid) <> current_revision then
    raise exception 'no_op_consumed_revision';
  end if;
  if (select count(*) from public.personal_memory_history
      where user_id = current_setting('pmw_test.user_id')::uuid) <> history_before then
    raise exception 'no_op_archived_history';
  end if;
  if (select count(*) from public.national_focus_mcp_audit_logs
      where user_id = current_setting('pmw_test.user_id')::uuid
        and action_kind = 'write') <> audit_before then
    raise exception 'no_op_wrote_audit';
  end if;
end
$mcp_no_op_probe$;

-- When only the core summary changes, affected_titles stays empty and the
-- redacted audit summary carries no entry titles.
do $mcp_core_only_audit_probe$
declare
  current_revision bigint;
  current_entries jsonb;
  payload jsonb;
begin
  select revision into current_revision
  from public.personal_memory
  where user_id = current_setting('pmw_test.user_id')::uuid;

  select jsonb_agg(jsonb_build_object(
    'id', entry.id,
    'title', entry.title,
    'kind', entry.kind,
    'when_to_read', entry.when_to_read,
    'content', entry.content
  ) order by entry.id)
  into current_entries
  from public.personal_memory_entries as entry
  where entry.user_id = current_setting('pmw_test.user_id')::uuid;

  payload := public.mutate_personal_memory(
    current_setting('pmw_test.readwrite_hash'), current_revision,
    'WRITE_CORE_SECRET：仅摘要。', current_entries,
    'mutate_personal_memory', '仅更新核心摘要');

  if (payload ->> 'no_op')::boolean is not false then
    raise exception 'core_only_write_reported_no_op';
  end if;
  if jsonb_array_length(payload -> 'affected_titles') <> 0 then
    raise exception 'core_only_change_listed_affected_titles';
  end if;
  if not exists (
    select 1 from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pmw_test.user_id')::uuid
      and action_kind = 'write'
      and summary like '写入个人记忆（条目 % 条）'
      and summary not like '%：%'
  ) then
    raise exception 'core_only_audit_has_titles';
  end if;
end
$mcp_core_only_audit_probe$;

-- A fabricated UUID that matches no stored entry is replaced by a server UUID:
-- only existing ids are preserved.
do $fabricated_id_probe$
declare
  fabricated_id uuid := gen_random_uuid();
  payload jsonb;
  revision_now bigint;
begin
  select revision into revision_now
  from public.personal_memory
  where user_id = current_setting('pmw_test.user_id')::uuid;

  payload := public.mutate_personal_memory(
    current_setting('pmw_test.readwrite_hash'), revision_now, null,
    jsonb_build_array(
      jsonb_build_object(
        'id', '11111111-1111-4111-8111-111111111111',
        'title', '作息边界', 'kind', 'constraint',
        'when_to_read', '设计或调整晨间卡片时',
        'content', 'WRITE_BODY_ONE：23:00 后禁用限制组 App。'),
      jsonb_build_object(
        'id', fabricated_id,
        'title', '伪造条目', 'kind', 'preference',
        'when_to_read', '探测伪造 id 时', 'content', 'FABRICATED_BODY：正文。')),
    'mutate_personal_memory', '伪造 id 写入');

  if (payload ->> 'no_op')::boolean is not false then
    raise exception 'fabricated_id_write_was_no_op';
  end if;
  if exists (
    select 1 from public.personal_memory_entries
    where user_id = current_setting('pmw_test.user_id')::uuid
      and id = fabricated_id
  ) then
    raise exception 'fabricated_entry_id_preserved';
  end if;
  if not exists (
    select 1 from public.personal_memory_entries
    where user_id = current_setting('pmw_test.user_id')::uuid
      and title = '伪造条目'
      and when_to_read = '探测伪造 id 时'
      and id <> fabricated_id
  ) then
    raise exception 'fabricated_entry_not_created_with_server_id';
  end if;
  if exists (
    select 1 from public.personal_memory_entries
    where user_id = current_setting('pmw_test.user_id')::uuid
      and id = '22222222-2222-4222-8222-222222222222'
  ) then
    raise exception 'fabricated_probe_kept_omitted_entry';
  end if;
end
$fabricated_id_probe$;

-- MCP first write: revision 0 is legal on an uninitialized account, creates the
-- head row and archives revision 1; a false revision on an empty account is
-- still a PT409.
do $mcp_first_write_probe$
declare
  payload jsonb;
begin
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.mcp_fresh_hash'), 1, 'FIRST_MCP_CORE',
      '[]'::jsonb, 'mutate_personal_memory', '错误首写');
    raise exception 'mcp_false_first_revision_accepted';
  exception when sqlstate 'PT409' then null;
  end;

  payload := public.mutate_personal_memory(
    current_setting('pmw_test.mcp_fresh_hash'), 0, 'FIRST_MCP_CORE',
    jsonb_build_array(jsonb_build_object(
      'id', null, 'title', '首条 MCP 条目', 'kind', 'constraint',
      'when_to_read', 'MCP 首次写入时', 'content', 'FIRST_MCP_BODY')),
    'mutate_personal_memory', 'MCP 首次写入');
  if (payload ->> 'memory_revision')::bigint <> 1 then
    raise exception 'mcp_first_write_revision_wrong';
  end if;
  if (payload ->> 'no_op')::boolean is not false then
    raise exception 'mcp_first_write_reported_no_op';
  end if;
  if (select revision from public.personal_memory
      where user_id = current_setting('pmw_test.mcp_fresh_user_id')::uuid) <> 1 then
    raise exception 'mcp_first_write_did_not_create_head_row';
  end if;
  if not exists (
    select 1 from public.personal_memory_history
    where user_id = current_setting('pmw_test.mcp_fresh_user_id')::uuid
      and revision = 1
      and source = 'mcp'
      and core_summary = 'FIRST_MCP_CORE'
  ) then
    raise exception 'mcp_first_write_history_missing';
  end if;
end
$mcp_first_write_probe$;

-- App writes share the same core, CAS, validation and history contract.
-- Under the authenticated role every read goes through the App RPCs; the
-- probe never touches the RLS-closed tables directly.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('pmw_test.user_id'), true);

do $app_write_probe$
declare
  payload jsonb;
  revision_before bigint;
  entries jsonb;
  history_rows jsonb;
begin
  revision_before := (public.read_personal_memory() ->> 'memory_revision')::bigint;

  -- A stale revision is a PT409 and writes nothing.
  begin
    perform public.write_personal_memory(revision_before - 1, 'x', '[]'::jsonb);
    raise exception 'app_stale_revision_wrote';
  exception when sqlstate 'PT409' then null;
  end;
  if public.read_personal_memory() ->> 'memory_revision'
      <> revision_before::text then
    raise exception 'app_cas_mismatch_changed_state';
  end if;

  payload := public.write_personal_memory(
    revision_before,
    'APP_CORE_SECRET：App 端摘要。',
    jsonb_build_array(
      jsonb_build_object(
        'id', null, 'title', 'App 新条目', 'kind', 'pattern',
        'when_to_read', 'App 端编辑时', 'content', 'APP_BODY_SECRET：正文。')
    )
  );
  if (payload ->> 'no_op')::boolean is not false then
    raise exception 'app_write_not_reported_as_change';
  end if;
  if (payload ->> 'memory_revision')::bigint <> revision_before + 1 then
    raise exception 'app_write_lost_revision_increment';
  end if;
  if public.read_personal_memory() ->> 'core_summary'
      <> 'APP_CORE_SECRET：App 端摘要。' then
    raise exception 'app_write_lost_summary';
  end if;

  history_rows := public.read_personal_memory_history(15);
  if not exists (
    select 1 from jsonb_array_elements(history_rows) as row_data
    where (row_data ->> 'memory_revision')::bigint = revision_before + 1
      and row_data ->> 'source' = 'app'
      and (row_data ->> 'entry_count')::integer = 1
  ) then
    raise exception 'app_write_history_not_archived';
  end if;

  -- Same no-op contract.
  select jsonb_agg(jsonb_build_object(
    'id', entry ->> 'id',
    'title', entry ->> 'title',
    'kind', entry ->> 'kind',
    'when_to_read', entry ->> 'when_to_read',
    'content', entry ->> 'content'
  ))
  into entries
  from jsonb_array_elements(public.read_personal_memory() -> 'entries') as entry;
  payload := public.write_personal_memory(
    revision_before + 1, 'APP_CORE_SECRET：App 端摘要。', entries);
  if (payload ->> 'no_op')::boolean is not true
    or (payload ->> 'memory_revision')::bigint <> revision_before + 1 then
    raise exception 'app_no_op_contract_broken';
  end if;
end
$app_write_probe$;

do $app_validation_probe$
declare
  revision_now bigint;
begin
  revision_now := (public.read_personal_memory() ->> 'memory_revision')::bigint;

  begin
    perform public.write_personal_memory(
      revision_now, repeat('字', 4001), '[]'::jsonb);
    raise exception 'app_overlong_summary_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.write_personal_memory(
      revision_now, 'x',
      jsonb_build_array(jsonb_build_object(
        'id', null, 'title', '标题', 'kind', 'diary',
        'when_to_read', '触发', 'content', '正文')));
    raise exception 'app_bad_kind_accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.write_personal_memory(
      revision_now, 'x',
      (select jsonb_agg(jsonb_build_object(
        'id', null, 'title', '条目 ' || series, 'kind', 'pattern',
        'when_to_read', '触发', 'content', '正文'))
       from generate_series(1, 31) as series));
    raise exception 'app_thirty_one_entries_accepted';
  exception when sqlstate '22023' then null;
  end;
end
$app_validation_probe$;

-- History reads: latest first, clamped to 15, lightweight list rows with
-- metadata and entry count only; the full payload comes from the version read.
do $history_read_probe$
declare
  history_rows jsonb;
  one_version jsonb;
  row_count integer;
begin
  history_rows := public.read_personal_memory_history(50);
  row_count := jsonb_array_length(history_rows);
  if row_count < 1 then
    raise exception 'history_list_empty_after_write';
  end if;
  if (history_rows -> 0 ->> 'memory_revision')::bigint
      < (history_rows -> (row_count - 1) ->> 'memory_revision')::bigint then
    raise exception 'history_list_not_newest_first';
  end if;
  if not jsonb_exists(history_rows -> 0, 'entry_count')
    or not jsonb_exists(history_rows -> 0, 'source')
    or not jsonb_exists(history_rows -> 0, 'change_summary')
    or not jsonb_exists(history_rows -> 0, 'created_at')
    or not jsonb_exists(history_rows -> 0, 'updated_at')
    or jsonb_exists(history_rows -> 0, 'core_summary')
    or jsonb_exists(history_rows -> 0, 'entries') then
    raise exception 'history_list_row_shape_wrong';
  end if;

  one_version := public.read_personal_memory_history_version(
    (history_rows -> 0 ->> 'memory_revision')::bigint);
  if not jsonb_exists(one_version, 'core_summary')
    or jsonb_typeof(one_version -> 'entries') is distinct from 'array' then
    raise exception 'history_version_payload_shape_wrong';
  end if;
  if jsonb_array_length(one_version -> 'entries')
      <> (history_rows -> 0 ->> 'entry_count')::integer then
    raise exception 'history_version_entry_count_mismatch';
  end if;

  -- A revision the caller does not own is reported as an invalid version.
  begin
    perform public.read_personal_memory_history_version(9223372036854775807);
    raise exception 'unknown_history_version_read';
  exception when sqlstate '22023' then null;
  end;
end
$history_read_probe$;

-- Rollback writes the historical version as a new revision and never truncates
-- history; clear-all writes an empty new revision that stays recoverable.
do $rollback_and_clear_probe$
declare
  revision_now bigint;
  target_revision bigint;
  target_core text;
  target_entries jsonb;
  target_payload jsonb;
  payload jsonb;
  history_rows jsonb;
  history_count integer;
  current_entries jsonb;
begin
  revision_now := (public.read_personal_memory() ->> 'memory_revision')::bigint;

  -- One more substantive write so two full versions exist to roll back from.
  select jsonb_agg(jsonb_build_object(
    'id', entry ->> 'id',
    'title', entry ->> 'title',
    'kind', entry ->> 'kind',
    'when_to_read', entry ->> 'when_to_read',
    'content', entry ->> 'content'
  ))
  into current_entries
  from jsonb_array_elements(public.read_personal_memory() -> 'entries') as entry;
  revision_now := (
    public.write_personal_memory(
      revision_now, 'APP_CORE_SECRET：第二版。', current_entries
    ) ->> 'memory_revision'
  )::bigint;

  history_rows := public.read_personal_memory_history(15);
  history_count := jsonb_array_length(history_rows);

  -- The list only carries metadata; the full version is fetched separately.
  select (row_data ->> 'memory_revision')::bigint
  into target_revision
  from jsonb_array_elements(history_rows) as row_data
  where (row_data ->> 'memory_revision')::bigint < revision_now
  order by (row_data ->> 'memory_revision')::bigint asc
  limit 1;

  target_payload := public.read_personal_memory_history_version(target_revision);
  target_core := target_payload ->> 'core_summary';
  target_entries := target_payload -> 'entries';

  perform set_config('pmw_test.rollback_target_revision', target_revision::text, true);

  payload := public.rollback_personal_memory(target_revision, revision_now);
  if (payload ->> 'memory_revision')::bigint <> revision_now + 1 then
    raise exception 'rollback_did_not_create_new_revision';
  end if;
  if public.read_personal_memory() ->> 'core_summary' is distinct from target_core then
    raise exception 'rollback_lost_historical_summary';
  end if;
  if jsonb_array_length(public.read_personal_memory() -> 'entries')
      <> jsonb_array_length(target_entries) then
    raise exception 'rollback_lost_historical_entries';
  end if;
  history_rows := public.read_personal_memory_history(15);
  if jsonb_array_length(history_rows) <= history_count then
    raise exception 'rollback_truncated_history';
  end if;
  if not exists (
    select 1 from jsonb_array_elements(history_rows) as row_data
    where (row_data ->> 'memory_revision')::bigint = revision_now + 1
      and row_data ->> 'source' = 'app'
      and row_data ->> 'change_summary' like '%' || target_revision || '%'
      and (row_data ->> 'entry_count')::integer = jsonb_array_length(target_entries)
  ) then
    raise exception 'rollback_missing_archive_or_change_summary';
  end if;

  -- Clear-all: empty summary and zero entries as a new revision.
  payload := public.clear_personal_memory(revision_now + 1);
  if (payload ->> 'memory_revision')::bigint <> revision_now + 2 then
    raise exception 'clear_did_not_create_new_revision';
  end if;
  if (payload ->> 'entry_count')::integer <> 0 then
    raise exception 'clear_kept_entries';
  end if;
  if public.read_personal_memory() ->> 'core_summary' <> '' then
    raise exception 'clear_kept_summary';
  end if;
  if jsonb_array_length(public.read_personal_memory() -> 'entries') <> 0 then
    raise exception 'clear_kept_entry_rows';
  end if;
  if not exists (
    select 1 from jsonb_array_elements(public.read_personal_memory_history(15)) as row_data
    where (row_data ->> 'memory_revision')::bigint = revision_now + 2
      and row_data ->> 'source' = 'app'
      and row_data ->> 'change_summary' = '清空全部个人记忆'
      and (row_data ->> 'entry_count')::integer = 0
  ) then
    raise exception 'clear_missing_archive';
  end if;

  -- The state before clear-all is recoverable through rollback.
  payload := public.rollback_personal_memory(revision_now + 1, revision_now + 2);
  if (payload ->> 'memory_revision')::bigint <> revision_now + 3 then
    raise exception 'clear_not_recoverable_in_history';
  end if;
  if (public.read_personal_memory() ->> 'core_summary')
      is distinct from (
        public.read_personal_memory_history_version(revision_now + 1)
          ->> 'core_summary'
      ) then
    raise exception 'clear_recovery_lost_summary';
  end if;
end
$rollback_and_clear_probe$;

-- 15-version retention: 18 substantive App writes keep only the newest 15.
do $history_trim_probe$
declare
  revision_now bigint;
  history_rows jsonb;
  oldest_retained bigint;
begin
  revision_now := (public.read_personal_memory() ->> 'memory_revision')::bigint;

  for series in 1..18 loop
    revision_now := (
      public.write_personal_memory(
        revision_now,
        'App 摘要 ' || series,
        '[]'::jsonb
      ) ->> 'memory_revision'
    )::bigint;
  end loop;

  history_rows := public.read_personal_memory_history(50);
  if jsonb_array_length(history_rows) <> 15 then
    raise exception 'history_retention_is_%_not_15', jsonb_array_length(history_rows);
  end if;
  select min((row_data ->> 'memory_revision')::bigint)
  into oldest_retained
  from jsonb_array_elements(history_rows) as row_data;
  if oldest_retained <> revision_now - 14 then
    raise exception 'history_trim_kept_wrong_range';
  end if;

  perform set_config('pmw_test.revision_at_suspend', revision_now::text, true);
  perform set_config('pmw_test.oldest_history_revision', oldest_retained::text, true);
end
$history_trim_probe$;

-- Cross-user isolation: auth.uid() decides the owner, history and versions are
-- owner-only, and a foreign revision is not readable.
select set_config('request.jwt.claim.sub', current_setting('pmw_test.other_user_id'), true);

do $cross_user_probe$
declare
  other_revision bigint;
  first_user_oldest_revision bigint;
begin
  other_revision := (public.read_personal_memory() ->> 'memory_revision')::bigint;
  first_user_oldest_revision :=
    current_setting('pmw_test.oldest_history_revision')::bigint;

  -- The other user reads only its own state and history.
  if public.read_personal_memory() ->> 'core_summary' <> 'OTHER_WRITE_CORE_SECRET' then
    raise exception 'cross_user_write_read_leaked';
  end if;
  if jsonb_array_length(public.read_personal_memory_history(15)) <> 0 then
    raise exception 'cross_user_history_leaked';
  end if;

  -- A revision that belongs to the first user is invisible here.
  begin
    perform public.read_personal_memory_history_version(first_user_oldest_revision);
    raise exception 'cross_user_history_version_read';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.rollback_personal_memory(first_user_oldest_revision, other_revision);
    raise exception 'cross_user_history_rolled_back';
  exception when sqlstate '22023' then null;
  end;

  -- Writes always land on the caller's account.
  perform public.write_personal_memory(
    other_revision, 'OTHER_APP_SECRET', '[]'::jsonb);
  if public.read_personal_memory() ->> 'memory_revision'
      <> (other_revision + 1)::text then
    raise exception 'foreign_write_target_changed';
  end if;

  -- Clear-all is likewise bound to the caller: it can only empty the caller's
  -- own memory, never the first user's.
  perform public.clear_personal_memory(other_revision + 1);
  if public.read_personal_memory() ->> 'memory_revision'
      <> (other_revision + 2)::text then
    raise exception 'foreign_clear_target_changed';
  end if;
end
$cross_user_probe$;

-- A freshly created account has no memory row: the first App write starts at
-- revision 0, and a stale/unknown revision is rejected without writing.
select set_config('request.jwt.claim.sub', current_setting('pmw_test.fresh_user_id'), true);

do $fresh_account_probe$
declare
  payload jsonb;
begin
  if public.read_personal_memory() ->> 'memory_revision' <> '0' then
    raise exception 'fresh_account_revision_not_zero';
  end if;
  begin
    perform public.write_personal_memory(1, 'x', '[]'::jsonb);
    raise exception 'fresh_account_false_revision_accepted';
  exception when sqlstate 'PT409' then null;
  end;
  begin
    perform public.rollback_personal_memory(0, 0);
    raise exception 'rollback_of_missing_version';
  exception when sqlstate '22023' then null;
  end;
  payload := public.write_personal_memory(
    0, 'FRESH_CORE_SECRET',
    jsonb_build_array(jsonb_build_object(
      'id', null, 'title', '首条', 'kind', 'phase',
      'when_to_read', '首次写入时', 'content', 'FRESH_BODY_SECRET')));
  if (payload ->> 'memory_revision')::bigint <> 1 then
    raise exception 'first_write_revision_wrong';
  end if;
  if (payload ->> 'entry_count')::integer <> 1 then
    raise exception 'first_write_lost_entry';
  end if;
  begin
    perform public.clear_personal_memory(0);
    raise exception 'clear_with_stale_revision';
  exception when sqlstate 'PT409' then null;
  end;
end
$fresh_account_probe$;

reset role;

-- Table-level retention check outside the client role: exactly the newest 15
-- versions remain, and the other account's rows are untouched.
do $history_table_probe$
declare
  retained integer;
  oldest_retained bigint;
  other_rows integer;
begin
  select count(*) into retained
  from public.personal_memory_history
  where user_id = current_setting('pmw_test.user_id')::uuid;
  if retained <> 15 then
    raise exception 'history_table_retention_is_%_not_15', retained;
  end if;
  select min(revision) into oldest_retained
  from public.personal_memory_history
  where user_id = current_setting('pmw_test.user_id')::uuid;
  if oldest_retained <> current_setting('pmw_test.revision_at_suspend')::bigint - 14 then
    raise exception 'history_table_trim_kept_wrong_range';
  end if;
  select count(*) into other_rows
  from public.personal_memory_history
  where user_id = current_setting('pmw_test.other_user_id')::uuid;
  if other_rows <> 2 then
    raise exception 'history_trim_crossed_account_boundary';
  end if;
end
$history_table_probe$;

reset role;

-- Suspended users are blocked on every App write path; MCP writes are blocked
-- through the grant verification.
do $suspend_seed$
begin
  insert into public.user_suspension_periods (user_id)
  values (current_setting('pmw_test.user_id')::uuid);
end
$suspend_seed$;

set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('pmw_test.user_id'), true);

do $suspended_app_write_probe$
declare
  revision_now bigint :=
    current_setting('pmw_test.revision_at_suspend')::bigint;
  oldest_revision bigint :=
    current_setting('pmw_test.oldest_history_revision')::bigint;
begin
  begin
    perform public.write_personal_memory(revision_now, 'x', '[]'::jsonb);
    raise exception 'suspended_user_wrote_memory';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.clear_personal_memory(revision_now);
    raise exception 'suspended_user_cleared_memory';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.rollback_personal_memory(oldest_revision, revision_now);
    raise exception 'suspended_user_rolled_back_memory';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.read_personal_memory_history(15);
    raise exception 'suspended_user_read_history';
  exception when sqlstate '42501' then null;
  end;
end
$suspended_app_write_probe$;

reset role;
set local role service_role;

do $suspended_mcp_write_probe$
begin
  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'),
      (select revision from public.personal_memory
       where user_id = current_setting('pmw_test.user_id')::uuid),
      'x', '[]'::jsonb, 'mutate_personal_memory', '写入');
    raise exception 'suspended_user_mcp_wrote_memory';
  exception when sqlstate '28000' then null;
  end;
end
$suspended_mcp_write_probe$;

-- Redacted write audit: the summary never carries summary or entry body text,
-- and trims at 240 characters.
reset role;

do $audit_redaction_probe$
begin
  if exists (
    select 1
    from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pmw_test.user_id')::uuid
      and (
        summary like '%WRITE_CORE_SECRET%'
        or summary like '%WRITE_BODY_ONE%'
        or summary like '%WRITE_BODY_TWO%'
        or summary like '%APP_CORE_SECRET%'
        or summary like '%APP_BODY_SECRET%'
      )
  ) then
    raise exception 'write_audit_leaked_memory_body';
  end if;
  if exists (
    select 1
    from public.national_focus_mcp_audit_logs
    where user_id = current_setting('pmw_test.user_id')::uuid
      and action_kind = 'write'
      and length(summary) > 240
  ) then
    raise exception 'write_audit_exceeded_trim_limit';
  end if;
end
$audit_redaction_probe$;

-- Downgrading memory_access or revoking the connection blocks further MCP
-- writes but never touches the stored memory or its history.
do $revoke_preserves_memory_probe$
declare
  memory_rows integer;
  history_rows integer;
  entries integer;
begin
  -- Lift the probe suspension so the grant checks — not the suspension check —
  -- decide the outcome below.
  update public.user_suspension_periods
  set restored_at = now()
  where user_id = current_setting('pmw_test.user_id')::uuid
    and restored_at is null;

  update public.national_focus_mcp_grants
  set memory_access = 'none'
  where id = current_setting('pmw_test.readwrite_grant_id')::uuid;

  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 0, 'x', '[]'::jsonb,
      'mutate_personal_memory', '写入');
    raise exception 'downgraded_grant_mutated_memory';
  exception when sqlstate 'PT403' then null;
  end;

  update public.national_focus_mcp_grants
  set memory_access = 'readwrite'
  where id = current_setting('pmw_test.readwrite_grant_id')::uuid;

  update public.national_focus_mcp_grants
  set revoked_at = now()
  where id = current_setting('pmw_test.readwrite_grant_id')::uuid;

  begin
    perform public.mutate_personal_memory(
      current_setting('pmw_test.readwrite_hash'), 0, 'x', '[]'::jsonb,
      'mutate_personal_memory', '写入');
    raise exception 'revoked_grant_mutated_memory';
  exception when sqlstate '28000' then null;
  end;

  select count(*) into memory_rows
  from public.personal_memory
  where user_id = current_setting('pmw_test.user_id')::uuid;
  select count(*) into history_rows
  from public.personal_memory_history
  where user_id = current_setting('pmw_test.user_id')::uuid;
  select count(*) into entries
  from public.personal_memory_entries
  where user_id = current_setting('pmw_test.user_id')::uuid;
  if memory_rows <> 1 or history_rows <> 15 then
    raise exception 'revoke_touched_memory_or_history';
  end if;
  if entries <> (
      select jsonb_array_length(latest.entries)
      from public.personal_memory_history as latest
      where latest.user_id = current_setting('pmw_test.user_id')::uuid
      order by latest.revision desc
      limit 1
  ) then
    raise exception 'revoke_changed_current_entries';
  end if;
end
$revoke_preserves_memory_probe$;

rollback;
