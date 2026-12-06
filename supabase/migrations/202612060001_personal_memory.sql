-- PM-01：个人记忆账号级存储底座、连接级 memory_access 授权与 MCP 只读闭环。
--
-- 个人记忆（Personal Memory）是账号级、跨设备的背景知识库，独立于 20 张手动
-- 业务快照表与「重置所有记录」：它不参与 Cloud Data Snapshot v6，也不会被业务
-- 快照的上传 / 恢复覆盖。采用两层渐进式结构：
--   * public.personal_memory          每个账号一行：统一 memory_revision 与
--                                     core_summary（硬上限 4,000 字符）；
--   * public.personal_memory_entries  最多 30 条自由主题条目（本迁移只建表，
--                                     上限由后续写入 RPC 校验）：稳定 UUID id、
--                                     标题、kind、when_to_read 触发指针与正文；
--   * public.personal_memory_history  最近 15 份完整历史版本（App / MCP 双端
--                                     写入路径负责裁剪，见 PM-02 / PM-04）。
--
-- 连接级隐私授权与主权限正交：national_focus_mcp_grants 增加 memory_access
-- （none / read / readwrite，默认 none）。既有生效中连接因默认值自动回落到
-- none，不写回填脚本（< 1.0.0 测试阶段策略）。national_focus:read 主权限最高
-- 只能携带 read，数据库表级 CHECK 与 RPC 双重拦截。
--
-- MCP 只读入口沿用 read_national_focus_mcp_* 的令牌校验形状：按 token hash
-- 校验吊销 / 过期 / 停用，memory_access = 'none' 以 SQLSTATE PT403 拒绝，
-- 每次读取写入现有审计日志并只保留动作与条目名称 / 数量，绝不含正文。
-- 个人记忆永不进入 MCP 静态 resources。
--
-- 账号 purge 同步扩展到个人记忆：物理删除本体、条目与全部历史。

create table public.personal_memory (
  user_id uuid primary key references auth.users(id) on delete cascade,
  revision bigint not null default 0,
  core_summary text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint personal_memory_core_summary_length
    check (char_length(core_summary) <= 4000),
  constraint personal_memory_revision_non_negative check (revision >= 0)
);

comment on table public.personal_memory is
  'Account-level Personal Memory (个人记忆): one row per user outside Cloud Data Snapshot v6, carrying the unified memory_revision and core summary. No row means uninitialized revision 0.';

create table public.personal_memory_entries (
  user_id uuid not null references auth.users(id) on delete cascade,
  id uuid not null default gen_random_uuid(),
  title text not null,
  kind text not null,
  when_to_read text not null,
  content text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, id),
  constraint personal_memory_entries_title_length
    check (char_length(title) between 1 and 60),
  constraint personal_memory_entries_kind
    check (kind in ('constraint', 'pattern', 'phase', 'preference')),
  constraint personal_memory_entries_when_to_read_length
    check (char_length(when_to_read) between 1 and 160),
  constraint personal_memory_entries_content_length
    check (char_length(content) between 1 and 4000)
);

create index personal_memory_entries_owner_updated_idx
  on public.personal_memory_entries (user_id, updated_at desc, id);

comment on table public.personal_memory_entries is
  'Account-level Personal Memory topic entries. Bounds: title 1..60, when_to_read 1..160, content 1..4000 characters; kind is one of constraint, pattern, phase, preference. At most 30 entries per user is enforced by write RPCs.';

create table public.personal_memory_history (
  id bigserial primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  revision bigint not null,
  core_summary text not null default '',
  entries jsonb not null,
  source text not null,
  change_summary text,
  created_at timestamptz not null default now(),
  constraint personal_memory_history_source check (source in ('app', 'mcp')),
  constraint personal_memory_history_revision_non_negative check (revision >= 0),
  constraint personal_memory_history_entries_array check (jsonb_typeof(entries) = 'array')
);

create index personal_memory_history_owner_revision_idx
  on public.personal_memory_history (user_id, revision desc, id desc);

comment on table public.personal_memory_history is
  'Full Personal Memory versions retained for rollback. Write RPCs keep the latest 15 versions per user; rollback creates a new revision instead of truncating history.';

alter table public.personal_memory enable row level security;
alter table public.personal_memory_entries enable row level security;
alter table public.personal_memory_history enable row level security;

revoke all on table
  public.personal_memory,
  public.personal_memory_entries,
  public.personal_memory_history
  from public, anon, authenticated;
grant all on table
  public.personal_memory,
  public.personal_memory_entries,
  public.personal_memory_history
  to service_role;
grant usage, select on sequence public.personal_memory_history_id_seq
  to service_role;

-- 连接级 memory_access：默认 none，主权限 read 最多只能 read。
alter table public.national_focus_mcp_grants
  add column memory_access text not null default 'none';

alter table public.national_focus_mcp_grants
  add constraint national_focus_mcp_grants_memory_access_values
  check (memory_access in ('none', 'read', 'readwrite'));

alter table public.national_focus_mcp_grants
  add constraint national_focus_mcp_grants_memory_access_bounded_by_scope
  check (scope <> 'national_focus:read' or memory_access <> 'readwrite');

comment on column public.national_focus_mcp_grants.memory_access is
  'Orthogonal Personal Memory access for this connection: none, read or readwrite. Defaults to none for new and existing grants; national_focus:read connections can carry at most read.';

-- 创建授权 RPC 增加可选的 memory_access。旧 4 参数签名必须删除再重建：PostgREST
-- 按函数名解析，保留重载会让同名调用变成歧义；默认值让现有 App 的 4 参数调用
-- 继续有效。
drop function if exists public.create_national_focus_mcp_grant(text, text, integer, text);

create function public.create_national_focus_mcp_grant(
  p_label text,
  p_scope text,
  p_ttl_seconds integer default null,
  p_agent_preset text default null,
  p_memory_access text default 'none'
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_label text := btrim(coalesce(p_label, ''));
  clean_preset text := nullif(btrim(coalesce(p_agent_preset, '')), '');
  clean_memory text := coalesce(nullif(btrim(coalesce(p_memory_access, '')), ''), 'none');
  raw_token text;
  hashed_token text;
  prefix_label text;
  expiry timestamptz;
  created_row public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_label = '' or length(clean_label) > 80
    or p_scope not in ('national_focus:read', 'national_focus:readwrite')
    or (clean_preset is not null and length(clean_preset) > 40)
    or (p_ttl_seconds is not null and (p_ttl_seconds < 60 or p_ttl_seconds > 315360000))
    or clean_memory not in ('none', 'read', 'readwrite')
    or (p_scope = 'national_focus:read' and clean_memory = 'readwrite') then
    raise exception 'invalid grant parameters' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('mcp-grant:' || owner_id::text, 0));

  if (
    select count(*)
    from public.national_focus_mcp_grants
    where user_id = owner_id
      and revoked_at is null
      and (expires_at is null or expires_at > now())
  ) >= 20 then
    raise exception 'too many active mcp connections' using errcode = 'PT429';
  end if;

  raw_token := 'pacta_mcp_'
    || replace(gen_random_uuid()::text, '-', '')
    || replace(gen_random_uuid()::text, '-', '');
  hashed_token := encode(sha256(convert_to(raw_token, 'UTF8')), 'hex');
  prefix_label := left(raw_token, 14) || '...';
  expiry := case
    when p_ttl_seconds is null then null
    else now() + make_interval(secs => p_ttl_seconds)
  end;

  insert into public.national_focus_mcp_grants (
    user_id, label, agent_preset, scope, token_hash, token_prefix, expires_at,
    memory_access
  ) values (
    owner_id, clean_label, clean_preset, p_scope, hashed_token, prefix_label,
    expiry, clean_memory
  )
  returning * into created_row;

  return jsonb_build_object(
    'id', created_row.id,
    'label', created_row.label,
    'agent_preset', created_row.agent_preset,
    'scope', created_row.scope,
    'token_prefix', created_row.token_prefix,
    'created_at', created_row.created_at,
    'expires_at', created_row.expires_at,
    'last_used_at', created_row.last_used_at,
    'revoked_at', created_row.revoked_at,
    'memory_access', created_row.memory_access,
    'token', raw_token
  );
end;
$$;

revoke all on function public.create_national_focus_mcp_grant(
  text, text, integer, text, text
) from public, anon;
grant execute on function public.create_national_focus_mcp_grant(
  text, text, integer, text, text
) to authenticated;

-- 列表 RPC 的返回形状变化（新增 memory_access）必须删除重建；App 的 fromJson
-- 只读取已知键，新增列向后兼容。
drop function if exists public.list_national_focus_mcp_grants();

create function public.list_national_focus_mcp_grants()
returns table(
  id uuid,
  label text,
  agent_preset text,
  scope text,
  token_prefix text,
  created_at timestamptz,
  expires_at timestamptz,
  last_used_at timestamptz,
  revoked_at timestamptz,
  memory_access text
)
language sql
stable
security definer
set search_path = public, pg_catalog
as $$
  select
    g.id,
    g.label,
    g.agent_preset,
    g.scope,
    g.token_prefix,
    g.created_at,
    g.expires_at,
    g.last_used_at,
    g.revoked_at,
    g.memory_access
  from public.national_focus_mcp_grants as g
  where g.user_id = auth.uid()
  order by g.created_at desc
  limit 50;
$$;

revoke all on function public.list_national_focus_mcp_grants()
  from public, anon;
grant execute on function public.list_national_focus_mcp_grants()
  to authenticated;

-- 就地修改生效中连接的 memory_access：不吊销令牌、不触碰个人记忆数据，下一次
-- MCP 请求即时生效。吊销 / 过期连接与越权组合一律拒绝。
create function public.update_national_focus_mcp_grant_memory_access(
  p_grant_id uuid,
  p_memory_access text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_memory text := btrim(coalesce(p_memory_access, ''));
  g public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_memory not in ('none', 'read', 'readwrite') then
    raise exception 'invalid memory access' using errcode = '22023';
  end if;

  select * into g
  from public.national_focus_mcp_grants
  where id = p_grant_id and user_id = owner_id
  for update;

  if not found then
    raise exception 'grant unavailable' using errcode = '42501';
  end if;
  if g.revoked_at is not null or (g.expires_at is not null and g.expires_at <= now()) then
    raise exception 'grant is no longer active' using errcode = '22023';
  end if;
  if g.scope = 'national_focus:read' and clean_memory = 'readwrite' then
    raise exception 'read-only connections cannot hold readwrite memory access'
      using errcode = '22023';
  end if;

  update public.national_focus_mcp_grants
  set memory_access = clean_memory
  where id = g.id
  returning * into g;

  return jsonb_build_object(
    'id', g.id,
    'label', g.label,
    'agent_preset', g.agent_preset,
    'scope', g.scope,
    'token_prefix', g.token_prefix,
    'created_at', g.created_at,
    'expires_at', g.expires_at,
    'last_used_at', g.last_used_at,
    'revoked_at', g.revoked_at,
    'memory_access', g.memory_access
  );
end;
$$;

revoke all on function public.update_national_focus_mcp_grant_memory_access(uuid, text)
  from public, anon;
grant execute on function public.update_national_focus_mcp_grant_memory_access(uuid, text)
  to authenticated;

-- 令牌校验的返回形状增加 memory_access，handler 据此裁剪 tools/list 并做服务端
-- 越权拦截；每次都重新读取授权行，因此就地修改下一次请求立即生效。
create or replace function public.verify_national_focus_mcp_grant(
  p_token_hash text,
  p_required_scope text default 'national_focus:read'
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  g public.national_focus_mcp_grants;
begin
  select * into g
  from public.national_focus_mcp_grants
  where token_hash = p_token_hash
    and revoked_at is null
    and (expires_at is null or expires_at > now());

  if not found
    or not exists (select 1 from auth.users where id = g.user_id)
    or exists (
      select 1 from public.user_suspension_periods
      where user_id = g.user_id and restored_at is null
    ) then
    raise exception 'invalid delegate' using errcode = '28000';
  end if;

  if p_required_scope = 'national_focus:readwrite'
    and g.scope <> 'national_focus:readwrite' then
    raise exception 'insufficient mcp scope' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'grant_id', g.id,
    'user_id', g.user_id,
    'label', g.label,
    'scope', g.scope,
    'memory_access', g.memory_access
  );
end;
$$;

revoke all on function public.verify_national_focus_mcp_grant(text, text)
  from public, anon, authenticated;
grant execute on function public.verify_national_focus_mcp_grant(text, text)
  to service_role;

-- 快照元数据返回形状增加 memory_access：个人记忆与快照状态完全正交，即使尚未
-- 上传快照或版本不受支持，工具可见性也必须按连接授权决定。只新增这一个键，
-- 其余读取语义与 v6 完全一致。
create or replace function public.read_national_focus_mcp_metadata(
  p_token_hash text,
  p_expected_revision bigint default null,
  p_required_scope text default 'national_focus:read'
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  owner_id uuid;
  memory_access text;
  snapshot public.cloud_business_snapshots;
  version text;
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, p_required_scope);
  owner_id := (grant_info ->> 'user_id')::uuid;
  memory_access := coalesce(grant_info ->> 'memory_access', 'none');

  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = owner_id;
  if not found then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'empty',
      'revision', null,
      'source_device', null,
      'uploaded_at', null,
      'data_updated_at', null,
      'freshness', 'never_uploaded',
      'memory_access', memory_access
    );
  end if;

  if p_expected_revision is not null then
    if snapshot.revision <> p_expected_revision then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'revision_changed',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  version := snapshot.payload ->> 'schemaVersion';
  if version not in ('1', '2', '3', '4', '5', '6') then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'unsupported_snapshot',
      'revision', snapshot.revision,
      'source_device', jsonb_build_object(
        'id', snapshot.device_id, 'name', snapshot.device_name),
      'uploaded_at', snapshot.uploaded_at,
      'data_updated_at', snapshot.data_updated_at,
      'freshness', 'latest_manual_upload',
      'memory_access', memory_access
    );
  end if;

  if version = '2' then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_schedules')
        is distinct from 'array'
      or jsonb_typeof(snapshot.payload -> 'tables' -> 'local_goals')
        is distinct from 'array' then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'focus_appointments') = 'array'
      and exists (
        select 1
        from jsonb_array_elements(
          snapshot.payload -> 'tables' -> 'focus_appointments') as appointment
        where jsonb_typeof(appointment) = 'object'
          and not jsonb_exists(appointment, 'preparation_seconds')
      ) then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  if version in ('4', '5', '6') then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_national_focus_cards')
        is distinct from 'array' then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
    if exists (
      select 1
      from jsonb_array_elements(
        snapshot.payload -> 'tables' -> 'local_national_focus_cards') as card
      where jsonb_typeof(card) = 'object'
        and not jsonb_exists(card, 'icon_key')
    ) then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  if version in ('5', '6') then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_national_focus_groups')
        is distinct from 'array'
      or exists (
        select 1
        from jsonb_array_elements(
          snapshot.payload -> 'tables' -> 'local_national_focus_cards') as card
        where jsonb_typeof(card) = 'object'
          and (
            not jsonb_exists(card, 'group_id')
            or not jsonb_exists(card, 'parent_group_id')
            or not jsonb_exists(card, 'cascade_source_group_id')
          )
      ) then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  if version = '6' then
    if jsonb_typeof(
        snapshot.payload -> 'tables' -> 'local_national_focus_card_edits')
        is distinct from 'array' then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'revision', snapshot.revision,
    'schema_version', version,
    'source_device', jsonb_build_object(
      'id', snapshot.device_id, 'name', snapshot.device_name),
    'uploaded_at', snapshot.uploaded_at,
    'data_updated_at', snapshot.data_updated_at,
    'freshness', 'latest_manual_upload',
    'memory_access', memory_access
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_metadata(text, bigint, text)
  from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_metadata(text, bigint, text)
  to service_role;

-- App 端最小只读入口（PM-02 / PM-04 的仓储层复用）：返回调用者自己的完整记忆。
-- 停用用户与匿名调用一律拒绝，跨用户不可见由 auth.uid() 唯一决定。
create or replace function public.read_personal_memory()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  stored public.personal_memory;
  entries jsonb;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;

  select * into stored
  from public.personal_memory
  where user_id = owner_id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', entry.id,
        'title', entry.title,
        'kind', entry.kind,
        'when_to_read', entry.when_to_read,
        'content', entry.content,
        'created_at', entry.created_at,
        'updated_at', entry.updated_at
      )
      order by entry.updated_at desc, entry.id
    ),
    '[]'::jsonb
  )
  into entries
  from public.personal_memory_entries as entry
  where entry.user_id = owner_id;

  return jsonb_build_object(
    'memory_revision', case when stored.user_id is null then 0 else stored.revision end,
    'updated_at', stored.updated_at,
    'core_summary', coalesce(stored.core_summary, ''),
    'entries', entries
  );
end;
$$;

revoke all on function public.read_personal_memory() from public, anon;
grant execute on function public.read_personal_memory() to authenticated;

-- MCP 只读：索引。返回 revision、更新时间、核心摘要、不含正文的目录、确定性
-- health_hints 与技能指引；每次读取写入脱敏审计。
create function public.get_personal_memory_index(
  p_token_hash text,
  p_tool_name text default 'get_personal_memory_index'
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
  entries jsonb;
  entry_count integer;
  summary_length integer;
  hints jsonb := '[]'::jsonb;
  stale_phase boolean;
  updated_at_value timestamptz;
  revision_value bigint;
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, 'national_focus:read');
  owner_id := (grant_info ->> 'user_id')::uuid;
  memory_access := coalesce(grant_info ->> 'memory_access', 'none');
  if memory_access = 'none' then
    raise exception 'personal memory access is disabled for this connection'
      using errcode = 'PT403';
  end if;

  select * into stored
  from public.personal_memory
  where user_id = owner_id;

  revision_value := case when stored.user_id is null then 0 else stored.revision end;
  updated_at_value := stored.updated_at;
  summary_length := char_length(coalesce(stored.core_summary, ''));

  select
    coalesce(
      jsonb_agg(
        jsonb_build_object(
          'id', entry.id,
          'title', entry.title,
          'kind', entry.kind,
          'when_to_read', entry.when_to_read,
          'char_count', char_length(entry.content),
          'updated_at', entry.updated_at
        )
        order by entry.updated_at desc, entry.id
      ),
      '[]'::jsonb
    ),
    count(*),
    coalesce(bool_or(
      entry.kind = 'phase' and entry.updated_at < now() - interval '30 days'
    ), false)
  into entries, entry_count, stale_phase
  from public.personal_memory_entries as entry
  where entry.user_id = owner_id;

  if summary_length > 1200 then
    hints := hints || jsonb_build_array(jsonb_build_object(
      'code', 'summary_too_long',
      'message', '核心摘要已超过 1,200 字符，建议压缩为高杠杆的长期事实。'
    ));
  end if;
  if stale_phase then
    hints := hints || jsonb_build_array(jsonb_build_object(
      'code', 'stale_phase_entry',
      'message', '存在超过 30 天未更新的阶段条目（phase），建议确认是否仍然成立。'
    ));
  end if;
  if entry_count >= 24 then
    hints := hints || jsonb_build_array(jsonb_build_object(
      'code', 'entries_near_capacity',
      'message', '主题条目已接近 30 条上限，建议合并或删减低价值条目。'
    ));
  end if;

  perform public.record_national_focus_mcp_audit(
    p_token_hash,
    p_tool_name,
    'read',
    left('读取个人记忆索引（' || entry_count || ' 条主题）', 240),
    null
  );

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'memory_revision', revision_value,
    'updated_at', updated_at_value,
    'core_summary', coalesce(stored.core_summary, ''),
    'entries', entries,
    'entry_count', entry_count,
    'health_hints', hints,
    'skill_guidance', jsonb_build_object(
      'recommended_skill', 'personal-memory',
      'guidance', '先读索引与 when_to_read 指针，只按需拉取相关条目正文；不要在每次会话重复加载全部条目。'
    )
  );
end;
$$;

revoke all on function public.get_personal_memory_index(text, text)
  from public, anon, authenticated;
grant execute on function public.get_personal_memory_index(text, text)
  to service_role;

-- MCP 只读：按 id 批量取正文，省略 p_entry_ids 时返回全部条目。1..30 的批量
-- 上限与缺失 id 回报都在服务端完成。
create function public.get_personal_memory_entries(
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
    coalesce(string_agg(entry.title, '、' order by entry.title), '')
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

-- 账号 purge：在回执翻面之前物理删除个人记忆本体、条目与全部历史版本。
-- 其余删除顺序与前置条件保持 202611220001 的定义不变。
create or replace function public.purge_user_business_data(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, auth, pg_catalog
as $purge_user_business_data$
declare
  current_receipt public.user_purge_receipts;
begin
  select * into current_receipt
  from public.user_purge_receipts as purge
  where purge.user_id = p_user_id
  for update;
  if not found or current_receipt.status <> 'pending' then
    raise exception 'purge request is not pending' using errcode = '55000';
  end if;
  if current_receipt.business_data_deleted then
    return;
  end if;
  if not exists (select 1 from auth.users as account where account.id = p_user_id) then
    raise exception 'auth identity is missing before cloud data purge';
  end if;

  delete from public.personal_memory_history where user_id = p_user_id;
  delete from public.personal_memory_entries where user_id = p_user_id;
  delete from public.personal_memory where user_id = p_user_id;

  -- 先删历史与请求台账，再删当前快照与十一张业务表，符合既有外键依赖顺序，
  -- 保证随后的 Auth Admin API 删除不会被 RESTRICT 约束挡住。账号清除后云端
  -- 不保留任何业务数据副本。
  delete from public.cloud_business_snapshot_upload_requests where user_id = p_user_id;
  delete from public.cloud_business_snapshot_history where user_id = p_user_id;
  delete from public.cloud_business_snapshots where user_id = p_user_id;
  delete from public.calendar_blocks where user_id = p_user_id;
  delete from public.focus_nodes where user_id = p_user_id;
  delete from public.focus_sessions where user_id = p_user_id;
  delete from public.focus_appointments where user_id = p_user_id;
  delete from public.tasks where user_id = p_user_id;
  delete from public.goals where user_id = p_user_id;
  delete from public.focus_chain_records where user_id = p_user_id;
  delete from public.appointment_chain_records where user_id = p_user_id;
  delete from public.focus_precedent_rules where user_id = p_user_id;
  delete from public.focus_sync_sources where user_id = p_user_id;
  delete from public.calendar_sources where user_id = p_user_id;

  update public.user_purge_receipts
  set business_data_deleted = true
  where user_id = p_user_id;
end;
$purge_user_business_data$;

revoke all on function public.purge_user_business_data(uuid)
  from public, anon, authenticated;
grant execute on function public.purge_user_business_data(uuid)
  to service_role;

comment on function public.purge_user_business_data(uuid) is
  'Project-owner purge step: deletes every cloud business row, snapshot, upload ledger entry and all Personal Memory rows (current, entries and retained history) for a user with a pending purge receipt. service_role only.';
