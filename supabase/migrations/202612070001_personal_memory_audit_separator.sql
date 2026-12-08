-- Personal Memory 审计标题分隔符改为全角分号。
--
-- 202612060001 / 202612060002 已在云端应用；这两条迁移的原始定义用顿号
-- 「、」连接条目标题，标题自身含顿号时会被前端错误地拆成多段，编号数
-- 与摘要声明数量矛盾。此处以新迁移把两个已部署函数重新定义成分号版本，
-- 其余行为逐字保留。

create or replace function public.get_personal_memory_entries(
  p_token_hash text,
  p_entry_ids uuid[] default null,
  p_tool_name text default 'get_personal_memory_entries'
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  owner_id uuid;
  memory_access text;
  stored public.personal_memory;
  requested_count integer;
  entries jsonb;
  missing jsonb;
  selected_titles text;
  audit_summary text;
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, 'national_focus:read');
  owner_id := (grant_info ->> 'user_id')::uuid;
  memory_access := coalesce(grant_info ->> 'memory_access', 'none');
  if memory_access = 'none' then
    raise exception 'personal memory access is disabled for this connection'
      using errcode = 'PT403';
  end if;

  if p_entry_ids is not null then
    requested_count := array_length(p_entry_ids, 1);
    if requested_count is null or requested_count < 1 or requested_count > 30
      or exists (
        select 1 from unnest(p_entry_ids) as requested(id) where requested.id is null
      ) then
      raise exception 'entry id batch must contain between 1 and 30 ids'
        using errcode = '22023';
    end if;
  end if;

  select * into stored
  from public.personal_memory
  where user_id = owner_id;

  select
    coalesce(
      jsonb_agg(
        jsonb_build_object(
          'id', entry.id,
          'title', entry.title,
          'kind', entry.kind,
          'when_to_read', entry.when_to_read,
          'content', entry.content,
          'char_count', char_length(entry.content),
          'created_at', entry.created_at,
          'updated_at', entry.updated_at
        )
        order by entry.updated_at desc, entry.id
      ),
      '[]'::jsonb
    ),
    coalesce(string_agg(entry.title, '；' order by entry.title), '')
  into entries, selected_titles
  from public.personal_memory_entries as entry
  where entry.user_id = owner_id
    and (p_entry_ids is null or entry.id = any (p_entry_ids));

  if p_entry_ids is null then
    missing := '[]'::jsonb;
    audit_summary := left('读取个人记忆条目（全部 ' || jsonb_array_length(entries) || ' 条）', 240);
  else
    select coalesce(jsonb_agg(distinct requested.id::text), '[]'::jsonb)
    into missing
    from unnest(p_entry_ids) as requested(id)
    where not exists (
      select 1
      from public.personal_memory_entries as entry
      where entry.user_id = owner_id and entry.id = requested.id
    );
    audit_summary := left(
      '读取个人记忆条目（按需 ' || jsonb_array_length(entries) || ' 条'
        || case
          when selected_titles = '' then ''
          else '：' || selected_titles
        end
        || case
          when jsonb_array_length(missing) > 0 then '；缺失 ' || jsonb_array_length(missing) || ' 条'
          else ''
        end
        || '）',
      240
    );
  end if;

  perform public.record_national_focus_mcp_audit(
    p_token_hash,
    p_tool_name,
    'read',
    audit_summary,
    null
  );

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'memory_revision', case when stored.user_id is null then 0 else stored.revision end,
    'updated_at', stored.updated_at,
    'entries', entries,
    'missing_entry_ids', missing
  );
end;
$$;

revoke all on function public.get_personal_memory_entries(text, uuid[], text)
  from public, anon, authenticated;
grant execute on function public.get_personal_memory_entries(text, uuid[], text)
  to service_role;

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
  select coalesce(string_agg(changed.value, '；'), '')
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
