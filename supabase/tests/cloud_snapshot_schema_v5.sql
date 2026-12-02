-- Rollback-only probe for whole-snapshot version 5 (v4 shape + national focus
-- groups). Run against an isolated Supabase project after applying
-- 202612010001_cloud_snapshot_schema_v5_and_mcp_groups.sql (and the migrations
-- it builds on). Requires one isolated active user identity; every step is
-- asserted and the whole script rolls back. No production project is contacted.
--
-- Version 5 is the current union shape: owned schedules, per-appointment
-- preparation seconds, the recurrence rule table, every instance's recurrence
-- basis, the reflection marker, per-card custom icon keys, the national focus
-- group table, the card group/cascade link columns and {"cards", "groups"}
-- failure tree snapshots. Fresh uploads must be complete 5; versions 1, 2, 3
-- and 4 are all refused with PT426. The request ledger still wins over the
-- version check, so a request committed before the upgrade replays read-only.
-- Compare-and-swap is unchanged. Rows already stored as version 1..4 stay
-- readable and are never rewritten by this migration.
begin;

do $setup$
declare
  owner_id uuid;
begin
  -- 管理员名单已随 202611220001_remove_legacy_admin_schema 移除：这里只要求
  -- 任意一名活跃用户，an isolated active test user is required.
  select account.id into owner_id
  from auth.users as account
  where not exists (
      select 1
      from public.user_suspension_periods as suspension
      where suspension.user_id = account.id
        and suspension.restored_at is null
    )
    and not exists (
      select 1
      from public.user_purge_receipts as purge
      where purge.user_id = account.id
        and purge.status in ('pending', 'completed')
    )
  order by account.created_at desc, account.id
  limit 1;
  if owner_id is null then
    raise exception 'an isolated active test user is required';
  end if;
  delete from public.cloud_business_snapshot_upload_requests where user_id = owner_id;
  delete from public.cloud_business_snapshot_history where user_id = owner_id;
  delete from public.cloud_business_snapshots where user_id = owner_id;
  delete from public.national_focus_mcp_grants where user_id = owner_id;
  perform set_config('schema_v5_test.owner_id', owner_id::text, true);
end
$setup$;

set local role authenticated;
do $owner_claim$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('schema_v5_test.owner_id'),
    true
  );
end
$owner_claim$;

-- A complete version 5 payload is accepted as the first upload and stored with
-- every group row, card group link and failure tree snapshot.
do $accept_complete_version_five$
declare
  owner_id text := current_setting('schema_v5_test.owner_id');
  -- 这份载荷就是客户端实际导出的形状：19 张业务表全部出现，有数据的表带齐
  -- 该表在 Drift 里的全部列（含可空列显式 null），星期集合是 TEXT 里的 JSON
  -- 文本，失败树快照是 {"cards", "groups"} 对象的 JSON 文本。
  -- test/sync/cloud_snapshot_sql_fixture_test.dart 会读这段 JSON 与真实客户端
  -- 导出逐表逐列比对，因此不要在这里手写不存在的字段。
  payload jsonb := replace(
    $snapshot_v5_fixture$
  {
    "schemaVersion": 5,
    "userId": "__OWNER_ID__",
    "tables": {
      "local_goals": [
        {
          "user_id": "__OWNER_ID__",
          "id": "goal-1",
          "title": "阅读计划",
          "description": "",
          "classification": "regular",
          "created_at": 1763251200,
          "updated_at": 1763251200,
          "deleted_at": null,
          "is_pinned": 1,
          "sort_order": 3
        }
      ],
      "local_tasks": [
        {
          "user_id": "__OWNER_ID__",
          "id": "task-1",
          "goal_id": "goal-1",
          "title": "读完一章",
          "description": "",
          "classification": "regular",
          "estimated_minutes": 1500,
          "deadline": null,
          "is_complete": 0,
          "focus_progress_seconds": 0,
          "created_at": 1763251200,
          "updated_at": 1763251200,
          "deleted_at": null
        }
      ],
      "local_national_focus_groups": [
        {
          "user_id": "__OWNER_ID__",
          "id": "group-1",
          "name": "每日习惯组",
          "icon_key": "lucide:layers",
          "parent_card_id": null,
          "parent_group_id": null,
          "allowed_failures": 1,
          "created_at": 1763251200,
          "updated_at": 1763251200
        }
      ],
      "local_national_focus_cards": [
        {
          "user_id": "__OWNER_ID__",
          "id": "card-1",
          "name": "每日阅读",
          "trigger_condition": "每天读书",
          "action": "读完一章",
          "scope": null,
          "exception_notes": null,
          "is_in_tree": 1,
          "parent_id": null,
          "state": "lit",
          "successful_days": 0,
          "current_consecutive_days": 0,
          "best_consecutive_days": 0,
          "maintenance_cycle_started": 0,
          "failure_reason": null,
          "cascade_source_card_id": null,
          "cascade_prior_state": null,
          "group_id": "group-1",
          "parent_group_id": null,
          "cascade_source_group_id": null,
          "review_disposition": "accepted",
          "active_strengthening_level": null,
          "icon_key": "lucide:book-open",
          "created_at": 1763251200,
          "updated_at": 1763251200,
          "deleted_at": null
        },
        {
          "user_id": "__OWNER_ID__",
          "id": "card-2",
          "name": "每日写作",
          "trigger_condition": "每天写字",
          "action": "写五百字",
          "scope": null,
          "exception_notes": null,
          "is_in_tree": 1,
          "parent_id": null,
          "state": "extinguished",
          "successful_days": 0,
          "current_consecutive_days": 0,
          "best_consecutive_days": 0,
          "maintenance_cycle_started": 0,
          "failure_reason": null,
          "cascade_source_card_id": null,
          "cascade_prior_state": null,
          "group_id": "group-1",
          "parent_group_id": null,
          "cascade_source_group_id": null,
          "review_disposition": "accepted",
          "active_strengthening_level": null,
          "icon_key": null,
          "created_at": 1763251200,
          "updated_at": 1763251200,
          "deleted_at": null
        },
        {
          "user_id": "__OWNER_ID__",
          "id": "card-3",
          "name": "每周复盘",
          "trigger_condition": "每周日",
          "action": "写复盘",
          "scope": null,
          "exception_notes": null,
          "is_in_tree": 1,
          "parent_id": null,
          "state": "extinguished",
          "successful_days": 0,
          "current_consecutive_days": 0,
          "best_consecutive_days": 0,
          "maintenance_cycle_started": 0,
          "failure_reason": null,
          "cascade_source_card_id": null,
          "cascade_prior_state": null,
          "group_id": null,
          "parent_group_id": null,
          "cascade_source_group_id": null,
          "review_disposition": "accepted",
          "active_strengthening_level": null,
          "icon_key": "lucide:notebook",
          "created_at": 1763251200,
          "updated_at": 1763251200,
          "deleted_at": null
        }
      ],
      "local_national_focus_strengthening_levels": [],
      "local_national_focus_maintenance": [],
      "local_national_focus_failures": [
        {
          "user_id": "__OWNER_ID__",
          "id": "failure-1",
          "batch_id": "batch-1",
          "card_id": "card-1",
          "checkpoint_at": 1763251200,
          "cause": "missed",
          "failure_reason": null,
          "shared_explanation": null,
          "tree_snapshot": "{\"cards\": [], \"groups\": []}",
          "review_disposition": "accepted",
          "reviewed_at": 1763251200
        }
      ],
      "focus_precedent_rules": [],
      "focus_appointments": [
        {
          "user_id": "__OWNER_ID__",
          "id": "appointment-1",
          "task_id": "task-1",
          "mode": "focus",
          "duration_seconds": 1500,
          "started_at": 1763251200,
          "ends_at": 1763252100,
          "status": "scheduled",
          "settled_at": null,
          "session_id": null,
          "failure_reason": null,
          "updated_at": 1763251200,
          "review_disposition": "accepted",
          "review_disposition_updated_at": null,
          "configuration_basis_source_id": null,
          "preparation_seconds": 600
        }
      ],
      "focus_sessions": [],
      "focus_nodes": [],
      "focus_chain_records": [],
      "appointment_chain_records": [],
      "chain_signals": [],
      "focus_sync_sources": [],
      "local_calendar_sources": [],
      "local_calendar_blocks": [],
      "local_schedules": [
        {
          "user_id": "__OWNER_ID__",
          "id": "schedule-1",
          "title": "周会",
          "notes": "",
          "starts_at": 1763251200,
          "ends_at": 1763254800,
          "all_day": 0,
          "all_day_start_date": null,
          "all_day_end_date_exclusive": null,
          "is_completed": 0,
          "completed_at": null,
          "task_id": null,
          "reminder_minutes_before": null,
          "origin": "owned",
          "source_ids": "[]",
          "source_names": "[]",
          "source_event_id": null,
          "occurrence_id": null,
          "event_identity": null,
          "recurrence_id": "rule-1",
          "recurrence_series_id": "series-1",
          "recurrence_date": "2026-11-16",
          "recurrence_time_zone_id": "Asia/Shanghai",
          "recurrence_start_minutes": 540,
          "is_recurrence_exception": 0,
          "is_recurrence_cancelled": 0,
          "created_at": 1763251200,
          "updated_at": 1763251200
        }
      ],
      "local_schedule_recurrences": [
        {
          "user_id": "__OWNER_ID__",
          "id": "rule-1",
          "frequency": "weekly",
          "weekdays": "[1]",
          "reminder_minutes_before": 10,
          "first_date": "2026-11-16",
          "end_date": "2026-12-31",
          "time_zone_id": "Asia/Shanghai",
          "all_day": 0,
          "start_minutes_of_day": 540,
          "duration_minutes": 60,
          "day_span": 1,
          "shift_days": 0,
          "title": "周会",
          "notes": "",
          "task_id": null,
          "created_at": 1763251200,
          "updated_at": 1763251200
        }
      ]
    }
  }
$snapshot_v5_fixture$,
    '__OWNER_ID__',
    owner_id
  )::jsonb;
  saved public.cloud_business_snapshots;
begin
  saved := public.save_cloud_business_snapshot(
    0, payload, 'probe-device', 'Probe device',
    '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null,
    'schema-v5-accept'
  );
  if saved.revision <> 1 or saved.payload ->> 'schemaVersion' <> '5' then
    raise exception 'complete version 5 upload was not stored as revision 1';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_groups'
      -> 0 ->> 'name' <> '每日习惯组' then
    raise exception 'stored version 5 payload lost its national focus group';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_groups'
      -> 0 ->> 'allowed_failures' <> '1' then
    raise exception 'stored version 5 payload lost the group tolerance';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_cards'
      -> 0 ->> 'group_id' <> 'group-1' then
    raise exception 'stored version 5 payload lost its card group link';
  end if;
  if jsonb_typeof(saved.payload -> 'tables' -> 'local_national_focus_cards'
      -> 2 -> 'group_id') <> 'null' then
    raise exception 'stored version 5 payload invented a card group link';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_failures'
      -> 0 ->> 'tree_snapshot' not like '{"cards":%' then
    raise exception 'stored version 5 payload lost its tree snapshot object';
  end if;
  if saved.payload -> 'tables' -> 'local_schedule_recurrences'
      -> 0 ->> 'frequency' <> 'weekly' then
    raise exception 'stored version 5 payload lost its recurrence rule';
  end if;
  if saved.payload -> 'tables' -> 'local_schedules'
      -> 0 ->> 'recurrence_date' <> '2026-11-16' then
    raise exception 'stored version 5 payload lost its occurrence basis';
  end if;
  if saved.payload -> 'tables' -> 'focus_appointments'
      -> 0 ->> 'preparation_seconds' <> '600' then
    raise exception 'stored version 5 payload lost its preparation duration';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_cards'
      -> 0 ->> 'icon_key' <> 'lucide:book-open' then
    raise exception 'stored version 5 payload lost its custom icon key';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_failures'
      -> 0 ->> 'reviewed_at' <> '1763251200' then
    raise exception 'stored version 5 payload lost its reflection marker';
  end if;

  -- 这份载荷还必须是客户端能整体还原的：预约和失败记录引用的任务、卡片都在
  -- 同一份快照里，而不是悬空的外键。
  if jsonb_array_length(saved.payload -> 'tables' -> 'local_tasks') <> 1 then
    raise exception 'complete version 5 upload lost the task its appointment references';
  end if;
  if saved.payload -> 'tables' -> 'focus_appointments' -> 0 ->> 'task_id'
      is distinct from 'task-1' then
    raise exception 'complete version 5 upload lost the appointment task reference';
  end if;
  if saved.payload -> 'tables' -> 'local_goals' -> 0 ->> 'id'
      is distinct from 'goal-1' then
    raise exception 'complete version 5 upload lost the goal its task references';
  end if;

  -- Retrying the same request returns the version it produced.
  saved := public.save_cloud_business_snapshot(
    1, payload, 'probe-device', 'Probe device',
    '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null,
    'schema-v5-accept'
  );
  if saved.revision <> 1 then
    raise exception 'retried version 5 request produced a new revision';
  end if;
end
$accept_complete_version_five$;

-- A brand-new version 1 upload cannot represent any of the current domains.
do $reject_new_version_one$
declare
  legacy_payload jsonb := jsonb_build_object(
    'schemaVersion', '1',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object('local_goals', '[]'::jsonb)
  );
begin
  begin
    perform public.save_cloud_business_snapshot(
      1, legacy_payload, 'old-device', 'Old device',
      '2026-11-15T02:01:00Z'::timestamptz, 0
    );
    raise exception 'new version 1 upload was accepted';
  exception
    when sqlstate 'PT426' then
      if sqlerrm not like '%outdated%' then
        raise exception 'version 1 rejection did not ask for an upgrade: %', sqlerrm;
      end if;
  end;
  if (select revision from public.cloud_business_snapshots
      where user_id = auth.uid()) <> 1 then
    raise exception 'rejected version 1 upload changed the stored snapshot';
  end if;
end
$reject_new_version_one$;

-- A complete version 2 payload is complete for the older shape but still lacks
-- the recurrence domain and the group table, so a fresh version 2 write is
-- refused as a whole.
do $reject_complete_version_two$
declare
  core2_payload jsonb := jsonb_build_object(
    'schemaVersion', '2',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'focus_appointments', jsonb_build_array(jsonb_build_object(
        'user_id', current_setting('schema_v5_test.owner_id'),
        'id', 'appointment-1',
        'task_id', 'task-1',
        'preparation_seconds', 600
      ))
    )
  );
begin
  begin
    perform public.save_cloud_business_snapshot(
      1, core2_payload, 'core2-device', 'Core 2 device',
      '2026-11-15T02:02:00Z'::timestamptz, 1
    );
    raise exception 'complete version 2 upload was accepted as a new write';
  exception
    when sqlstate 'PT426' then
      if sqlerrm not like '%outdated%' then
        raise exception 'version 2 rejection did not ask for an upgrade: %', sqlerrm;
      end if;
  end;
  if (select revision from public.cloud_business_snapshots
      where user_id = auth.uid()) <> 1 then
    raise exception 'rejected version 2 upload changed the stored snapshot';
  end if;
  if (select payload -> 'tables' ->> 'local_schedules'
      from public.cloud_business_snapshots where user_id = auth.uid()) is null then
    raise exception 'rejected version 2 upload erased the stored schedules';
  end if;
end
$reject_complete_version_two$;

-- A complete version 3 payload still uses the retired table list.
do $reject_complete_version_three$
declare
  previous_payload jsonb := jsonb_build_object(
    'schemaVersion', '3',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb,
      'local_national_focus_requirement_versions', '[]'::jsonb
    )
  );
begin
  begin
    perform public.save_cloud_business_snapshot(
      1, previous_payload, 'v3-device', 'Version 3 device',
      '2026-11-15T02:03:00Z'::timestamptz, 0
    );
    raise exception 'version 3 upload was accepted as a new write';
  exception
    when sqlstate 'PT426' then
      if sqlerrm not like '%outdated%' then
        raise exception 'version 3 rejection did not ask for an upgrade: %', sqlerrm;
      end if;
  end;
  if (select revision from public.cloud_business_snapshots
      where user_id = auth.uid()) <> 1 then
    raise exception 'rejected version 3 upload changed the stored snapshot';
  end if;
end
$reject_complete_version_three$;

-- A complete version 4 payload (the previous current shape, still without any
-- national focus group) is refused with the same upgrade instruction.
do $reject_complete_version_four$
declare
  previous_payload jsonb := jsonb_build_object(
    'schemaVersion', '4',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb
    )
  );
begin
  begin
    perform public.save_cloud_business_snapshot(
      1, previous_payload, 'v4-device', 'Version 4 device',
      '2026-11-15T02:03:30Z'::timestamptz, 0
    );
    raise exception 'version 4 upload was accepted as a new write';
  exception
    when sqlstate 'PT426' then
      if sqlerrm not like '%outdated%' then
        raise exception 'version 4 rejection did not ask for an upgrade: %', sqlerrm;
      end if;
  end;
  if (select revision from public.cloud_business_snapshots
      where user_id = auth.uid()) <> 1 then
    raise exception 'rejected version 4 upload changed the stored snapshot';
  end if;
end
$reject_complete_version_four$;

-- 每一条 negative 都从"已被接受的那份完整载荷"出发，只改一个目标字段或删掉
-- 一个键；其它字段一律保持客户端真实形状。这样拒绝的原因只能是这一处，
-- 不会因为另一处也缺字段而假通过。每一条都断言错误码是 PT426、消息指名的
-- 是预期的那一类问题，并且快照 revision 没有变化。
do $reject_single_field_mutations$
declare
  base_payload jsonb;
  candidate jsonb;
  item record;
  cases jsonb := jsonb_build_array(
    jsonb_build_object('label', 'missing_schedules_table', 'op', 'remove', 'path', '{tables,local_schedules}', 'expect', 'owned schedules are missing'),
    jsonb_build_object('label', 'missing_recurrence_table', 'op', 'remove', 'path', '{tables,local_schedule_recurrences}', 'expect', 'schedule recurrence rules are missing'),
    jsonb_build_object('label', 'missing_preparation_seconds', 'op', 'remove', 'path', '{tables,focus_appointments,0,preparation_seconds}', 'expect', 'preparation duration is missing'),
    jsonb_build_object('label', 'icon_key_missing', 'op', 'remove', 'path', '{tables,local_national_focus_cards,0,icon_key}', 'expect', 'icon keys are malformed'),
    jsonb_build_object('label', 'icon_key_empty', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,icon_key}', 'expect', 'icon keys are malformed', 'value', to_jsonb(''::text)),
    jsonb_build_object('label', 'icon_key_leading_space', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,icon_key}', 'expect', 'icon keys are malformed', 'value', to_jsonb(' lucide:book-open'::text)),
    jsonb_build_object('label', 'icon_key_number', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,icon_key}', 'expect', 'icon keys are malformed', 'value', to_jsonb(42)),
    jsonb_build_object('label', 'weekdays_native_array', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', '[1]'::jsonb),
    jsonb_build_object('label', 'weekdays_bad_json_text', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('[1'::text)),
    jsonb_build_object('label', 'weekdays_non_array_text', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('1'::text)),
    jsonb_build_object('label', 'weekdays_fractional', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('[1.5]'::text)),
    jsonb_build_object('label', 'weekdays_zero', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('[0]'::text)),
    jsonb_build_object('label', 'weekdays_eight', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('[8]'::text)),
    jsonb_build_object('label', 'weekdays_duplicate', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('[1,1]'::text)),
    jsonb_build_object('label', 'weekdays_empty_weekly', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', to_jsonb('[]'::text)),
    jsonb_build_object('label', 'weekdays_null', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed', 'value', 'null'::jsonb),
    jsonb_build_object('label', 'weekdays_missing', 'op', 'remove', 'path', '{tables,local_schedule_recurrences,0,weekdays}', 'expect', 'rules are malformed'),
    jsonb_build_object('label', 'frequency_unknown', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,frequency}', 'expect', 'rules are malformed', 'value', to_jsonb('yearly'::text)),
    jsonb_build_object('label', 'frequency_daily_with_weekdays', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,frequency}', 'expect', 'rules are malformed', 'value', to_jsonb('daily'::text)),
    jsonb_build_object('label', 'time_zone_unknown', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,time_zone_id}', 'expect', 'rules are malformed', 'value', to_jsonb('Mars/Olympus'::text)),
    jsonb_build_object('label', 'first_date_feb30', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,first_date}', 'expect', 'rules are malformed', 'value', to_jsonb('2026-02-30'::text)),
    jsonb_build_object('label', 'first_date_month13', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,first_date}', 'expect', 'rules are malformed', 'value', to_jsonb('2026-13-01'::text)),
    jsonb_build_object('label', 'first_date_year0', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,first_date}', 'expect', 'rules are malformed', 'value', to_jsonb('0000-01-01'::text)),
    jsonb_build_object('label', 'end_date_before_first', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,end_date}', 'expect', 'rules are malformed', 'value', to_jsonb('2026-11-01'::text)),
    jsonb_build_object('label', 'end_date_not_a_date', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,end_date}', 'expect', 'rules are malformed', 'value', to_jsonb('not-a-date'::text)),
    jsonb_build_object('label', 'shift_days_fractional', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,shift_days}', 'expect', 'rules are malformed', 'value', to_jsonb(3.5)),
    jsonb_build_object('label', 'shift_days_huge', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,shift_days}', 'expect', 'rules are malformed', 'value', to_jsonb(1000000000000000)),
    jsonb_build_object('label', 'start_minutes_overflow', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,start_minutes_of_day}', 'expect', 'rules are malformed', 'value', to_jsonb(1440)),
    jsonb_build_object('label', 'duration_zero', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,duration_minutes}', 'expect', 'rules are malformed', 'value', to_jsonb(0)),
    jsonb_build_object('label', 'day_span_zero', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,day_span}', 'expect', 'rules are malformed', 'value', to_jsonb(0)),
    jsonb_build_object('label', 'all_day_two', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,all_day}', 'expect', 'rules are malformed', 'value', to_jsonb(2)),
    jsonb_build_object('label', 'title_empty', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,title}', 'expect', 'rules are malformed', 'value', to_jsonb(''::text)),
    jsonb_build_object('label', 'notes_missing', 'op', 'remove', 'path', '{tables,local_schedule_recurrences,0,notes}', 'expect', 'rules are malformed'),
    jsonb_build_object('label', 'task_id_wrong_type', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,task_id}', 'expect', 'rules are malformed', 'value', to_jsonb(42)),
    jsonb_build_object('label', 'rule_user_other', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,user_id}', 'expect', 'rules are malformed', 'value', to_jsonb('00000000-0000-0000-0000-000000000001'::text)),
    jsonb_build_object('label', 'rule_id_empty', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,id}', 'expect', 'rules are malformed', 'value', to_jsonb(''::text)),
    jsonb_build_object('label', 'created_at_string', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,created_at}', 'expect', 'rules are malformed', 'value', to_jsonb('x'::text)),
    jsonb_build_object('label', 'instance_recurrence_id_null', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_id}', 'expect', 'identity is malformed', 'value', 'null'::jsonb),
    jsonb_build_object('label', 'instance_series_null', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_series_id}', 'expect', 'identity is malformed', 'value', 'null'::jsonb),
    jsonb_build_object('label', 'instance_date_feb30', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_date}', 'expect', 'identity is malformed', 'value', to_jsonb('2026-02-30'::text)),
    jsonb_build_object('label', 'instance_zone_unknown', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_time_zone_id}', 'expect', 'identity is malformed', 'value', to_jsonb('Mars/Olympus'::text)),
    jsonb_build_object('label', 'instance_zone_mismatch', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_time_zone_id}', 'expect', 'identity is malformed', 'value', to_jsonb('Europe/Paris'::text)),
    jsonb_build_object('label', 'instance_rule_unknown', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_id}', 'expect', 'identity is malformed', 'value', to_jsonb('rule-2'::text)),
    jsonb_build_object('label', 'instance_start_minutes_overflow', 'op', 'set', 'path', '{tables,local_schedules,0,recurrence_start_minutes}', 'expect', 'identity is malformed', 'value', to_jsonb(1440)),
    jsonb_build_object('label', 'instance_start_minutes_missing', 'op', 'remove', 'path', '{tables,local_schedules,0,recurrence_start_minutes}', 'expect', 'identity is malformed'),
    jsonb_build_object('label', 'instance_exception_two', 'op', 'set', 'path', '{tables,local_schedules,0,is_recurrence_exception}', 'expect', 'identity is malformed', 'value', to_jsonb(2)),
    jsonb_build_object('label', 'instance_cancelled_string', 'op', 'set', 'path', '{tables,local_schedules,0,is_recurrence_cancelled}', 'expect', 'identity is malformed', 'value', to_jsonb('0'::text)),
    jsonb_build_object('label', 'instance_completed_at_missing', 'op', 'remove', 'path', '{tables,local_schedules,0,completed_at}', 'expect', 'identity is malformed'),
    jsonb_build_object('label', 'instance_origin_missing', 'op', 'remove', 'path', '{tables,local_schedules,0,origin}', 'expect', 'identity is malformed'),
    jsonb_build_object('label', 'rule_reminder_negative', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb(-1)),
    jsonb_build_object('label', 'rule_reminder_over_max', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb(10081)),
    jsonb_build_object('label', 'rule_reminder_fractional', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb(1.5)),
    jsonb_build_object('label', 'rule_reminder_string', 'op', 'set', 'path', '{tables,local_schedule_recurrences,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb('30'::text)),
    jsonb_build_object('label', 'rule_reminder_missing', 'op', 'remove', 'path', '{tables,local_schedule_recurrences,0,reminder_minutes_before}', 'expect', 'rules are malformed'),
    jsonb_build_object('label', 'instance_reminder_negative', 'op', 'set', 'path', '{tables,local_schedules,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb(-1)),
    jsonb_build_object('label', 'instance_reminder_over_max', 'op', 'set', 'path', '{tables,local_schedules,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb(10081)),
    jsonb_build_object('label', 'instance_reminder_fractional', 'op', 'set', 'path', '{tables,local_schedules,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb(1.5)),
    jsonb_build_object('label', 'instance_reminder_string', 'op', 'set', 'path', '{tables,local_schedules,0,reminder_minutes_before}', 'expect', 'reminder offsets are malformed', 'value', to_jsonb('30'::text)),
    jsonb_build_object('label', 'instance_reminder_missing', 'op', 'remove', 'path', '{tables,local_schedules,0,reminder_minutes_before}', 'expect', 'identity is malformed'),
    jsonb_build_object('label', 'groups_table_missing', 'op', 'remove', 'path', '{tables,local_national_focus_groups}', 'expect', 'national focus groups are missing'),
    jsonb_build_object('label', 'groups_table_not_array', 'op', 'set', 'path', '{tables,local_national_focus_groups}', 'expect', 'national focus groups are missing', 'value', 'null'::jsonb),
    jsonb_build_object('label', 'group_row_not_object', 'op', 'set', 'path', '{tables,local_national_focus_groups,0}', 'expect', 'national focus groups are malformed', 'value', to_jsonb('group-1'::text)),
    jsonb_build_object('label', 'group_id_empty', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,id}', 'expect', 'national focus groups are malformed', 'value', to_jsonb(''::text)),
    jsonb_build_object('label', 'group_name_empty', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,name}', 'expect', 'national focus groups are malformed', 'value', to_jsonb('   '::text)),
    jsonb_build_object('label', 'group_icon_empty', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,icon_key}', 'expect', 'national focus groups are malformed', 'value', to_jsonb(''::text)),
    jsonb_build_object('label', 'group_icon_leading_space', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,icon_key}', 'expect', 'national focus groups are malformed', 'value', to_jsonb(' lucide:layers'::text)),
    jsonb_build_object('label', 'group_allowed_negative', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,allowed_failures}', 'expect', 'national focus groups are malformed', 'value', to_jsonb(-1)),
    jsonb_build_object('label', 'group_allowed_fractional', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,allowed_failures}', 'expect', 'national focus groups are malformed', 'value', to_jsonb(1.5)),
    jsonb_build_object('label', 'group_allowed_huge', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,allowed_failures}', 'expect', 'national focus groups are malformed', 'value', to_jsonb(2147483648)),
    jsonb_build_object('label', 'group_created_at_string', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,created_at}', 'expect', 'national focus groups are malformed', 'value', to_jsonb('x'::text)),
    jsonb_build_object('label', 'group_user_other', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,user_id}', 'expect', 'national focus groups are malformed', 'value', to_jsonb('00000000-0000-0000-0000-000000000001'::text)),
    jsonb_build_object('label', 'group_unknown_key', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,unexpected}', 'expect', 'national focus groups are malformed', 'value', to_jsonb('must be rejected'::text)),
    jsonb_build_object('label', 'group_parent_both', 'op', 'set', 'path', '{tables,local_national_focus_groups,0,parent_card_id}', 'expect', 'national focus groups are malformed', 'value', to_jsonb('card-3'::text), 'path2', '{tables,local_national_focus_groups,0,parent_group_id}', 'value2', to_jsonb('group-1'::text)),
    jsonb_build_object('label', 'card_group_id_missing', 'op', 'remove', 'path', '{tables,local_national_focus_cards,0,group_id}', 'expect', 'card group links are malformed'),
    jsonb_build_object('label', 'card_parent_group_id_missing', 'op', 'remove', 'path', '{tables,local_national_focus_cards,0,parent_group_id}', 'expect', 'card group links are malformed'),
    jsonb_build_object('label', 'card_cascade_source_group_id_missing', 'op', 'remove', 'path', '{tables,local_national_focus_cards,0,cascade_source_group_id}', 'expect', 'card group links are malformed'),
    jsonb_build_object('label', 'card_group_id_empty', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,group_id}', 'expect', 'card group links are malformed', 'value', to_jsonb(''::text)),
    jsonb_build_object('label', 'card_group_id_leading_space', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,group_id}', 'expect', 'card group links are malformed', 'value', to_jsonb(' group-1'::text)),
    jsonb_build_object('label', 'card_group_id_number', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,group_id}', 'expect', 'card group links are malformed', 'value', to_jsonb(42)),
    jsonb_build_object('label', 'card_member_with_parent', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,parent_id}', 'expect', 'card group links are malformed', 'value', to_jsonb('card-3'::text)),
    jsonb_build_object('label', 'card_member_not_in_tree', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,is_in_tree}', 'expect', 'card group links are malformed', 'value', to_jsonb(0)),
    jsonb_build_object('label', 'card_parent_both', 'op', 'set', 'path', '{tables,local_national_focus_cards,2,parent_id}', 'expect', 'card group links are malformed', 'value', to_jsonb('card-3'::text), 'path2', '{tables,local_national_focus_cards,2,parent_group_id}', 'value2', to_jsonb('group-1'::text)),
    jsonb_build_object('label', 'card_cascade_both', 'op', 'set', 'path', '{tables,local_national_focus_cards,2,cascade_source_card_id}', 'expect', 'card group links are malformed', 'value', to_jsonb('card-1'::text), 'path2', '{tables,local_national_focus_cards,2,cascade_source_group_id}', 'value2', to_jsonb('group-1'::text)),
    -- 卡片行的归属由更早的图标键检查先一步拒绝（同一谓词里要求 user_id = owner），
    -- 因此这里断言的是那一类消息，而不是组链接那一类。
    jsonb_build_object('label', 'card_user_other', 'op', 'set', 'path', '{tables,local_national_focus_cards,0,user_id}', 'expect', 'icon keys are malformed', 'value', to_jsonb('00000000-0000-0000-0000-000000000001'::text)),
    jsonb_build_object('label', 'tree_snapshot_missing', 'op', 'remove', 'path', '{tables,local_national_focus_failures,0,tree_snapshot}', 'expect', 'failure tree snapshots are malformed'),
    jsonb_build_object('label', 'tree_snapshot_legacy_array', 'op', 'set', 'path', '{tables,local_national_focus_failures,0,tree_snapshot}', 'expect', 'failure tree snapshots are malformed', 'value', to_jsonb('[]'::text)),
    jsonb_build_object('label', 'tree_snapshot_not_json', 'op', 'set', 'path', '{tables,local_national_focus_failures,0,tree_snapshot}', 'expect', 'failure tree snapshots are malformed', 'value', to_jsonb('[{'::text)),
    jsonb_build_object('label', 'tree_snapshot_missing_groups', 'op', 'set', 'path', '{tables,local_national_focus_failures,0,tree_snapshot}', 'expect', 'failure tree snapshots are malformed', 'value', to_jsonb('{"cards": []}'::text)),
    jsonb_build_object('label', 'tree_snapshot_native_object', 'op', 'set', 'path', '{tables,local_national_focus_failures,0,tree_snapshot}', 'expect', 'failure tree snapshots are malformed', 'value', jsonb_build_object('cards', '[]'::jsonb, 'groups', '[]'::jsonb))
  );
begin
  select payload into base_payload
  from public.cloud_business_snapshots
  where user_id = auth.uid();
  for item in select * from jsonb_to_recordset(cases) as rec(
      label text, op text, path text, value jsonb, path2 text, value2 jsonb,
      expect text)
  loop
    if item.op = 'set' then
      candidate := jsonb_set(
        base_payload, item.path::text[], coalesce(item.value, 'null'::jsonb), true);
      if item.path2 is not null then
        candidate := jsonb_set(
          candidate, item.path2::text[], coalesce(item.value2, 'null'::jsonb), true);
      end if;
    else
      candidate := base_payload #- item.path::text[];
    end if;
    if candidate = base_payload then
      raise exception 'mutation % did not change the payload', item.label;
    end if;
    begin
      perform public.save_cloud_business_snapshot(
        1, candidate, 'mutation-device', 'Mutation device',
        '2026-11-15T02:04:00Z'::timestamptz, 3
      );
      raise exception 'mutation % was accepted', item.label;
    exception
      when sqlstate 'PT426' then
        if sqlerrm not like '%' || item.expect || '%' then
          raise exception 'mutation % was rejected for the wrong reason: %',
            item.label, sqlerrm;
        end if;
    end;
  end loop;
  if (select revision from public.cloud_business_snapshots
      where user_id = auth.uid()) <> 1 then
    raise exception 'rejected field mutations changed the stored snapshot';
  end if;
end
$reject_single_field_mutations$;

-- The upload contract tolerates a group whose members were all deleted (the
-- client's record reset keeps authored groups and can therefore export one).
-- Member-count rules belong to the MCP write path, not to the whole upload.
do $accept_group_without_members$
declare
  owner_id text := current_setting('schema_v5_test.owner_id');
  base_payload jsonb;
  candidate jsonb;
  saved public.cloud_business_snapshots;
begin
  select payload into base_payload
  from public.cloud_business_snapshots
  where user_id = auth.uid();
  candidate := jsonb_set(
    jsonb_set(
      base_payload,
      '{tables,local_national_focus_cards}',
      (
        select jsonb_agg(
          jsonb_set(card, '{group_id}', 'null'::jsonb) order by ordinality)
        from jsonb_array_elements(
          base_payload -> 'tables' -> 'local_national_focus_cards'
        ) with ordinality as card_rows(card, ordinality)
      )
    ),
    '{tables,local_national_focus_groups}',
    jsonb_build_array(jsonb_build_object(
      'user_id', owner_id,
      'id', 'group-empty',
      'name', '空组',
      'icon_key', null,
      'parent_card_id', null,
      'parent_group_id', null,
      'allowed_failures', 0,
      'created_at', 1763251200,
      'updated_at', 1763251200
    ))
  );
  saved := public.save_cloud_business_snapshot(
    1, candidate, 'empty-group-device', 'Empty group device',
    '2026-11-15T02:05:00Z'::timestamptz, 3, null, null, null,
    'schema-v5-empty-group'
  );
  if saved.revision <> 2 then
    raise exception 'version 5 group without members was not stored as revision 2';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_groups'
      -> 0 ->> 'id' <> 'group-empty' then
    raise exception 'version 5 group without members was not stored';
  end if;
  if saved.payload -> 'tables' -> 'local_national_focus_groups'
      -> 0 ->> 'allowed_failures' <> '0' then
    raise exception 'version 5 group without members lost its tolerance';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(
      saved.payload -> 'tables' -> 'local_national_focus_cards') as card
    where jsonb_typeof(card -> 'group_id') <> 'null'
  ) then
    raise exception 'version 5 group without members kept a stale member link';
  end if;
end
$accept_group_without_members$;

-- Compare-and-swap still guards complete version 5 writes.
do $keep_cas_guard$
declare
  payload jsonb := jsonb_build_object(
    'schemaVersion', '5',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb,
      'local_national_focus_groups', '[]'::jsonb
    )
  );
begin
  begin
    perform public.save_cloud_business_snapshot(
      0, payload, 'probe-device', 'Probe device',
      '2026-11-15T02:06:00Z'::timestamptz, 0
    );
    raise exception 'stale revision was accepted';
  exception
    when sqlstate 'PT409' then null;
  end;
end
$keep_cas_guard$;

reset role;

-- Trusted-session evidence: the RPC archived the accepted upload and recorded
-- its request ledger entry, which the authenticated role cannot see.
do $private_upload_evidence$
declare
  owner_id uuid := current_setting('schema_v5_test.owner_id')::uuid;
  archived integer;
  ledger integer;
begin
  select count(*) into archived
  from public.cloud_business_snapshot_history
  where user_id = owner_id
    and revision = 1
    and request_id = 'schema-v5-accept';
  if archived <> 1 then
    raise exception 'complete version 5 upload was not archived with its request id';
  end if;
  select count(*) into ledger
  from public.cloud_business_snapshot_upload_requests
  where user_id = owner_id
    and request_id = 'schema-v5-accept'
    and revision = 1;
  if ledger <> 1 then
    raise exception 'complete version 5 upload did not record its request ledger entry';
  end if;
end
$private_upload_evidence$;

-- Seed a request committed before this migration: a version 4 upload that
-- already has its ledger entry and an archived history row.
do $seed_committed_version_four$
declare
  owner_id uuid := current_setting('schema_v5_test.owner_id')::uuid;
  previous_payload jsonb := jsonb_build_object(
    'schemaVersion', '4',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb
    )
  );
begin
  insert into public.cloud_business_snapshot_history (
    user_id, revision, payload, device_id, device_name, data_updated_at,
    uploaded_at, row_count, request_id
  ) values (
    owner_id, 7, previous_payload, 'legacy-device', 'Legacy device',
    '2026-11-15T00:30:00Z'::timestamptz, '2026-11-15T00:30:00Z'::timestamptz,
    0, 'schema-v5-committed-v4'
  );
  insert into public.cloud_business_snapshot_upload_requests (
    user_id, request_id, revision, payload_fingerprint
  ) values (
    owner_id, 'schema-v5-committed-v4', 7, md5(previous_payload::text)
  );
end
$seed_committed_version_four$;

set local role authenticated;
do $owner_claim_again$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('schema_v5_test.owner_id'),
    true
  );
end
$owner_claim_again$;

-- The ledger is consulted before the version check: a request committed before
-- the upgrade is replayed read-only instead of being rejected as outdated.
do $replay_committed_version_four$
declare
  previous_payload jsonb := jsonb_build_object(
    'schemaVersion', '4',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb
    )
  );
  changed_payload jsonb := jsonb_build_object(
    'schemaVersion', '4',
    'userId', current_setting('schema_v5_test.owner_id'),
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', jsonb_build_array(jsonb_build_object(
        'user_id', current_setting('schema_v5_test.owner_id'),
        'id', 'goal-1'
      )),
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb
    )
  );
  saved public.cloud_business_snapshots;
begin
  saved := public.save_cloud_business_snapshot(
    2, previous_payload, 'probe-device', 'Probe device',
    '2026-11-15T02:07:00Z'::timestamptz, 0, null, null, null,
    'schema-v5-committed-v4'
  );
  if saved.revision <> 7 or saved.payload ->> 'schemaVersion' <> '4' then
    raise exception 'committed version 4 replay did not return its own revision';
  end if;
  if (select revision from public.cloud_business_snapshots
      where user_id = auth.uid()) <> 2 then
    raise exception 'committed version 4 replay wrote the current snapshot';
  end if;

  -- Same request id with different content still conflicts.
  begin
    perform public.save_cloud_business_snapshot(
      2, changed_payload, 'probe-device', 'Probe device',
      '2026-11-15T02:07:30Z'::timestamptz, 0, null, null, null,
      'schema-v5-committed-v4'
    );
    raise exception 'reused request id with different data was accepted';
  exception
    when sqlstate 'PT422' then null;
  end;
end
$replay_committed_version_four$;

reset role;

-- 合法提醒偏移必须能完整往返：0、上边界 10080 与 null（不提醒）都既属于
-- 客户端契约，也必须被服务端接受。每条都用新 revision 写入，读回的载荷里
-- 规则模板与实例值都必须与写入一致。
set local role authenticated;
do $owner_claim_for_reminder_bounds$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('schema_v5_test.owner_id'),
    true
  );
end
$owner_claim_for_reminder_bounds$;

do $accept_reminder_bounds$
declare
  base_payload jsonb;
  candidate jsonb;
  saved public.cloud_business_snapshots;
  revision integer;
  item record;
  cases jsonb := jsonb_build_array(
    jsonb_build_object('label', 'zero', 'rule', to_jsonb(0), 'instance', to_jsonb(0)),
    jsonb_build_object('label', 'upper', 'rule', to_jsonb(10080), 'instance', to_jsonb(10080)),
    jsonb_build_object('label', 'unset', 'rule', 'null'::jsonb, 'instance', 'null'::jsonb)
  );
begin
  select payload, snapshot.revision into base_payload, revision
  from public.cloud_business_snapshots as snapshot
  where user_id = auth.uid();
  -- jsonb_to_recordset 会把 JSON null 变成 SQL NULL，而 jsonb_set 收到 SQL
  -- NULL 新值时整份载荷会变成 NULL（随后被入站校验拒绝）。先归一成 jsonb 的
  -- null，才能真的把该键设成 null 并原样读回。
  for item in
    select rec.label,
           coalesce(rec.rule, 'null'::jsonb) as rule,
           coalesce(rec.instance, 'null'::jsonb) as instance
    from jsonb_to_recordset(cases) as rec(
      label text, rule jsonb, instance jsonb)
  loop
    candidate := jsonb_set(
      jsonb_set(
        base_payload,
        '{tables,local_schedule_recurrences,0,reminder_minutes_before}',
        item.rule,
        true
      ),
      '{tables,local_schedules,0,reminder_minutes_before}',
      item.instance,
      true
    );
    saved := public.save_cloud_business_snapshot(
      revision, candidate, 'bound-device', 'Bound device',
      '2026-11-15T02:08:00Z'::timestamptz, 3, null, null, null,
      'schema-v5-reminder-' || item.label
    );
    revision := revision + 1;
    if saved.revision <> revision then
      raise exception 'reminder bound % was not stored as the next revision',
        item.label;
    end if;
    if saved.payload -> 'tables' -> 'local_schedule_recurrences' -> 0
        -> 'reminder_minutes_before' is distinct from item.rule then
      raise exception 'rule reminder bound % did not round-trip', item.label;
    end if;
    if saved.payload -> 'tables' -> 'local_schedules' -> 0
        -> 'reminder_minutes_before' is distinct from item.instance then
      raise exception 'instance reminder bound % did not round-trip', item.label;
    end if;
    base_payload := saved.payload;
  end loop;
end
$accept_reminder_bounds$;

reset role;

-- Rows already stored as version 4 stay readable and are not rewritten by the
-- migration. The analysis entrypoint's own contract (including
-- unsupported_snapshot for partial shapes) is covered by its dedicated probe.
do $seed_stored_version_four$
declare
  owner_id uuid := current_setting('schema_v5_test.owner_id')::uuid;
  previous_payload jsonb := jsonb_build_object(
    'schemaVersion', '4',
    'userId', owner_id::text,
    'tables', jsonb_build_object(
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'local_goals', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb
    )
  );
begin
  update public.cloud_business_snapshots
  set payload = previous_payload
  where user_id = owner_id;
end
$seed_stored_version_four$;

set local role authenticated;
do $owner_claim_final$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('schema_v5_test.owner_id'),
    true
  );
end
$owner_claim_final$;

do $stored_version_four_stays_readable$
declare
  stored jsonb;
begin
  select payload into stored
  from public.cloud_business_snapshots
  where user_id = auth.uid();
  if stored ->> 'schemaVersion' <> '4' then
    raise exception 'stored version 4 row was rewritten to %', stored ->> 'schemaVersion';
  end if;
  if jsonb_typeof(stored -> 'tables' -> 'focus_appointments') <> 'array' then
    raise exception 'stored version 4 row lost its appointment table';
  end if;
end
$stored_version_four_stays_readable$;

rollback;
