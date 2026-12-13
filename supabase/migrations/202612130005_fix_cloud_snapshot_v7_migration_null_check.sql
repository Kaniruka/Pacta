-- 修正 migrate_cloud_snapshot_payload_to_v7 在键缺失时 jsonb_typeof(null) <> 'array'
-- 求值为 NULL 而跳过补表的问题：改用 IS DISTINCT FROM 'array'，并对所有存量
-- 尚未达到完整 22 表结构的 v7（原 v4/v5/v6）快照及历史备份幂等补齐。

create or replace function public.migrate_cloud_snapshot_payload_to_v7(p_payload jsonb)
returns jsonb
language plpgsql
immutable
set search_path = pg_catalog
as $$
declare
  v_tables jsonb;
begin
  if p_payload is null
    or jsonb_typeof(p_payload) is distinct from 'object'
    or jsonb_typeof(p_payload -> 'tables') is distinct from 'object'
    or coalesce(p_payload ->> 'schemaVersion', '') not in ('4', '5', '6', '7') then
    return p_payload;
  end if;

  v_tables := p_payload -> 'tables';

  -- 1. 补齐 v5/v6/v7 新增的空数组表（键不存在时 jsonb_typeof 为 NULL，必须用 IS DISTINCT FROM）
  if jsonb_typeof(v_tables -> 'local_national_focus_groups') is distinct from 'array' then
    v_tables := jsonb_set(v_tables, '{local_national_focus_groups}', '[]'::jsonb, true);
  end if;
  if jsonb_typeof(v_tables -> 'local_national_focus_card_edits') is distinct from 'array' then
    v_tables := jsonb_set(v_tables, '{local_national_focus_card_edits}', '[]'::jsonb, true);
  end if;
  if jsonb_typeof(v_tables -> 'local_quick_notes') is distinct from 'array' then
    v_tables := jsonb_set(v_tables, '{local_quick_notes}', '[]'::jsonb, true);
  end if;
  if jsonb_typeof(v_tables -> 'local_national_focus_lighting_logs') is distinct from 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_national_focus_lighting_logs}',
      '[]'::jsonb,
      true
    );
  end if;

  -- 2. 国策卡补齐 v5 组链接三列，并规范 review_disposition
  if jsonb_typeof(v_tables -> 'local_national_focus_cards') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_national_focus_cards}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) is distinct from 'object' then elem
              else (
                jsonb_build_object(
                  'group_id', null::text,
                  'parent_group_id', null::text,
                  'cascade_source_group_id', null::text
                ) || case
                  when elem ? 'review_disposition'
                    and (elem ->> 'review_disposition') is distinct from 'accepted'
                  then jsonb_set(elem, '{review_disposition}', '"accepted"'::jsonb)
                  else elem
                end
              )
            end
          )
          from jsonb_array_elements(v_tables -> 'local_national_focus_cards') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  -- 3. 国策失败记录：v4 裸数组 tree_snapshot 升级为 {cards, groups}，并规范 review_disposition
  if jsonb_typeof(v_tables -> 'local_national_focus_failures') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_national_focus_failures}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) is distinct from 'object' then elem
              else (
                case
                  when elem ? 'tree_snapshot'
                    and jsonb_typeof(elem -> 'tree_snapshot') = 'string'
                    and ltrim(elem ->> 'tree_snapshot') like '[%'
                  then jsonb_set(
                    elem,
                    '{tree_snapshot}',
                    to_jsonb(
                      jsonb_build_object(
                        'cards', (elem ->> 'tree_snapshot')::jsonb,
                        'groups', '[]'::jsonb
                      )::text
                    )
                  )
                  else elem
                end
              )
            end
          )
          from (
            select
              case
                when jsonb_typeof(raw_elem) = 'object'
                  and raw_elem ? 'review_disposition'
                  and (raw_elem ->> 'review_disposition') is distinct from 'accepted'
                then jsonb_set(raw_elem, '{review_disposition}', '"accepted"'::jsonb)
                else raw_elem
              end as elem,
              ord
            from jsonb_array_elements(v_tables -> 'local_national_focus_failures') with ordinality as r(raw_elem, ord)
          ) normalized
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  -- 4. 日程与重复规则补齐 v6 国策卡外键列
  if jsonb_typeof(v_tables -> 'local_schedules') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_schedules}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) is distinct from 'object' then elem
              else jsonb_build_object('national_focus_card_id', null::text) || elem
            end
          )
          from jsonb_array_elements(v_tables -> 'local_schedules') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  if jsonb_typeof(v_tables -> 'local_schedule_recurrences') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_schedule_recurrences}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) is distinct from 'object' then elem
              else jsonb_build_object('national_focus_card_id', null::text) || elem
            end
          )
          from jsonb_array_elements(v_tables -> 'local_schedule_recurrences') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  -- 5. 目标与任务分类收窄为 elite | regular
  if jsonb_typeof(v_tables -> 'local_goals') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_goals}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) = 'object' and elem ->> 'classification' = 'both'
              then jsonb_set(elem, '{classification}', '"regular"'::jsonb)
              else elem
            end
          )
          from jsonb_array_elements(v_tables -> 'local_goals') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  if jsonb_typeof(v_tables -> 'local_tasks') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{local_tasks}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) = 'object' and elem ->> 'classification' = 'both'
              then jsonb_set(elem, '{classification}', '"regular"'::jsonb)
              else elem
            end
          )
          from jsonb_array_elements(v_tables -> 'local_tasks') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  -- 6. 专注会话与预约记录规范化残留非 accepted 裁定
  if jsonb_typeof(v_tables -> 'focus_sessions') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{focus_sessions}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) = 'object'
                and elem ? 'review_disposition'
                and (elem ->> 'review_disposition') is distinct from 'accepted'
              then jsonb_set(elem, '{review_disposition}', '"accepted"'::jsonb)
              else elem
            end
          )
          from jsonb_array_elements(v_tables -> 'focus_sessions') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  if jsonb_typeof(v_tables -> 'focus_appointments') = 'array' then
    v_tables := jsonb_set(
      v_tables,
      '{focus_appointments}',
      coalesce(
        (
          select jsonb_agg(
            case
              when jsonb_typeof(elem) = 'object'
                and elem ? 'review_disposition'
                and (elem ->> 'review_disposition') is distinct from 'accepted'
              then jsonb_set(elem, '{review_disposition}', '"accepted"'::jsonb)
              else elem
            end
          )
          from jsonb_array_elements(v_tables -> 'focus_appointments') with ordinality as t(elem, ord)
        ),
        '[]'::jsonb
      ),
      true
    );
  end if;

  return jsonb_set(
    jsonb_set(p_payload, '{tables}', v_tables, true),
    '{schemaVersion}',
    to_jsonb(7),
    true
  );
end;
$$;

revoke all on function public.migrate_cloud_snapshot_payload_to_v7(jsonb)
  from public, anon, authenticated;

update public.cloud_business_snapshots
set payload = public.migrate_cloud_snapshot_payload_to_v7(payload)
where public.migrate_cloud_snapshot_payload_to_v7(payload) is distinct from payload;

update public.cloud_business_snapshot_history
set payload = public.migrate_cloud_snapshot_payload_to_v7(payload)
where public.migrate_cloud_snapshot_payload_to_v7(payload) is distinct from payload;
