-- v0.7 / T09: 客户端兼容性策略（自更新强制门的云端主源）。
--
-- 数据库或快照协议发生破坏性变更时，与迁移一起更新这一行：
--   min_app_version            低于它的客户端必须升级；
--   min_snapshot_schema_version 本机可读写的快照协议低于它时必须升级；
--   update_reason              展示给用户的一句人话（不写技术代号）。
--
-- 客户端在登录、冷启与同步前读取；只读 RPC 同时开放给 anon 与 authenticated，
-- 未登录状态也能识别强制要求。读不到（离线 / 未部署）时客户端按「没有强制
-- 信号」处理，持续离线的设备因此不会被误锁。
--
-- 写入仅限 service_role：表开启 RLS 且不建任何策略，普通角色只能经 RPC 读取。

create table if not exists public.app_compatibility_policy (
  singleton boolean primary key default true check (singleton),
  min_app_version text,
  min_snapshot_schema_version integer,
  update_reason text,
  updated_at timestamptz not null default now()
);

comment on table public.app_compatibility_policy is
  'Single-row client compatibility policy read before login, cold start and cloud sync. Updated alongside breaking database or snapshot schema migrations.';

alter table public.app_compatibility_policy enable row level security;

-- v0.7 上线：快照协议 v7 为最低要求。ON CONFLICT DO NOTHING 让运维可以先
-- 部署再调整；发布 v0.7 客户端后本行即生效。
insert into public.app_compatibility_policy (
  singleton,
  min_app_version,
  min_snapshot_schema_version,
  update_reason
)
values (
  true,
  '0.7.0',
  7,
  '云端数据格式已升级，请更新 Pacta 后继续同步。'
)
on conflict (singleton) do nothing;

create or replace function public.app_compatibility_policy()
returns jsonb
language sql
stable
security definer
set search_path = public, pg_catalog
as $$
  select jsonb_build_object(
    'min_app_version', policy.min_app_version,
    'min_snapshot_schema_version', policy.min_snapshot_schema_version,
    'update_reason', policy.update_reason
  )
  from public.app_compatibility_policy as policy
  where policy.singleton
$$;

comment on function public.app_compatibility_policy() is
  'Returns the client compatibility policy as {min_app_version, min_snapshot_schema_version, update_reason}; empty result means no forced update.';

revoke all on function public.app_compatibility_policy() from public;
grant execute on function public.app_compatibility_policy() to anon, authenticated;

-- 写入只能经后台运维（service_role）执行；不向客户端暴露任何写入路径。
grant select on public.app_compatibility_policy to service_role;