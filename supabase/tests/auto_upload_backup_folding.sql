-- Rollback-only probe for automatic-upload backup folding (ADR 0013 / T07).
-- Run against an isolated Supabase project after applying
-- 202612130001_auto_upload_backup_folding.sql (and the migrations it builds on).
-- Requires one isolated active user identity; every step is asserted and the
-- whole script rolls back. No production project is contacted.
--
-- 验证：
--   * 手动上传与自动上传在历史表里分别记 source = manual / auto；
--   * 30 分钟窗口内的连续自动上传原地折叠为一个自动槽位（旧自动 revision
--     不再单独保留），手动槽位不受影响；
--   * 超出窗口的自动上传开启新的自动槽位；
--   * MCP 写函数保持原签名，其历史行由 device_id 的 `mcp:` 前缀标注为 mcp。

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
  delete from public.cloud_business_snapshot_upload_requests
  where user_id = owner_id;
  delete from public.cloud_business_snapshot_history where user_id = owner_id;
  delete from public.cloud_business_snapshots where user_id = owner_id;
  -- 直接从 revision 1 起步，绕开初始上传的 legacy 令牌分支。
  insert into public.cloud_business_snapshots (
    user_id, revision, payload, device_id, device_name,
    data_updated_at, uploaded_at, row_count
  ) values (
    owner_id, 1,
    jsonb_build_object(
      'schemaVersion', '7',
      'userId', owner_id::text,
      'tables', jsonb_build_object(
        'local_goals', '[]'::jsonb,
        'local_tasks', '[]'::jsonb,
        'local_national_focus_groups', '[]'::jsonb,
        'local_national_focus_cards', '[]'::jsonb,
        'local_national_focus_lighting_logs', '[]'::jsonb,
        'local_national_focus_strengthening_levels', '[]'::jsonb,
        'local_national_focus_card_edits', '[]'::jsonb,
        'local_national_focus_maintenance', '[]'::jsonb,
        'local_national_focus_failures', '[]'::jsonb,
        'focus_precedent_rules', '[]'::jsonb,
        'focus_appointments', '[]'::jsonb,
        'focus_sessions', '[]'::jsonb,
        'focus_nodes', '[]'::jsonb,
        'focus_chain_records', '[]'::jsonb,
        'appointment_chain_records', '[]'::jsonb,
        'chain_signals', '[]'::jsonb,
        'focus_sync_sources', '[]'::jsonb,
        'local_calendar_sources', '[]'::jsonb,
        'local_calendar_blocks', '[]'::jsonb,
        'local_schedules', '[]'::jsonb,
        'local_schedule_recurrences', '[]'::jsonb,
        'local_quick_notes', '[]'::jsonb
      )
    ),
    'probe-device', '验收设备（Windows）', now(), now(), 0
  );
  perform set_config('folding_test.owner_id', owner_id::text, true);
end
$setup$;

set local role authenticated;

do $owner_claim$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('folding_test.owner_id'),
    true
  );
end
$owner_claim$;

do $folding$
declare
  owner_id uuid := current_setting('folding_test.owner_id')::uuid;
  payload jsonb := jsonb_build_object(
    'schemaVersion', '7',
    'userId', owner_id::text,
    'tables', jsonb_build_object(
      'local_goals', '[]'::jsonb,
      'local_tasks', '[]'::jsonb,
      'local_national_focus_groups', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb,
      'local_national_focus_lighting_logs', '[]'::jsonb,
      'local_national_focus_strengthening_levels', '[]'::jsonb,
      'local_national_focus_card_edits', '[]'::jsonb,
      'local_national_focus_maintenance', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'focus_precedent_rules', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'focus_sessions', '[]'::jsonb,
      'focus_nodes', '[]'::jsonb,
      'focus_chain_records', '[]'::jsonb,
      'appointment_chain_records', '[]'::jsonb,
      'chain_signals', '[]'::jsonb,
      'focus_sync_sources', '[]'::jsonb,
      'local_calendar_sources', '[]'::jsonb,
      'local_calendar_blocks', '[]'::jsonb,
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'local_quick_notes', '[]'::jsonb
    )
  );
  auto_count integer;
begin
  -- 手动上传 rev 2：独立手动槽位。
  perform public.save_cloud_business_snapshot(
    1, payload, 'probe-device', '验收设备（Windows）', now(), 0,
    null, null, null, null, 'manual'
  );
  if not exists (
    select 1 from public.cloud_business_snapshot_history
    where user_id = owner_id and revision = 2 and source = 'manual'
  ) then
    raise exception 'manual upload did not keep a manual slot';
  end if;

  -- 自动上传 rev 3、rev 4：窗口内折叠为一个自动槽位。
  perform public.save_cloud_business_snapshot(
    2, payload, 'probe-device', '验收设备（Windows）', now(), 0,
    null, null, null, null, 'auto'
  );
  perform public.save_cloud_business_snapshot(
    3, payload, 'probe-device', '验收设备（Windows）', now(), 0,
    null, null, null, null, 'auto'
  );
  if exists (
    select 1 from public.cloud_business_snapshot_history
    where user_id = owner_id and revision = 3
  ) then
    raise exception 'folded auto slot revision 3 should no longer exist';
  end if;
  if not exists (
    select 1 from public.cloud_business_snapshot_history
    where user_id = owner_id and revision = 4 and source = 'auto'
  ) then
    raise exception 'latest auto upload did not occupy the folded slot';
  end if;
  select count(*) into auto_count
  from public.cloud_business_snapshot_history
  where user_id = owner_id and source = 'auto';
  if auto_count <> 1 then
    raise exception 'expected exactly one auto slot, got %', auto_count;
  end if;

  -- 手动上传 rev 5：自动折叠不覆盖手动槽位。
  perform public.save_cloud_business_snapshot(
    4, payload, 'probe-device', '验收设备（Windows）', now(), 0,
    null, null, null, null, 'manual'
  );
  if (
    select count(*) from public.cloud_business_snapshot_history
    where user_id = owner_id and source = 'manual'
  ) <> 2 then
    raise exception 'manual slots were folded or lost';
  end if;
end
$folding$;

-- 把自动槽位推离折叠窗口，下一次自动上传必须开启新槽位。
reset role;
update public.cloud_business_snapshot_history
set uploaded_at = now() - interval '31 minutes'
where user_id = current_setting('folding_test.owner_id')::uuid
  and source = 'auto';
set local role authenticated;

do $new_slot$
declare
  owner_id uuid := current_setting('folding_test.owner_id')::uuid;
  payload jsonb;
  auto_count integer;
begin
  select jsonb_build_object(
    'schemaVersion', '7',
    'userId', owner_id::text,
    'tables', jsonb_build_object(
      'local_goals', '[]'::jsonb,
      'local_tasks', '[]'::jsonb,
      'local_national_focus_groups', '[]'::jsonb,
      'local_national_focus_cards', '[]'::jsonb,
      'local_national_focus_lighting_logs', '[]'::jsonb,
      'local_national_focus_strengthening_levels', '[]'::jsonb,
      'local_national_focus_card_edits', '[]'::jsonb,
      'local_national_focus_maintenance', '[]'::jsonb,
      'local_national_focus_failures', '[]'::jsonb,
      'focus_precedent_rules', '[]'::jsonb,
      'focus_appointments', '[]'::jsonb,
      'focus_sessions', '[]'::jsonb,
      'focus_nodes', '[]'::jsonb,
      'focus_chain_records', '[]'::jsonb,
      'appointment_chain_records', '[]'::jsonb,
      'chain_signals', '[]'::jsonb,
      'focus_sync_sources', '[]'::jsonb,
      'local_calendar_sources', '[]'::jsonb,
      'local_calendar_blocks', '[]'::jsonb,
      'local_schedules', '[]'::jsonb,
      'local_schedule_recurrences', '[]'::jsonb,
      'local_quick_notes', '[]'::jsonb
    )
  ) into payload;

  perform public.save_cloud_business_snapshot(
    5, payload, 'probe-device', '验收设备（Windows）', now(), 0,
    null, null, null, null, 'auto'
  );
  select count(*) into auto_count
  from public.cloud_business_snapshot_history
  where user_id = owner_id and source = 'auto';
  if auto_count <> 2 then
    raise exception 'auto upload outside the window should open a new slot, got %', auto_count;
  end if;
end
$new_slot$;

-- MCP 写函数保持原签名：不带 source 的历史行按 `mcp:` 设备前缀标注为 mcp。
reset role;
insert into public.cloud_business_snapshot_history (
  user_id, revision, payload, device_id, device_name,
  data_updated_at, uploaded_at, row_count
) values (
  current_setting('folding_test.owner_id')::uuid,
  100,
  jsonb_build_object(
    'schemaVersion', '7',
    'userId', current_setting('folding_test.owner_id'),
    'tables', '{}'::jsonb
  ),
  'mcp:probe-grant', '验收设备（MCP）', now(), now(), 0
);
do $mcp_slot$
begin
  if (
    select source from public.cloud_business_snapshot_history
    where user_id = current_setting('folding_test.owner_id')::uuid
      and revision = 100
  ) <> 'mcp' then
    raise exception 'mcp writes must keep a distinct mcp source slot';
  end if;

  raise notice 'AUTO_UPLOAD_BACKUP_FOLDING PASS';
end
$mcp_slot$;
rollback;
