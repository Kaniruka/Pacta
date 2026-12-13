-- Rollback-only checks for T08 open-capabilities RPCs (R4/R5/R6):
--   * active-grant rename / lease extension and immutable historical audit labels;
--   * the `grant_label（MCP）` cloud source label (no middle dot);
--   * per-connection schedule_access gating, busy-only anonymisation and the
--     constrained lighting-plan schedule write (non-lighting rows preserved);
--   * the constrained failure-review writeback (only the editable layer).
-- Run only in an isolated Supabase project after applying
-- 202612130002_open_capabilities_r4_r5_r6.sql (and the migrations it builds on):
--   supabase db query --linked -f supabase/tests/open_capabilities_r4_r5_r6.sql
-- Creates transaction-local test identities; no ordinary user is selected or
-- modified, and everything below is rolled back.

begin;

do $setup$
declare
  owner_id uuid := gen_random_uuid();
  other_id uuid := gen_random_uuid();
  busy_token text := 'pacta_mcp_' || repeat('3', 64);
  busy_hash text := encode(sha256(convert_to(busy_token, 'UTF8')), 'hex');
  expired_token text := 'pacta_mcp_' || repeat('4', 64);
  expired_hash text := encode(sha256(convert_to(expired_token, 'UTF8')), 'hex');
  busy_grant_id uuid;
  expired_grant_id uuid;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  insert into auth.users(
    instance_id, id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at
  ) values
    ('00000000-0000-0000-0000-000000000000', owner_id, 'authenticated',
     'authenticated', 't08-' || owner_id || '@probe.invalid', '', now(), now(), now()),
    ('00000000-0000-0000-0000-000000000000', other_id, 'authenticated',
     'authenticated', 't08-' || other_id || '@probe.invalid', '', now(), now(), now());

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, expires_at, schedule_access
  ) values (
    owner_id, 'Probe Link', 'national_focus:readwrite', busy_hash,
    'pacta_mcp_3333...', now() + interval '1 hour', 'lighting_plans_busy'
  ) returning id into busy_grant_id;

  insert into public.national_focus_mcp_grants(
    user_id, label, scope, token_hash, token_prefix, expires_at
  ) values (
    owner_id, 'Expired Link', 'national_focus:readwrite', expired_hash,
    'pacta_mcp_4444...', now() - interval '1 hour'
  ) returning id into expired_grant_id;

  -- Historical audit label: it must stay "Probe Link" after a rename.
  perform public.record_national_focus_mcp_audit(
    busy_hash, 'probe_read', 'read', '读取国策树', 2);

  insert into public.cloud_business_snapshots(
    user_id, revision, payload, device_id, device_name, data_updated_at, row_count
  ) values (
    owner_id,
    2,
    jsonb_build_object(
      'schemaVersion', 7,
      'userId', owner_id::text,
      'tables', jsonb_build_object(
        'local_national_focus_cards', jsonb_build_array(
          jsonb_build_object(
            'user_id', owner_id::text,
            'id', 'card-a',
            'name', '晨读',
            'trigger_condition', '',
            'action', 'read',
            'scope', null,
            'exception_notes', null,
            'is_in_tree', 1,
            'parent_id', null,
            'group_id', null,
            'parent_group_id', null,
            'state', 'lit',
            'successful_days', 3,
            'current_consecutive_days', 2,
            'best_consecutive_days', 3,
            'maintenance_cycle_started', 1,
            'failure_reason', null,
            'cascade_source_card_id', null,
            'cascade_source_group_id', null,
            'cascade_prior_state', null,
            'icon_key', null,
            'created_at', 1764547200,
            'updated_at', 1764547200,
            'deleted_at', null
          )
        ),
        'local_national_focus_groups', '[]'::jsonb,
        'local_national_focus_strengthening_levels', '[]'::jsonb,
        'local_national_focus_maintenance', '[]'::jsonb,
        'local_national_focus_failures', jsonb_build_array(
          jsonb_build_object(
            'user_id', owner_id::text,
            'id', 'failure-1',
            'batch_id', 'batch-1',
            'card_id', 'card-a',
            'checkpoint_at', 1765396800,
            'cause', 'missed_confirmation',
            'failure_reason', '忘了确认',
            'shared_explanation', null,
            'tree_snapshot', jsonb_build_object(
              'cards', jsonb_build_array(
                jsonb_build_object(
                  'id', 'card-a', 'name', '晨读', 'triggerCondition', '',
                  'action', 'read', 'scope', null, 'exceptionNotes', null,
                  'isInTree', true, 'parentId', null, 'state', 'extinguished',
                  'successfulDays', 3, 'currentConsecutiveDays', 0,
                  'bestConsecutiveDays', 3, 'maintenanceCycleStarted', true,
                  'failureReason', '忘了确认', 'cascadeSourceCardId', null,
                  'cascadePriorState', null, 'createdAt', 1764547200,
                  'updatedAt', 1764547200
                )
              ),
              'groups', '[]'::jsonb
            )::text,
            'review_disposition', 'accepted',
            'reviewed_at', null
          )
        ),
        'local_schedules', jsonb_build_array(
          jsonb_build_object(
            'user_id', owner_id::text,
            'id', 'lp-1',
            'title', '晨读计划',
            'notes', '',
            'starts_at', 1765758600,
            'ends_at', 1765760400,
            'all_day', 0,
            'all_day_start_date', null,
            'all_day_end_date_exclusive', null,
            'is_completed', 0,
            'completed_at', null,
            'task_id', null,
            'national_focus_card_id', 'card-a',
            'reminder_minutes_before', null,
            'origin', 'owned',
            'source_ids', '[]',
            'source_names', '[]',
            'source_event_id', null,
            'occurrence_id', null,
            'event_identity', null,
            'recurrence_id', null,
            'recurrence_series_id', null,
            'recurrence_date', null,
            'recurrence_time_zone_id', null,
            'recurrence_start_minutes', null,
            'is_recurrence_exception', 0,
            'is_recurrence_cancelled', 0,
            'created_at', 1764547200,
            'updated_at', 1764547200
          ),
          jsonb_build_object(
            'user_id', owner_id::text,
            'id', 'nl-1',
            'title', '私密会议',
            'notes', '不要外传',
            'starts_at', 1765758600,
            'ends_at', 1765760400,
            'all_day', 0,
            'all_day_start_date', null,
            'all_day_end_date_exclusive', null,
            'is_completed', 0,
            'completed_at', null,
            'task_id', null,
            'national_focus_card_id', null,
            'reminder_minutes_before', null,
            'origin', 'owned',
            'source_ids', '[]',
            'source_names', '[]',
            'source_event_id', null,
            'occurrence_id', null,
            'event_identity', null,
            'recurrence_id', null,
            'recurrence_series_id', null,
            'recurrence_date', null,
            'recurrence_time_zone_id', null,
            'recurrence_start_minutes', null,
            'is_recurrence_exception', 0,
            'is_recurrence_cancelled', 0,
            'created_at', 1764547200,
            'updated_at', 1764547200
          )
        ),
        'local_schedule_recurrences', jsonb_build_array(
          jsonb_build_object(
            'user_id', owner_id::text,
            'id', 'rule-1',
            'frequency', 'weekly',
            'weekdays', '[1,3]',
            'first_date', '2026-12-14',
            'end_date', null,
            'time_zone_id', 'Asia/Shanghai',
            'all_day', 0,
            'start_minutes_of_day', 510,
            'duration_minutes', 30,
            'day_span', 1,
            'shift_days', 0,
            'title', '晨读规律',
            'notes', '',
            'task_id', null,
            'national_focus_card_id', 'card-a',
            'reminder_minutes_before', null,
            'created_at', 1764547200,
            'updated_at', 1764547200
          ),
          jsonb_build_object(
            'user_id', owner_id::text,
            'id', 'other-rule-1',
            'frequency', 'daily',
            'weekdays', '[]',
            'first_date', '2026-12-14',
            'end_date', null,
            'time_zone_id', 'Asia/Shanghai',
            'all_day', 0,
            'start_minutes_of_day', 720,
            'duration_minutes', 20,
            'day_span', 1,
            'shift_days', 0,
            'title', '私密规律',
            'notes', '不要外传',
            'task_id', null,
            'national_focus_card_id', null,
            'reminder_minutes_before', null,
            'created_at', 1764547200,
            'updated_at', 1764547200
          )
        )
      )
    ),
    'probe-device', 'Probe device', now(), 6
  );

  perform set_config('t08.owner_id', owner_id::text, true);
  perform set_config('t08.other_id', other_id::text, true);
  perform set_config('t08.busy_token', busy_token, true);
  perform set_config('t08.busy_hash', busy_hash, true);
  perform set_config('t08.expired_hash', expired_hash, true);
  perform set_config('t08.busy_grant_id', busy_grant_id::text, true);
  perform set_config('t08.expired_grant_id', expired_grant_id::text, true);
end
$setup$;

-- ---------------------------------------------------------------------------
-- R4: rename is trimmed, 1..80 chars, active-only, and never rewrites history.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claim.sub', current_setting('t08.owner_id'), true);

do $rename_ok$
declare
  renamed jsonb;
begin
  renamed := public.rename_national_focus_mcp_grant(
    current_setting('t08.busy_grant_id')::uuid, '  夜间复盘链接  ');
  if renamed ->> 'label' <> '夜间复盘链接' then
    raise exception 'rename did not trim to 1..80 characters';
  end if;
  if (select grant_label from public.national_focus_mcp_audit_logs
      where user_id = current_setting('t08.owner_id')::uuid
      order by created_at limit 1) <> 'Probe Link' then
    raise exception 'historical audit grant_label was rewritten by rename';
  end if;
end
$rename_ok$;

do $rename_rejects$
begin
  begin
    perform public.rename_national_focus_mcp_grant(
      current_setting('t08.busy_grant_id')::uuid, '   ');
    raise exception 'blank rename was accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.rename_national_focus_mcp_grant(
      current_setting('t08.busy_grant_id')::uuid, repeat('名', 81));
    raise exception 'overlong rename was accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.rename_national_focus_mcp_grant(
      current_setting('t08.expired_grant_id')::uuid, '复活过期连接');
    raise exception 'expired grant was renamed';
  exception when sqlstate '22023' then null;
  end;
end
$rename_rejects$;

-- ---------------------------------------------------------------------------
-- R4: lease extension (+7d / +30d / never) only for active grants.
-- ---------------------------------------------------------------------------
do $lease_ok$
declare
  before_expiry timestamptz;
  after_expiry timestamptz;
begin
  select expires_at into before_expiry
  from public.national_focus_mcp_grants
  where id = current_setting('t08.busy_grant_id')::uuid;
  perform public.extend_national_focus_mcp_grant_lease(
    current_setting('t08.busy_grant_id')::uuid, 'seven_days');
  select expires_at into after_expiry
  from public.national_focus_mcp_grants
  where id = current_setting('t08.busy_grant_id')::uuid;
  if after_expiry < before_expiry + interval '7 days' then
    raise exception 'seven-day lease extension did not extend the lease';
  end if;

  perform public.extend_national_focus_mcp_grant_lease(
    current_setting('t08.busy_grant_id')::uuid, 'never');
  if (select expires_at from public.national_focus_mcp_grants
      where id = current_setting('t08.busy_grant_id')::uuid) is not null then
    raise exception 'never-expires lease extension did not clear expires_at';
  end if;
end
$lease_ok$;

do $lease_rejects$
begin
  begin
    perform public.extend_national_focus_mcp_grant_lease(
      current_setting('t08.expired_grant_id')::uuid, 'thirty_days');
    raise exception 'expired grant lease was extended (revived)';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.extend_national_focus_mcp_grant_lease(
      current_setting('t08.busy_grant_id')::uuid, 'forever');
    raise exception 'invalid lease duration was accepted';
  exception when sqlstate '22023' then null;
  end;
end
$lease_rejects$;

-- ---------------------------------------------------------------------------
-- R4: the MCP write source label is `grant_label（MCP）`, with no middle dot.
-- ---------------------------------------------------------------------------
do $source_label$
declare
  written jsonb;
  snapshot public.cloud_business_snapshots;
  renamed jsonb;
  cards jsonb;
begin
  renamed := public.rename_national_focus_mcp_grant(
    current_setting('t08.busy_grant_id')::uuid, '夜间复盘链接');
  if position('·' in (renamed ->> 'label')) > 0 then
    raise exception 'renamed label contains a middle dot';
  end if;

  select payload -> 'tables' -> 'local_national_focus_cards' into cards
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;
  -- Force a substantive write so the source device label is stamped.
  cards := jsonb_set(cards, '{0,name}', '"晨读（修订）"'::jsonb);

  written := public.write_national_focus_mcp_snapshot(
    current_setting('t08.busy_hash'),
    2,
    cards,
    '[]'::jsonb,
    '[]'::jsonb,
    'probe_write',
    '测试来源标签',
    '[]'::jsonb
  );
  if written -> 'source_device' ->> 'name' <> '夜间复盘链接（MCP）' then
    raise exception 'unexpected MCP written source label: %', written -> 'source_device' ->> 'name';
  end if;
  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;
  if snapshot.device_name <> '夜间复盘链接（MCP）' then
    raise exception 'unexpected MCP source label: %', snapshot.device_name;
  end if;
  if position('·' in snapshot.device_name) > 0 then
    raise exception 'MCP source label still contains a middle dot';
  end if;
end
$source_label$;

-- ---------------------------------------------------------------------------
-- R5: schedule access gates reads and hides other schedules as busy windows.
-- ---------------------------------------------------------------------------
do $schedule_access$
declare
  metadata jsonb;
  busy jsonb;
begin

  -- schedule_access defaults to none on new grants.
  if (select schedule_access from public.national_focus_mcp_grants
      where id = current_setting('t08.busy_grant_id')::uuid) <> 'lighting_plans_busy' then
    raise exception 'expected the probe grant to carry lighting_plans_busy';
  end if;
  if (select column_default from information_schema.columns
      where table_schema = 'public'
        and table_name = 'national_focus_mcp_grants'
        and column_name = 'schedule_access') not like '''none''%' then
    raise exception 'schedule_access does not default to none';
  end if;

  metadata := public.read_national_focus_mcp_schedules_snapshot(
    current_setting('t08.busy_hash'), null, null, 3);
  if metadata ->> 'schedule_access' <> 'lighting_plans_busy' then
    raise exception 'schedule read did not carry the grant schedule_access';
  end if;
  if jsonb_array_length(metadata -> 'lighting_schedules') <> 1 then
    raise exception 'expected exactly one lighting plan';
  end if;
  if jsonb_array_length(metadata -> 'other_busy_windows') <> 1 then
    raise exception 'expected one busy window';
  end if;
  busy := metadata -> 'other_busy_windows' -> 0;
  if jsonb_exists(busy, 'title') or jsonb_exists(busy, 'notes') then
    raise exception 'busy-only projection leaked titles or notes';
  end if;
  if jsonb_exists(metadata -> 'other_rule_busy_windows' -> 0, 'title') then
    raise exception 'busy-only rule projection leaked a title';
  end if;
end
$schedule_access$;

do $schedule_write_rejects$
declare
  schedules jsonb;
begin
  select payload -> 'tables' -> 'local_schedules' into schedules
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;

  -- Non-lighting rows cannot be smuggled in as lighting plans.
  begin
    perform public.write_national_focus_mcp_schedules(
      current_setting('t08.busy_hash'), 3,
      jsonb_set(schedules, '{1,national_focus_card_id}', '"card-a"'::jsonb),
      '[]'::jsonb, 'probe_schedules', '尝试转换非点亮计划');
    raise exception 'non-lighting schedule conversion was accepted';
  exception when sqlstate '42501' then null;
  end;

  -- A lighting plan cannot also carry a task link.
  begin
    perform public.write_national_focus_mcp_schedules(
      current_setting('t08.busy_hash'), 3,
      jsonb_build_array(jsonb_set(schedules -> 0, '{task_id}', '"task-1"'::jsonb)),
      '[]'::jsonb, 'probe_schedules', '尝试双重链接');
    raise exception 'lighting plan with task_id was accepted';
  exception when sqlstate '22023' then null;
  end;

  -- CAS mismatch.
  begin
    perform public.write_national_focus_mcp_schedules(
      current_setting('t08.busy_hash'), 99,
      jsonb_build_array(schedules -> 0), '[]'::jsonb,
      'probe_schedules', '过期 revision');
    raise exception 'stale revision was accepted';
  exception when sqlstate 'PT409' then null;
  end;
end
$schedule_write_rejects$;

do $schedule_write_ok$
declare
  snapshot public.cloud_business_snapshots;
  lighting jsonb;
  written jsonb;
  other_row jsonb;
begin
  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;
  lighting := jsonb_build_array(
    jsonb_set(
      snapshot.payload -> 'tables' -> 'local_schedules' -> 0,
      '{title}', '"晨读计划（调整）"'::jsonb));

  written := public.write_national_focus_mcp_schedules(
    current_setting('t08.busy_hash'),
    (snapshot.revision)::bigint,
    lighting,
    jsonb_build_array(
      snapshot.payload -> 'tables' -> 'local_schedule_recurrences' -> 0
    ), -- keep only the lighting rule; the non-lighting rule is preserved
    'write_national_focus_lighting_schedules',
    '调整点亮计划');

  if written ->> 'no_op' <> 'false' then
    raise exception 'schedule write was treated as a no-op';
  end if;
  if written -> 'source_device' ->> 'name' <> '夜间复盘链接（MCP）' then
    raise exception 'schedule write used a non-conforming source label';
  end if;

  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;
  if jsonb_array_length(snapshot.payload -> 'tables' -> 'local_schedules') <> 2 then
    raise exception 'schedule write lost the non-lighting row';
  end if;
  select value into other_row
  from jsonb_array_elements(snapshot.payload -> 'tables' -> 'local_schedules')
  where value ->> 'id' = 'nl-1';
  if other_row ->> 'title' <> '私密会议' or other_row ->> 'notes' <> '不要外传' then
    raise exception 'schedule write mutated the non-lighting row';
  end if;
  if jsonb_array_length(
      snapshot.payload -> 'tables' -> 'local_schedule_recurrences') <> 2 then
    raise exception 'schedule write lost a non-lighting rule';
  end if;
end
$schedule_write_ok$;

-- ---------------------------------------------------------------------------
-- R6: failure review rewrites only the editable layer, by id, under CAS.
-- ---------------------------------------------------------------------------
do $failure_review$
declare
  written jsonb;
  snapshot public.cloud_business_snapshots;
  row_data jsonb;
begin
  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;

  written := public.write_national_focus_mcp_failure_review(
    current_setting('t08.busy_hash'),
    snapshot.revision,
    jsonb_build_array(jsonb_build_object(
      'id', 'failure-1',
      'shared_explanation', '睡前复盘时间不足',
      'failure_reason', '手机不在身边',
      'reviewed_at', 1765526400
    )),
    'update_national_focus_failure_review',
    '与用户完成失败复盘'
  );
  if written ->> 'updated_count' <> '1' then
    raise exception 'failure review did not report one update';
  end if;

  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = current_setting('t08.owner_id')::uuid;
  select value into row_data
  from jsonb_array_elements(snapshot.payload -> 'tables' -> 'local_national_focus_failures');
  if row_data ->> 'shared_explanation' <> '睡前复盘时间不足'
    or row_data ->> 'failure_reason' <> '手机不在身边'
    or (row_data ->> 'reviewed_at')::bigint <> 1765526400 then
    raise exception 'failure review did not persist the editable layer';
  end if;
  if row_data ->> 'cause' <> 'missed_confirmation'
    or row_data ->> 'batch_id' <> 'batch-1'
    or row_data ->> 'card_id' <> 'card-a'
    or not jsonb_exists(row_data, 'tree_snapshot') then
    raise exception 'failure review mutated frozen fields';
  end if;

  begin
    perform public.write_national_focus_mcp_failure_review(
      current_setting('t08.busy_hash'),
      snapshot.revision,
      jsonb_build_array(jsonb_build_object(
        'id', 'missing-failure',
        'shared_explanation', null,
        'failure_reason', null,
        'reviewed_at', null
      )),
      'update_national_focus_failure_review',
      '未知记录');
    raise exception 'unknown failure record was accepted';
  exception when sqlstate '22023' then null;
  end;

  begin
    perform public.write_national_focus_mcp_failure_review(
      current_setting('t08.busy_hash'),
      snapshot.revision,
      jsonb_build_array(jsonb_build_object(
        'id', 'failure-1',
        'shared_explanation', null,
        'failure_reason', null,
        'reviewed_at', null,
        'tree_snapshot', '{}'
      )),
      'update_national_focus_failure_review',
      '越权字段');
    raise exception 'failure review accepted an extra frozen field';
  exception when sqlstate '22023' then null;
  end;
end
$failure_review$;

reset role;
rollback;