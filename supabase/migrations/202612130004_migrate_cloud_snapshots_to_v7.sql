-- 将存量云端业务快照与历史备份（schemaVersion 4 / 5 / 6）就地向前自动迁移至 v7。
--
-- 不在运行时保留旧格式读取/写入兼容分支；数据结构演进时，随迁移一并把云端
-- 存量快照及历史备份（最多 15 份）补齐到当前唯一严格形状（22 张表、v7）：
--   * 补齐缺失表：local_national_focus_groups / local_national_focus_card_edits /
--     local_quick_notes / local_national_focus_lighting_logs 默认 []；
--   * 卡片补齐缺失的 group_id / parent_group_id / cascade_source_group_id 为 null；
--   * 日程与重复规则补齐缺失的 national_focus_card_id 为 null；
--   * 失败记录若 tree_snapshot 仍为 v4 裸数组，升级为 {"cards": [...], "groups": []}；
--   * 目标与任务分类把 legacy 'both' 规范化为 'regular'；
--   * 残留非 'accepted' 的 review_disposition 直接规范化为 'accepted'；
--   * schemaVersion 统一升级为 JSON 数字 7。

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
    or jsonb_typeof(p_payload) <> 'object'
    or jsonb_typeof(p_payload -> 'tables') <> 'object'
    or coalesce(p_payload ->> 'schemaVersion', '') not in ('4', '5', '6', '7') then
    return p_payload;
  end if;

  v_tables := p_payload -> 'tables';

  -- 1. 补齐 v5/v6/v7 新增的空数组表
  if jsonb_typeof(v_tables -> 'local_national_focus_groups') <> 'array' then
    v_tables := jsonb_set(v_tables, '{local_national_focus_groups}', '[]'::jsonb, true);
  end if;
  if jsonb_typeof(v_tables -> 'local_national_focus_card_edits') <> 'array' then
    v_tables := jsonb_set(v_tables, '{local_national_focus_card_edits}', '[]'::jsonb, true);
  end if;
  if jsonb_typeof(v_tables -> 'local_quick_notes') <> 'array' then
    v_tables := jsonb_set(v_tables, '{local_quick_notes}', '[]'::jsonb, true);
  end if;
  if jsonb_typeof(v_tables -> 'local_national_focus_lighting_logs') <> 'array' then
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
              when jsonb_typeof(elem) <> 'object' then elem
              else (
                jsonb_build_object(
                  'group_id', null::text,
                  'parent_group_id', null::text,
                  'cascade_source_group_id', null::text
                ) || case
                  when elem ? 'review_disposition'
                    and coalesce(elem ->> 'review_disposition', '') <> 'accepted'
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
              when jsonb_typeof(elem) <> 'object' then elem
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
                  and coalesce(raw_elem ->> 'review_disposition', '') <> 'accepted'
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
              when jsonb_typeof(elem) <> 'object' then elem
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
              when jsonb_typeof(elem) <> 'object' then elem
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
                and coalesce(elem ->> 'review_disposition', '') <> 'accepted'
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
                and coalesce(elem ->> 'review_disposition', '') <> 'accepted'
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
where payload ->> 'schemaVersion' in ('4', '5', '6');

update public.cloud_business_snapshot_history
set payload = public.migrate_cloud_snapshot_payload_to_v7(payload)
where payload ->> 'schemaVersion' in ('4', '5', '6');
