-- Rollback-only probe for whole-snapshot version 7 (v6 shape + the two v7
-- business tables: minimalist Quick Notes and the National Focus manual
-- lighting log).
-- Run against an isolated Supabase project after applying
-- 202612120001_cloud_snapshot_schema_v7.sql (and the migrations it builds on).
-- Requires one isolated active user identity; every step is asserted and the
-- whole script rolls back. No production project is contacted.
--
-- Version 7 is the current union shape: everything version 6 carried, plus
-- local_quick_notes (one short sentence anchored to the account civil day,
-- optional single tag) and local_national_focus_lighting_logs (manual lighting
-- milestones with card_id, lit_at and date_key). Classification values are
-- strictly elite | regular; a legacy both is normalized to regular. Fresh
-- uploads must be complete 7; versions 1 through 6 are refused with PT426.
-- Compare-and-swap is unchanged.

begin;

do $setup$
declare
  owner_id uuid;
begin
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
  perform set_config('schema_v7_test.owner_id', owner_id::text, true);
end
$setup$;

set local role authenticated;
do $owner_claim$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('schema_v7_test.owner_id'),
    true
  );
end
$owner_claim$;

do $accept_complete_version_six$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  payload jsonb := replace(
    $snapshot_v5_fixture$

  {
    "schemaVersion": 7,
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
          "national_focus_card_id": null,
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
          "national_focus_card_id": null,
          "created_at": 1763251200,
          "updated_at": 1763251200
        }
      ],
      "local_national_focus_card_edits": [],
      "local_quick_notes": [
        {
          "user_id": "__OWNER_ID__",
          "id": "note-1",
          "date_key": "2026-11-16",
          "text": "今天状态不错",
          "tag": "mood",
          "created_at": 1763251200,
          "updated_at": 1763251200
        }
      ],
      "local_national_focus_lighting_logs": [
        {
          "user_id": "__OWNER_ID__",
          "id": "lighting-1",
          "card_id": "card-1",
          "lit_at": 1763251200,
          "date_key": "2026-11-16"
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
    'schema-v7-accept'
  );
  if saved.revision <> 1 or saved.payload ->> 'schemaVersion' <> '7' then
    raise exception 'complete version 7 upload was not stored as revision 1';
  end if;
  if (select count(*) from jsonb_object_keys(saved.payload -> 'tables')) <> 22 then
    raise exception 'complete version 7 upload did not store exactly 22 tables';
  end if;
  if jsonb_typeof(saved.payload -> 'tables' -> 'local_quick_notes')
      is distinct from 'array' then
    raise exception 'stored version 7 payload lost the quick notes table';
  end if;
  if jsonb_typeof(
      saved.payload -> 'tables' -> 'local_national_focus_lighting_logs')
      is distinct from 'array' then
    raise exception 'stored version 7 payload lost the lighting log table';
  end if;
  if jsonb_typeof(saved.payload -> 'tables' -> 'local_national_focus_card_edits')
      is distinct from 'array' then
    raise exception 'stored version 7 payload lost the card edit history table';
  end if;
  if not jsonb_exists(
      saved.payload -> 'tables' -> 'local_schedules' -> 0,
      'national_focus_card_id') then
    raise exception 'stored version 7 payload lost the schedule lighting-plan link column';
  end if;
  if not jsonb_exists(
      saved.payload -> 'tables' -> 'local_schedule_recurrences' -> 0,
      'national_focus_card_id') then
    raise exception 'stored version 7 payload lost the recurrence lighting-plan link column';
  end if;

  -- Retrying the same request returns the revision it produced, not a new one.
  saved := public.save_cloud_business_snapshot(
    1, payload, 'probe-device', 'Probe device',
    '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null,
    'schema-v7-accept'
  );
  if saved.revision <> 1 then
    raise exception 'retried version 7 request produced a new revision';
  end if;
end
$accept_complete_version_six$;

-- Every older complete version is refused: the remedy is the same for all of
-- them (upgrade the client, then upload), so the code is PT426.
do $reject_older_versions$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  payload jsonb;
  version text;
begin
  foreach version in array array['1', '2', '3', '4', '5', '6'] loop
    payload := jsonb_build_object(
      'schemaVersion', version,
      'userId', owner_id,
      'tables', jsonb_build_object('local_goals', '[]'::jsonb)
    );
    begin
      perform public.save_cloud_business_snapshot(
        1, payload, 'probe-device', 'Probe device',
        '2026-11-15T02:00:00Z'::timestamptz, 0, null, null, null, null
      );
      raise exception 'version % upload was accepted by the version 7 writer', version;
    exception
      when sqlstate 'PT426' then null;
    end;
  end loop;
end
$reject_older_versions$;

-- A version 7 payload without the card edit table is incomplete.
do $reject_missing_card_edits$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  payload jsonb := jsonb_build_object(
    'schemaVersion', '7',
    'userId', owner_id,
    'tables', jsonb_build_object('local_goals', '[]'::jsonb)
  );
begin
  begin
    perform public.save_cloud_business_snapshot(
      1, payload, 'probe-device', 'Probe device',
      '2026-11-15T02:00:00Z'::timestamptz, 0, null, null, null, null
    );
    raise exception 'incomplete version 7 payload was accepted';
  exception
    when sqlstate 'PT426' then null;
  end;
end
$reject_missing_card_edits$;

-- A card edit row with an unknown source is malformed: the column only ever
-- carries 'app' or 'mcp', and a third value would let a client launder an
-- external write as a local edit.
do $reject_bad_edit_source$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  table_set jsonb;
begin
  select saved.payload -> 'tables' into table_set
  from public.cloud_business_snapshots as saved
  where saved.user_id = auth.uid();

  table_set := jsonb_set(
    table_set,
    '{local_national_focus_card_edits}',
    jsonb_build_array(
      jsonb_build_object(
        'user_id', owner_id,
        'id', 'edit-1',
        'card_id', 'card-1',
        'edited_at', 1763251200,
        'source', 'user',
        'operation', 'edit_card',
        'name', '演示卡',
        'action', '动作',
        'exception_notes', null,
        'active_strengthening_level', null,
        'strengthening_levels_json', '[]',
        'changed_fields_json', '["action"]'
      )
    )
  );

  begin
    perform public.save_cloud_business_snapshot(
      1,
      jsonb_build_object(
        'schemaVersion', '7',
        'userId', owner_id,
        'tables', table_set
      ),
      'probe-device', 'Probe device',
      '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null, null
    );
    raise exception 'card edit row with an unknown source was accepted';
  exception
    when sqlstate 'PT426' then null;
  end;
end
$reject_bad_edit_source$;

-- A card edit that references a card absent from the same snapshot is
-- malformed: restoring it would leave a history row pointing at nothing.
do $reject_dangling_edit$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  table_set jsonb;
begin
  select saved.payload -> 'tables' into table_set
  from public.cloud_business_snapshots as saved
  where saved.user_id = auth.uid();

  table_set := jsonb_set(
    table_set,
    '{local_national_focus_card_edits}',
    jsonb_build_array(
      jsonb_build_object(
        'user_id', owner_id,
        'id', 'edit-2',
        'card_id', 'card-that-does-not-exist',
        'edited_at', 1763251200,
        'source', 'app',
        'operation', 'edit_card',
        'name', '演示卡',
        'action', '动作',
        'exception_notes', null,
        'active_strengthening_level', null,
        'strengthening_levels_json', '[]',
        'changed_fields_json', '["action"]'
      )
    )
  );

  begin
    perform public.save_cloud_business_snapshot(
      1,
      jsonb_build_object(
        'schemaVersion', '7',
        'userId', owner_id,
        'tables', table_set
      ),
      'probe-device', 'Probe device',
      '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null, null
    );
    raise exception 'card edit pointing at a missing card was accepted';
  exception
    when sqlstate 'PT426' then null;
  end;
end
$reject_dangling_edit$;

-- A schedule that carries both a task and a national focus card is malformed:
-- the two links are mutually exclusive, one schedule serves one goal.
do $reject_double_link$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  schedules jsonb;
begin
  select saved.payload -> 'tables' -> 'local_schedules' into schedules
  from public.cloud_business_snapshots as saved
  where saved.user_id = auth.uid();

  schedules := jsonb_set(schedules, '{0,task_id}', '"task-1"'::jsonb);
  schedules := jsonb_set(
    schedules, '{0,national_focus_card_id}', '"card-1"'::jsonb
  );

  begin
    perform public.save_cloud_business_snapshot(
      1,
      jsonb_build_object(
        'schemaVersion', '7',
        'userId', owner_id,
        'tables', jsonb_set(
          (select saved.payload -> 'tables'
           from public.cloud_business_snapshots as saved
           where saved.user_id = auth.uid()),
          '{local_schedules}', schedules
        )
      ),
      'probe-device', 'Probe device',
      '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null, null
    );
    raise exception 'schedule with both a task and a card link was accepted';
  exception
    when sqlstate 'PT426' then null;
  end;
end
$reject_double_link$;

-- v7 收窄了任务分类：与目标一样只接受 elite / regular。旧 both 必须由
-- 客户端在导入时归一为 regular；服务端放行 unknown 值会让读取端拿到无法
-- 渲染的分类，因此整份拒绝。
do $reject_unknown_task_classification$
declare
  owner_id text := current_setting('schema_v7_test.owner_id');
  table_set jsonb;
  tasks jsonb;
begin
  select saved.payload -> 'tables' into table_set
  from public.cloud_business_snapshots as saved
  where saved.user_id = auth.uid();

  tasks := table_set -> 'local_tasks';
  tasks := jsonb_set(tasks, '{0,classification}', '"both"'::jsonb);

  begin
    perform public.save_cloud_business_snapshot(
      1,
      jsonb_build_object(
        'schemaVersion', '7',
        'userId', owner_id,
        'tables', jsonb_set(table_set, '{local_tasks}', tasks)
      ),
      'probe-device', 'Probe device',
      '2026-11-15T02:00:00Z'::timestamptz, 3, null, null, null, null
    );
    raise exception 'task with legacy classification both was accepted';
  exception
    when sqlstate 'PT426' then null;
  end;
end
$reject_unknown_task_classification$;

rollback;
