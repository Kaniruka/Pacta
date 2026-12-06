-- PM-02：个人记忆受控原子写入、revision CAS 与 15 版历史归档 / 回退。
--
-- 写入语义（迁移头即契约）：p_entries 是「本次写入后的完整期望条目集合」，
-- 不是增量操作列表。集合内 id 匹配现有条目的条目被更新；id 为 null 或未知
-- id 的条目由服务端分配新 UUID（只有已存在的 id 会被保留）；现有但未出现在
-- 集合中的条目被删除。整批在一个事务内完成，因此
-- 不会出现「摘要已改、条目只写了一半」的中间态。所有写入路径（MCP 与 App）
-- 共用 public.apply_personal_memory_write 这一内部 security definer 助手：
--   * 先校验参数（revision 非负、条目字段与条数上限、kind 枚举、change_summary
--     非空且 <= 240），再在用户级 advisory lock 下读取当前版本并做 CAS；
--   * 版本不匹配抛 PT409（客户端映射为 409 memory_changed），不写入任何行；
--   * 归一化后与现状完全一致（同一 core_summary 与同一组 id/title/kind/
--     when_to_read/content）视为 no-op：不递增 revision、不落历史、不写审计；
--   * 实质写入递增 memory_revision，并把写入后的完整状态归档到
--     personal_memory_history，单用户仅保留最近 15 版。
--
-- 回退（rollback_personal_memory）读取历史版本后按同一写入核心生成一个新
-- revision，不抹掉历史；清空（clear_personal_memory）写入空摘要与零条目，同样
-- 是新 revision，因此在 15 版内仍可恢复。
--
-- MCP 写入要求连接 memory_access = 'readwrite'（read / none 一律 PT403），并
-- 在现有审计日志记录脱敏摘要：仅动作、核心摘要是否变化与本次真正新增 /
-- 修改 / 删除的条目标题与数量，绝不写入 core_summary 或条目正文。

create or replace function public.apply_personal_memory_write(
  p_user_id uuid,
  p_expected_revision bigint,
  p_core_summary text,
  p_entries jsonb,
  p_source text,
  p_change_summary text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  uuid_pattern constant text :=
    '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  stored public.personal_memory;
  current_revision bigint;
  current_core text;
  effective_core text;
  current_entry_count integer;
  desired_entry_count integer;
  desired_entries jsonb;
  entry jsonb;
  entry_id uuid;
  core_changed boolean;
  is_no_op boolean;
  next_revision bigint;
  written public.personal_memory;
  ids_by_title jsonb;
  archived_entries jsonb;
  affected_titles jsonb := '[]'::jsonb;
begin
  -- 参数校验全部在加锁之前完成：非法请求不排队、也不触碰任何行。
  -- p_core_summary 允许为 null，表示保留当前摘要不变。
  if p_user_id is null
    or p_expected_revision is null
    or p_expected_revision < 0
    or (p_core_summary is not null and char_length(p_core_summary) > 4000)
    or p_entries is null
    or jsonb_typeof(p_entries) <> 'array'
    or p_source is null
    or p_source not in ('app', 'mcp')
    or btrim(coalesce(p_change_summary, '')) = ''
    or char_length(p_change_summary) > 240 then
    raise exception 'invalid personal memory write payload' using errcode = '22023';
  end if;

  desired_entry_count := jsonb_array_length(p_entries);
  if desired_entry_count > 30 then
    raise exception 'too many personal memory entries' using errcode = '22023';
  end if;

  for entry in select value from jsonb_array_elements(p_entries) loop
    -- 先验形状与类型，再验长度与枚举：分开判断，不依赖 OR 的求值顺序。
    if jsonb_typeof(entry) <> 'object' then
      raise exception 'invalid personal memory entry' using errcode = '22023';
    end if;
    if not (entry ?& array['id', 'title', 'kind', 'when_to_read', 'content'])
      or (select count(*) from jsonb_object_keys(entry)) <> 5 then
      raise exception 'invalid personal memory entry' using errcode = '22023';
    end if;
    if jsonb_typeof(entry -> 'id') not in ('null', 'string')
      or jsonb_typeof(entry -> 'title') <> 'string'
      or jsonb_typeof(entry -> 'kind') <> 'string'
      or jsonb_typeof(entry -> 'when_to_read') <> 'string'
      or jsonb_typeof(entry -> 'content') <> 'string' then
      raise exception 'invalid personal memory entry' using errcode = '22023';
    end if;
    if (jsonb_typeof(entry -> 'id') = 'string'
        and (entry ->> 'id') !~* uuid_pattern)
      or char_length(entry ->> 'title') not between 1 and 60
      or btrim(entry ->> 'title') = ''
      or (entry ->> 'kind') not in ('constraint', 'pattern', 'phase', 'preference')
      or char_length(entry ->> 'when_to_read') not between 1 and 160
      or btrim(entry ->> 'when_to_read') = ''
      or char_length(entry ->> 'content') not between 1 and 4000
      or btrim(entry ->> 'content') = '' then
      raise exception 'invalid personal memory entry' using errcode = '22023';
    end if;
  end loop;

  if exists (
    select 1
    from jsonb_array_elements(p_entries) as item
    where jsonb_typeof(item -> 'id') = 'string'
    group by item ->> 'id'
    having count(*) > 1
  ) then
    raise exception 'duplicate personal memory entry ids' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('pacta.personal_memory:' || p_user_id::text, 0));

  select * into stored
  from public.personal_memory
  where user_id = p_user_id
  for update;
  if found then
    current_revision := stored.revision;
    current_core := stored.core_summary;
  else
    current_revision := 0;
    current_core := '';
  end if;

  if current_revision <> p_expected_revision then
    raise exception 'personal memory revision changed' using errcode = 'PT409';
  end if;

  -- null 摘要沿用现状；首次写入（无行）时即为空字符串。
  effective_core := coalesce(p_core_summary, current_core);

  select count(*) into current_entry_count
  from public.personal_memory_entries
  where user_id = p_user_id;

  core_changed := current_core is distinct from effective_core;

  -- 无实质变化：同一摘要、同样的条目集合与字段值。新建条目（id 为 null）永远
  -- 不算 no-op，因为服务端尚未分配 id，无法与现状逐字段相等。
  is_no_op := effective_core = current_core
    and desired_entry_count = current_entry_count
    and not exists (
      select 1
      from jsonb_array_elements(p_entries) as item
      where jsonb_typeof(item -> 'id') <> 'string'
    )
    and not exists (
      select 1
      from jsonb_array_elements(p_entries) as item
      where not exists (
        select 1
        from public.personal_memory_entries as existing
        where existing.user_id = p_user_id
          and existing.id = (item ->> 'id')::uuid
          and existing.title = item ->> 'title'
          and existing.kind = item ->> 'kind'
          and existing.when_to_read = item ->> 'when_to_read'
          and existing.content = item ->> 'content'
      )
    );

  if is_no_op then
    -- Titles are not unique across entries, so the convenience map keeps the
    -- first id per title instead of failing on a duplicate key.
    select coalesce(
      jsonb_object_agg(distinct_title.title, distinct_title.id),
      '{}'::jsonb
    )
    into ids_by_title
    from (
      select distinct on (item ->> 'title')
        item ->> 'title' as title,
        (item ->> 'id')::uuid as id
      from jsonb_array_elements(p_entries) as item
      where jsonb_typeof(item -> 'id') = 'string'
      order by item ->> 'title', (item ->> 'id')::uuid
    ) as distinct_title;

    return jsonb_build_object(
      'status', 'available',
      'no_op', true,
      'memory_revision', current_revision,
      'updated_at', case when stored.user_id is null then null else stored.updated_at end,
      'entry_count', current_entry_count,
      'core_summary_changed', false,
      'entry_ids_by_title', ids_by_title,
      'affected_titles', '[]'::jsonb
    );
  end if;

  -- 解析服务端 UUID：只有匹配现有条目的 id 会被保留；id 为 null 或未知
  -- id 的条目一律由服务端分配新的稳定 UUID（回退恢复已删除条目时同样如此）。
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', case
          when exists (
            select 1
            from public.personal_memory_entries as existing
            where existing.user_id = p_user_id
              and existing.id = (item ->> 'id')::uuid
          ) then (item ->> 'id')::uuid
          else gen_random_uuid()
        end,
        'title', item ->> 'title',
        'kind', item ->> 'kind',
        'when_to_read', item ->> 'when_to_read',
        'content', item ->> 'content'
      )
      order by ordinal
    ),
    '[]'::jsonb
  )
  into desired_entries
  from jsonb_array_elements(p_entries) with ordinality as rows(item, ordinal);

  -- 脱敏审计只列本次真正新增、字段有变化或被删除的条目标题；仅改核心摘要
  -- 或 no-op 时为空数组。标题按名称去重排序，审计正文与摘要保持不变。
  select coalesce(
    jsonb_agg(changed.title order by changed.title),
    '[]'::jsonb
  )
  into affected_titles
  from (
    select item ->> 'title' as title
    from jsonb_array_elements(desired_entries) as item
    where not exists (
      select 1
      from public.personal_memory_entries as existing
      where existing.user_id = p_user_id
        and existing.id = (item ->> 'id')::uuid
    )
    union
    select item ->> 'title' as title
    from jsonb_array_elements(desired_entries) as item
    join public.personal_memory_entries as existing
      on existing.user_id = p_user_id
     and existing.id = (item ->> 'id')::uuid
    where (existing.title, existing.kind, existing.when_to_read, existing.content)
      is distinct from (
        item ->> 'title', item ->> 'kind', item ->> 'when_to_read',
        item ->> 'content')
    union
    select existing.title
    from public.personal_memory_entries as existing
    where existing.user_id = p_user_id
      and existing.id not in (
        select (value ->> 'id')::uuid
        from jsonb_array_elements(desired_entries)
      )
  ) as changed;

  for entry in select value from jsonb_array_elements(desired_entries) loop
    entry_id := (entry ->> 'id')::uuid;
    -- 只刷新真正变化的条目：无关条目的 updated_at 保持原值，30 天 stale phase
    -- 提示才不会被一次无关写入重置。
    update public.personal_memory_entries
    set title = entry ->> 'title',
        kind = entry ->> 'kind',
        when_to_read = entry ->> 'when_to_read',
        content = entry ->> 'content',
        updated_at = now()
    where user_id = p_user_id
      and id = entry_id
      and (title, kind, when_to_read, content) is distinct from (
        entry ->> 'title', entry ->> 'kind', entry ->> 'when_to_read',
        entry ->> 'content');

    if not found then
      if not exists (
        select 1
        from public.personal_memory_entries as existing
        where existing.user_id = p_user_id
          and existing.id = entry_id
      ) then
        insert into public.personal_memory_entries (
          user_id, id, title, kind, when_to_read, content
        ) values (
          p_user_id, entry_id, entry ->> 'title', entry ->> 'kind',
          entry ->> 'when_to_read', entry ->> 'content'
        );
      end if;
    end if;
  end loop;

  delete from public.personal_memory_entries
  where user_id = p_user_id
    and id not in (
      select (value ->> 'id')::uuid
      from jsonb_array_elements(desired_entries)
    );

  next_revision := current_revision + 1;
  insert into public.personal_memory (user_id, revision, core_summary, updated_at)
  values (p_user_id, next_revision, effective_core, now())
  on conflict (user_id) do update
  set revision = excluded.revision,
      core_summary = excluded.core_summary,
      updated_at = excluded.updated_at
  returning * into written;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', entry_row.id,
        'title', entry_row.title,
        'kind', entry_row.kind,
        'when_to_read', entry_row.when_to_read,
        'content', entry_row.content
      )
      order by entry_row.title, entry_row.id
    ),
    '[]'::jsonb
  )
  into archived_entries
  from public.personal_memory_entries as entry_row
  where entry_row.user_id = p_user_id;

  insert into public.personal_memory_history (
    user_id, revision, core_summary, entries, source, change_summary
  ) values (
    p_user_id, next_revision, effective_core, archived_entries, p_source,
    left(p_change_summary, 240)
  );

  delete from public.personal_memory_history as stale
  where stale.user_id = p_user_id
    and stale.id not in (
      select retained.id
      from public.personal_memory_history as retained
      where retained.user_id = p_user_id
      order by retained.revision desc, retained.id desc
      limit 15
    );

  select count(*) into current_entry_count
  from public.personal_memory_entries
  where user_id = p_user_id;

  select coalesce(
    jsonb_object_agg(distinct_title.title, distinct_title.id),
    '{}'::jsonb
  )
  into ids_by_title
  from (
    select distinct on (entry_row.title)
      entry_row.title,
      entry_row.id
    from public.personal_memory_entries as entry_row
    where entry_row.user_id = p_user_id
    order by entry_row.title, entry_row.id
  ) as distinct_title;

  return jsonb_build_object(
    'status', 'available',
    'no_op', false,
    'memory_revision', next_revision,
    'updated_at', written.updated_at,
    'entry_count', current_entry_count,
    'core_summary_changed', core_changed,
    'entry_ids_by_title', ids_by_title,
    'affected_titles', affected_titles
  );
end;
$$;

revoke all on function public.apply_personal_memory_write(
  uuid, bigint, text, jsonb, text, text
) from public, anon, authenticated;

comment on function public.apply_personal_memory_write(
  uuid, bigint, text, jsonb, text, text
) is
  'Internal Personal Memory write core shared by the MCP mutation and the App RPCs: validates the full desired entry set, takes the per-user advisory lock, enforces expected revision CAS (PT409), detects exact no-ops, increments memory_revision, archives the new full state and trims history to the latest 15 versions. Never granted to client roles.';

-- MCP 原子写入：仅限 memory_access = 'readwrite' 的连接；审计只记录脱敏摘要。
create or replace function public.mutate_personal_memory(
  p_token_hash text,
  p_expected_memory_revision bigint,
  p_core_summary text,
  p_entries jsonb,
  p_tool_name text,
  p_change_summary text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  owner_id uuid;
  memory_access text;
  result jsonb;
  affected_titles text;
  audit_summary text;
begin
  grant_info := public.verify_national_focus_mcp_grant(
    p_token_hash, 'national_focus:read');
  owner_id := (grant_info ->> 'user_id')::uuid;
  memory_access := coalesce(grant_info ->> 'memory_access', 'none');
  if memory_access <> 'readwrite' then
    raise exception 'personal memory write access is disabled for this connection'
      using errcode = 'PT403';
  end if;
  if btrim(coalesce(p_tool_name, '')) = '' then
    raise exception 'invalid mcp memory write payload' using errcode = '22023';
  end if;

  result := public.apply_personal_memory_write(
    owner_id,
    p_expected_memory_revision,
    p_core_summary,
    p_entries,
    'mcp',
    p_change_summary
  );

  -- no-op 不落历史、不写审计，也不消耗 revision。
  if coalesce((result ->> 'no_op')::boolean, false) then
    return result;
  end if;

  -- 审计标题来自写入核心真正发生变化的条目，而不是请求里的全部条目。
  select coalesce(string_agg(changed.value, '、'), '')
  into affected_titles
  from jsonb_array_elements_text(result -> 'affected_titles') as changed;

  -- 审计只记录动作、条目数量与真正变化的标题，绝不落盘 core_summary 或条目正文。
  audit_summary := left(
    '写入个人记忆（条目 ' || (result ->> 'entry_count') || ' 条'
      || case when affected_titles = '' then '' else '：' || affected_titles end
      || '）',
    240
  );

  perform public.record_national_focus_mcp_audit(
    p_token_hash, p_tool_name, 'write', audit_summary, null);

  return result;
end;
$$;

revoke all on function public.mutate_personal_memory(
  text, bigint, text, jsonb, text, text
) from public, anon, authenticated;
grant execute on function public.mutate_personal_memory(
  text, bigint, text, jsonb, text, text
) to service_role;

-- App 原子编辑：auth.uid() 决定唯一写入目标；停用用户一律 42501。
create or replace function public.write_personal_memory(
  p_expected_memory_revision bigint,
  p_core_summary text,
  p_entries jsonb
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;

  return public.apply_personal_memory_write(
    owner_id, p_expected_memory_revision, p_core_summary, p_entries, 'app',
    'App 端更新个人记忆');
end;
$$;

revoke all on function public.write_personal_memory(bigint, text, jsonb)
  from public, anon;
grant execute on function public.write_personal_memory(bigint, text, jsonb)
  to authenticated;

-- 非破坏性回退：把历史版本作为新 revision 写回，历史本身不删除。
create or replace function public.rollback_personal_memory(
  p_revision bigint,
  p_expected_memory_revision bigint
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  target public.personal_memory_history;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if p_revision is null or p_revision < 0 then
    raise exception 'invalid memory version' using errcode = '22023';
  end if;

  select * into target
  from public.personal_memory_history
  where user_id = owner_id
    and revision = p_revision
  order by id desc
  limit 1;
  if not found then
    raise exception 'memory version not found' using errcode = '22023';
  end if;

  return public.apply_personal_memory_write(
    owner_id,
    p_expected_memory_revision,
    target.core_summary,
    target.entries,
    'app',
    left('从版本 ' || p_revision || ' 回退', 240)
  );
end;
$$;

revoke all on function public.rollback_personal_memory(bigint, bigint)
  from public, anon;
grant execute on function public.rollback_personal_memory(bigint, bigint)
  to authenticated;

-- 清空全部个人记忆：写入空摘要与零条目，生成新 revision，仍可在 15 版内回退。
create or replace function public.clear_personal_memory(
  p_expected_memory_revision bigint
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;

  return public.apply_personal_memory_write(
    owner_id, p_expected_memory_revision, '', '[]'::jsonb, 'app',
    '清空全部个人记忆');
end;
$$;

revoke all on function public.clear_personal_memory(bigint) from public, anon;
grant execute on function public.clear_personal_memory(bigint)
  to authenticated;

-- 历史列表：最新在前，p_limit 收敛到 1..15。列表只返回展示所需元数据与条目
-- 数量，不携带核心摘要与条目正文；完整内容由单版本读取按需返回。
create or replace function public.read_personal_memory_history(
  p_limit integer default 15
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  bounded_limit integer;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;

  bounded_limit := least(greatest(coalesce(p_limit, 15), 1), 15);

  return coalesce(
    (
      select jsonb_agg(
        jsonb_build_object(
          'memory_revision', recent.revision,
          'updated_at', recent.created_at,
          'source', recent.source,
          'change_summary', recent.change_summary,
          'created_at', recent.created_at,
          'entry_count', jsonb_array_length(recent.entries)
        )
        order by recent.revision desc, recent.id desc
      )
      from (
        select history.id, history.revision, history.entries,
               history.source, history.change_summary, history.created_at
        from public.personal_memory_history as history
        where history.user_id = owner_id
        order by history.revision desc, history.id desc
        limit bounded_limit
      ) as recent
    ),
    '[]'::jsonb
  );
end;
$$;

revoke all on function public.read_personal_memory_history(integer)
  from public, anon;
grant execute on function public.read_personal_memory_history(integer)
  to authenticated;

-- 单个历史版本（预览 / 回退前核对），仅限所有者。
create or replace function public.read_personal_memory_history_version(
  p_revision bigint
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  target public.personal_memory_history;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if p_revision is null or p_revision < 0 then
    raise exception 'invalid memory version' using errcode = '22023';
  end if;

  select * into target
  from public.personal_memory_history
  where user_id = owner_id
    and revision = p_revision
  order by id desc
  limit 1;
  if not found then
    raise exception 'memory version not found' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'memory_revision', target.revision,
    'updated_at', target.created_at,
    'core_summary', target.core_summary,
    'entries', target.entries,
    'source', target.source,
    'change_summary', target.change_summary,
    'created_at', target.created_at
  );
end;
$$;

revoke all on function public.read_personal_memory_history_version(bigint)
  from public, anon;
grant execute on function public.read_personal_memory_history_version(bigint)
  to authenticated;

comment on function public.mutate_personal_memory(
  text, bigint, text, jsonb, text, text
) is
  'MCP Personal Memory atomic write: requires a grant whose memory_access is readwrite, applies the full desired entry set under expected_memory_revision CAS (PT409 -> client 409 memory_changed), returns no_op for identical content, archives the new full state with source mcp and writes a redacted write audit. service_role only.';

comment on function public.write_personal_memory(bigint, text, jsonb) is
  'App Personal Memory atomic edit with the same validation, CAS and 15-version history contract as the MCP mutation; source is app and suspended users are rejected with SQLSTATE 42501.';

comment on function public.rollback_personal_memory(bigint, bigint) is
  'App Personal Memory rollback: writes one owner-only historical version back as a new revision through the shared write core; history is not truncated and stays recoverable within the latest 15 versions.';

comment on function public.clear_personal_memory(bigint) is
  'App Personal Memory clear-all: writes an empty summary and zero entries as a new revision so the previous state remains recoverable within the latest 15 versions.';

comment on function public.read_personal_memory_history(integer) is
  'App Personal Memory history list: the caller''s latest versions (limit clamped to 1..15, newest first) as lightweight rows with revision, timestamps, source, change summary and entry count; full summaries and entries are only returned by the single-version read.';

comment on function public.read_personal_memory_history_version(bigint) is
  'App Personal Memory single historical version for the caller; raises SQLSTATE 22023 when the revision does not belong to the caller or no longer exists.';
