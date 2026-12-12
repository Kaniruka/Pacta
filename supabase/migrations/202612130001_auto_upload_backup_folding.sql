-- v0.7 / T07：自动上传的服务端历史备份折叠（ADR 0013 / R3）。
--
-- 历史表新增 source：manual（手动上传）、mcp（MCP 写入）、auto（自动上传）。
-- 手动与 MCP 写入始终各占独立槽位；自动上传在 30 分钟窗口内原地改写最新
-- 的自动槽位（revision 前进，旧自动版本不再单独保留），因此高频编辑不会
-- 把跨日备份挤出 15 份上限。
--
-- 写入口升级为 11 参数：末尾新增 p_source（默认 manual）。旧 10 参数签名
-- 直接下线，避免 PostgREST 在两个重载之间产生歧义。MCP 写函数不改签名，
-- 其历史行由触发器按 device_id 的 `mcp:` 前缀标注为 mcp；显式 source 的
-- 插入不受影响。
--
-- 重试去重语义不变：命中请求台账时直接返回当初写入的版本，不重复落档。
-- 若该版本已被后续自动折叠覆盖，按 PT425（备份已不在保留范围）处理。

alter table public.cloud_business_snapshot_history
  add column if not exists source text not null default 'manual';

alter table public.cloud_business_snapshot_history
  drop constraint if exists cloud_business_snapshot_history_source;
alter table public.cloud_business_snapshot_history
  add constraint cloud_business_snapshot_history_source
  check (source in ('manual', 'mcp', 'auto'));

comment on column public.cloud_business_snapshot_history.source is
  'manual = client manual upload; mcp = MCP write; auto = folded automatic upload (ADR 0013).';

create or replace function public.classify_cloud_snapshot_history_source()
returns trigger
language plpgsql
set search_path = public, pg_catalog
as $$
begin
  -- MCP 写函数保持原签名，历史插入不带 source；设备标识前缀是它唯一的
  -- 来源特征。显式写入的 manual/auto 不会被改写。
  if new.source = 'manual' and new.device_id like 'mcp:%' then
    new.source := 'mcp';
  end if;
  return new;
end;
$$;

drop trigger if exists cloud_snapshot_history_source
  on public.cloud_business_snapshot_history;
create trigger cloud_snapshot_history_source
  before insert or update on public.cloud_business_snapshot_history
  for each row execute function public.classify_cloud_snapshot_history_source();

revoke all on function public.classify_cloud_snapshot_history_source()
  from public, anon, authenticated;

drop function if exists public.save_cloud_business_snapshot(
  bigint, jsonb, text, text, timestamptz, integer, text, text, text, text
);

create or replace function public.save_cloud_business_snapshot(
  p_expected_revision bigint,
  p_payload jsonb,
  p_device_id text,
  p_device_name text,
  p_data_updated_at timestamptz,
  p_row_count integer,
  p_expected_legacy_token text default null,
  p_device_manufacturer text default null,
  p_device_model text default null,
  p_request_id text default null,
  p_source text default 'manual'
)
returns public.cloud_business_snapshots
language plpgsql
security definer
set search_path = public, pg_catalog
-- 整份 v6 载荷要校验 11 MB 级 jsonb 并写快照与 15 份历史；authenticated 角色
-- 默认 8 秒语句超时会把大快照上传判成 57014。该函数自身限时，放行到 60 秒。
set statement_timeout = '60s'
as $$
declare
  saved public.cloud_business_snapshots;
  owner_id uuid := auth.uid();
  current_revision bigint;
  current_legacy_records jsonb;
  current_legacy_token text;
  legacy_row_count bigint;
  handled_request public.cloud_business_snapshot_upload_requests;
  payload_fingerprint text := md5(p_payload::text);
begin
  if owner_id is null then
    raise exception 'authenticated user required' using errcode = '42501';
  end if;
  if not public.current_user_is_active() then
    raise exception 'suspended user cannot upload business data'
      using errcode = '42501';
  end if;
  if p_expected_revision is null or p_expected_revision < 0
    or p_payload is null
    or jsonb_typeof(p_payload) <> 'object'
    or p_payload ->> 'userId' is distinct from owner_id::text
    or jsonb_typeof(p_payload -> 'tables') is distinct from 'object'
    or p_device_id is null or btrim(p_device_id) = ''
    or p_device_name is null or btrim(p_device_name) = ''
    or p_data_updated_at is null
    or p_row_count is null or p_row_count < 0
    or (p_device_manufacturer is not null and btrim(p_device_manufacturer) = '')
    or (p_device_model is not null and btrim(p_device_model) = '')
    or (p_request_id is not null
      and (btrim(p_request_id) = '' or length(p_request_id) > 200))
    or p_source is null
    or p_source not in ('manual', 'auto') then
    raise exception 'invalid cloud business snapshot' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(owner_id::text, 0));

  if p_request_id is not null then
    select * into handled_request
    from public.cloud_business_snapshot_upload_requests as request
    where request.user_id = owner_id
      and request.request_id = p_request_id;
    if found then
      if handled_request.payload_fingerprint <> payload_fingerprint then
        raise exception 'upload request id was reused with different data'
          using errcode = 'PT422';
      end if;
      select
        history.user_id, history.revision, history.payload, history.device_id,
        history.device_name, history.data_updated_at, history.uploaded_at,
        history.row_count, history.device_manufacturer, history.device_model
      into saved
      from public.cloud_business_snapshot_history as history
      where history.user_id = owner_id
        and history.revision = handled_request.revision;
      if found then
        return saved;
      end if;
      raise exception 'upload request was already handled but its backup is no longer retained'
        using errcode = 'PT425';
    end if;
  end if;

  -- 版本判定放在请求台账之后：升级前已经写入的旧版本请求，重试时仍按原
  -- 请求身份读取它产生的版本（只读返回）。
  if p_payload ->> 'schemaVersion' is distinct from '7' then
    if p_payload ->> 'schemaVersion' in ('1', '2', '3', '4', '5', '6') then
      raise exception 'snapshot schema version % is outdated; upgrade before uploading',
        p_payload ->> 'schemaVersion'
        using errcode = 'PT426';
    end if;
    raise exception 'invalid cloud business snapshot' using errcode = '22023';
  end if;

  -- 表集合必须精确等于 22 张：多一张（旧客户端把已删除的表带回来）或少一张
  -- （升级后的客户端仍按旧版本发送）都会让投影端出现缺键或脏键，因此整体拒绝。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_card_edits')
    is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: national focus card edit history is missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  -- v7：随手记与国策点亮日志整表随快照同步。缺表就分不清"没有记录"与
  -- "这一端没带表"，与其它严格表一样整体拒绝。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_quick_notes')
    is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: quick notes are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_lighting_logs')
    is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: national focus lighting logs are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if (select count(*) from jsonb_object_keys(p_payload -> 'tables')) <> 22 then
    raise exception 'snapshot payload version 7 is incomplete: business table set is not the current 22 tables; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  if jsonb_typeof(p_payload -> 'tables' -> 'local_schedules') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: owned schedules are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if jsonb_typeof(p_payload -> 'tables' -> 'focus_appointments') = 'array'
    and exists (
      select 1
      from jsonb_array_elements(p_payload -> 'tables' -> 'focus_appointments') as appointment
      where jsonb_typeof(appointment) = 'object'
        and not jsonb_exists(appointment, 'preparation_seconds')
    ) then
    raise exception 'snapshot payload version 7 is incomplete: appointment preparation duration is missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 07：目标置顶与手动排序位。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_goals') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: goal pin fields are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_payload -> 'tables' -> 'local_goals') as goal
    where (
      jsonb_typeof(goal) = 'object'
      and goal ?& array[
        'user_id', 'id', 'title', 'description', 'classification',
        'created_at', 'updated_at', 'deleted_at', 'is_pinned', 'sort_order'
      ]
      and public.cloud_snapshot_only_keys(goal, array[
        'user_id', 'id', 'title', 'description', 'classification',
        'created_at', 'updated_at', 'deleted_at', 'is_pinned', 'sort_order'
      ])
      and jsonb_typeof(goal -> 'user_id') = 'string'
      and goal ->> 'user_id' = owner_id::text
      and jsonb_typeof(goal -> 'id') = 'string'
      and btrim(goal ->> 'id') <> ''
      and jsonb_typeof(goal -> 'title') = 'string'
      and jsonb_typeof(goal -> 'description') = 'string'
      and jsonb_typeof(goal -> 'classification') = 'string'
      and (goal ->> 'classification') in ('elite', 'regular')
      and public.cloud_snapshot_integer_between(goal -> 'is_pinned', 0, 1)
      and (
        jsonb_typeof(goal -> 'sort_order') = 'null'
        or public.cloud_snapshot_integer_between(
          goal -> 'sort_order', 0, 2147483647)
      )
      and jsonb_typeof(goal -> 'created_at') = 'number'
      and jsonb_typeof(goal -> 'updated_at') = 'number'
      and jsonb_typeof(goal -> 'deleted_at') in ('number', 'null')
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: goal pin fields are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v7：任务分类与目标一样只允许 elite / regular。客户端导入时已把旧 both
  -- 归一为 regular；服务端若放行其它取值，读取端会在本地库里得到无法渲染
  -- 的分类。因此与目标校验同一组取值。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_tasks') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: task classification is missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_payload -> 'tables' -> 'local_tasks') as task
    where (
      jsonb_typeof(task) = 'object'
      and jsonb_typeof(task -> 'classification') = 'string'
      and (task ->> 'classification') in ('elite', 'regular')
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: task classification is malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 11：失败记录的回顾标记。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_failures') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: failure review state is missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_failures') as failure
    where (
      jsonb_typeof(failure) = 'object'
      and jsonb_exists(failure, 'reviewed_at')
      and jsonb_typeof(failure -> 'reviewed_at') in ('number', 'null')
      and jsonb_typeof(failure -> 'user_id') = 'string'
      and failure ->> 'user_id' = owner_id::text
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: failure review state is malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v4：国策卡自定义图标键。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_cards') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: national focus card icon keys are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v5：卡片的组链接三列。
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_cards') as card
    where (
      jsonb_typeof(card) = 'object'
      and jsonb_exists(card, 'icon_key')
      and public.cloud_snapshot_optional_text(card -> 'icon_key')
      and jsonb_exists(card, 'group_id')
      and jsonb_exists(card, 'parent_group_id')
      and jsonb_exists(card, 'cascade_source_group_id')
      and public.cloud_snapshot_optional_text(card -> 'group_id')
      and public.cloud_snapshot_optional_text(card -> 'parent_group_id')
      and public.cloud_snapshot_optional_text(card -> 'cascade_source_group_id')
      and jsonb_typeof(card -> 'user_id') = 'string'
      and card ->> 'user_id' = owner_id::text
      and (
        jsonb_typeof(card -> 'group_id') = 'null'
        or (
          coalesce(card ->> 'is_in_tree', '') in ('1', 'true')
          and jsonb_typeof(card -> 'parent_id') = 'null'
          and jsonb_typeof(card -> 'parent_group_id') = 'null'
        )
      )
      and not (
        jsonb_typeof(card -> 'parent_id') = 'string'
        and jsonb_typeof(card -> 'parent_group_id') = 'string'
      )
      and not (
        jsonb_typeof(card -> 'cascade_source_card_id') = 'string'
        and jsonb_typeof(card -> 'cascade_source_group_id') = 'string'
      )
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: national focus card group links are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v5：国策组整表。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_groups') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: national focus groups are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_groups') as focus_group
    where (
      jsonb_typeof(focus_group) = 'object'
      and focus_group ?& array[
        'user_id', 'id', 'name', 'icon_key', 'parent_card_id',
        'parent_group_id', 'allowed_failures', 'created_at', 'updated_at'
      ]
      and public.cloud_snapshot_only_keys(focus_group, array[
        'user_id', 'id', 'name', 'icon_key', 'parent_card_id',
        'parent_group_id', 'allowed_failures', 'created_at', 'updated_at'
      ])
      and jsonb_typeof(focus_group -> 'user_id') = 'string'
      and focus_group ->> 'user_id' = owner_id::text
      and jsonb_typeof(focus_group -> 'id') = 'string'
      and btrim(focus_group ->> 'id') <> ''
      and jsonb_typeof(focus_group -> 'name') = 'string'
      and btrim(focus_group ->> 'name') <> ''
      and public.cloud_snapshot_optional_text(focus_group -> 'icon_key')
      and public.cloud_snapshot_optional_text(focus_group -> 'parent_card_id')
      and public.cloud_snapshot_optional_text(focus_group -> 'parent_group_id')
      and not (
        jsonb_typeof(focus_group -> 'parent_card_id') = 'string'
        and jsonb_typeof(focus_group -> 'parent_group_id') = 'string'
      )
      and public.cloud_snapshot_integer_between(
        focus_group -> 'allowed_failures', 0, 2147483647)
      and jsonb_typeof(focus_group -> 'created_at') = 'number'
      and jsonb_typeof(focus_group -> 'updated_at') = 'number'
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: national focus groups are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v5：失败记录的树快照必须是 {"cards": [...], "groups": [...]} 的 JSON 文本。
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_failures') as failure
    where (
      jsonb_typeof(failure) = 'object'
      and public.cloud_snapshot_tree_snapshot(failure -> 'tree_snapshot')
      and jsonb_typeof(failure -> 'user_id') = 'string'
      and failure ->> 'user_id' = owner_id::text
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: national focus failure tree snapshots are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v6：卡片编辑历史。每行严格十一列，未知字段整体拒绝；operation 与 source 是
  -- 有限集合，两个 JSON 列必须是合法 JSON 文本，历史指向的卡必须存在于同一份
  -- 载荷里（导入删除一半的快照会让界面读到悬空历史）。
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_card_edits') as edit
    where (
      jsonb_typeof(edit) = 'object'
      and edit ?& array[
        'user_id', 'id', 'card_id', 'edited_at', 'source', 'operation',
        'name', 'action', 'exception_notes', 'active_strengthening_level',
        'strengthening_levels_json', 'changed_fields_json'
      ]
      and public.cloud_snapshot_only_keys(edit, array[
        'user_id', 'id', 'card_id', 'edited_at', 'source', 'operation',
        'name', 'action', 'exception_notes', 'active_strengthening_level',
        'strengthening_levels_json', 'changed_fields_json'
      ])
      and jsonb_typeof(edit -> 'user_id') = 'string'
      and edit ->> 'user_id' = owner_id::text
      and jsonb_typeof(edit -> 'id') = 'string'
      and btrim(edit ->> 'id') <> ''
      and jsonb_typeof(edit -> 'card_id') = 'string'
      and btrim(edit ->> 'card_id') <> ''
      and jsonb_typeof(edit -> 'edited_at') = 'number'
      and jsonb_typeof(edit -> 'source') = 'string'
      and (edit ->> 'source') in ('app', 'mcp')
      and jsonb_typeof(edit -> 'operation') = 'string'
      and (edit ->> 'operation') in (
        'create_card', 'edit_card', 'rename_card',
        'edit_strengthening_level', 'select_strengthening_level'
      )
      and jsonb_typeof(edit -> 'name') = 'string'
      and jsonb_typeof(edit -> 'action') = 'string'
      and public.cloud_snapshot_optional_text(edit -> 'exception_notes')
      and (
        jsonb_typeof(edit -> 'active_strengthening_level') = 'null'
        or public.cloud_snapshot_integer_between(
          edit -> 'active_strengthening_level', 1, 5)
      )
      and jsonb_typeof(edit -> 'strengthening_levels_json') = 'string'
      and (
        select coalesce(
          jsonb_typeof((edit ->> 'strengthening_levels_json')::jsonb) = 'array',
          false
        )
        where (edit ->> 'strengthening_levels_json') is not null
      )
      and jsonb_typeof(edit -> 'changed_fields_json') = 'string'
      and (
        select coalesce(
          jsonb_typeof((edit ->> 'changed_fields_json')::jsonb) = 'array',
          false
        )
        where (edit ->> 'changed_fields_json') is not null
      )
      and exists (
        select 1
        from jsonb_array_elements(
          p_payload -> 'tables' -> 'local_national_focus_cards') as card
        where card ->> 'id' = edit ->> 'card_id'
      )
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: national focus card edit history is malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  if jsonb_typeof(p_payload -> 'tables' -> 'local_schedule_recurrences') is distinct from 'array' then
    raise exception 'snapshot payload version 7 is incomplete: schedule recurrence rules are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- r3：重复领域是严格并集。规则行必须带齐全部列（含 v6 的 national_focus_card_id）。
  if exists (
    select 1
    from jsonb_array_elements(p_payload -> 'tables' -> 'local_schedule_recurrences') as rule
    cross join lateral (
      select public.cloud_snapshot_weekday_values(rule -> 'weekdays') as days
    ) as weekday_set
    where (
      jsonb_typeof(rule) = 'object'
      and rule ?& array[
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
      and public.cloud_snapshot_integer_between(
        rule -> 'shift_days', -3660, 3660)
      and jsonb_typeof(rule -> 'title') = 'string'
      and btrim(rule ->> 'title') <> ''
      and jsonb_typeof(rule -> 'notes') = 'string'
      and public.cloud_snapshot_optional_text(rule -> 'task_id')
      and public.cloud_snapshot_optional_text(rule -> 'national_focus_card_id')
      and not (
        jsonb_typeof(rule -> 'task_id') = 'string'
        and jsonb_typeof(rule -> 'national_focus_card_id') = 'string'
      )
      and (
        jsonb_typeof(rule -> 'national_focus_card_id') = 'null'
        or exists (
          select 1
          from jsonb_array_elements(
            p_payload -> 'tables' -> 'local_national_focus_cards') as card
          where card ->> 'id' = rule ->> 'national_focus_card_id'
        )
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
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: schedule recurrence rules are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 实例行同样必须带齐列（含 v6 的 national_focus_card_id）。
  if exists (
    select 1
    from jsonb_array_elements(p_payload -> 'tables' -> 'local_schedules') as instance
    where (
      jsonb_typeof(instance) = 'object'
      and instance ?& array[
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
      and public.cloud_snapshot_optional_text(instance -> 'task_id')
      and public.cloud_snapshot_optional_text(instance -> 'national_focus_card_id')
      and not (
        jsonb_typeof(instance -> 'task_id') = 'string'
        and jsonb_typeof(instance -> 'national_focus_card_id') = 'string'
      )
      and (
        jsonb_typeof(instance -> 'national_focus_card_id') = 'null'
        or exists (
          select 1
          from jsonb_array_elements(
            p_payload -> 'tables' -> 'local_national_focus_cards') as card
          where card ->> 'id' = instance ->> 'national_focus_card_id'
        )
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
            from jsonb_array_elements(
              p_payload -> 'tables' -> 'local_schedule_recurrences'
            ) as rule
            where rule ->> 'id' = instance ->> 'recurrence_id'
              and rule ->> 'user_id' = instance ->> 'user_id'
              and rule ->> 'time_zone_id'
                = instance ->> 'recurrence_time_zone_id'
          )
        )
      )
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: schedule recurrence identity is malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 提醒偏移的入站范围与客户端一致：null（不提醒）或 0..10080 分钟。
  if exists (
    select 1
    from (
      select rule as row
      from jsonb_array_elements(
        p_payload -> 'tables' -> 'local_schedule_recurrences'
      ) as rule
      union all
      select instance as row
      from jsonb_array_elements(
        p_payload -> 'tables' -> 'local_schedules'
      ) as instance
    ) as reminder_row
    where not (
      jsonb_typeof(reminder_row.row -> 'reminder_minutes_before') = 'null'
      or public.cloud_snapshot_integer_between(
        reminder_row.row -> 'reminder_minutes_before', 0, 10080)
    )
  ) then
    raise exception 'snapshot payload version 7 is incomplete: schedule reminder offsets are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v7：随手记。每行严格七列，未知字段整体拒绝；日期键必须是真实日历日，
  -- 文本非空，标签只允许 null / mood / event / idea。
  if exists (
    select 1
    from jsonb_array_elements(p_payload -> 'tables' -> 'local_quick_notes') as note
    where (
      jsonb_typeof(note) = 'object'
      and note ?& array[
        'user_id', 'id', 'date_key', 'text', 'tag', 'created_at', 'updated_at'
      ]
      and public.cloud_snapshot_only_keys(note, array[
        'user_id', 'id', 'date_key', 'text', 'tag', 'created_at', 'updated_at'
      ])
      and jsonb_typeof(note -> 'user_id') = 'string'
      and note ->> 'user_id' = owner_id::text
      and jsonb_typeof(note -> 'id') = 'string'
      and btrim(note ->> 'id') <> ''
      and jsonb_typeof(note -> 'date_key') = 'string'
      and public.cloud_snapshot_calendar_date(note ->> 'date_key') is not null
      and jsonb_typeof(note -> 'text') = 'string'
      and btrim(note ->> 'text') <> ''
      and (
        jsonb_typeof(note -> 'tag') = 'null'
        or (jsonb_typeof(note -> 'tag') = 'string'
          and (note ->> 'tag') in ('mood', 'event', 'idea'))
      )
      and jsonb_typeof(note -> 'created_at') = 'number'
      and jsonb_typeof(note -> 'updated_at') = 'number'
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: quick notes are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v7：国策手动点亮日志。每行严格五列；card_id 必须指向同一份载荷里的卡片，
  -- 否则恢复后会留下指向空白的里程碑。
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_lighting_logs') as log
    where (
      jsonb_typeof(log) = 'object'
      and log ?& array['user_id', 'id', 'card_id', 'lit_at', 'date_key']
      and public.cloud_snapshot_only_keys(log, array[
        'user_id', 'id', 'card_id', 'lit_at', 'date_key'
      ])
      and jsonb_typeof(log -> 'user_id') = 'string'
      and log ->> 'user_id' = owner_id::text
      and jsonb_typeof(log -> 'id') = 'string'
      and btrim(log ->> 'id') <> ''
      and jsonb_typeof(log -> 'card_id') = 'string'
      and btrim(log ->> 'card_id') <> ''
      and jsonb_typeof(log -> 'lit_at') = 'number'
      and jsonb_typeof(log -> 'date_key') = 'string'
      and public.cloud_snapshot_calendar_date(log ->> 'date_key') is not null
      and exists (
        select 1
        from jsonb_array_elements(
          p_payload -> 'tables' -> 'local_national_focus_cards') as card
        where card ->> 'id' = log ->> 'card_id'
      )
    ) is not true
  ) then
    raise exception 'snapshot payload version 7 is incomplete: national focus lighting logs are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  select snapshot.revision into current_revision
  from public.cloud_business_snapshots as snapshot
  where snapshot.user_id = owner_id
  for update;
  current_revision := coalesce(current_revision, 0);
  if current_revision <> p_expected_revision then
    raise exception 'cloud snapshot revision changed; inspect before retrying'
      using errcode = 'PT409';
  end if;
  if current_revision = 0 then
    current_legacy_records := public.legacy_business_records_for_user(owner_id);
    select coalesce(sum(jsonb_array_length(value)), 0)
    into legacy_row_count
    from jsonb_each(current_legacy_records);
    if legacy_row_count > 0 then
      current_legacy_token := md5(current_legacy_records::text);
    else
      current_legacy_token := null;
    end if;
    if p_expected_legacy_token is distinct from current_legacy_token then
      raise exception 'legacy cloud data changed; inspect before retrying'
        using errcode = 'PT409';
    end if;
  elsif p_expected_legacy_token is not null then
    raise exception 'legacy token is only valid for the initial snapshot'
      using errcode = '22023';
  end if;

  insert into public.cloud_business_snapshots as current_snapshot (
    user_id, revision, payload, device_id, device_name,
    data_updated_at, uploaded_at, row_count,
    device_manufacturer, device_model
  ) values (
    owner_id, 1, p_payload, p_device_id, p_device_name,
    p_data_updated_at, now(), p_row_count,
    p_device_manufacturer, p_device_model
  )
  on conflict (user_id) do update set
    revision = current_snapshot.revision + 1,
    payload = excluded.payload,
    device_id = excluded.device_id,
    device_name = excluded.device_name,
    data_updated_at = excluded.data_updated_at,
    uploaded_at = now(),
    row_count = excluded.row_count,
    device_manufacturer = excluded.device_manufacturer,
    device_model = excluded.device_model
  returning * into saved;

  if p_source = 'auto' then
    -- 自动上传在同一窗口内原地折叠到最新的自动槽位：先尝试把该槽位改写为
    -- 本次版本，窗口外或还没有自动槽位时才新增。手动与 MCP 槽位永不参与。
    update public.cloud_business_snapshot_history as folded
    set revision = saved.revision,
        payload = saved.payload,
        device_id = saved.device_id,
        device_name = saved.device_name,
        device_manufacturer = saved.device_manufacturer,
        device_model = saved.device_model,
        data_updated_at = saved.data_updated_at,
        uploaded_at = saved.uploaded_at,
        row_count = saved.row_count,
        request_id = p_request_id
    where folded.user_id = owner_id
      and folded.source = 'auto'
      and folded.revision = (
        select latest.revision
        from public.cloud_business_snapshot_history as latest
        where latest.user_id = owner_id
          and latest.source = 'auto'
        order by latest.revision desc
        limit 1
      )
      and folded.uploaded_at >= saved.uploaded_at - interval '30 minutes';
    if not found then
      insert into public.cloud_business_snapshot_history (
        user_id, revision, payload, device_id, device_name,
        device_manufacturer, device_model, data_updated_at, uploaded_at,
        row_count, request_id, source
      ) values (
        saved.user_id, saved.revision, saved.payload, saved.device_id,
        saved.device_name, saved.device_manufacturer, saved.device_model,
        saved.data_updated_at, saved.uploaded_at, saved.row_count,
        p_request_id, 'auto'
      );
    end if;
  else
    insert into public.cloud_business_snapshot_history (
      user_id, revision, payload, device_id, device_name,
      device_manufacturer, device_model, data_updated_at, uploaded_at,
      row_count, request_id, source
    ) values (
      saved.user_id, saved.revision, saved.payload, saved.device_id,
      saved.device_name, saved.device_manufacturer, saved.device_model,
      saved.data_updated_at, saved.uploaded_at, saved.row_count,
      p_request_id, 'manual'
    );
  end if;

  if p_request_id is not null then
    insert into public.cloud_business_snapshot_upload_requests (
      user_id, request_id, revision, payload_fingerprint
    ) values (
      owner_id, p_request_id, saved.revision, payload_fingerprint
    );
  end if;

  delete from public.cloud_business_snapshot_history as stale
  where stale.user_id = owner_id
    and stale.revision not in (
      select retained.revision
      from public.cloud_business_snapshot_history as retained
      where retained.user_id = owner_id
      order by retained.revision desc
      limit 15
    );

  return saved;
end;
$$;

revoke all on function public.save_cloud_business_snapshot(
  bigint, jsonb, text, text, timestamptz, integer, text, text, text, text, text
) from public, anon;
grant execute on function public.save_cloud_business_snapshot(
  bigint, jsonb, text, text, timestamptz, integer, text, text, text, text, text
) to authenticated;
