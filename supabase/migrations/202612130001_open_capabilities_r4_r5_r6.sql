-- v0.7 / T08：开放能力 R4 / R5 / R6（MCP 侧）。
--
-- R4 —— 活跃连接就地重命名与延长租期：
--   * rename_national_focus_mcp_grant：仅活跃（未撤销、未过期）连接可改
--     label（去首尾空白后 1..80 字符）；令牌与外部客户端配置不变。
--   * extend_national_focus_mcp_grant_lease：仅活跃连接可就地延长租期
--     （+7 天 / +30 天 / 永不过期），绝不复活已撤销或已过期连接。
--   * 历史 national_focus_mcp_audit_logs.grant_label 是不回改的事件快照。
--   * write_national_focus_mcp_snapshot 的来源标签从违规的
--     'MCP · ' || grant_label 改为 grant_label || '（MCP）'，与本机来源
--     （型号（Android）、设备名（Windows））一致，消除中圆点。
--
-- R5 —— 按连接独立的国策点亮计划日程权限：
--   * national_focus_mcp_grants.schedule_access：
--       none（默认）/ lighting_plans_busy / lighting_plans_full_read，
--     与 national_focus:readwrite 正交，默认关闭。
--   * update_national_focus_mcp_grant_schedule_access：活跃连接就地切换。
--   * write_national_focus_mcp_schedules：受限写入 local_schedules /
--     local_schedule_recurrences。仅允许增删改 national_focus_card_id 非空
--     的点亮计划（单次与重复）；非点亮计划必须逐字节保持不变（既不能改，
--     也不能删，更不能新增隐藏的非点亮计划）。仍走 CAS expected_revision、
--     自动历史备份、national_focus_card_id / task_id 互斥与被动单向标记。
--
-- R6 —— 受限的 AI 联合失败回顾写回：
--   * write_national_focus_mcp_failure_review：仅允许更新既有
--     local_national_focus_failures 行的 shared_explanation、
--     failure_reason 与 reviewed_at（逐行完整三元组，值可为 null），走 CAS
--     expected_revision 与审计日志。冻结 tree_snapshot、cause、batch_id、
--     card_id、checkpoint_at 等一律不可改；删除失败记录仍严格仅限 App。
--
-- verify / metadata / list 三个读入口都新增返回 schedule_access，让 Edge
-- Function 每次请求实时读取，无需缓存失效。

-- ---------------------------------------------------------------------------
-- R5：按连接的日程权限列（默认关闭）
-- ---------------------------------------------------------------------------
alter table public.national_focus_mcp_grants
  add column schedule_access text not null default 'none'
    check (schedule_access in (
      'none', 'lighting_plans_busy', 'lighting_plans_full_read'));

comment on column public.national_focus_mcp_grants.schedule_access is
  'Per-connection Lighting Plan schedule permission, orthogonal to scope. none hides every schedule tool and rejects schedule calls; lighting_plans_busy allows reading/writing lighting-plan schedules and returns only anonymized busy windows for other schedules; lighting_plans_full_read additionally allows read-only full details of non-lighting schedules. Non-lighting schedules are never writable through MCP.';

-- ---------------------------------------------------------------------------
-- R4：活跃连接重命名
-- ---------------------------------------------------------------------------
create or replace function public.rename_national_focus_mcp_grant(
  p_grant_id uuid,
  p_label text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_label text := btrim(coalesce(p_label, ''));
  g public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_label = '' or length(clean_label) > 80 then
    raise exception 'invalid connection label' using errcode = '22023';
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

  update public.national_focus_mcp_grants
  set label = clean_label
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
    'memory_access', g.memory_access,
    'schedule_access', g.schedule_access,
    'allow_query_token', g.allow_query_token
  );
end;
$$;

revoke all on function public.rename_national_focus_mcp_grant(uuid, text)
  from public, anon;
grant execute on function public.rename_national_focus_mcp_grant(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- R4：活跃连接延长租期（+7 天 / +30 天 / 永不过期）
-- ---------------------------------------------------------------------------
create or replace function public.extend_national_focus_mcp_grant_lease(
  p_grant_id uuid,
  p_duration text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_duration text := btrim(coalesce(p_duration, ''));
  g public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_duration not in ('seven_days', 'thirty_days', 'never') then
    raise exception 'invalid lease extension' using errcode = '22023';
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

  -- 延长从当前到期时刻继续叠加；永不过期的连接再延长本就是无操作。
  update public.national_focus_mcp_grants
  set expires_at = case clean_duration
    when 'never' then null
    when 'seven_days' then
      case when expires_at is null then null else expires_at + interval '7 days' end
    else
      case when expires_at is null then null else expires_at + interval '30 days' end
  end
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
    'memory_access', g.memory_access,
    'schedule_access', g.schedule_access,
    'allow_query_token', g.allow_query_token
  );
end;
$$;

revoke all on function public.extend_national_focus_mcp_grant_lease(uuid, text)
  from public, anon;
grant execute on function public.extend_national_focus_mcp_grant_lease(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- R5：活跃连接切换日程权限
-- ---------------------------------------------------------------------------
create or replace function public.update_national_focus_mcp_grant_schedule_access(
  p_grant_id uuid,
  p_schedule_access text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_access text := btrim(coalesce(p_schedule_access, ''));
  g public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_access not in ('none', 'lighting_plans_busy', 'lighting_plans_full_read') then
    raise exception 'invalid schedule access' using errcode = '22023';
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

  update public.national_focus_mcp_grants
  set schedule_access = clean_access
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
    'memory_access', g.memory_access,
    'schedule_access', g.schedule_access,
    'allow_query_token', g.allow_query_token
  );
end;
$$;

revoke all on function public.update_national_focus_mcp_grant_schedule_access(uuid, text)
  from public, anon;
grant execute on function public.update_national_focus_mcp_grant_schedule_access(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 读入口：list / verify 增加 schedule_access
-- ---------------------------------------------------------------------------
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
  memory_access text,
  schedule_access text,
  allow_query_token boolean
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
    g.memory_access,
    g.schedule_access,
    g.allow_query_token
  from public.national_focus_mcp_grants as g
  where g.user_id = auth.uid()
  order by g.created_at desc
  limit 50;
$$;

revoke all on function public.list_national_focus_mcp_grants()
  from public, anon;
grant execute on function public.list_national_focus_mcp_grants()
  to authenticated;

create or replace function public.verify_national_focus_mcp_grant(
  p_token_hash text,
  p_required_scope text default 'national_focus:read',
  p_via_query boolean default false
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

  -- PT431: valid active grant does not opt in to URL query-parameter tokens.
  if coalesce(p_via_query, false) and not g.allow_query_token then
    raise exception 'query token not allowed' using errcode = 'PT431';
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
    'memory_access', g.memory_access,
    'schedule_access', g.schedule_access,
    'allow_query_token', g.allow_query_token
  );
end;
$$;

revoke all on function public.verify_national_focus_mcp_grant(text, text, boolean)
  from public, anon, authenticated;
grant execute on function public.verify_national_focus_mcp_grant(text, text, boolean)
  to service_role;

-- ---------------------------------------------------------------------------
-- R5：受限写入点亮计划日程
--
-- 只接受「点亮计划」本身的完整期望集合（national_focus_card_id 非空，单次与
-- 重复规则分开），由 SQL 把非点亮计划按原样保留：非点亮行永远不经过这条
-- 通道，因此不可能被改写、删除或被伪装成点亮计划。若提供的行 id 已存在为
-- 非点亮计划，整批拒绝。点亮计划被省略即删除该条点亮计划；国策卡的点亮
-- 状态不受影响（被动单向标记）。CAS 失败 PT409，权限关闭 PT432。
-- ---------------------------------------------------------------------------
create or replace function public.write_national_focus_mcp_schedules(
  p_token_hash text,
  p_expected_revision bigint,
  p_lighting_schedules jsonb,
  p_lighting_schedule_recurrences jsonb,
  p_tool_name text,
  p_summary text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  grant_id uuid;
  grant_label text;
  schedule_access text;
  owner_id uuid;
  s public.cloud_business_snapshots;
  saved public.cloud_business_snapshots;
  next_payload jsonb;
  next_row_count integer;
  old_schedules jsonb;
  old_recurrences jsonb;
  kept_non_lighting jsonb;
  kept_non_lighting_rules jsonb;
  merged_schedules jsonb;
  merged_recurrences jsonb;
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, 'national_focus:readwrite');
  grant_id := (grant_info ->> 'grant_id')::uuid;
  grant_label := grant_info ->> 'label';
  schedule_access := coalesce(grant_info ->> 'schedule_access', 'none');
  owner_id := (grant_info ->> 'user_id')::uuid;

  if schedule_access = 'none' then
    raise exception 'schedule access is disabled for this connection'
      using errcode = 'PT432';
  end if;
  if p_expected_revision is null or p_expected_revision < 1
    or p_lighting_schedules is null or jsonb_typeof(p_lighting_schedules) <> 'array'
    or p_lighting_schedule_recurrences is null
      or jsonb_typeof(p_lighting_schedule_recurrences) <> 'array'
    or btrim(coalesce(p_tool_name, '')) = ''
    or btrim(coalesce(p_summary, '')) = '' then
    raise exception 'invalid mcp schedule write payload' using errcode = '22023';
  end if;

  -- 这条入口只写点亮计划：非空 national_focus_card_id 是每一行的硬前提。
  if exists (
    select 1
    from jsonb_array_elements(p_lighting_schedules) as instance
    where jsonb_typeof(instance) <> 'object'
      or jsonb_typeof(instance -> 'national_focus_card_id') is distinct from 'string'
  ) then
    raise exception 'mcp only writes lighting plan schedules' using errcode = '42501';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_lighting_schedule_recurrences) as rule
    where jsonb_typeof(rule) <> 'object'
      or jsonb_typeof(rule -> 'national_focus_card_id') is distinct from 'string'
  ) then
    raise exception 'mcp only writes lighting plan schedule rules' using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(owner_id::text, 0));

  select * into s
  from public.cloud_business_snapshots
  where user_id = owner_id
  for update;
  if not found then
    raise exception 'snapshot not found' using errcode = '22023';
  end if;
  if s.revision <> p_expected_revision then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;
  if s.payload ->> 'schemaVersion' is distinct from '7'
    or jsonb_typeof(s.payload -> 'tables') is distinct from 'object'
    or s.payload ->> 'userId' is distinct from owner_id::text then
    raise exception 'snapshot version does not support mcp write' using errcode = 'PT426';
  end if;

  old_schedules := coalesce(s.payload -> 'tables' -> 'local_schedules', '[]'::jsonb);
  old_recurrences := coalesce(
    s.payload -> 'tables' -> 'local_schedule_recurrences', '[]'::jsonb);

  -- 既有非点亮计划原样保留；若提供的点亮行 id 与之冲突，说明在试图把一个
  -- 非点亮计划改写成点亮计划，整批拒绝。
  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into kept_non_lighting
  from jsonb_array_elements(old_schedules) as row_data
  where row_data ->> 'national_focus_card_id' is null;

  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into kept_non_lighting_rules
  from jsonb_array_elements(old_recurrences) as row_data
  where row_data ->> 'national_focus_card_id' is null;

  if exists (
    select 1
    from jsonb_array_elements(p_lighting_schedules) as instance
    where exists (
      select 1
      from jsonb_array_elements(kept_non_lighting) as kept
      where kept ->> 'id' = instance ->> 'id'
    )
  ) then
    raise exception 'mcp cannot convert a non-lighting schedule' using errcode = '42501';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_lighting_schedule_recurrences) as rule
    where exists (
      select 1
      from jsonb_array_elements(kept_non_lighting_rules) as kept
      where kept ->> 'id' = rule ->> 'id'
    )
  ) then
    raise exception 'mcp cannot convert a non-lighting schedule rule' using errcode = '42501';
  end if;

  -- 日程实例：完整列、owner、类型、互斥与链接存在性（与 save 的 v7 校验一致）。
  if exists (
    select 1
    from jsonb_array_elements(p_lighting_schedules) as instance
    where (
      instance ?& array[
        'user_id', 'id', 'title', 'notes', 'starts_at', 'ends_at', 'all_day',
        'all_day_start_date', 'all_day_end_date_exclusive', 'is_completed',
        'completed_at', 'task_id', 'national_focus_card_id',
        'reminder_minutes_before', 'origin',
        'source_ids', 'source_names', 'source_event_id', 'occurrence_id',
        'event_identity', 'recurrence_id', 'recurrence_series_id',
        'recurrence_date', 'recurrence_time_zone_id',
        'recurrence_start_minutes', 'is_recurrence_exception',
        'is_recurrence_cancelled', 'created_at', 'updated_at'
      ]
      and public.cloud_snapshot_only_keys(instance, array[
        'user_id', 'id', 'title', 'notes', 'starts_at', 'ends_at', 'all_day',
        'all_day_start_date', 'all_day_end_date_exclusive', 'is_completed',
        'completed_at', 'task_id', 'national_focus_card_id',
        'reminder_minutes_before', 'origin',
        'source_ids', 'source_names', 'source_event_id', 'occurrence_id',
        'event_identity', 'recurrence_id', 'recurrence_series_id',
        'recurrence_date', 'recurrence_time_zone_id',
        'recurrence_start_minutes', 'is_recurrence_exception',
        'is_recurrence_cancelled', 'created_at', 'updated_at'
      ])
      and jsonb_typeof(instance -> 'user_id') = 'string'
      and instance ->> 'user_id' = owner_id::text
      and jsonb_typeof(instance -> 'id') = 'string'
      and btrim(instance ->> 'id') <> ''
      and jsonb_typeof(instance -> 'title') = 'string'
      and btrim(instance ->> 'title') <> ''
      and jsonb_typeof(instance -> 'notes') = 'string'
      and jsonb_typeof(instance -> 'starts_at') = 'number'
      and jsonb_typeof(instance -> 'ends_at') = 'number'
      and public.cloud_snapshot_integer_between(instance -> 'all_day', 0, 1)
      and public.cloud_snapshot_optional_text(instance -> 'task_id')
      and public.cloud_snapshot_optional_text(instance -> 'national_focus_card_id')
      -- 点亮计划与任务互斥：两条链接不能同时存在。
      and jsonb_typeof(instance -> 'task_id') = 'null'
      and exists (
        select 1
        from jsonb_array_elements(
          s.payload -> 'tables' -> 'local_national_focus_cards') as card
        where card ->> 'id' = instance ->> 'national_focus_card_id'
      )
      and jsonb_typeof(instance -> 'created_at') = 'number'
      and jsonb_typeof(instance -> 'updated_at') = 'number'
      and (
        jsonb_typeof(instance -> 'reminder_minutes_before') = 'null'
        or public.cloud_snapshot_integer_between(
          instance -> 'reminder_minutes_before', 0, 10080)
      )
      and (
        (
          jsonb_typeof(instance -> 'recurrence_id') = 'null'
          and jsonb_typeof(instance -> 'recurrence_series_id') = 'null'
          and jsonb_typeof(instance -> 'recurrence_date') = 'null'
          and jsonb_typeof(instance -> 'recurrence_time_zone_id') = 'null'
          and jsonb_typeof(instance -> 'recurrence_start_minutes') = 'null'
          and public.cloud_snapshot_integer_between(
            instance -> 'is_recurrence_exception', 0, 1)
          and public.cloud_snapshot_integer_between(
            instance -> 'is_recurrence_cancelled', 0, 1)
          and instance ->> 'is_recurrence_exception' = '0'
          and instance ->> 'is_recurrence_cancelled' = '0'
        )
        or (
          jsonb_typeof(instance -> 'recurrence_id') = 'string'
          and btrim(instance ->> 'recurrence_id') <> ''
          and jsonb_typeof(instance -> 'recurrence_series_id') = 'string'
          and btrim(instance ->> 'recurrence_series_id') <> ''
          and jsonb_typeof(instance -> 'recurrence_date') = 'string'
          and public.cloud_snapshot_calendar_date(
            instance ->> 'recurrence_date') is not null
          and jsonb_typeof(instance -> 'recurrence_time_zone_id') = 'string'
          and (instance ->> 'recurrence_time_zone_id')
            in (select name from pg_timezone_names)
          and (
            jsonb_typeof(instance -> 'recurrence_start_minutes') = 'null'
            or public.cloud_snapshot_integer_between(
              instance -> 'recurrence_start_minutes', 0, 1439)
          )
          and public.cloud_snapshot_integer_between(
            instance -> 'is_recurrence_exception', 0, 1)
          and public.cloud_snapshot_integer_between(
            instance -> 'is_recurrence_cancelled', 0, 1)
          and exists (
            select 1
            from jsonb_array_elements(p_lighting_schedule_recurrences) as rule
            where rule ->> 'id' = instance ->> 'recurrence_id'
              and rule ->> 'user_id' = instance ->> 'user_id'
              and rule ->> 'time_zone_id'
                = instance ->> 'recurrence_time_zone_id'
          )
        )
      )
    ) is not true
  ) then
    raise exception 'invalid mcp schedule row' using errcode = '22023';
  end if;

  -- 重复规则行：完整列、owner、有限枚举、时区与日期合法，且必须是点亮计划。
  if exists (
    select 1
    from jsonb_array_elements(p_lighting_schedule_recurrences) as rule
    cross join lateral (
      select public.cloud_snapshot_weekday_values(rule -> 'weekdays') as days
    ) as weekday_set
    where (
      rule ?& array[
        'user_id', 'id', 'frequency', 'weekdays', 'first_date', 'end_date',
        'time_zone_id', 'all_day', 'start_minutes_of_day', 'duration_minutes',
        'day_span', 'shift_days', 'title', 'notes', 'task_id',
        'national_focus_card_id',
        'reminder_minutes_before', 'created_at', 'updated_at'
      ]
      and public.cloud_snapshot_only_keys(rule, array[
        'user_id', 'id', 'frequency', 'weekdays', 'first_date', 'end_date',
        'time_zone_id', 'all_day', 'start_minutes_of_day', 'duration_minutes',
        'day_span', 'shift_days', 'title', 'notes', 'task_id',
        'national_focus_card_id',
        'reminder_minutes_before', 'created_at', 'updated_at'
      ])
      and jsonb_typeof(rule -> 'user_id') = 'string'
      and rule ->> 'user_id' = owner_id::text
      and jsonb_typeof(rule -> 'id') = 'string'
      and btrim(rule ->> 'id') <> ''
      and rule ->> 'frequency' in ('daily', 'weekly')
      and jsonb_typeof(rule -> 'weekdays') = 'string'
      and weekday_set.days is not null
      and (
        (rule ->> 'frequency' = 'weekly'
          and cardinality(weekday_set.days) >= 1)
        or (rule ->> 'frequency' = 'daily'
          and cardinality(weekday_set.days) = 0)
      )
      and jsonb_typeof(rule -> 'time_zone_id') = 'string'
      and (rule ->> 'time_zone_id') in (select name from pg_timezone_names)
      and public.cloud_snapshot_integer_between(rule -> 'all_day', 0, 1)
      and public.cloud_snapshot_integer_between(
        rule -> 'start_minutes_of_day', 0, 1439)
      and public.cloud_snapshot_integer_between(
        rule -> 'duration_minutes', 1, 2147483647)
      and public.cloud_snapshot_integer_between(rule -> 'day_span', 1, 2147483647)
      and public.cloud_snapshot_integer_between(rule -> 'shift_days', -3660, 3660)
      and jsonb_typeof(rule -> 'title') = 'string'
      and btrim(rule ->> 'title') <> ''
      and jsonb_typeof(rule -> 'notes') = 'string'
      and jsonb_typeof(rule -> 'task_id') = 'null'
      and exists (
        select 1
        from jsonb_array_elements(
          s.payload -> 'tables' -> 'local_national_focus_cards') as card
        where card ->> 'id' = rule ->> 'national_focus_card_id'
      )
      and jsonb_typeof(rule -> 'first_date') = 'string'
      and public.cloud_snapshot_calendar_date(rule ->> 'first_date') is not null
      and jsonb_typeof(rule -> 'end_date') in ('string', 'null')
      and (
        rule ->> 'end_date' is null
        or (
          public.cloud_snapshot_calendar_date(rule ->> 'end_date') is not null
          and public.cloud_snapshot_calendar_date(rule ->> 'end_date')
            >= public.cloud_snapshot_calendar_date(rule ->> 'first_date')
        )
      )
      and jsonb_typeof(rule -> 'created_at') = 'number'
      and jsonb_typeof(rule -> 'updated_at') = 'number'
      and (
        jsonb_typeof(rule -> 'reminder_minutes_before') = 'null'
        or public.cloud_snapshot_integer_between(
          rule -> 'reminder_minutes_before', 0, 10080)
      )
    ) is not true
  ) then
    raise exception 'invalid mcp schedule rule row' using errcode = '22023';
  end if;

  if (
    select count(*) from jsonb_array_elements(p_lighting_schedules) as row_data
  ) <> (
    select count(distinct row_data ->> 'id')
    from jsonb_array_elements(p_lighting_schedules) as row_data
  ) then
    raise exception 'duplicate schedule id' using errcode = '22023';
  end if;
  if (
    select count(*) from jsonb_array_elements(p_lighting_schedule_recurrences) as rule
  ) <> (
    select count(distinct rule ->> 'id')
    from jsonb_array_elements(p_lighting_schedule_recurrences) as rule
  ) then
    raise exception 'duplicate schedule rule id' using errcode = '22023';
  end if;

  -- 合并：非点亮计划原样保留，点亮计划替换为期望集合。
  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into merged_schedules
  from (
    select value as row_data from jsonb_array_elements(kept_non_lighting)
    union all
    select value as row_data from jsonb_array_elements(p_lighting_schedules)
  ) as combined;

  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into merged_recurrences
  from (
    select value as row_data from jsonb_array_elements(kept_non_lighting_rules)
    union all
    select value as row_data
    from jsonb_array_elements(p_lighting_schedule_recurrences)
  ) as combined;

  if merged_schedules = old_schedules
    and merged_recurrences = old_recurrences then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'available',
      'revision', s.revision,
      'no_op', true,
      'source_device', jsonb_build_object('id', s.device_id, 'name', s.device_name),
      'uploaded_at', s.uploaded_at,
      'data_updated_at', s.data_updated_at,
      'freshness', 'latest_manual_upload'
    );
  end if;

  next_payload := jsonb_set(
    jsonb_set(
      s.payload,
      '{tables,local_schedules}',
      merged_schedules
    ),
    '{tables,local_schedule_recurrences}',
    merged_recurrences
  );

  select coalesce(sum(jsonb_array_length(t.value)), 0)::integer
  into next_row_count
  from jsonb_each(next_payload -> 'tables') as t;

  update public.cloud_business_snapshots
  set revision = s.revision + 1,
      payload = next_payload,
      device_id = 'mcp:' || grant_id::text,
      device_name = left(grant_label || '（MCP）', 120),
      device_manufacturer = null,
      device_model = null,
      data_updated_at = now(),
      uploaded_at = now(),
      row_count = next_row_count
  where user_id = owner_id
  returning * into saved;

  insert into public.cloud_business_snapshot_history (
    user_id, revision, payload, device_id, device_name,
    device_manufacturer, device_model, data_updated_at, uploaded_at,
    row_count, request_id
  ) values (
    saved.user_id, saved.revision, saved.payload, saved.device_id,
    saved.device_name, saved.device_manufacturer, saved.device_model,
    saved.data_updated_at, saved.uploaded_at, saved.row_count, null
  );

  delete from public.cloud_business_snapshot_history as stale
  where stale.user_id = owner_id
    and stale.revision not in (
      select retained.revision
      from public.cloud_business_snapshot_history as retained
      where retained.user_id = owner_id
      order by retained.revision desc
      limit 15
    );

  perform public.record_national_focus_mcp_audit(
    p_token_hash, p_tool_name, 'write', p_summary, saved.revision
  );

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'revision', saved.revision,
    'no_op', false,
    'source_device', jsonb_build_object('id', saved.device_id, 'name', saved.device_name),
    'uploaded_at', saved.uploaded_at,
    'data_updated_at', saved.data_updated_at,
    'freshness', 'latest_manual_upload'
  );
end;
$$;

revoke all on function public.write_national_focus_mcp_schedules(
  text, bigint, jsonb, jsonb, text, text
) from public, anon, authenticated;
grant execute on function public.write_national_focus_mcp_schedules(
  text, bigint, jsonb, jsonb, text, text
) to service_role;

-- ---------------------------------------------------------------------------
-- R5：日程只读入口（服务端按 schedule_access 脱敏）
--
-- * lighting_schedules / lighting_plan_rules：点亮计划整行，供 AI 读写前核对。
-- * lighting_plans_busy：非点亮日程只返回起止 / 全天的忙闲窗口，以及非点亮
--   重复规则的窗口形状；绝不返回标题、备注或任务链接。
-- * lighting_plans_full_read：非点亮日程返回完整只读行（排程参考）。
-- 日程时间以 epoch 秒原样返回，由 Edge Function 投影为契约文本。
-- ---------------------------------------------------------------------------
create or replace function public.read_national_focus_mcp_schedules_snapshot(
  p_token_hash text,
  p_window_start_at timestamptz default null,
  p_window_end_at timestamptz default null,
  p_expected_revision bigint default null
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  schedule_access text;
  owner_id uuid;
  metadata jsonb;
  snapshot public.cloud_business_snapshots;
  lighting_schedules jsonb;
  lighting_rules jsonb;
  other_rows jsonb;
  other_rules jsonb;
  other_busy jsonb;
  other_rule_busy jsonb;
begin
  grant_info := public.verify_national_focus_mcp_grant(
    p_token_hash, 'national_focus:read', false
  );
  schedule_access := coalesce(grant_info ->> 'schedule_access', 'none');
  if schedule_access = 'none' then
    raise exception 'schedule access is disabled for this connection'
      using errcode = 'PT432';
  end if;
  if p_window_start_at is not null and p_window_end_at is not null
    and p_window_end_at <= p_window_start_at then
    raise exception 'invalid schedule window' using errcode = '22023';
  end if;

  metadata := public.read_national_focus_mcp_metadata(
    p_token_hash, p_expected_revision, 'national_focus:read'
  );
  if metadata ->> 'status' <> 'available' then
    return metadata;
  end if;
  if p_expected_revision is not null and (metadata ->> 'revision')::bigint <> p_expected_revision then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;

  select s.* into snapshot
  from public.cloud_business_snapshots s
  join public.national_focus_mcp_grants g on g.user_id = s.user_id
  where g.token_hash = p_token_hash;
  if not found then
    raise exception 'snapshot not found' using errcode = '22023';
  end if;

  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into lighting_schedules
  from jsonb_array_elements(
    coalesce(snapshot.payload -> 'tables' -> 'local_schedules', '[]'::jsonb)) as row_data
  where row_data ->> 'national_focus_card_id' is not null;

  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into lighting_rules
  from jsonb_array_elements(
    coalesce(snapshot.payload -> 'tables' -> 'local_schedule_recurrences', '[]'::jsonb)) as row_data
  where row_data ->> 'national_focus_card_id' is not null;

  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into other_rows
  from jsonb_array_elements(
    coalesce(snapshot.payload -> 'tables' -> 'local_schedules', '[]'::jsonb)) as row_data
  where row_data ->> 'national_focus_card_id' is null
    and (
      p_window_start_at is null
      or p_window_end_at is null
      or (
        (row_data ->> 'ends_at')::numeric
          > extract(epoch from p_window_start_at)
        and (row_data ->> 'starts_at')::numeric
          < extract(epoch from p_window_end_at)
      )
    );

  select coalesce(jsonb_agg(row_data order by row_data ->> 'id'), '[]'::jsonb)
  into other_rules
  from jsonb_array_elements(
    coalesce(snapshot.payload -> 'tables' -> 'local_schedule_recurrences', '[]'::jsonb)) as row_data
  where row_data ->> 'national_focus_card_id' is null;

  if schedule_access = 'lighting_plans_full_read' then
    return metadata || jsonb_build_object(
      'schedule_access', schedule_access,
      'lighting_schedules', lighting_schedules,
      'lighting_plan_rules', lighting_rules,
      'other_schedules', other_rows,
      'other_schedule_rules', other_rules
    );
  end if;

  -- lighting_plans_busy：非点亮日程仅脱敏忙闲窗口；不返回标题、备注、链接。
  select coalesce(jsonb_agg(jsonb_build_object(
    'starts_at', row_data -> 'starts_at',
    'ends_at', row_data -> 'ends_at',
    'all_day', row_data -> 'all_day',
    'all_day_start_date', row_data -> 'all_day_start_date',
    'all_day_end_date_exclusive', row_data -> 'all_day_end_date_exclusive'
  ) order by row_data ->> 'id'), '[]'::jsonb)
  into other_busy
  from jsonb_array_elements(other_rows) as row_data;

  select coalesce(jsonb_agg(jsonb_build_object(
    'frequency', row_data -> 'frequency',
    'weekdays', row_data -> 'weekdays',
    'first_date', row_data -> 'first_date',
    'end_date', row_data -> 'end_date',
    'time_zone_id', row_data -> 'time_zone_id',
    'all_day', row_data -> 'all_day',
    'start_minutes_of_day', row_data -> 'start_minutes_of_day',
    'duration_minutes', row_data -> 'duration_minutes',
    'day_span', row_data -> 'day_span',
    'shift_days', row_data -> 'shift_days'
  ) order by row_data ->> 'id'), '[]'::jsonb)
  into other_rule_busy
  from jsonb_array_elements(other_rules) as row_data;

  return metadata || jsonb_build_object(
    'schedule_access', schedule_access,
    'lighting_schedules', lighting_schedules,
    'lighting_plan_rules', lighting_rules,
    'other_busy_windows', other_busy,
    'other_rule_busy_windows', other_rule_busy
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_schedules_snapshot(
  text, timestamptz, timestamptz, bigint
) from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_schedules_snapshot(
  text, timestamptz, timestamptz, bigint
) to service_role;

comment on function public.read_national_focus_mcp_schedules_snapshot(
  text, timestamptz, timestamptz, bigint
) is
  'MCP schedule read for Lighting Plan management: returns full lighting-plan schedules and rules; with lighting_plans_busy only anonymized busy windows (start/end/all-day) for other schedules and window shapes for other rules, with lighting_plans_full_read full read-only rows. Requires a non-none schedule_access (PT432 otherwise). service_role only.';

-- ---------------------------------------------------------------------------
-- R6：受限失败回顾写回（仅 shared_explanation / failure_reason / reviewed_at）
-- ---------------------------------------------------------------------------
create or replace function public.write_national_focus_mcp_failure_review(
  p_token_hash text,
  p_expected_revision bigint,
  p_updates jsonb,
  p_tool_name text,
  p_summary text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  grant_id uuid;
  grant_label text;
  owner_id uuid;
  s public.cloud_business_snapshots;
  saved public.cloud_business_snapshots;
  old_failures jsonb;
  new_failures jsonb;
  next_payload jsonb;
  next_row_count integer;
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, 'national_focus:readwrite');
  grant_id := (grant_info ->> 'grant_id')::uuid;
  grant_label := grant_info ->> 'label';
  owner_id := (grant_info ->> 'user_id')::uuid;

  if p_expected_revision is null or p_expected_revision < 1
    or p_updates is null or jsonb_typeof(p_updates) <> 'array'
    or jsonb_array_length(p_updates) < 1 or jsonb_array_length(p_updates) > 200
    or btrim(coalesce(p_tool_name, '')) = ''
    or btrim(coalesce(p_summary, '')) = '' then
    raise exception 'invalid mcp failure review payload' using errcode = '22023';
  end if;

  -- 每条 update 必须恰是 {id, shared_explanation, failure_reason, reviewed_at}
  -- 四键完整三元组：缺失与显式 null 必须可区分，因此不允许省略任一可空键。
  if exists (
    select 1
    from jsonb_array_elements(p_updates) as upd
    where jsonb_typeof(upd) <> 'object'
      or (select count(*) from jsonb_object_keys(upd)) <> 4
      or not (upd ?& array['id', 'shared_explanation', 'failure_reason', 'reviewed_at'])
      or jsonb_typeof(upd -> 'id') <> 'string'
      or btrim(upd ->> 'id') = ''
      or jsonb_typeof(upd -> 'shared_explanation') not in ('string', 'null')
      or jsonb_typeof(upd -> 'failure_reason') not in ('string', 'null')
      or jsonb_typeof(upd -> 'reviewed_at') not in ('number', 'null')
      or (
        jsonb_typeof(upd -> 'shared_explanation') = 'string'
        and (
          btrim(upd ->> 'shared_explanation') = ''
          or char_length(upd ->> 'shared_explanation') > 500
        )
      )
      or (
        jsonb_typeof(upd -> 'failure_reason') = 'string'
        and (
          btrim(upd ->> 'failure_reason') = ''
          or char_length(upd ->> 'failure_reason') > 500
        )
      )
      or (
        jsonb_typeof(upd -> 'reviewed_at') = 'number'
        and (upd ->> 'reviewed_at')::numeric < 0
      )
  ) then
    raise exception 'invalid mcp failure review row' using errcode = '22023';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_updates) as upd
    group by upd ->> 'id'
    having count(*) > 1
  ) then
    raise exception 'duplicate failure review id' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(owner_id::text, 0));

  select * into s
  from public.cloud_business_snapshots
  where user_id = owner_id
  for update;
  if not found then
    raise exception 'snapshot not found' using errcode = '22023';
  end if;
  if s.revision <> p_expected_revision then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;
  if s.payload ->> 'schemaVersion' is distinct from '7'
    or jsonb_typeof(s.payload -> 'tables') is distinct from 'object'
    or s.payload ->> 'userId' is distinct from owner_id::text then
    raise exception 'snapshot version does not support mcp write' using errcode = 'PT426';
  end if;

  old_failures := coalesce(
    s.payload -> 'tables' -> 'local_national_focus_failures', '[]'::jsonb);

  -- 每个目标 id 必须指向当前快照里的既有失败行；不存在即整体拒绝，
  -- 不创建新行、也不猜测 batch。
  if exists (
    select 1
    from jsonb_array_elements(p_updates) as upd
    where not exists (
      select 1
      from jsonb_array_elements(old_failures) as f
      where f ->> 'id' = upd ->> 'id'
    )
  ) then
    raise exception 'failure record not found' using errcode = '22023';
  end if;

  -- 只重写那三个字段；tree_snapshot、cause、batch_id、card_id、
  -- checkpoint_at、review_disposition 等其余键保持原样。
  select coalesce(
    jsonb_agg(
      case
        when upd.id is not null then
          f.value || jsonb_build_object(
            'shared_explanation', upd.shared_explanation,
            'failure_reason', upd.failure_reason,
            'reviewed_at', upd.reviewed_at
          )
        else f.value
      end
      order by f.ord
    ),
    '[]'::jsonb
  )
  into new_failures
  from jsonb_array_elements(old_failures) with ordinality as f(value, ord)
  left join (
    select
      (value ->> 'id') as id,
      (value -> 'shared_explanation') as shared_explanation,
      (value -> 'failure_reason') as failure_reason,
      (value -> 'reviewed_at') as reviewed_at
    from jsonb_array_elements(p_updates)
  ) as upd on upd.id = f.value ->> 'id';

  if new_failures = old_failures then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'available',
      'revision', s.revision,
      'no_op', true,
      'updated_count', 0,
      'source_device', jsonb_build_object('id', s.device_id, 'name', s.device_name),
      'uploaded_at', s.uploaded_at,
      'data_updated_at', s.data_updated_at,
      'freshness', 'latest_manual_upload'
    );
  end if;

  next_payload := jsonb_set(
    s.payload,
    '{tables,local_national_focus_failures}',
    new_failures
  );

  select coalesce(sum(jsonb_array_length(t.value)), 0)::integer
  into next_row_count
  from jsonb_each(next_payload -> 'tables') as t;

  update public.cloud_business_snapshots
  set revision = s.revision + 1,
      payload = next_payload,
      device_id = 'mcp:' || grant_id::text,
      device_name = left(grant_label || '（MCP）', 120),
      device_manufacturer = null,
      device_model = null,
      data_updated_at = now(),
      uploaded_at = now(),
      row_count = next_row_count
  where user_id = owner_id
  returning * into saved;

  insert into public.cloud_business_snapshot_history (
    user_id, revision, payload, device_id, device_name,
    device_manufacturer, device_model, data_updated_at, uploaded_at,
    row_count, request_id
  ) values (
    saved.user_id, saved.revision, saved.payload, saved.device_id,
    saved.device_name, saved.device_manufacturer, saved.device_model,
    saved.data_updated_at, saved.uploaded_at, saved.row_count, null
  );

  delete from public.cloud_business_snapshot_history as stale
  where stale.user_id = owner_id
    and stale.revision not in (
      select retained.revision
      from public.cloud_business_snapshot_history as retained
      where retained.user_id = owner_id
      order by retained.revision desc
      limit 15
    );

  perform public.record_national_focus_mcp_audit(
    p_token_hash, p_tool_name, 'write', p_summary, saved.revision
  );

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'revision', saved.revision,
    'no_op', false,
    'updated_count', jsonb_array_length(p_updates),
    'source_device', jsonb_build_object('id', saved.device_id, 'name', saved.device_name),
    'uploaded_at', saved.uploaded_at,
    'data_updated_at', saved.data_updated_at,
    'freshness', 'latest_manual_upload'
  );
end;
$$;

revoke all on function public.write_national_focus_mcp_failure_review(
  text, bigint, jsonb, text, text
) from public, anon, authenticated;
grant execute on function public.write_national_focus_mcp_failure_review(
  text, bigint, jsonb, text, text
) to service_role;

comment on function public.write_national_focus_mcp_schedules(
  text, bigint, jsonb, jsonb, text, text
) is
  'Constrained MCP Lighting Plan schedule write: requires readwrite scope and a non-none schedule_access; takes the complete desired set of lighting-plan instances and rules only, merges them over byte-preserved non-lighting rows under expected_revision CAS, refuses converting a non-lighting row into a lighting plan, preserves national_focus_card_id/task_id exclusivity, backs up history and audit-logs. service_role only.';

comment on function public.write_national_focus_mcp_failure_review(
  text, bigint, jsonb, text, text
) is
  'Constrained MCP collaborative failure review: updates only shared_explanation, failure_reason and reviewed_at on existing local_national_focus_failures rows by id under expected_revision CAS; frozen tree_snapshot, cause, streaks, successful_days, lit state and deletion stay App-only. service_role only.';-- ---------------------------------------------------------------------------
-- R4：来源标签消除中圆点（历史迁移不改写；这里就地替换现行函数定义）
-- ---------------------------------------------------------------------------
create or replace function public.write_national_focus_mcp_snapshot(
  p_token_hash text,
  p_expected_revision bigint,
  p_cards jsonb,
  p_groups jsonb,
  p_strengthening_levels jsonb,
  p_tool_name text,
  p_summary text,
  p_card_edits jsonb default null
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  grant_id uuid;
  grant_label text;
  owner_id uuid;
  s public.cloud_business_snapshots;
  saved public.cloud_business_snapshots;
  next_payload jsonb;
  next_row_count integer;
  old_card jsonb;
  new_card jsonb;
  old_in_tree boolean;
  new_in_tree boolean;
  violation_count integer;
  existing_edits jsonb;
  merged_edits jsonb;
  created_ids text[];
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, 'national_focus:readwrite');
  grant_id := (grant_info ->> 'grant_id')::uuid;
  grant_label := grant_info ->> 'label';
  owner_id := (grant_info ->> 'user_id')::uuid;

  if p_expected_revision is null or p_expected_revision < 1
    or p_cards is null or jsonb_typeof(p_cards) <> 'array'
    or p_groups is null or jsonb_typeof(p_groups) <> 'array'
    or p_strengthening_levels is null or jsonb_typeof(p_strengthening_levels) <> 'array'
    or btrim(coalesce(p_tool_name, '')) = ''
    or btrim(coalesce(p_summary, '')) = '' then
    raise exception 'invalid mcp write payload' using errcode = '22023';
  end if;
  if p_card_edits is not null and jsonb_typeof(p_card_edits) <> 'array' then
    raise exception 'invalid mcp card edit payload' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(owner_id::text, 0));

  select * into s
  from public.cloud_business_snapshots
  where user_id = owner_id
  for update;

  if not found then
    raise exception 'snapshot not found' using errcode = '22023';
  end if;

  if s.revision <> p_expected_revision then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;

  if s.payload ->> 'schemaVersion' is distinct from '7'
    or jsonb_typeof(s.payload -> 'tables') is distinct from 'object'
    or s.payload ->> 'userId' is distinct from owner_id::text then
    raise exception 'snapshot version does not support mcp write' using errcode = 'PT426';
  end if;

  -- 无变更写入不消耗 revision：这一条比"允许空写"更重要，因为 MCP 客户端会
  -- 在读取后重放同一份内容做校验，若每次都递增 revision，另一端的 CAS 会持续
  -- 失败并且 revision 会被无意义地推高。
  if p_cards = coalesce(s.payload -> 'tables' -> 'local_national_focus_cards', '[]'::jsonb)
    and p_groups = coalesce(s.payload -> 'tables' -> 'local_national_focus_groups', '[]'::jsonb)
    and p_strengthening_levels = coalesce(
      s.payload -> 'tables' -> 'local_national_focus_strengthening_levels', '[]'::jsonb)
    and (p_card_edits is null or p_card_edits = '[]'::jsonb) then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'available',
      'revision', s.revision,
      'no_op', true,
      'source_device', jsonb_build_object(
        'id', s.device_id, 'name', s.device_name),
      'uploaded_at', s.uploaded_at,
      'data_updated_at', s.data_updated_at,
      'freshness', 'latest_manual_upload'
    );
  end if;

  -- Ownership and basic row checks for cards (v6: the group link columns are
  -- mandatory on every card row).
  if exists (
    select 1 from jsonb_array_elements(p_cards) row_data
    where jsonb_typeof(row_data) <> 'object'
      or row_data ->> 'user_id' is distinct from owner_id::text
      or btrim(coalesce(row_data ->> 'id', '')) = ''
      or btrim(coalesce(row_data ->> 'name', '')) = ''
      or btrim(coalesce(row_data ->> 'action', '')) = ''
      or not jsonb_exists(row_data, 'group_id')
      or not jsonb_exists(row_data, 'parent_group_id')
      or not jsonb_exists(row_data, 'cascade_source_group_id')
      or not public.cloud_snapshot_optional_text(row_data -> 'group_id')
      or not public.cloud_snapshot_optional_text(row_data -> 'parent_group_id')
      or not public.cloud_snapshot_optional_text(row_data -> 'cascade_source_group_id')
  ) then
    -- 具体消息与 v5 一致，调用方按错误码处理；这里只需区分"行形状不对"。
    raise exception 'invalid mcp card row' using errcode = '22023';
  end if;

  -- 本次批次新建的卡：这些卡允许已经挂在树上或组里（temp_id 单批语义），
  -- 但仍必须从零开始：熄灭、无归因、无软删除、不计入任何统计。
  select coalesce(array_agg(n.value ->> 'id'), array[]::text[])
  into created_ids
  from jsonb_array_elements(p_cards) as n
  where not exists (
    select 1
    from jsonb_array_elements(
      coalesce(s.payload -> 'tables' -> 'local_national_focus_cards', '[]'::jsonb)
    ) as old_c
    where old_c.value ->> 'id' = n.value ->> 'id'
  );

  if exists (
    select 1
    from jsonb_array_elements(p_cards) as n
    where (n.value ->> 'id') = any (created_ids)
      and (
        (n.value ->> 'state') <> 'extinguished'
        or coalesce((n.value ->> 'successful_days')::integer, -1) <> 0
        or coalesce((n.value ->> 'current_consecutive_days')::integer, -1) <> 0
        or coalesce((n.value ->> 'best_consecutive_days')::integer, -1) <> 0
        or coalesce(n.value ->> 'maintenance_cycle_started', '') not in ('0', 'false')
        or (n.value ->> 'deleted_at') is not null
        or (n.value ->> 'cascade_source_card_id') is not null
        or (n.value ->> 'cascade_source_group_id') is not null
      )
  ) then
    raise exception 'new mcp card violates initial invariants' using errcode = '42501';
  end if;

  -- Hard invariant: existing cards cannot be hard-deleted or have runtime
  -- progress / streaks / lit status / cascade attribution forged. New cards in
  -- this batch are exempt from the "must still be in the library" shape only.
  for old_card in
    select value from jsonb_array_elements(s.payload -> 'tables' -> 'local_national_focus_cards')
  loop
    select value into new_card
    from jsonb_array_elements(p_cards)
    where value ->> 'id' = old_card ->> 'id'
    limit 1;

    if not found then
      raise exception 'mcp cannot hard delete existing card' using errcode = '42501';
    end if;

    if (new_card -> 'successful_days') is distinct from (old_card -> 'successful_days')
      or (new_card -> 'current_consecutive_days') is distinct from (old_card -> 'current_consecutive_days')
      or (new_card -> 'best_consecutive_days') is distinct from (old_card -> 'best_consecutive_days')
      or (new_card -> 'maintenance_cycle_started') is distinct from (old_card -> 'maintenance_cycle_started')
      or (new_card -> 'failure_reason') is distinct from (old_card -> 'failure_reason')
      or (new_card -> 'cascade_source_card_id') is distinct from (old_card -> 'cascade_source_card_id')
      or (new_card -> 'cascade_source_group_id') is distinct from (old_card -> 'cascade_source_group_id')
      or (new_card -> 'cascade_prior_state') is distinct from (old_card -> 'cascade_prior_state')
      or (new_card -> 'created_at') is distinct from (old_card -> 'created_at') then
      raise exception 'mcp cannot alter card runtime records' using errcode = '42501';
    end if;

    old_in_tree := coalesce(old_card ->> 'is_in_tree', '') in ('1', 'true');
    new_in_tree := coalesce(new_card ->> 'is_in_tree', '') in ('1', 'true');

    if (new_card ->> 'state') is distinct from (old_card ->> 'state') then
      if not (
        old_in_tree
        and not new_in_tree
        and (old_card ->> 'state') in ('lit', 'pending_today_confirmation')
        and (new_card ->> 'state') = 'pending_today_confirmation'
      ) then
        raise exception 'mcp cannot alter card lighting state' using errcode = '42501';
      end if;
    end if;
  end loop;

  next_payload := jsonb_set(
    jsonb_set(
      jsonb_set(
        s.payload,
        '{tables,local_national_focus_cards}',
        p_cards
      ),
      '{tables,local_national_focus_groups}',
      p_groups
    ),
    '{tables,local_national_focus_strengthening_levels}',
    p_strengthening_levels
  );

  -- 卡片编辑历史合并：新记录逐行校验后追加，再按单卡最近 50 条裁剪。
  -- source 强制为 'mcp'：客户端不能把一次外部写入伪装成 App 内编辑。
  if p_card_edits is not null and jsonb_array_length(p_card_edits) > 0 then
    if exists (
      select 1
      from jsonb_array_elements(p_card_edits) as edit
      where jsonb_typeof(edit) <> 'object'
        or edit ->> 'user_id' is distinct from owner_id::text
        or btrim(coalesce(edit ->> 'id', '')) = ''
        or btrim(coalesce(edit ->> 'card_id', '')) = ''
        or (edit ->> 'operation') not in (
          'create_card', 'edit_card', 'rename_card',
          'edit_strengthening_level', 'select_strengthening_level'
        )
        or jsonb_typeof(edit -> 'edited_at') is distinct from 'number'
        or not exists (
          select 1
          from jsonb_array_elements(p_cards) as card
          where card ->> 'id' = edit ->> 'card_id'
        )
    ) then
      raise exception 'invalid mcp card edit row' using errcode = '22023';
    end if;

    existing_edits := coalesce(
      s.payload -> 'tables' -> 'local_national_focus_card_edits', '[]'::jsonb);

    with appended as (
      select coalesce(
        (edit ->> 'id'),
        md5(edit::text)
      ) as edit_id, edit
      from jsonb_array_elements(existing_edits) as edit
      union all
      select
        coalesce(
          (edit ->> 'id'),
          md5(edit::text)
        ) as edit_id,
        jsonb_set(edit, '{source}', '"mcp"'::jsonb)
      from jsonb_array_elements(p_card_edits) as edit
    ),
    ranked as (
      select
        edit,
        edit_id,
        row_number() over (
          partition by edit ->> 'card_id'
          order by (edit ->> 'edited_at')::numeric desc, edit_id desc
        ) as position
      from appended
    )
    select coalesce(jsonb_agg(edit order by position), '[]'::jsonb)
    into merged_edits
    from ranked
    where position <= 50;

    next_payload := jsonb_set(
      next_payload,
      '{tables,local_national_focus_card_edits}',
      merged_edits
    );
  end if;

  select coalesce(sum(jsonb_array_length(t.value)), 0)::integer
  into next_row_count
  from jsonb_each(next_payload -> 'tables') as t;

  update public.cloud_business_snapshots
  set revision = s.revision + 1,
      payload = next_payload,
      device_id = 'mcp:' || grant_id::text,
      device_name = left(grant_label || '（MCP）', 120),
      device_manufacturer = null,
      device_model = null,
      data_updated_at = now(),
      uploaded_at = now(),
      row_count = next_row_count
  where user_id = owner_id
  returning * into saved;

  insert into public.cloud_business_snapshot_history (
    user_id, revision, payload, device_id, device_name,
    device_manufacturer, device_model, data_updated_at, uploaded_at,
    row_count, request_id
  ) values (
    saved.user_id, saved.revision, saved.payload, saved.device_id,
    saved.device_name, saved.device_manufacturer, saved.device_model,
    saved.data_updated_at, saved.uploaded_at, saved.row_count, null
  );

  delete from public.cloud_business_snapshot_history as stale
  where stale.user_id = owner_id
    and stale.revision not in (
      select retained.revision
      from public.cloud_business_snapshot_history as retained
      where retained.user_id = owner_id
      order by retained.revision desc
      limit 15
    );

  perform public.record_national_focus_mcp_audit(
    p_token_hash, p_tool_name, 'write', p_summary, saved.revision
  );

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'revision', saved.revision,
    'no_op', false,
    'created_card_ids', to_jsonb(created_ids),
    'source_device', jsonb_build_object('id', saved.device_id, 'name', saved.device_name),
    'uploaded_at', saved.uploaded_at,
    'data_updated_at', saved.data_updated_at,
    'freshness', 'latest_manual_upload'
  );
end;
$$;

revoke all on function
  public.verify_national_focus_mcp_grant(text, text, boolean),
  public.read_national_focus_mcp_metadata(text, bigint, text, boolean),
  public.read_national_focus_mcp_snapshot(text, bigint),
  public.read_national_focus_mcp_card_edits_snapshot(
    text, text, timestamptz, timestamptz, integer, text, bigint),
  public.read_national_focus_mcp_history_snapshot(text, bigint),
  public.record_national_focus_mcp_audit(text, text, text, text, bigint),
  public.write_national_focus_mcp_snapshot(
    text, bigint, jsonb, jsonb, jsonb, text, text, jsonb)
  from public, anon, authenticated;

grant execute on function
  public.verify_national_focus_mcp_grant(text, text, boolean),
  public.read_national_focus_mcp_metadata(text, bigint, text, boolean),
  public.read_national_focus_mcp_snapshot(text, bigint),
  public.read_national_focus_mcp_card_edits_snapshot(
    text, text, timestamptz, timestamptz, integer, text, bigint),
  public.read_national_focus_mcp_history_snapshot(text, bigint),
  public.record_national_focus_mcp_audit(text, text, text, text, bigint),
  public.write_national_focus_mcp_snapshot(
    text, bigint, jsonb, jsonb, jsonb, text, text, jsonb)
  to service_role;

-- ---------------------------------------------------------------------------
-- R5/R4：metadata 读入口增加 schedule_access（每次请求实时读取）
-- ---------------------------------------------------------------------------
create or replace function public.read_national_focus_mcp_metadata(
  p_token_hash text,
  p_expected_revision bigint default null,
  p_required_scope text default 'national_focus:read',
  p_via_query boolean default false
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
  schedule_access text;
  snapshot public.cloud_business_snapshots;
  version text;
begin
  grant_info := public.verify_national_focus_mcp_grant(
    p_token_hash, p_required_scope, p_via_query
  );
  owner_id := (grant_info ->> 'user_id')::uuid;
  memory_access := coalesce(grant_info ->> 'memory_access', 'none');
  schedule_access := coalesce(grant_info ->> 'schedule_access', 'none');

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
      'memory_access', memory_access,
      'schedule_access', schedule_access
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
      );
    end if;
  end if;

  version := snapshot.payload ->> 'schemaVersion';
  if version not in ('1', '2', '3', '4', '5', '6', '7') then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'unsupported_snapshot',
      'revision', snapshot.revision,
      'source_device', jsonb_build_object(
        'id', snapshot.device_id, 'name', snapshot.device_name),
      'uploaded_at', snapshot.uploaded_at,
      'data_updated_at', snapshot.data_updated_at,
      'freshness', 'latest_manual_upload',
      'memory_access', memory_access,
      'schedule_access', schedule_access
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
      );
    end if;
  end if;

  if version in ('4', '5', '6', '7') then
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
      );
    end if;
  end if;

  if version in ('5', '6', '7') then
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
      );
    end if;
  end if;

  if version = '6' or version = '7' then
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
      );
    end if;
  end if;

  -- v7：随手记与国策点亮日志同样整表随快照同步；缺表时读取侧降级为
  -- unsupported，而不是把它们当成"没有记录"。
  if version = '7' then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_quick_notes')
        is distinct from 'array'
      or jsonb_typeof(
        snapshot.payload -> 'tables' -> 'local_national_focus_lighting_logs')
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
        'memory_access', memory_access,
      'schedule_access', schedule_access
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
    'memory_access', memory_access,
      'schedule_access', schedule_access
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_metadata(
  text, bigint, text, boolean
) from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_metadata(
  text, bigint, text, boolean
) to service_role;
