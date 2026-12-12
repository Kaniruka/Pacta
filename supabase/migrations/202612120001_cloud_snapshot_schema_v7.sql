-- v0.7 / T01: 业务整份快照载荷版本 7 + 两张新业务表。
--
-- 版本 7 在 v6（卡片编辑历史、点亮计划卡链接、国策组、{cards, groups} 失败树）
-- 之上加入：
--   * local_quick_notes：随手记（R2），账号显示时区公民日 date_key + 必填短句
--     + 可选单枚标签（mood / event / idea）；
--   * local_national_focus_lighting_logs：国策手动点亮日志（R7），card_id、
--     lit_at 与账号时区公民日 date_key；常规「每日确认」不写。
--
-- 因此业务表从 20 张变成 22 张。目标与任务的分类字段同时收窄为
-- elite / regular：客户端已在导入时把旧 both 归一为 regular，服务端对
-- local_goals 与 local_tasks 都只校验两种取值。
--
-- 写入口只接受完整 v7；版本 1..6 一律以 PT426 拒绝（补救动作一致：先升级
-- 客户端再上传），没有任何 v6 回退分支。读取侧保留 1..7：现存快照与历史备份
-- 继续可读。
--
-- MCP：
--   * read_national_focus_mcp_snapshot 仍是精确 4 张表（不改形状）；
--   * read_national_focus_mcp_card_edits_snapshot 保持按卡 / 时间段 / 游标分页；
--   * write_national_focus_mcp_snapshot 保持 8 参数，严格要求 schemaVersion = '7'；
--     它只拥有 cards / groups / strengthening_levels / card_edits 四个面，不写
--     随手记与点亮日志。运行期记录、状态、归因与无环等安全不变量全部保留。
--   * 无变更写入仍不消耗 revision。

alter table public.cloud_business_snapshots
  drop constraint if exists cloud_business_snapshots_schema;
alter table public.cloud_business_snapshots
  add constraint cloud_business_snapshots_schema check (
    coalesce(
      payload ->> 'schemaVersion' in ('1', '2', '3', '4', '5', '6', '7')
      and jsonb_typeof(payload -> 'tables') = 'object',
      false
    )
  );

alter table public.cloud_business_snapshot_history
  drop constraint if exists cloud_business_snapshot_history_schema;
alter table public.cloud_business_snapshot_history
  add constraint cloud_business_snapshot_history_schema check (
    coalesce(
      payload ->> 'schemaVersion' in ('1', '2', '3', '4', '5', '6', '7')
      and jsonb_typeof(payload -> 'tables') = 'object',
      false
    )
  );

comment on constraint cloud_business_snapshots_schema
  on public.cloud_business_snapshots is
  'Accepts snapshot schema versions 1 through 7; version 7 adds the quick notes table and the national focus lighting log table and narrows task classification to elite|regular; version 6 adds the national focus card edit history table and the schedule national focus card link; version 5 adds the national focus group table plus card group links and freezes failure trees as a {cards, groups} object; version 4 carries custom card icon keys and drops the requirement-version table; version 3 carries owned schedules, per-appointment preparation seconds, schedule recurrence rules with per-instance basis, goal pin fields and the failure review marker.';

-- 写入口：结构、归属与版本校验沿用原错误码。
-- 全新上传必须是完整 v7；版本 1–6 一律以 PT426 提示“先升级再上传”。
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
  p_request_id text default null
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
      and (btrim(p_request_id) = '' or length(p_request_id) > 200)) then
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

  insert into public.cloud_business_snapshot_history (
    user_id, revision, payload, device_id, device_name,
    device_manufacturer, device_model, data_updated_at, uploaded_at,
    row_count, request_id
  ) values (
    saved.user_id, saved.revision, saved.payload, saved.device_id,
    saved.device_name, saved.device_manufacturer, saved.device_model,
    saved.data_updated_at, saved.uploaded_at, saved.row_count, p_request_id
  );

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
  bigint, jsonb, text, text, timestamptz, integer, text, text, text, text
) from public, anon;
grant execute on function public.save_cloud_business_snapshot(
  bigint, jsonb, text, text, timestamptz, integer, text, text, text, text
) to authenticated;

-- Metadata RPC: keep the 4-argument form (p_via_query forwards into
-- verify_national_focus_mcp_grant on every MCP HTTP request) and extend the
-- readable version set to 1..7.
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
  snapshot public.cloud_business_snapshots;
  version text;
begin
  grant_info := public.verify_national_focus_mcp_grant(
    p_token_hash, p_required_scope, p_via_query
  );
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
        'memory_access', memory_access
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
        'memory_access', memory_access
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

revoke all on function public.read_national_focus_mcp_metadata(
  text, bigint, text, boolean
) from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_metadata(
  text, bigint, text, boolean
) to service_role;

-- 只读内容入口：保持精确 4 张表，不加入编辑历史——历史是单独的入口，
-- 让一次树读取的体积不随历史增长。
create or replace function public.read_national_focus_mcp_snapshot(
  p_token_hash text,
  p_expected_revision bigint default null
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  metadata jsonb;
  snapshot public.cloud_business_snapshots;
begin
  metadata := public.read_national_focus_mcp_metadata(
    p_token_hash, p_expected_revision, 'national_focus:read'
  );
  if p_expected_revision is not null and metadata ->> 'revision' is null then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;
  if metadata ->> 'status' <> 'available' then
    return metadata;
  end if;
  select s.* into snapshot
  from public.cloud_business_snapshots s
  join public.national_focus_mcp_grants g on g.user_id = s.user_id
  where g.token_hash = p_token_hash;
  return metadata || jsonb_build_object(
    'tables', jsonb_build_object(
      'local_national_focus_cards', snapshot.payload -> 'tables' -> 'local_national_focus_cards',
      'local_national_focus_groups', coalesce(
        snapshot.payload -> 'tables' -> 'local_national_focus_groups',
        '[]'::jsonb),
      'local_national_focus_strengthening_levels', snapshot.payload -> 'tables' -> 'local_national_focus_strengthening_levels',
      'local_national_focus_maintenance', snapshot.payload -> 'tables' -> 'local_national_focus_maintenance'
    )
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_snapshot(text, bigint)
  from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_snapshot(text, bigint)
  to service_role;

-- 新增只读入口：卡片编辑历史。
--
-- 分页契约：按 edited_at 降序、id 降序排；游标是上一页最后一行的
-- "edited_at|id"，下一页只返回严格排在它之后的记录。这样同一毫秒内的多行
-- 也不会漏读或重复读。
create or replace function public.read_national_focus_mcp_card_edits_snapshot(
  p_token_hash text,
  p_card_id text default null,
  p_since timestamptz default null,
  p_until timestamptz default null,
  p_limit integer default 20,
  p_cursor text default null,
  p_expected_revision bigint default null
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  metadata jsonb;
  snapshot public.cloud_business_snapshots;
  rows jsonb;
  cursor_time text;
  cursor_id text;
  next_cursor text;
begin
  if p_limit is null or p_limit < 1 or p_limit > 100 then
    raise exception 'card edit page size must be between 1 and 100'
      using errcode = '22023';
  end if;
  if p_card_id is not null and btrim(p_card_id) = '' then
    raise exception 'card id must not be blank' using errcode = '22023';
  end if;

  metadata := public.read_national_focus_mcp_metadata(
    p_token_hash, p_expected_revision, 'national_focus:read'
  );
  if p_expected_revision is not null and metadata ->> 'revision' is null then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;
  if metadata ->> 'status' <> 'available' then
    return metadata;
  end if;

  select s.* into snapshot
  from public.cloud_business_snapshots s
  join public.national_focus_mcp_grants g on g.user_id = s.user_id
  where g.token_hash = p_token_hash;

  if (snapshot.payload ->> 'schemaVersion') is distinct from '7' then
    return metadata || jsonb_build_object(
      'status', 'unsupported_snapshot',
      'card_edits', '[]'::jsonb,
      'next_cursor', null
    );
  end if;

  -- 指定卡时先确认它确实属于这份快照：不把"这张卡没有任何历史"与"这张卡
  -- 不存在"混成同一个空结果。
  if p_card_id is not null and not exists (
    select 1
    from jsonb_array_elements(
      snapshot.payload -> 'tables' -> 'local_national_focus_cards') as card
    where card ->> 'id' = btrim(p_card_id)
  ) then
    raise exception 'national focus card not found' using errcode = '22023';
  end if;

  if p_cursor is not null and btrim(p_cursor) <> '' then
    cursor_time := split_part(btrim(p_cursor), '|', 1);
    cursor_id := split_part(btrim(p_cursor), '|', 2);
    if cursor_time = '' or cursor_id = '' then
      raise exception 'card edit cursor is malformed' using errcode = '22023';
    end if;
  end if;

  with filtered as (
    select
      edit,
      (edit ->> 'edited_at')::numeric as edited_at_value,
      edit ->> 'id' as edit_id
    from jsonb_array_elements(
      snapshot.payload -> 'tables' -> 'local_national_focus_card_edits') as edit
    where jsonb_typeof(edit) = 'object'
      and (p_card_id is null or (edit ->> 'card_id') = btrim(p_card_id))
      and (
        p_since is null
        or to_timestamp((edit ->> 'edited_at')::double precision) >= p_since
      )
      and (
        p_until is null
        or to_timestamp((edit ->> 'edited_at')::double precision) <= p_until
      )
      and (
        cursor_time is null
        or (edit ->> 'edited_at')::numeric < cursor_time::numeric
        or (
          (edit ->> 'edited_at')::numeric = cursor_time::numeric
          and (edit ->> 'id') < cursor_id
        )
      )
  ),
  page as (
    select edit, edited_at_value, edit_id
    from filtered
    order by edited_at_value desc, edit_id desc
    limit p_limit
  )
  select
    coalesce(jsonb_agg(page.edit order by page.edited_at_value desc, page.edit_id desc), '[]'::jsonb),
    max(page.edited_at_value::text || '|' || page.edit_id)
  into rows, next_cursor
  from page;

  return metadata || jsonb_build_object(
    'card_edits', rows,
    'next_cursor', next_cursor
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_card_edits_snapshot(
  text, text, timestamptz, timestamptz, integer, text, bigint
) from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_card_edits_snapshot(
  text, text, timestamptz, timestamptz, integer, text, bigint
) to service_role;

-- 写入口升级为 8 参数：p_card_edits 是本次 MCP 写入产生的编辑记录。
-- 旧 7 参数版本直接下线：不带历史的写入会让"谁改了什么"永久缺失。
drop function if exists public.write_national_focus_mcp_snapshot(
  text, bigint, jsonb, jsonb, jsonb, text, text
);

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
      device_name = left('MCP · ' || grant_label, 120),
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

comment on table public.cloud_business_snapshots is
  'One revisioned whole-account business-data snapshot per user; upload is compare-and-swap and only accepts the complete current payload schema version 7 (owned schedules with national focus card links, per-appointment preparation seconds, schedule recurrence rules with per-instance basis, goal pin fields, the failure review marker, per-card custom icon keys, the national focus group table, card group links, the national focus card edit history, quick notes, the national focus lighting log and {cards, groups} failure tree snapshots).';
