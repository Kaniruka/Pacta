-- Rollback-only authorization, RLS, scoped token, audit log, suspension,
-- constrained write-invariant, national-focus-group and card-edit-history checks
-- for MCP v6. Run only in an isolated Supabase project after applying
-- 202612040002_cloud_snapshot_schema_v6_and_mcp_card_edits.sql (and the
-- migrations it builds on). Creates transaction-local test identities; no
-- ordinary user is selected or modified.

begin;

do $setup$
declare
  test_user_id uuid := gen_random_uuid();
  other_user_id uuid := gen_random_uuid();
  other_token text := 'pacta_mcp_' || repeat('b', 64);
  other_token_hash text;
  other_grant_id uuid;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  insert into auth.users(instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,created_at,updated_at)
  values
    ('00000000-0000-0000-0000-000000000000',test_user_id,'authenticated','authenticated','nf-v6-'||test_user_id||'@probe.invalid','',now(),now(),now()),
    ('00000000-0000-0000-0000-000000000000',other_user_id,'authenticated','authenticated','nf-v6-'||other_user_id||'@probe.invalid','',now(),now(),now());

  other_token_hash := encode(sha256(convert_to(other_token, 'UTF8')), 'hex');

  insert into public.national_focus_mcp_grants(
    user_id, label, agent_preset, scope, token_hash, token_prefix, expires_at
  ) values (
    other_user_id, 'Other user token', 'codex', 'national_focus:read',
    other_token_hash, 'pacta_mcp_bbbb...', now() + interval '1 hour'
  ) returning id into other_grant_id;

  -- v6 fixture: one focus group with a single lit member, plus a lit tree card
  -- and an extinguished downstream card hanging under the group. The group is
  -- satisfied (1 of 1), so every mutation below starts from a legal state.
  -- Version 6 requires the complete 20-table set, so every table appears even
  -- when empty.
  insert into public.cloud_business_snapshots(
    user_id, revision, payload, device_id, device_name, data_updated_at, row_count
  ) values (
    test_user_id,
    1,
    jsonb_build_object(
      'schemaVersion', 6,
      'userId', test_user_id::text,
      'tables', jsonb_build_object(
        'local_goals', '[]'::jsonb,
        'local_tasks', '[]'::jsonb,
        'local_national_focus_groups', jsonb_build_array(
          jsonb_build_object(
            'user_id', test_user_id::text,
            'id', 'group-1',
            'name', '习惯组',
            'icon_key', null,
            'parent_card_id', null,
            'parent_group_id', null,
            'allowed_failures', 0,
            'created_at', 1700000000,
            'updated_at', 1700000000
          )
        ),
        'local_national_focus_cards', jsonb_build_array(
          jsonb_build_object(
            'user_id', test_user_id::text,
            'id', 'card-1',
            'name', '早起断屏',
            'trigger_condition', '',
            'action', '起床 30 分钟内不用娱乐 App',
            'scope', null,
            'exception_notes', null,
            'is_in_tree', 1,
            'parent_id', null,
            'state', 'lit',
            'successful_days', 5,
            'current_consecutive_days', 3,
            'best_consecutive_days', 4,
            'maintenance_cycle_started', 1,
            'failure_reason', null,
            'cascade_source_card_id', null,
            'cascade_prior_state', null,
            'group_id', null,
            'parent_group_id', null,
            'cascade_source_group_id', null,
            'review_disposition', 'accepted',
            'active_strengthening_level', null,
            'icon_key', 'lucide:sunrise',
            'created_at', 1700000000,
            'updated_at', 1700000000,
            'deleted_at', null
          ),
          jsonb_build_object(
            'user_id', test_user_id::text,
            'id', 'member-1',
            'name', '每日阅读',
            'trigger_condition', '',
            'action', '读完一章',
            'scope', null,
            'exception_notes', null,
            'is_in_tree', 1,
            'parent_id', null,
            'state', 'lit',
            'successful_days', 2,
            'current_consecutive_days', 1,
            'best_consecutive_days', 1,
            'maintenance_cycle_started', 1,
            'failure_reason', null,
            'cascade_source_card_id', null,
            'cascade_prior_state', null,
            'group_id', 'group-1',
            'parent_group_id', null,
            'cascade_source_group_id', null,
            'review_disposition', 'accepted',
            'active_strengthening_level', null,
            'icon_key', null,
            'created_at', 1700000000,
            'updated_at', 1700000000,
            'deleted_at', null
          ),
          jsonb_build_object(
            'user_id', test_user_id::text,
            'id', 'downstream-1',
            'name', '组后延伸',
            'trigger_condition', '',
            'action', '整理桌面',
            'scope', null,
            'exception_notes', null,
            'is_in_tree', 1,
            'parent_id', null,
            'state', 'extinguished',
            'successful_days', 0,
            'current_consecutive_days', 0,
            'best_consecutive_days', 0,
            'maintenance_cycle_started', 0,
            'failure_reason', null,
            'cascade_source_card_id', null,
            'cascade_prior_state', null,
            'group_id', null,
            'parent_group_id', 'group-1',
            'cascade_source_group_id', null,
            'review_disposition', 'accepted',
            'active_strengthening_level', null,
            'icon_key', null,
            'created_at', 1700000000,
            'updated_at', 1700000000,
            'deleted_at', null
          )
        ),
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
        'local_schedule_recurrences', '[]'::jsonb
      )
    ),
    'probe-device-id', 'Probe device', now(), 1
  );

  insert into public.user_suspension_periods(user_id) values (other_user_id);

  perform set_config('nf_mcp_test.user_id', test_user_id::text, true);
  perform set_config('nf_mcp_test.other_user_id', other_user_id::text, true);
  perform set_config('nf_mcp_test.other_token_hash', other_token_hash, true);
  perform set_config('nf_mcp_test.other_grant_id', other_grant_id::text, true);
end
$setup$;

-- The 6-argument write RPC is gone; only the 7-argument v5 signature remains and
-- it stays service-role only.
do $write_signature$
begin
  if to_regprocedure(
      'public.write_national_focus_mcp_snapshot(text,bigint,jsonb,jsonb,jsonb,text,text)'
    ) is not null then
    raise exception 'legacy_seven_argument_write_rpc_still_exists';
  end if;
  if to_regprocedure(
      'public.write_national_focus_mcp_snapshot(text,bigint,jsonb,jsonb,jsonb,text,text,jsonb)'
    ) is null then
    raise exception 'eight_argument_write_rpc_missing';
  end if;
  if has_function_privilege(
      'authenticated',
      'public.write_national_focus_mcp_snapshot(text,bigint,jsonb,jsonb,jsonb,text,text,jsonb)',
      'EXECUTE'
    ) then
    raise exception 'write_rpc_granted_to_client_role';
  end if;
end
$write_signature$;

-- Default-deny RLS check for authenticated role.
grant select, insert, update, delete on
  public.national_focus_mcp_grants,
  public.national_focus_mcp_audit_logs
to authenticated;

set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('nf_mcp_test.user_id'), true);

do $rls_and_create_probe$
declare
  visible_rows integer;
  created_ro jsonb;
  created_rw jsonb;
  ro_hash text;
  rw_hash text;
begin
  select count(*) into visible_rows from public.national_focus_mcp_grants;
  if visible_rows <> 0 then
    raise exception 'rls_leaked_grants';
  end if;
  select count(*) into visible_rows from public.national_focus_mcp_audit_logs;
  if visible_rows <> 0 then
    raise exception 'rls_leaked_audit_logs';
  end if;

  -- Foreign revoke must fail with 42501.
  begin
    perform public.revoke_national_focus_mcp_grant(current_setting('nf_mcp_test.other_grant_id')::uuid);
    raise exception 'foreign_grant_revoked';
  exception when sqlstate '42501' then null;
  end;

  created_ro := public.create_national_focus_mcp_grant('Codex Read', 'national_focus:read', 1800, 'codex');
  created_rw := public.create_national_focus_mcp_grant('Antigravity RW', 'national_focus:readwrite', null, 'antigravity');

  if (created_ro ->> 'token') not like 'pacta_mcp_%'
    or created_rw ->> 'expires_at' is not null then
    raise exception 'unexpected_created_grant_shape';
  end if;

  ro_hash := encode(sha256(convert_to(created_ro ->> 'token', 'UTF8')), 'hex');
  rw_hash := encode(sha256(convert_to(created_rw ->> 'token', 'UTF8')), 'hex');

  perform set_config('nf_mcp_test.ro_id', created_ro ->> 'id', true);
  perform set_config('nf_mcp_test.rw_id', created_rw ->> 'id', true);
  perform set_config('nf_mcp_test.ro_hash', ro_hash, true);
  perform set_config('nf_mcp_test.rw_hash', rw_hash, true);
end
$rls_and_create_probe$;

reset role;
set local role service_role;

do $service_scope_and_write_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  meta jsonb;
  stored_cards jsonb;
  stored_groups jsonb;
  bad_cards jsonb;
  renamed_cards jsonb;
  cascade_cards jsonb;
  new_member jsonb;
  created_meta jsonb;
begin
  -- Suspended user token fails.
  begin
    perform public.read_national_focus_mcp_metadata(current_setting('nf_mcp_test.other_token_hash'), null, 'national_focus:read');
    raise exception 'suspended_token_accepted';
  exception when sqlstate '28000' then null;
  end;

  -- Readonly token fails when readwrite scope is required.
  begin
    perform public.verify_national_focus_mcp_grant(current_setting('nf_mcp_test.ro_hash'), 'national_focus:readwrite');
    raise exception 'readonly_token_escalated';
  exception when sqlstate '42501' then null;
  end;

  meta := public.read_national_focus_mcp_metadata(current_setting('nf_mcp_test.rw_hash'), 1, 'national_focus:readwrite');
  if meta ->> 'status' <> 'available' or (meta ->> 'revision')::integer <> 1 then
    raise exception 'unexpected_metadata_before_write';
  end if;

  select payload -> 'tables' -> 'local_national_focus_cards',
         payload -> 'tables' -> 'local_national_focus_groups'
  into stored_cards, stored_groups
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  -- Forbidden runtime mutation (altering successful_days) must fail.
  bad_cards := jsonb_set(stored_cards, '{0,successful_days}', '999'::jsonb);
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, bad_cards, stored_groups,
      '[]'::jsonb, 'update_national_focus_card', 'illegal progress edit',
      null
    );
    raise exception 'illegal_progress_mutation_succeeded';
  exception when sqlstate '42501' then null;
  end;

  -- Forbidden cascade attribution mutation (cascade_source_group_id) must fail.
  cascade_cards := jsonb_set(
    stored_cards, '{2,cascade_source_group_id}', to_jsonb('group-1'::text));
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, cascade_cards, stored_groups,
      '[]'::jsonb, 'update_national_focus_card', 'illegal cascade attribution',
      null
    );
    raise exception 'illegal_cascade_mutation_succeeded';
  exception when sqlstate '42501' then null;
  end;

  -- v6: a newly created card MAY be placed into a group in the same
  -- write. The previous rejection ("new cards must stay in the library")
  -- is gone; what still holds is the initial-invariant set on the row
  -- itself (extinguished, zeroed, no cascade attribution, not soft-deleted).
  new_member := jsonb_build_object(
    'user_id', owner_id,
    'id', 'new-member',
    'name', '新成员',
    'trigger_condition', '',
    'action', '读一页',
    'scope', null,
    'exception_notes', null,
    'is_in_tree', 1,
    'parent_id', null,
    'state', 'extinguished',
    'successful_days', 0,
    'current_consecutive_days', 0,
    'best_consecutive_days', 0,
    'maintenance_cycle_started', 0,
    'failure_reason', null,
    'cascade_source_card_id', null,
    'cascade_prior_state', null,
    'group_id', 'group-1',
    'parent_group_id', null,
    'cascade_source_group_id', null,
    'review_disposition', 'accepted',
    'active_strengthening_level', null,
    'icon_key', null,
    'created_at', 1700000000,
    'updated_at', 1700000000,
    'deleted_at', null
  );
  created_meta := public.write_national_focus_mcp_snapshot(
    current_setting('nf_mcp_test.rw_hash'), 1,
    stored_cards || jsonb_build_array(new_member),
    stored_groups, '[]'::jsonb,
    'create_national_focus_card', 'new card joins a group in one write',
    null
  );
  if (created_meta ->> 'revision')::bigint <> 2 then
    raise exception 'new card plus group membership was rejected in v6';
  end if;
  if created_meta ->> 'no_op' is distinct from 'false' then
    raise exception 'an effective write was reported as a no-op';
  end if;

  -- Malformed group rows are refused before any write.
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, stored_cards,
      jsonb_set(stored_groups, '{0,name}', to_jsonb('   '::text)),
      '[]'::jsonb, 'update_national_focus_group', 'empty group name',
      null
    );
    raise exception 'empty_group_name_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- A group without members is refused.
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, stored_cards,
      stored_groups || jsonb_build_array(jsonb_build_object(
        'user_id', owner_id,
        'id', 'group-empty',
        'name', '空组',
        'icon_key', null,
        'parent_card_id', null,
        'parent_group_id', null,
        'allowed_failures', 0,
        'created_at', 1700000000,
        'updated_at', 1700000000
      )),
      '[]'::jsonb, 'create_national_focus_group', 'group without members',
      null
    );
    raise exception 'memberless_group_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- Tolerance can never exceed the members it protects.
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, stored_cards,
      jsonb_set(stored_groups, '{0,allowed_failures}', '1'::jsonb),
      '[]'::jsonb, 'update_national_focus_group', 'tolerance above member count',
      null
    );
    raise exception 'oversized_tolerance_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- The group parent graph must stay acyclic.
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, stored_cards,
      jsonb_set(stored_groups, '{0,parent_group_id}', to_jsonb('group-1'::text)),
      '[]'::jsonb, 'update_national_focus_group', 'cyclic group hierarchy',
      null
    );
    raise exception 'cyclic_group_hierarchy_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- A group cannot hang under a member card.
  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 1, stored_cards,
      jsonb_set(stored_groups, '{0,parent_card_id}', to_jsonb('member-1'::text)),
      '[]'::jsonb, 'update_national_focus_group', 'group under member card',
      null
    );
    raise exception 'group_under_member_card_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  -- Valid constrained write advances revision and archives history.
  renamed_cards := jsonb_set(
    stored_cards, '{0,name}', to_jsonb('先发制人'::text));
  meta := public.write_national_focus_mcp_snapshot(
    current_setting('nf_mcp_test.rw_hash'), 1, renamed_cards, stored_groups,
    '[]'::jsonb, 'update_national_focus_card', '更新国策卡「先发制人」',
    null
  );
  if (meta ->> 'revision')::integer <> 2 then
    raise exception 'write_did_not_advance_revision';
  end if;
  if not exists (
    select 1 from public.cloud_business_snapshot_history
    where user_id = current_setting('nf_mcp_test.user_id')::uuid and revision = 2
  ) then
    raise exception 'write_did_not_archive_history';
  end if;
end
$service_scope_and_write_probe$;

-- A mixed card/group cycle must be rejected: a group hanging under a card that
-- hangs under that same group closes a cycle even though neither node kind
-- closes it alone. Only the cross-kind parent walk can see it.
do $mixed_cycle_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  stored_cards jsonb;
  stored_groups jsonb;
begin
  select payload -> 'tables' -> 'local_national_focus_cards',
         payload -> 'tables' -> 'local_national_focus_groups'
  into stored_cards, stored_groups
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 2,
      jsonb_set(stored_cards, '{0,parent_group_id}', to_jsonb('group-1'::text)),
      jsonb_set(stored_groups, '{0,parent_card_id}', to_jsonb('card-1'::text)),
      '[]'::jsonb,
      'move_national_focus_card', 'mixed card group cycle',
      null
    );
    raise exception 'mixed_card_group_cycle_was_accepted';
  exception when sqlstate '22023' then null;
  end;
end
$mixed_cycle_probe$;

-- Q10: an extinguished group must never keep lit or pending downstream cards.
-- The stored payload is pushed into that shape directly (a state the App would
-- only reach by extinguishing the members first), then any write passing those
-- same rows must be refused.
do $q10_downstream_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  stored_cards jsonb;
  stored_groups jsonb;
begin
  update public.cloud_business_snapshots
  set payload = jsonb_set(
    jsonb_set(
      payload,
      '{tables,local_national_focus_cards,1,state}',
      to_jsonb('extinguished'::text)
    ),
    '{tables,local_national_focus_cards,2,state}',
    to_jsonb('lit'::text)
  )
  where user_id = owner_id::uuid;

  select payload -> 'tables' -> 'local_national_focus_cards',
         payload -> 'tables' -> 'local_national_focus_groups'
  into stored_cards, stored_groups
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), 2,
      jsonb_set(stored_cards, '{0,name}', to_jsonb('先发制人（二次）'::text)),
      stored_groups, '[]'::jsonb,
      'update_national_focus_card', 'extinguished group keeps lit downstream',
      null
    );
    raise exception 'q10_downstream_violation_was_accepted';
  exception when sqlstate '22023' then null;
  end;
end
$q10_downstream_probe$;


-- Q10 across a nested child group: an extinguished group's own surviving lit
-- member stays legal, but a lit member inside a downstream child group must be
-- rejected. Both shapes share one scenario payload; only the downstream member's
-- state differs.
do $q10_child_group_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  original_payload jsonb;
  scenario_cards jsonb;
  scenario_groups jsonb;
  scenario_revision bigint;
  meta jsonb;
  card_template jsonb := jsonb_build_object(
    'user_id', current_setting('nf_mcp_test.user_id'),
    'id', 'template',
    'name', '模板卡',
    'trigger_condition', '',
    'action', '执行',
    'scope', null,
    'exception_notes', null,
    'is_in_tree', 1,
    'parent_id', null,
    'state', 'extinguished',
    'successful_days', 0,
    'current_consecutive_days', 0,
    'best_consecutive_days', 0,
    'maintenance_cycle_started', 0,
    'failure_reason', null,
    'cascade_source_card_id', null,
    'cascade_prior_state', null,
    'group_id', null,
    'parent_group_id', null,
    'cascade_source_group_id', null,
    'review_disposition', 'accepted',
    'active_strengthening_level', null,
    'icon_key', null,
    'created_at', 1700000000,
    'updated_at', 1700000000,
    'deleted_at', null
  );
begin
  select payload into original_payload
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  scenario_groups := jsonb_build_array(
    jsonb_build_object(
      'user_id', owner_id,
      'id', 'group-1',
      'name', '习惯组',
      'icon_key', null,
      'parent_card_id', null,
      'parent_group_id', null,
      'allowed_failures', 0,
      'created_at', 1700000000,
      'updated_at', 1700000000
    ),
    jsonb_build_object(
      'user_id', owner_id,
      'id', 'group-2',
      'name', '子组',
      'icon_key', null,
      'parent_card_id', null,
      'parent_group_id', 'group-1',
      'allowed_failures', 0,
      'created_at', 1700000000,
      'updated_at', 1700000000
    )
  );
  -- G1 熄灭（2 名成员只点亮 1 名），G2 是它的下游子组。
  scenario_cards := jsonb_build_array(
    card_template || jsonb_build_object(
      'id', 'g1-member-failed',
      'group_id', 'group-1',
      'state', 'extinguished'
    ),
    card_template || jsonb_build_object(
      'id', 'g1-member-lit',
      'group_id', 'group-1',
      'state', 'lit',
      'successful_days', 3,
      'current_consecutive_days', 2,
      'best_consecutive_days', 2,
      'maintenance_cycle_started', 1
    ),
    card_template || jsonb_build_object(
      'id', 'g2-member',
      'group_id', 'group-2',
      'state', 'extinguished'
    )
  );

  update public.cloud_business_snapshots
  set payload = jsonb_set(
    jsonb_set(
      original_payload,
      '{tables,local_national_focus_cards}',
      scenario_cards
    ),
    '{tables,local_national_focus_groups}',
    scenario_groups
  )
  where user_id = owner_id::uuid;

  select revision into scenario_revision
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  -- G1 自己的点亮成员不触发 Q10，下游子组当前也熄灭：这次写入必须成功。
  meta := public.write_national_focus_mcp_snapshot(
    current_setting('nf_mcp_test.rw_hash'), scenario_revision,
    scenario_cards, scenario_groups, '[]'::jsonb,
    'update_national_focus_group', 'extinguished group keeps its own lit member',
    null
  );
  if (meta ->> 'revision')::bigint <> scenario_revision + 1 then
    raise exception 'q10_parent_group_lit_member_was_not_accepted';
  end if;

  -- 下游子组里的成员点亮：Q10 必须跨组拒绝。
  update public.cloud_business_snapshots
  set payload = jsonb_set(
    payload,
    '{tables,local_national_focus_cards,2,state}',
    to_jsonb('lit'::text)
  )
  where user_id = owner_id::uuid;

  select payload -> 'tables' -> 'local_national_focus_cards'
  into scenario_cards
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  begin
    perform public.write_national_focus_mcp_snapshot(
      current_setting('nf_mcp_test.rw_hash'), scenario_revision + 1,
      scenario_cards, scenario_groups, '[]'::jsonb,
      'update_national_focus_card', 'lit member inside downstream child group',
      null
    );
    raise exception 'q10_child_group_lit_member_was_accepted';
  exception when sqlstate '22023' then null;
  end;

  update public.cloud_business_snapshots
  set payload = original_payload
  where user_id = owner_id::uuid;
end
$q10_child_group_probe$;

-- v5 metadata shape: a snapshot whose group table or card group links are
-- malformed is reported as unsupported_snapshot, never as available. The
-- payload is restored afterwards so later probes keep working.
do $v5_metadata_shape_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  original_payload jsonb;
  result jsonb;
begin
  select payload into original_payload
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  update public.cloud_business_snapshots
  set payload = jsonb_set(
    original_payload, '{tables,local_national_focus_groups}', 'null'::jsonb)
  where user_id = owner_id::uuid;
  result := public.read_national_focus_mcp_metadata(
    current_setting('nf_mcp_test.rw_hash'), null, 'national_focus:read');
  if result ->> 'status' <> 'unsupported_snapshot' then
    raise exception 'missing_v5_group_table_was_available';
  end if;

  update public.cloud_business_snapshots
  set payload = original_payload #- '{tables,local_national_focus_cards,0,group_id}'
  where user_id = owner_id::uuid;
  result := public.read_national_focus_mcp_metadata(
    current_setting('nf_mcp_test.rw_hash'), null, 'national_focus:read');
  if result ->> 'status' <> 'unsupported_snapshot' then
    raise exception 'card_without_v5_group_columns_was_available';
  end if;

  update public.cloud_business_snapshots
  set payload = jsonb_set(
    original_payload,
    '{tables,local_national_focus_groups,0,allowed_failures}',
    '-1'::jsonb)
  where user_id = owner_id::uuid;
  result := public.read_national_focus_mcp_metadata(
    current_setting('nf_mcp_test.rw_hash'), null, 'national_focus:read');
  if result ->> 'status' <> 'unsupported_snapshot' then
    raise exception 'negative_group_tolerance_was_available';
  end if;

  update public.cloud_business_snapshots
  set payload = original_payload
  where user_id = owner_id::uuid;
  result := public.read_national_focus_mcp_metadata(
    current_setting('nf_mcp_test.rw_hash'), null, 'national_focus:read');
  if result ->> 'status' <> 'available' then
    raise exception 'restored_v5_snapshot_was_not_available';
  end if;
end
$v5_metadata_shape_probe$;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('nf_mcp_test.user_id'), true);

do $audit_and_revoke_probe$
declare
  log_count integer;
  revoked integer;
  remaining_grants integer;
  preserved_label text;
begin
  -- Two accepted writes (the simple card rename and the Q10 scenario with an
  -- extinguished group keeping its own lit member); every rejected attempt
  -- above raised before the audit entry was written.
  select count(*) into log_count from public.list_national_focus_mcp_audit_logs(20);
  if log_count <> 2 then
    raise exception 'expected_two_audit_logs_got_%', log_count;
  end if;

  -- Active grant cannot be deleted before revocation.
  begin
    perform public.delete_national_focus_mcp_grant(current_setting('nf_mcp_test.rw_id')::uuid);
    raise exception 'active_grant_deleted';
  exception when sqlstate '22023' then null;
  end;

  -- Foreign grant cannot be deleted.
  begin
    perform public.delete_national_focus_mcp_grant(current_setting('nf_mcp_test.other_grant_id')::uuid);
    raise exception 'foreign_grant_deleted';
  exception when sqlstate '42501' then null;
  end;

  revoked := public.revoke_all_national_focus_mcp_grants();
  if revoked <> 2 then
    raise exception 'expected_two_revoked_grants_got_%', revoked;
  end if;

  -- Revoking deletes grants directly while keeping historical audit log intact.
  select count(*) into remaining_grants from public.list_national_focus_mcp_grants();
  if remaining_grants <> 0 then
    raise exception 'expected_zero_remaining_grants_got_%', remaining_grants;
  end if;

  select grant_label into preserved_label
  from public.list_national_focus_mcp_audit_logs(20)
  limit 1;
  if preserved_label <> 'Antigravity RW' then
    raise exception 'audit_log_not_preserved_after_grant_revoke';
  end if;
end
$audit_and_revoke_probe$;

reset role;
set local role service_role;

-- Insert two expired grants for the test user to verify single delete and bulk clear.
do $seed_expired_grants$
declare
  uid uuid := current_setting('nf_mcp_test.user_id')::uuid;
  exp1 uuid;
begin
  insert into public.national_focus_mcp_grants(
    user_id, label, agent_preset, scope, token_hash, token_prefix, expires_at
  ) values
    (uid, 'Expired One', 'codex', 'national_focus:read', encode(sha256('exp1'::bytea), 'hex'), 'pacta_mcp_exp1...', now() - interval '2 hours'),
    (uid, 'Expired Two', 'codex', 'national_focus:read', encode(sha256('exp2'::bytea), 'hex'), 'pacta_mcp_exp2...', now() - interval '1 hour');
  select id into exp1 from public.national_focus_mcp_grants where user_id = uid and label = 'Expired One';
  perform set_config('nf_mcp_test.exp1_id', exp1::text, true);
end
$seed_expired_grants$;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', current_setting('nf_mcp_test.user_id'), true);

do $clear_expired_probe$
declare
  cleared integer;
  remaining integer;
begin
  perform public.delete_national_focus_mcp_grant(current_setting('nf_mcp_test.exp1_id')::uuid);
  cleared := public.clear_expired_national_focus_mcp_grants();
  if cleared <> 1 then
    raise exception 'expected_one_cleared_expired_grant_got_%', cleared;
  end if;
  select count(*) into remaining from public.list_national_focus_mcp_grants();
  if remaining <> 0 then
    raise exception 'expected_zero_grants_after_clear_got_%', remaining;
  end if;
end
$clear_expired_probe$;

reset role;
set local role service_role;

do $revoked_rejected$
begin
  begin
    perform public.read_national_focus_mcp_metadata(current_setting('nf_mcp_test.rw_hash'), null, 'national_focus:read');
    raise exception 'revoked_token_accepted';
  exception when sqlstate '28000' then null;
  end;
end
$revoked_rejected$;

-- v6: the hidden card edit history is readable through its own RPC, paginates
-- with a stable cursor, and rejects out-of-range arguments. It reads the same
-- snapshot the write path produces, so the probes below first write one edit.
do $card_edits_read_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  hash text := current_setting('nf_mcp_test.rw_hash');
  current_revision bigint;
  cards jsonb;
  groups jsonb;
  levels jsonb;
  result jsonb;
  first_page jsonb;
  second_page jsonb;
  cursor_value text;
begin
  select revision,
         payload -> 'tables' -> 'local_national_focus_cards',
         payload -> 'tables' -> 'local_national_focus_groups',
         coalesce(
           payload -> 'tables' -> 'local_national_focus_strengthening_levels',
           '[]'::jsonb)
  into current_revision, cards, groups, levels
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  -- One valid edit row is appended with source forced to 'mcp'.
  result := public.write_national_focus_mcp_snapshot(
    hash, current_revision, cards, groups, levels,
    'update_national_focus_card', 'probe appends one edit history row',
    jsonb_build_array(jsonb_build_object(
      'user_id', owner_id,
      'id', 'edit-probe-1',
      'card_id', 'card-1',
      'edited_at', 1700000001,
      'source', 'app',
      'operation', 'edit_card',
      'name', '早起断屏',
      'action', '起床 30 分钟内不用娱乐 App',
      'exception_notes', null,
      'active_strengthening_level', null,
      'strengthening_levels_json', '[]',
      'changed_fields_json', '["action"]'
    ))
  );
  if (result ->> 'revision')::bigint <> current_revision + 1 then
    raise exception 'card edit write did not advance the revision';
  end if;
  if result ->> 'no_op' is distinct from 'false' then
    raise exception 'card edit write was reported as a no-op';
  end if;

  -- The stored row is stamped 'mcp' regardless of what the caller sent: a
  -- client cannot launder an external write as a local edit.
  if (select edit ->> 'source'
      from public.cloud_business_snapshots as s,
           jsonb_array_elements(
             s.payload -> 'tables' -> 'local_national_focus_card_edits') as edit
      where s.user_id = owner_id::uuid
        and edit ->> 'id' = 'edit-probe-1') <> 'mcp' then
    raise exception 'mcp card edit was not stamped with source mcp';
  end if;

  -- Reading back through the dedicated RPC returns the row.
  result := public.read_national_focus_mcp_card_edits_snapshot(
    hash, 'card-1', null, null, 20, null, null
  );
  if result ->> 'status' <> 'available' then
    raise exception 'card edit read did not report available';
  end if;
  if jsonb_array_length(result -> 'card_edits') <> 1 then
    raise exception 'card edit read returned % rows instead of 1',
      jsonb_array_length(result -> 'card_edits');
  end if;
  if result -> 'card_edits' -> 0 ->> 'operation' <> 'edit_card' then
    raise exception 'card edit read lost the operation';
  end if;

  -- Page size bounds are enforced by the RPC, not the caller.
  begin
    perform public.read_national_focus_mcp_card_edits_snapshot(
      hash, null, null, null, 0, null, null
    );
    raise exception 'zero page size was accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.read_national_focus_mcp_card_edits_snapshot(
      hash, null, null, null, 101, null, null
    );
    raise exception 'page size above 100 was accepted';
  exception when sqlstate '22023' then null;
  end;

  -- An unknown card is an error, not an empty page: "no history yet" and
  -- "this card does not exist" must not collapse into the same answer.
  begin
    perform public.read_national_focus_mcp_card_edits_snapshot(
      hash, 'card-that-does-not-exist', null, null, 20, null, null
    );
    raise exception 'unknown card id was accepted by the edit history read';
  exception when sqlstate '22023' then null;
  end;

  -- Cursor pagination returns disjoint pages.
  first_page := public.read_national_focus_mcp_card_edits_snapshot(
    hash, null, null, null, 1, null, null
  );
  cursor_value := first_page ->> 'next_cursor';
  if jsonb_array_length(first_page -> 'card_edits') <> 1 then
    raise exception 'first page did not return exactly one row';
  end if;
  second_page := public.read_national_focus_mcp_card_edits_snapshot(
    hash, null, null, null, 1, cursor_value, null
  );
  if (second_page -> 'card_edits' -> 0 ->> 'id')
      = (first_page -> 'card_edits' -> 0 ->> 'id') then
    raise exception 'cursor pagination repeated the same row';
  end if;
end
$card_edits_read_probe$;

-- v6: a write that changes nothing must not burn a revision. MCP clients
-- replay the payload they just read to verify it, and if that replay bumped
-- the revision the other device's CAS would fail forever.
do $no_op_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  hash text := current_setting('nf_mcp_test.rw_hash');
  current_revision bigint;
  cards jsonb;
  groups jsonb;
  levels jsonb;
  result jsonb;
begin
  select revision,
         payload -> 'tables' -> 'local_national_focus_cards',
         payload -> 'tables' -> 'local_national_focus_groups',
         coalesce(
           payload -> 'tables' -> 'local_national_focus_strengthening_levels',
           '[]'::jsonb)
  into current_revision, cards, groups, levels
  from public.cloud_business_snapshots
  where user_id = owner_id::uuid;

  result := public.write_national_focus_mcp_snapshot(
    hash, current_revision, cards, groups, levels,
    'get_national_focus_tree', 'probe replays the payload it just read',
    null
  );
  if result ->> 'no_op' is distinct from 'true' then
    raise exception 'an identical write was not reported as a no-op';
  end if;
  if (result ->> 'revision')::bigint <> current_revision then
    raise exception 'a no-op write advanced the revision';
  end if;
  if (select revision from public.cloud_business_snapshots
      where user_id = owner_id::uuid) <> current_revision then
    raise exception 'a no-op write changed the stored revision';
  end if;
end
$no_op_probe$;

-- Opt-in URL query-parameter token probe: default grants stay header-only and
-- raise PT431 when presented via ?token=; opt-in grants accept both query and
-- header transport, preserve allow_query_token across memory_access updates,
-- and still honor scope + revocation checks.
do $query_token_probe$
declare
  owner_id text := current_setting('nf_mcp_test.user_id');
  header_only_hash text := current_setting('nf_mcp_test.rw_hash');
  url_grant jsonb;
  url_grant_id uuid;
  url_hash text;
  updated_grant jsonb;
  listed_allow boolean;
  meta jsonb;
begin
  -- Header-only grant rejects query-parameter transport with PT431.
  begin
    perform public.read_national_focus_mcp_metadata(
      header_only_hash, null, 'national_focus:read', true
    );
    raise exception 'header-only grant accepted query-parameter transport';
  exception when sqlstate 'PT431' then null;
  end;

  -- Create an opt-in URL-token grant as the authenticated owner.
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claim.sub', owner_id, true);
  url_grant := public.create_national_focus_mcp_grant(
    'URL 令牌', 'national_focus:read', 3600, 'url_token', 'none', true
  );
  if (url_grant ->> 'allow_query_token')::boolean is distinct from true then
    raise exception 'opt-in grant did not return allow_query_token=true';
  end if;
  url_grant_id := (url_grant ->> 'id')::uuid;
  url_hash := encode(sha256(convert_to(url_grant ->> 'token', 'UTF8')), 'hex');

  select g.allow_query_token into listed_allow
  from public.list_national_focus_mcp_grants() as g
  where g.id = url_grant_id;
  if listed_allow is distinct from true then
    raise exception 'list_national_focus_mcp_grants did not return allow_query_token=true';
  end if;

  updated_grant := public.update_national_focus_mcp_grant_memory_access(
    url_grant_id, 'read'
  );
  if (updated_grant ->> 'allow_query_token')::boolean is distinct from true then
    raise exception 'memory_access update lost allow_query_token=true';
  end if;

  -- Opt-in grant succeeds via query transport and via header transport, while
  -- still enforcing read-only scope on readwrite endpoints.
  perform set_config('request.jwt.claim.role', 'service_role', true);
  meta := public.read_national_focus_mcp_metadata(
    url_hash, null, 'national_focus:read', true
  );
  if meta ->> 'status' <> 'available' or meta ->> 'memory_access' <> 'read' then
    raise exception 'opt-in grant failed query-parameter metadata read: %', meta;
  end if;

  meta := public.read_national_focus_mcp_metadata(
    url_hash, null, 'national_focus:read', false
  );
  if meta ->> 'status' <> 'available' then
    raise exception 'opt-in grant failed header metadata read: %', meta;
  end if;

  begin
    perform public.read_national_focus_mcp_metadata(
      url_hash, null, 'national_focus:readwrite', true
    );
    raise exception 'read-only opt-in grant passed readwrite scope check';
  exception when sqlstate '42501' then null;
  end;

  -- Revoking the opt-in grant immediately fails with 28000 even via ?token=.
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claim.sub', owner_id, true);
  perform public.revoke_national_focus_mcp_grant(url_grant_id);

  perform set_config('request.jwt.claim.role', 'service_role', true);
  begin
    perform public.read_national_focus_mcp_metadata(
      url_hash, null, 'national_focus:read', true
    );
    raise exception 'revoked opt-in grant was accepted via query transport';
  exception when sqlstate '28000' then null;
  end;
end
$query_token_probe$;

rollback;
