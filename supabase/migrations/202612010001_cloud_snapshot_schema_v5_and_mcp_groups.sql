-- 业务整份快照载荷版本 5（国策组）+ MCP v5 读写。
--
-- 版本 5 在 v4（完整 core 2 + 重复日程 + 卡片自定义图标键）之上加入国策组
-- （GitHub Issue #115）：
-- * 新表 local_national_focus_groups：树上 N-of-M 容错容器的结构行，
--   纯容器，不存任何统计；
-- * local_national_focus_cards 新增 group_id / parent_group_id /
--   cascade_source_group_id 三列（组成员、组下游、组归因）；
-- * local_national_focus_failures.tree_snapshot 升级为
--   {"cards": [...], "groups": [...]} 对象，不再接受 v4 的裸数组。
--
-- 写入口只接受完整的当前版本，版本 1、2、3、4 一律拒绝（PT426）：补救动作
-- 一致——先升级客户端再上传。请求台账重放仍是第一步：同一 request_id 且内容
-- 相同则返回它原本写入的版本；不同内容 PT422；历史已被淘汰 PT425。升级前
-- 已写入的旧请求只读重放，不被版本判定改写。
--
-- 读取侧保留 1、2、3、4、5：现存快照与历史备份继续可读、可恢复。服务端读
-- 路径把残缺的 pre-merge 2、残缺 3、缺 icon_key 的 4、以及缺国策组结构的 5
-- 都判为 unsupported_snapshot。
--
-- 表约束与历史表接受 1..5。绝不从约束里删掉 1–4：现存行仍是历史版本，
-- ALTER TABLE 重新加约束时旧值必须继续通过，否则迁移直接失败。
--
-- MCP v5：
-- * read_national_focus_mcp_metadata 接受 1..5，v5 额外校验国策组数组与卡片
--   的组链接列；
-- * read_national_focus_mcp_snapshot 在 tables 里返回 local_national_focus_groups
--   （pre-v5 快照 coalesce 成 []，v5 返回原样数组）；
-- * write_national_focus_mcp_snapshot 升级为 7 参数（新增 p_groups），严格
--   要求 schemaVersion = '5'，并新增组成员 / 容错 / 父子互斥 / 无环 / Q10
--   下游规则；卡片运行期记录与新建卡片初始不变量继续受保护。
--
-- 其余行为保持不变：每用户 advisory lock、revision CAS（PT409）、旧令牌守卫、
-- 历史落档与 15 个版本保留清扫、RLS 与函数授权。

alter table public.cloud_business_snapshots
  drop constraint if exists cloud_business_snapshots_schema;
alter table public.cloud_business_snapshots
  add constraint cloud_business_snapshots_schema check (
    coalesce(
      payload ->> 'schemaVersion' in ('1', '2', '3', '4', '5')
      and jsonb_typeof(payload -> 'tables') = 'object',
      false
    )
  );

alter table public.cloud_business_snapshot_history
  drop constraint if exists cloud_business_snapshot_history_schema;
alter table public.cloud_business_snapshot_history
  add constraint cloud_business_snapshot_history_schema check (
    coalesce(
      payload ->> 'schemaVersion' in ('1', '2', '3', '4', '5')
      and jsonb_typeof(payload -> 'tables') = 'object',
      false
    )
  );

comment on constraint cloud_business_snapshots_schema
  on public.cloud_business_snapshots is
  'Accepts snapshot schema versions 1, 2, 3, 4 and 5; version 5 adds the national focus group table plus card group links and freezes failure trees as a {cards, groups} object; version 4 carries custom card icon keys and drops the requirement-version table; version 3 carries owned schedules, per-appointment preparation seconds, schedule recurrence rules with per-instance basis, goal pin fields and the failure review marker.';

-- 可选文本列的统一形状：缺失拒绝，JSON null 合法，有值时必须是已去首尾空白的
-- 非空字符串。缺失（SQL NULL）返回 false，调用方据此把“没带这一列”判为畸形，
-- 不会因为 jsonb_typeof(NULL) 的 NULL 传播把坏行放过去。
create or replace function public.cloud_snapshot_optional_text(p_value jsonb)
returns boolean
language sql
immutable
set search_path = pg_catalog
as $$
  select coalesce(
    jsonb_typeof(p_value) = 'null'
    or (
      jsonb_typeof(p_value) = 'string'
      and btrim(p_value #>> '{}') <> ''
      and btrim(p_value #>> '{}') = p_value #>> '{}'
    ),
    false
  );
$$;
revoke all on function public.cloud_snapshot_optional_text(jsonb)
  from public, anon, authenticated;

-- 失败记录冻结的树快照：客户端写成 TEXT 列里的 JSON 文本，内容是
-- {"cards": [...], "groups": [...]}。非法 JSON、非对象、缺任一数组一律 false，
-- 由调用方把整份载荷判为畸形；v4 的裸数组同样 false。
create or replace function public.cloud_snapshot_tree_snapshot(p_value jsonb)
returns boolean
language plpgsql
immutable
set search_path = pg_catalog
as $$
declare
  parsed jsonb;
begin
  if p_value is null or jsonb_typeof(p_value) is distinct from 'string' then
    return false;
  end if;
  begin
    parsed := (p_value #>> '{}')::jsonb;
  exception
    when others then
      return false;
  end;
  if jsonb_typeof(parsed) is distinct from 'object' then
    return false;
  end if;
  return coalesce(
    jsonb_typeof(parsed -> 'cards') = 'array'
    and jsonb_typeof(parsed -> 'groups') = 'array',
    false
  );
end;
$$;
revoke all on function public.cloud_snapshot_tree_snapshot(jsonb)
  from public, anon, authenticated;

-- 写入口：结构与归属校验沿用原错误码，版本单独判定。
-- 全新上传必须是完整 v5；版本 1–4 一律以 PT426 提示“先升级再上传”，
-- 便于旧客户端把它识别为版本问题，而不是普通非法载荷。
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
  -- A per-user transaction lock also serializes the first insert, when there
  -- is no row available for SELECT FOR UPDATE to lock yet.
  perform pg_advisory_xact_lock(hashtextextended(owner_id::text, 0));

  -- 同一 request id 的重试返回该请求原本写入的版本，绝不返回当前版本：
  -- 否则调用方会把别的设备的数据标记成本机已处理。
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
      -- 原版本已被保留上限淘汰：台账仍证明该请求已处理，但不能当作新请求重写。
      raise exception 'upload request was already handled but its backup is no longer retained'
        using errcode = 'PT425';
    end if;
  end if;

  -- 版本判定放在请求台账之后：升级前已经写入的旧版本请求，重试时仍按原
  -- 请求身份读取它产生的版本（只读返回），不重复写入，也不改写它的载荷。
  -- 只有全新的上传才被要求使用当前载荷版本。
  if p_payload ->> 'schemaVersion' is distinct from '5' then
    if p_payload ->> 'schemaVersion' in ('1', '2', '3', '4') then
      raise exception 'snapshot schema version % is outdated; upgrade before uploading',
        p_payload ->> 'schemaVersion'
        using errcode = 'PT426';
    end if;
    raise exception 'invalid cloud business snapshot' using errcode = '22023';
  end if;

  -- 残缺版本 2：合并前两个客户端各自只写过一半，任一残缺载荷整体拒绝。
  -- 判定在任何写入之前，因此不会留下半份快照；错误码沿用 PT426（补救动作
  -- 同样是先升级再上传），消息区分缺日程表与缺准备时长两种情况。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_schedules') is distinct from 'array' then
    raise exception 'snapshot payload version 5 is incomplete: owned schedules are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if jsonb_typeof(p_payload -> 'tables' -> 'focus_appointments') = 'array'
    and exists (
      select 1
      from jsonb_array_elements(p_payload -> 'tables' -> 'focus_appointments') as appointment
      where jsonb_typeof(appointment) = 'object'
        and not jsonb_exists(appointment, 'preparation_seconds')
    ) then
    raise exception 'snapshot payload version 5 is incomplete: appointment preparation duration is missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 07：目标置顶与手动排序位是 v3 并集的一部分。表必须存在、每行带齐两列，
  -- 类型与范围严格，未知字段整体拒绝。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_goals') is distinct from 'array' then
    raise exception 'snapshot payload version 5 is incomplete: goal pin fields are missing; upgrade before uploading'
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
    raise exception 'snapshot payload version 5 is incomplete: goal pin fields are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 11：失败记录的回顾标记同样是并集列；缺表、缺键或类型不对都整体拒绝。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_failures') is distinct from 'array' then
    raise exception 'snapshot payload version 5 is incomplete: failure review state is missing; upgrade before uploading'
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
    raise exception 'snapshot payload version 5 is incomplete: failure review state is malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v4：国策卡自定义图标键。列必须存在；有值时必须是已去首尾空白的非空
  -- 字符串，否则跨端会同步出一个渲染端无法解析、又永远清不掉的脏键。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_cards') is distinct from 'array' then
    raise exception 'snapshot payload version 5 is incomplete: national focus card icon keys are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_cards') as card
    where (
      jsonb_typeof(card) = 'object'
      and jsonb_exists(card, 'icon_key')
      and public.cloud_snapshot_optional_text(card -> 'icon_key')
      and jsonb_typeof(card -> 'user_id') = 'string'
      and card ->> 'user_id' = owner_id::text
    ) is not true
  ) then
    raise exception 'snapshot payload version 5 is incomplete: national focus card icon keys are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v5：卡片的组链接三列。每行都必须带齐这三列（值可为 null），非空时必须是
  -- 已去首尾空白的字符串；组成员是树上的单层原子卡（没有私有父节点，也不挂
  -- 在组下）；parent_id 与 parent_group_id 互斥；两条熄灭归因互斥。
  if exists (
    select 1
    from jsonb_array_elements(
      p_payload -> 'tables' -> 'local_national_focus_cards') as card
    where (
      jsonb_typeof(card) = 'object'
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
    raise exception 'snapshot payload version 5 is incomplete: national focus card group links are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v5：国策组整表。必须存在且是数组；每行严格九个列，未知字段整体拒绝
  -- （旧版或第三方写入不允许被静默吞掉）。
  if jsonb_typeof(p_payload -> 'tables' -> 'local_national_focus_groups') is distinct from 'array' then
    raise exception 'snapshot payload version 5 is incomplete: national focus groups are missing; upgrade before uploading'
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
    raise exception 'snapshot payload version 5 is incomplete: national focus groups are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- v5：失败记录的树快照必须是 {"cards": [...], "groups": [...]} 的 JSON 文本。
  -- v4 的裸数组是已废弃形状，整体拒绝。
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
    raise exception 'snapshot payload version 5 is incomplete: national focus failure tree snapshots are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  if jsonb_typeof(p_payload -> 'tables' -> 'local_schedule_recurrences') is distinct from 'array' then
    raise exception 'snapshot payload version 5 is incomplete: schedule recurrence rules are missing; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- r3：重复领域是严格并集。规则行必须带齐全部列（可空列也必须出现，值可为
  -- null），并逐字段校验类型与取值。任何子表达式为 NULL（例如缺键）都会让整行
  -- 谓词变成 NULL，因此统一用 "is not true" 判定：不合格或无法判定都拒绝，绝不
  -- 让 SQL 三值逻辑把坏行放过去。
  --
  -- 时区使用 PostgreSQL 自带的 IANA 目录（与 02 的资料时区校验同一来源），
  -- 不把导入/重复限制成界面上的 7 个城市；客户端 supported 集合是它的子集。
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
        'reminder_minutes_before', 'created_at', 'updated_at'
      ]
      and public.cloud_snapshot_only_keys(rule, array[
        'user_id', 'id', 'frequency', 'weekdays', 'first_date', 'end_date',
        'time_zone_id', 'all_day', 'start_minutes_of_day', 'duration_minutes',
        'day_span', 'shift_days', 'title', 'notes', 'task_id',
        'reminder_minutes_before', 'created_at', 'updated_at'
      ])
      and jsonb_typeof(rule -> 'user_id') = 'string'
      and rule ->> 'user_id' = owner_id::text
      and jsonb_typeof(rule -> 'id') = 'string'
      and btrim(rule ->> 'id') <> ''
      and rule ->> 'frequency' in ('daily', 'weekly')
      -- 客户端把星期集合写成 TEXT 里的 JSON 文本；解析与内容校验都在
      -- cloud_snapshot_weekday_values 里完成，任何畸形形状返回 NULL 并整体拒绝。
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
      and jsonb_typeof(rule -> 'task_id') in ('string', 'null')
      and (rule ->> 'task_id' is null or btrim(rule ->> 'task_id') <> '')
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
    raise exception 'snapshot payload version 5 is incomplete: schedule recurrence rules are malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 实例行同样必须带齐列。非重复行的重复领域必须整体为空；重复行的原始身份必须
  -- 是真实日历日，时区必须可用且与所属规则一致，否则客户端恢复后无法展开。
  if exists (
    select 1
    from jsonb_array_elements(p_payload -> 'tables' -> 'local_schedules') as instance
    where (
      jsonb_typeof(instance) = 'object'
      and instance ?& array[
        'user_id', 'id', 'title', 'notes', 'starts_at', 'ends_at', 'all_day',
        'all_day_start_date', 'all_day_end_date_exclusive', 'is_completed',
        'completed_at', 'task_id', 'reminder_minutes_before', 'origin',
        'source_ids', 'source_names', 'source_event_id', 'occurrence_id',
        'event_identity', 'recurrence_id', 'recurrence_series_id',
        'recurrence_date', 'recurrence_time_zone_id',
        'recurrence_start_minutes', 'is_recurrence_exception',
        'is_recurrence_cancelled', 'created_at', 'updated_at'
      ]
      and public.cloud_snapshot_only_keys(instance, array[
        'user_id', 'id', 'title', 'notes', 'starts_at', 'ends_at', 'all_day',
        'all_day_start_date', 'all_day_end_date_exclusive', 'is_completed',
        'completed_at', 'task_id', 'reminder_minutes_before', 'origin',
        'source_ids', 'source_names', 'source_event_id', 'occurrence_id',
        'event_identity', 'recurrence_id', 'recurrence_series_id',
        'recurrence_date', 'recurrence_time_zone_id',
        'recurrence_start_minutes', 'is_recurrence_exception',
        'is_recurrence_cancelled', 'created_at', 'updated_at'
      ])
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
    raise exception 'snapshot payload version 5 is incomplete: schedule recurrence identity is malformed; upgrade before uploading'
      using errcode = 'PT426';
  end if;

  -- 提醒偏移的入站范围与客户端一致：null（不提醒）或 0..10080 分钟。规则模板
  -- 与普通实例共用同一契约；负数、越界、小数与字符串都在写入前整体拒绝，绝不
  -- 静默夹到边界。缺键与列类型由上面的完整列集合拒绝。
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
    raise exception 'snapshot payload version 5 is incomplete: schedule reminder offsets are malformed; upgrade before uploading'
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

  -- 历史落档与快照写入同一事务：任一步失败都不会留下半份版本。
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

  -- 新版本已写入后才淘汰超出的最旧版本。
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

-- 只读分析入口读取 1、2、3、4、5 五个版本：现存旧快照继续可分析，
-- 新上传的版本 5 不被当成 unsupported_snapshot。v5 额外要求国策组整表与
-- 卡片的组链接列完整（缺表、缺列或形状不对都判 unsupported_snapshot），
-- 让投影端永远不会在已 available 的快照上 fallback 成空树。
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
  s public.cloud_business_snapshots;
  table_name text;
  old_format boolean := false;
  version text;
begin
  grant_info := public.verify_national_focus_mcp_grant(p_token_hash, p_required_scope);
  owner_id := (grant_info ->> 'user_id')::uuid;

  select * into s from public.cloud_business_snapshots where user_id = owner_id;
  if not found then
    return jsonb_build_object(
      'contract_version', 1,
      'status', case
        when exists(
          select 1 from jsonb_each(public.legacy_business_records_for_user(owner_id))
          where jsonb_array_length(value) > 0
        ) then 'legacy_snapshot'
        else 'no_snapshot'
      end,
      'revision', null,
      'source_device', null,
      'uploaded_at', null,
      'recovery', 'Manually upload a whole-data snapshot in Pacta.'
    );
  end if;

  if p_expected_revision is not null and s.revision <> p_expected_revision then
    raise exception 'snapshot revision changed' using errcode = 'PT409';
  end if;

  version := s.payload ->> 'schemaVersion';

  foreach table_name in array array[
    'local_national_focus_cards',
    'local_national_focus_strengthening_levels',
    'local_national_focus_maintenance',
    'local_national_focus_failures'
  ] loop
    if jsonb_typeof(s.payload -> 'tables' -> table_name) is distinct from 'array' then
      old_format := true;
    elsif exists(
      select 1 from jsonb_array_elements(s.payload -> 'tables' -> table_name) row_data
      where jsonb_typeof(row_data) is distinct from 'object'
        or row_data ->> 'user_id' is distinct from owner_id::text
    ) then
      old_format := true;
    end if;
  end loop;

  if not old_format and exists(
    select 1 from jsonb_array_elements(s.payload -> 'tables' -> 'local_national_focus_cards') row_data
    where jsonb_typeof(row_data -> 'name') is distinct from 'string'
      or btrim(coalesce(row_data ->> 'name', '')) = ''
  ) then
    old_format := true;
  end if;

  if not old_format and exists(
    select 1 from jsonb_array_elements(s.payload -> 'tables' -> 'local_national_focus_cards') row_data
    where jsonb_exists(row_data, 'icon_key')
      and jsonb_typeof(row_data -> 'icon_key') not in ('null', 'string')
  ) then
    old_format := true;
  end if;

  if not old_format and version in ('4', '5') and exists(
    select 1 from jsonb_array_elements(s.payload -> 'tables' -> 'local_national_focus_cards') row_data
    where not jsonb_exists(row_data, 'icon_key')
      or not public.cloud_snapshot_optional_text(row_data -> 'icon_key')
  ) then
    old_format := true;
  end if;

  -- v5：国策组整表与卡片组链接列。任一形状不对都判 unsupported_snapshot。
  if not old_format and version = '5' then
    if jsonb_typeof(s.payload -> 'tables' -> 'local_national_focus_groups') is distinct from 'array' then
      old_format := true;
    elsif exists(
      select 1 from jsonb_array_elements(
        s.payload -> 'tables' -> 'local_national_focus_groups') as focus_group
      where jsonb_typeof(focus_group) is distinct from 'object'
        or focus_group ->> 'user_id' is distinct from owner_id::text
        or jsonb_typeof(focus_group -> 'name') is distinct from 'string'
        or btrim(coalesce(focus_group ->> 'name', '')) = ''
        or not public.cloud_snapshot_optional_text(focus_group -> 'icon_key')
        or not public.cloud_snapshot_optional_text(focus_group -> 'parent_card_id')
        or not public.cloud_snapshot_optional_text(focus_group -> 'parent_group_id')
        or (
          jsonb_typeof(focus_group -> 'parent_card_id') = 'string'
          and jsonb_typeof(focus_group -> 'parent_group_id') = 'string'
        )
        or not public.cloud_snapshot_integer_between(
          focus_group -> 'allowed_failures', 0, 2147483647)
    ) then
      old_format := true;
    end if;

    if not old_format and exists(
      select 1 from jsonb_array_elements(
        s.payload -> 'tables' -> 'local_national_focus_cards') as row_data
      where not jsonb_exists(row_data, 'group_id')
        or not jsonb_exists(row_data, 'parent_group_id')
        or not jsonb_exists(row_data, 'cascade_source_group_id')
        or not public.cloud_snapshot_optional_text(row_data -> 'group_id')
        or not public.cloud_snapshot_optional_text(row_data -> 'parent_group_id')
        or not public.cloud_snapshot_optional_text(row_data -> 'cascade_source_group_id')
        or (
          jsonb_typeof(row_data -> 'parent_id') = 'string'
          and jsonb_typeof(row_data -> 'parent_group_id') = 'string'
        )
        or (
          jsonb_typeof(row_data -> 'group_id') = 'string'
          and (
            coalesce(row_data ->> 'is_in_tree', '') not in ('1', 'true')
            or row_data ->> 'parent_id' is not null
            or row_data ->> 'parent_group_id' is not null
          )
        )
    ) then
      old_format := true;
    end if;
  end if;

  if old_format
    or version is null
    or version not in ('1', '2', '3', '4', '5')
    or jsonb_typeof(s.payload -> 'tables') is distinct from 'object'
    or s.payload ->> 'userId' is distinct from owner_id::text
    -- 残缺版本 2 不是可分析的完整快照；版本 1 本来就没有日程表。
    or (version = '2'
      and jsonb_typeof(s.payload -> 'tables' -> 'local_schedules') is distinct from 'array')
    or (version in ('3', '4', '5')
      and (jsonb_typeof(s.payload -> 'tables' -> 'local_schedules') is distinct from 'array'
        or jsonb_typeof(s.payload -> 'tables' -> 'local_schedule_recurrences') is distinct from 'array')) then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'unsupported_snapshot',
      'revision', s.revision,
      'source_device', null,
      'uploaded_at', null,
      'recovery', 'Update Pacta and manually upload a whole-data snapshot.'
    );
  end if;

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'revision', s.revision,
    'source_device', jsonb_build_object('id', s.device_id, 'name', s.device_name),
    'uploaded_at', s.uploaded_at,
    'data_updated_at', s.data_updated_at,
    'freshness', 'latest_manual_upload'
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_metadata(text, bigint, text)
  from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_metadata(text, bigint, text)
  to service_role;

-- 只读内容入口：v5 起 tables 里多出 local_national_focus_groups。pre-v5 快照
-- 没有这张表，coalesce 成 [] 让投影端拿到稳定的空集合，而不是缺键；v5 返回
-- 原样数组（与云端存储逐字一致）。参数、返回形状、MVCC 语义与权限保持不变。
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

-- 写入口升级为 7 参数：p_groups 是完整国策组数组。旧 6 参数版本直接下线，
-- 不允许“不带组”的写入把组结构丢掉。
drop function if exists public.write_national_focus_mcp_snapshot(
  text, bigint, jsonb, jsonb, text, text
);

create function public.write_national_focus_mcp_snapshot(
  p_token_hash text,
  p_expected_revision bigint,
  p_cards jsonb,
  p_groups jsonb,
  p_strengthening_levels jsonb,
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
  next_payload jsonb;
  next_row_count integer;
  old_card jsonb;
  new_card jsonb;
  old_in_tree boolean;
  new_in_tree boolean;
  violation_count integer;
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

  if s.payload ->> 'schemaVersion' is distinct from '5'
    or jsonb_typeof(s.payload -> 'tables') is distinct from 'object'
    or s.payload ->> 'userId' is distinct from owner_id::text then
    raise exception 'snapshot version does not support mcp write' using errcode = 'PT426';
  end if;

  -- Ownership and basic row checks for cards (v5: the group link columns are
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
      -- icon_key 仍与 v4 一致：允许整列缺席，出现时只能是 null 或去空白非空字符串。
      or (jsonb_exists(row_data, 'icon_key')
        and not public.cloud_snapshot_optional_text(row_data -> 'icon_key'))
      or coalesce(row_data ->> 'state', '') not in ('lit', 'pending_today_confirmation', 'extinguished')
  ) then
    raise exception 'invalid national focus card row' using errcode = '22023';
  end if;

  -- Unique card IDs.
  if (
    select count(*) from jsonb_array_elements(p_cards) row_data
  ) <> (
    select count(distinct row_data ->> 'id') from jsonb_array_elements(p_cards) row_data
  ) then
    raise exception 'duplicate card id' using errcode = '22023';
  end if;

  -- v5: group rows are strict; unknown keys and foreign owners are refused.
  if exists (
    select 1 from jsonb_array_elements(p_groups) focus_group
    where jsonb_typeof(focus_group) <> 'object'
      or focus_group ->> 'user_id' is distinct from owner_id::text
      or btrim(coalesce(focus_group ->> 'id', '')) = ''
      or btrim(coalesce(focus_group ->> 'name', '')) = ''
      or not public.cloud_snapshot_optional_text(focus_group -> 'icon_key')
      or not public.cloud_snapshot_optional_text(focus_group -> 'parent_card_id')
      or not public.cloud_snapshot_optional_text(focus_group -> 'parent_group_id')
      or not public.cloud_snapshot_integer_between(
        focus_group -> 'allowed_failures', 0, 2147483647)
  ) then
    raise exception 'invalid national focus group row' using errcode = '22023';
  end if;

  -- Unique group IDs.
  if (
    select count(*) from jsonb_array_elements(p_groups) focus_group
  ) <> (
    select count(distinct focus_group ->> 'id') from jsonb_array_elements(p_groups) focus_group
  ) then
    raise exception 'duplicate national focus group id' using errcode = '22023';
  end if;

  -- A focus card hangs under exactly one parent (card or group) and an
  -- extinguishing event is attributed to exactly one source (card or group).
  if exists (
    select 1 from jsonb_array_elements(p_cards) row_data
    where (
      jsonb_typeof(row_data -> 'parent_id') = 'string'
      and jsonb_typeof(row_data -> 'parent_group_id') = 'string'
    )
    or (
      jsonb_typeof(row_data -> 'cascade_source_card_id') = 'string'
      and jsonb_typeof(row_data -> 'cascade_source_group_id') = 'string'
    )
  ) then
    raise exception 'invalid national focus card group links' using errcode = '22023';
  end if;

  -- A group hangs under exactly one parent, and each referenced parent must
  -- exist: a tree card that is not itself a group member, or another group.
  if exists (
    select 1 from jsonb_array_elements(p_groups) focus_group
    where (
      jsonb_typeof(focus_group -> 'parent_card_id') = 'string'
      and jsonb_typeof(focus_group -> 'parent_group_id') = 'string'
    )
    or (
      jsonb_typeof(focus_group -> 'parent_card_id') = 'string'
      and not exists (
        select 1 from jsonb_array_elements(p_cards) parent_card
        where parent_card ->> 'id' = focus_group ->> 'parent_card_id'
          and jsonb_typeof(parent_card -> 'group_id') = 'null'
          and coalesce(parent_card ->> 'is_in_tree', '') in ('1', 'true')
      )
    )
    or (
      jsonb_typeof(focus_group -> 'parent_group_id') = 'string'
      and not exists (
        select 1 from jsonb_array_elements(p_groups) parent_group
        where parent_group ->> 'id' = focus_group ->> 'parent_group_id'
      )
    )
  ) then
    raise exception 'invalid national focus group parent' using errcode = '22023';
  end if;

  -- The whole parent graph must stay acyclic — groups and cards mixed. A group
  -- hanging under a card that hangs under that same group is a cycle even though
  -- no single node kind closes it on its own, so the walk carries both node kinds
  -- and every parent edge (group -> parent_group_id / parent_card_id,
  -- card -> parent_id / parent_group_id). The depth bound keeps the walk finite
  -- on a cyclic input.
  select count(*) into violation_count
  from (
    with recursive walk(start_kind, start_id, cur_kind, cur_id, depth) as (
      select 'group', focus_group ->> 'id', 'group',
             focus_group ->> 'parent_group_id', 1
      from jsonb_array_elements(p_groups) as focus_group
      where focus_group ->> 'parent_group_id' is not null
      union all
      select 'group', focus_group ->> 'id', 'card',
             focus_group ->> 'parent_card_id', 1
      from jsonb_array_elements(p_groups) as focus_group
      where focus_group ->> 'parent_card_id' is not null
      union all
      select 'card', card ->> 'id', 'card', card ->> 'parent_id', 1
      from jsonb_array_elements(p_cards) as card
      where card ->> 'parent_id' is not null
      union all
      select 'card', card ->> 'id', 'group', card ->> 'parent_group_id', 1
      from jsonb_array_elements(p_cards) as card
      where card ->> 'parent_group_id' is not null
      union all
      select walk.start_kind, walk.start_id, 'group',
             parent ->> 'parent_group_id', walk.depth + 1
      from walk
      join jsonb_array_elements(p_groups) as parent
        on walk.cur_kind = 'group' and parent ->> 'id' = walk.cur_id
      where walk.depth <= jsonb_array_length(p_groups)
          + jsonb_array_length(p_cards) + 2
        and parent ->> 'parent_group_id' is not null
      union all
      select walk.start_kind, walk.start_id, 'card',
             parent ->> 'parent_card_id', walk.depth + 1
      from walk
      join jsonb_array_elements(p_groups) as parent
        on walk.cur_kind = 'group' and parent ->> 'id' = walk.cur_id
      where walk.depth <= jsonb_array_length(p_groups)
          + jsonb_array_length(p_cards) + 2
        and parent ->> 'parent_card_id' is not null
      union all
      select walk.start_kind, walk.start_id, 'card',
             parent ->> 'parent_id', walk.depth + 1
      from walk
      join jsonb_array_elements(p_cards) as parent
        on walk.cur_kind = 'card' and parent ->> 'id' = walk.cur_id
      where walk.depth <= jsonb_array_length(p_groups)
          + jsonb_array_length(p_cards) + 2
        and parent ->> 'parent_id' is not null
      union all
      select walk.start_kind, walk.start_id, 'group',
             parent ->> 'parent_group_id', walk.depth + 1
      from walk
      join jsonb_array_elements(p_cards) as parent
        on walk.cur_kind = 'card' and parent ->> 'id' = walk.cur_id
      where walk.depth <= jsonb_array_length(p_groups)
          + jsonb_array_length(p_cards) + 2
        and parent ->> 'parent_group_id' is not null
    )
    select 1 as hit from walk
    where walk.cur_kind = walk.start_kind and walk.cur_id = walk.start_id
  ) as cycle_probe;
  if violation_count > 0 then
    raise exception 'national focus group hierarchy is cyclic' using errcode = '22023';
  end if;

  -- Every group keeps at least one member card, and members are single-layer
  -- atomic tree nodes: in the tree, with no private parent and not downstream
  -- of another group.
  if exists (
    select 1 from jsonb_array_elements(p_groups) focus_group
    where not exists (
      select 1 from jsonb_array_elements(p_cards) member
      where member ->> 'group_id' = focus_group ->> 'id'
    )
  ) then
    raise exception 'national focus group requires at least one member card' using errcode = '22023';
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_cards) member
    where member ->> 'group_id' is not null
      and (
        coalesce(member ->> 'is_in_tree', '') not in ('1', 'true')
        or member ->> 'parent_id' is not null
        or member ->> 'parent_group_id' is not null
      )
  ) then
    raise exception 'group member card must be an atomic tree card' using errcode = '22023';
  end if;
  -- Members are leaves: no card and no group may point at a member as parent.
  if exists (
    select 1 from jsonb_array_elements(p_cards) member
    where member ->> 'group_id' is not null
      and (
        exists (
          select 1 from jsonb_array_elements(p_cards) child
          where child ->> 'id' <> member ->> 'id'
            and child ->> 'parent_id' = member ->> 'id'
        )
        or exists (
          select 1 from jsonb_array_elements(p_groups) child_group
          where child_group ->> 'parent_card_id' = member ->> 'id'
        )
      )
  ) then
    raise exception 'group member card cannot have children' using errcode = '22023';
  end if;
  -- Tolerance never exceeds the members it can absorb.
  if exists (
    select 1 from jsonb_array_elements(p_groups) focus_group
    where (focus_group ->> 'allowed_failures')::integer > (
      select count(*) from jsonb_array_elements(p_cards) member
      where member ->> 'group_id' = focus_group ->> 'id'
    ) - 1
  ) then
    raise exception 'national focus group tolerance exceeds its member count' using errcode = '22023';
  end if;

  -- Q10: an extinguished group (lit + pending below the derived threshold) must
  -- not keep lit or pending downstream cards. The group's own members stay
  -- exempt — surviving lit siblings are legal — but every downstream node is
  -- walked, including members of a downstream child group (Q10 crosses nested
  -- containers).
  select count(*) into violation_count
  from (
    with recursive members as (
      select
        member ->> 'id' as card_id,
        member ->> 'group_id' as group_id,
        coalesce(member ->> 'state', '') as state
      from jsonb_array_elements(p_cards) as member
    ),
    metrics as (
      select
        focus_group ->> 'id' as group_id,
        (select count(*) from members where members.group_id = focus_group ->> 'id') as member_count,
        (select count(*) from members
          where members.group_id = focus_group ->> 'id'
            and members.state = 'lit') as lit_count,
        (select count(*) from members
          where members.group_id = focus_group ->> 'id'
            and members.state = 'pending_today_confirmation') as pending_count,
        (focus_group ->> 'allowed_failures')::integer as allowed_failures
      from jsonb_array_elements(p_groups) as focus_group
    ),
    states as (
      select
        group_id,
        member_count,
        lit_count + pending_count as satisfied_count,
        greatest(1, member_count - least(
          greatest(allowed_failures, 0), greatest(member_count - 1, 0))) as min_required
      from metrics
      where member_count > 0
    ),
    extinguished as (
      select group_id from states where satisfied_count < min_required
    ),
    reach(start_group, kind, node_id) as (
      select group_id, 'group', group_id from extinguished
      union
      select reach.start_group, 'group', child ->> 'id'
      from reach
      join jsonb_array_elements(p_groups) as child
        on (reach.kind = 'group' and child ->> 'parent_group_id' = reach.node_id)
        or (reach.kind = 'card' and child ->> 'parent_card_id' = reach.node_id)
      union
      select reach.start_group, 'card', child ->> 'id'
      from reach
      join jsonb_array_elements(p_cards) as child
        on (reach.kind = 'group' and child ->> 'parent_group_id' = reach.node_id)
        or (reach.kind = 'card' and child ->> 'parent_id' = reach.node_id)
        -- Members of a downstream child group are downstream too. The start
        -- group itself is excluded so its own surviving lit members stay legal.
        or (reach.kind = 'group'
          and reach.node_id <> reach.start_group
          and child ->> 'group_id' = reach.node_id)
    )
    select 1 as hit
    from reach
    join members on reach.kind = 'card' and members.card_id = reach.node_id
    where members.state in ('lit', 'pending_today_confirmation')
  ) as q10_violation;
  if violation_count > 0 then
    raise exception 'extinguished national focus group cannot keep lit or pending downstream cards'
      using errcode = '22023';
  end if;

  -- Strengthening levels belong to owner and reference existing cards.
  if exists (
    select 1 from jsonb_array_elements(p_strengthening_levels) lvl
    where jsonb_typeof(lvl) <> 'object'
      or lvl ->> 'user_id' is distinct from owner_id::text
      or btrim(coalesce(lvl ->> 'card_id', '')) = ''
      or not exists (
        select 1 from jsonb_array_elements(p_cards) c
        where c ->> 'id' = lvl ->> 'card_id'
      )
      or jsonb_typeof(lvl -> 'level_number') <> 'number'
      or (lvl ->> 'level_number')::integer < 1
      or (lvl ->> 'level_number')::integer > 5
      or (
        btrim(coalesce(lvl ->> 'action_override', '')) = ''
        and btrim(coalesce(lvl ->> 'trigger_condition_override', '')) = ''
      )
  ) then
    raise exception 'invalid strengthening level row' using errcode = '22023';
  end if;

  -- Hard invariant: existing cards cannot be hard-deleted or have runtime
  -- progress / streaks / lit status / cascade attribution forged.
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

  -- Hard invariant: newly created cards must start in library, extinguished,
  -- zeroed, without any group membership, parent or cascade attribution.
  for new_card in
    select value from jsonb_array_elements(p_cards)
    where not exists (
      select 1 from jsonb_array_elements(s.payload -> 'tables' -> 'local_national_focus_cards') old_c
      where old_c.value ->> 'id' = value ->> 'id'
    )
  loop
    if coalesce(new_card ->> 'is_in_tree', '') not in ('0', 'false')
      or (new_card ->> 'parent_id') is not null
      or (new_card ->> 'group_id') is not null
      or (new_card ->> 'parent_group_id') is not null
      or (new_card ->> 'cascade_source_group_id') is not null
      or (new_card ->> 'state') <> 'extinguished'
      or coalesce((new_card ->> 'successful_days')::integer, -1) <> 0
      or coalesce((new_card ->> 'current_consecutive_days')::integer, -1) <> 0
      or coalesce((new_card ->> 'best_consecutive_days')::integer, -1) <> 0
      or coalesce(new_card ->> 'maintenance_cycle_started', '') not in ('0', 'false')
      or (new_card ->> 'deleted_at') is not null then
      raise exception 'new mcp card violates initial invariants' using errcode = '42501';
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
    'source_device', jsonb_build_object('id', saved.device_id, 'name', saved.device_name),
    'uploaded_at', saved.uploaded_at,
    'data_updated_at', saved.data_updated_at,
    'freshness', 'latest_manual_upload'
  );
end;
$$;

revoke all on function
  public.verify_national_focus_mcp_grant(text, text),
  public.read_national_focus_mcp_metadata(text, bigint, text),
  public.read_national_focus_mcp_snapshot(text, bigint),
  public.read_national_focus_mcp_history_snapshot(text, bigint),
  public.record_national_focus_mcp_audit(text, text, text, text, bigint),
  public.write_national_focus_mcp_snapshot(text, bigint, jsonb, jsonb, jsonb, text, text)
  from public, anon, authenticated;

grant execute on function
  public.verify_national_focus_mcp_grant(text, text),
  public.read_national_focus_mcp_metadata(text, bigint, text),
  public.read_national_focus_mcp_snapshot(text, bigint),
  public.read_national_focus_mcp_history_snapshot(text, bigint),
  public.record_national_focus_mcp_audit(text, text, text, text, bigint),
  public.write_national_focus_mcp_snapshot(text, bigint, jsonb, jsonb, jsonb, text, text)
  to service_role;

comment on table public.cloud_business_snapshots is
  'One revisioned whole-account business-data snapshot per user; upload is compare-and-swap and only accepts the complete current payload schema version 5 (owned schedules, per-appointment preparation seconds, schedule recurrence rules with per-instance basis, goal pin fields, the failure review marker, per-card custom icon keys, the national focus group table, card group links and {cards, groups} failure tree snapshots).';
