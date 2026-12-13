-- Rollback-only probe for public.migrate_cloud_snapshot_payload_to_v7(jsonb).
-- Verifies synthetic schemaVersion 4, 5, and 6 payloads normalize cleanly to v7
-- (22 business tables, group links, schedule card links, {cards, groups} failure
-- snapshots, elite|regular classification, and accepted review_disposition).

begin;

do $probe$
declare
  v4 jsonb := $payload_v4${
    "schemaVersion": 4,
    "userId": "user-test",
    "tables": {
      "local_goals": [{"id": "g1", "classification": "both"}],
      "local_tasks": [{"id": "t1", "classification": "both"}],
      "local_national_focus_cards": [{"id": "c1", "review_disposition": "pending_review"}],
      "local_national_focus_strengthening_levels": [],
      "local_national_focus_maintenance": [],
      "local_national_focus_failures": [{
        "id": "f1",
        "review_disposition": "duplicate",
        "tree_snapshot": "[{\"id\":\"c1\",\"state\":\"extinguished\"}]"
      }],
      "focus_precedent_rules": [],
      "focus_appointments": [{"id": "a1", "review_disposition": "pending_review"}],
      "focus_sessions": [{"id": "s1", "review_disposition": "duplicate"}],
      "focus_nodes": [],
      "focus_chain_records": [],
      "appointment_chain_records": [],
      "chain_signals": [],
      "focus_sync_sources": [],
      "local_calendar_sources": [],
      "local_calendar_blocks": [],
      "local_schedules": [{"id": "sch1", "title": "日程"}],
      "local_schedule_recurrences": [{"id": "rec1", "title": "循环"}]
    }
  }$payload_v4$::jsonb;
  v5 jsonb;
  v6 jsonb;
  out_v4 jsonb;
  out_v5 jsonb;
  out_v6 jsonb;
  parsed_ts jsonb;
begin
  out_v4 := public.migrate_cloud_snapshot_payload_to_v7(v4);
  if out_v4 ->> 'schemaVersion' <> '7' or jsonb_typeof(out_v4 -> 'schemaVersion') <> 'number' then
    raise exception 'expected v4 -> schemaVersion number 7, got %', out_v4 -> 'schemaVersion';
  end if;
  if (select count(*) from jsonb_object_keys(out_v4 -> 'tables')) <> 22 then
    raise exception 'expected 22 tables for v4 upgrade';
  end if;
  if out_v4 -> 'tables' -> 'local_goals' -> 0 ->> 'classification' <> 'regular'
    or out_v4 -> 'tables' -> 'local_tasks' -> 0 ->> 'classification' <> 'regular' then
    raise exception 'expected legacy both normalized to regular';
  end if;
  if out_v4 -> 'tables' -> 'local_national_focus_cards' -> 0 ->> 'review_disposition' <> 'accepted'
    or out_v4 -> 'tables' -> 'local_national_focus_failures' -> 0 ->> 'review_disposition' <> 'accepted'
    or out_v4 -> 'tables' -> 'focus_sessions' -> 0 ->> 'review_disposition' <> 'accepted'
    or out_v4 -> 'tables' -> 'focus_appointments' -> 0 ->> 'review_disposition' <> 'accepted' then
    raise exception 'expected review_disposition normalized to accepted';
  end if;
  if not ((out_v4 -> 'tables' -> 'local_national_focus_cards' -> 0) ?& array['group_id', 'parent_group_id', 'cascade_source_group_id']) then
    raise exception 'expected card group columns backfilled with null';
  end if;
  if not ((out_v4 -> 'tables' -> 'local_schedules' -> 0) ? 'national_focus_card_id')
    or not ((out_v4 -> 'tables' -> 'local_schedule_recurrences' -> 0) ? 'national_focus_card_id') then
    raise exception 'expected schedule national_focus_card_id column backfilled';
  end if;
  parsed_ts := (out_v4 -> 'tables' -> 'local_national_focus_failures' -> 0 ->> 'tree_snapshot')::jsonb;
  if jsonb_typeof(parsed_ts) <> 'object'
    or jsonb_typeof(parsed_ts -> 'cards') <> 'array'
    or jsonb_typeof(parsed_ts -> 'groups') <> 'array'
    or jsonb_array_length(parsed_ts -> 'cards') <> 1 then
    raise exception 'expected v4 failure tree_snapshot wrapped in {cards, groups}, got %', parsed_ts;
  end if;

  v5 := jsonb_set(
    jsonb_set(out_v4, '{schemaVersion}', '5'::jsonb),
    '{tables}',
    (out_v4 -> 'tables') - 'local_national_focus_card_edits' - 'local_quick_notes' - 'local_national_focus_lighting_logs'
  );
  out_v5 := public.migrate_cloud_snapshot_payload_to_v7(v5);
  if (select count(*) from jsonb_object_keys(out_v5 -> 'tables')) <> 22 then
    raise exception 'expected 22 tables for v5 upgrade';
  end if;

  v6 := jsonb_set(
    jsonb_set(out_v4, '{schemaVersion}', '6'::jsonb),
    '{tables}',
    (out_v4 -> 'tables') - 'local_quick_notes' - 'local_national_focus_lighting_logs'
  );
  out_v6 := public.migrate_cloud_snapshot_payload_to_v7(v6);
  if (select count(*) from jsonb_object_keys(out_v6 -> 'tables')) <> 22 then
    raise exception 'expected 22 tables for v6 upgrade';
  end if;
end
$probe$;

rollback;
