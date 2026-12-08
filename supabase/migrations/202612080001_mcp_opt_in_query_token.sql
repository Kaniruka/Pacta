-- Per-connection opt-in URL query-parameter token authentication (`?token=`)
-- for headerless MCP clients such as Gemini Web.
--
-- Default grants stay header-only (`allow_query_token = false`) and reject
-- query-parameter delivery with SQLSTATE `PT431` (mapped to HTTP 403
-- `query_token_not_allowed`). Opt-in grants accept both `?token=` and
-- `Authorization: Bearer`; `allow_query_token` is immutable after creation.

alter table public.national_focus_mcp_grants
  add column allow_query_token boolean not null default false;

comment on column public.national_focus_mcp_grants.allow_query_token is
  'Whether this connection may authenticate with the ?token= URL query parameter in addition to Authorization: Bearer headers. Defaults to false and is immutable after creation.';

-- Replace the 5-argument create RPC with the 6-argument version so PostgREST
-- has a single unambiguous signature while keeping p_allow_query_token optional.
drop function if exists public.create_national_focus_mcp_grant(
  text, text, integer, text, text
);

create function public.create_national_focus_mcp_grant(
  p_label text,
  p_scope text,
  p_ttl_seconds integer default null,
  p_agent_preset text default null,
  p_memory_access text default 'none',
  p_allow_query_token boolean default false
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_label text := btrim(coalesce(p_label, ''));
  clean_preset text := nullif(btrim(coalesce(p_agent_preset, '')), '');
  clean_memory text := coalesce(nullif(btrim(coalesce(p_memory_access, '')), ''), 'none');
  clean_allow_query boolean := coalesce(p_allow_query_token, false);
  raw_token text;
  hashed_token text;
  prefix_label text;
  expiry timestamptz;
  created_row public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_label = '' or length(clean_label) > 80
    or p_scope not in ('national_focus:read', 'national_focus:readwrite')
    or (clean_preset is not null and length(clean_preset) > 40)
    or (p_ttl_seconds is not null and (p_ttl_seconds < 60 or p_ttl_seconds > 315360000))
    or clean_memory not in ('none', 'read', 'readwrite')
    or (p_scope = 'national_focus:read' and clean_memory = 'readwrite') then
    raise exception 'invalid grant parameters' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('mcp-grant:' || owner_id::text, 0));

  if (
    select count(*)
    from public.national_focus_mcp_grants
    where user_id = owner_id
      and revoked_at is null
      and (expires_at is null or expires_at > now())
  ) >= 20 then
    raise exception 'too many active mcp connections' using errcode = 'PT429';
  end if;

  raw_token := 'pacta_mcp_'
    || replace(gen_random_uuid()::text, '-', '')
    || replace(gen_random_uuid()::text, '-', '');
  hashed_token := encode(sha256(convert_to(raw_token, 'UTF8')), 'hex');
  prefix_label := left(raw_token, 14) || '...';
  expiry := case
    when p_ttl_seconds is null then null
    else now() + make_interval(secs => p_ttl_seconds)
  end;

  insert into public.national_focus_mcp_grants (
    user_id, label, agent_preset, scope, token_hash, token_prefix, expires_at,
    memory_access, allow_query_token
  ) values (
    owner_id, clean_label, clean_preset, p_scope, hashed_token, prefix_label,
    expiry, clean_memory, clean_allow_query
  )
  returning * into created_row;

  return jsonb_build_object(
    'id', created_row.id,
    'label', created_row.label,
    'agent_preset', created_row.agent_preset,
    'scope', created_row.scope,
    'token_prefix', created_row.token_prefix,
    'created_at', created_row.created_at,
    'expires_at', created_row.expires_at,
    'last_used_at', created_row.last_used_at,
    'revoked_at', created_row.revoked_at,
    'memory_access', created_row.memory_access,
    'allow_query_token', created_row.allow_query_token,
    'token', raw_token
  );
end;
$$;

revoke all on function public.create_national_focus_mcp_grant(
  text, text, integer, text, text, boolean
) from public, anon;
grant execute on function public.create_national_focus_mcp_grant(
  text, text, integer, text, text, boolean
) to authenticated;

drop function if exists public.list_national_focus_mcp_grants();

create function public.list_national_focus_mcp_grants()
returns table(
  id uuid,
  label text,
  agent_preset text,
  scope text,
  token_prefix text,
  created_at timestamptz,
  expires_at timestamptz,
  last_used_at timestamptz,
  revoked_at timestamptz,
  memory_access text,
  allow_query_token boolean
)
language sql
stable
security definer
set search_path = public, pg_catalog
as $$
  select
    g.id,
    g.label,
    g.agent_preset,
    g.scope,
    g.token_prefix,
    g.created_at,
    g.expires_at,
    g.last_used_at,
    g.revoked_at,
    g.memory_access,
    g.allow_query_token
  from public.national_focus_mcp_grants as g
  where g.user_id = auth.uid()
  order by g.created_at desc
  limit 50;
$$;

revoke all on function public.list_national_focus_mcp_grants()
  from public, anon;
grant execute on function public.list_national_focus_mcp_grants()
  to authenticated;

create or replace function public.update_national_focus_mcp_grant_memory_access(
  p_grant_id uuid,
  p_memory_access text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  clean_memory text := btrim(coalesce(p_memory_access, ''));
  g public.national_focus_mcp_grants;
begin
  if owner_id is null or not public.current_user_is_active() then
    raise exception 'active user required' using errcode = '42501';
  end if;
  if clean_memory not in ('none', 'read', 'readwrite') then
    raise exception 'invalid memory access' using errcode = '22023';
  end if;

  select * into g
  from public.national_focus_mcp_grants
  where id = p_grant_id and user_id = owner_id
  for update;

  if not found then
    raise exception 'grant unavailable' using errcode = '42501';
  end if;
  if g.revoked_at is not null or (g.expires_at is not null and g.expires_at <= now()) then
    raise exception 'grant is no longer active' using errcode = '22023';
  end if;
  if g.scope = 'national_focus:read' and clean_memory = 'readwrite' then
    raise exception 'read-only connections cannot hold readwrite memory access'
      using errcode = '22023';
  end if;

  update public.national_focus_mcp_grants
  set memory_access = clean_memory
  where id = g.id
  returning * into g;

  return jsonb_build_object(
    'id', g.id,
    'label', g.label,
    'agent_preset', g.agent_preset,
    'scope', g.scope,
    'token_prefix', g.token_prefix,
    'created_at', g.created_at,
    'expires_at', g.expires_at,
    'last_used_at', g.last_used_at,
    'revoked_at', g.revoked_at,
    'memory_access', g.memory_access,
    'allow_query_token', g.allow_query_token
  );
end;
$$;

revoke all on function public.update_national_focus_mcp_grant_memory_access(uuid, text)
  from public, anon;
grant execute on function public.update_national_focus_mcp_grant_memory_access(uuid, text)
  to authenticated;

-- Replace the 2-argument verifier with a 3-argument version (p_via_query
-- defaults to false so existing internal PL/pgSQL callers keep working).
drop function if exists public.verify_national_focus_mcp_grant(text, text);

create function public.verify_national_focus_mcp_grant(
  p_token_hash text,
  p_required_scope text default 'national_focus:read',
  p_via_query boolean default false
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  g public.national_focus_mcp_grants;
begin
  select * into g
  from public.national_focus_mcp_grants
  where token_hash = p_token_hash
    and revoked_at is null
    and (expires_at is null or expires_at > now());

  if not found
    or not exists (select 1 from auth.users where id = g.user_id)
    or exists (
      select 1 from public.user_suspension_periods
      where user_id = g.user_id and restored_at is null
    ) then
    raise exception 'invalid delegate' using errcode = '28000';
  end if;

  -- PT431: valid active grant does not opt in to URL query-parameter tokens.
  if coalesce(p_via_query, false) and not g.allow_query_token then
    raise exception 'query token not allowed' using errcode = 'PT431';
  end if;

  if p_required_scope = 'national_focus:readwrite'
    and g.scope <> 'national_focus:readwrite' then
    raise exception 'insufficient mcp scope' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'grant_id', g.id,
    'user_id', g.user_id,
    'label', g.label,
    'scope', g.scope,
    'memory_access', g.memory_access,
    'allow_query_token', g.allow_query_token
  );
end;
$$;

revoke all on function public.verify_national_focus_mcp_grant(text, text, boolean)
  from public, anon, authenticated;
grant execute on function public.verify_national_focus_mcp_grant(text, text, boolean)
  to service_role;

-- Replace the 3-argument metadata RPC with a 4-argument version forwarding
-- p_via_query into verify_national_focus_mcp_grant on every MCP HTTP request.
drop function if exists public.read_national_focus_mcp_metadata(text, bigint, text);

create function public.read_national_focus_mcp_metadata(
  p_token_hash text,
  p_expected_revision bigint default null,
  p_required_scope text default 'national_focus:read',
  p_via_query boolean default false
) returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_catalog
as $$
declare
  grant_info jsonb;
  owner_id uuid;
  memory_access text;
  snapshot public.cloud_business_snapshots;
  version text;
begin
  grant_info := public.verify_national_focus_mcp_grant(
    p_token_hash, p_required_scope, p_via_query
  );
  owner_id := (grant_info ->> 'user_id')::uuid;
  memory_access := coalesce(grant_info ->> 'memory_access', 'none');

  select * into snapshot
  from public.cloud_business_snapshots
  where user_id = owner_id;
  if not found then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'empty',
      'revision', null,
      'source_device', null,
      'uploaded_at', null,
      'data_updated_at', null,
      'freshness', 'never_uploaded',
      'memory_access', memory_access
    );
  end if;

  if p_expected_revision is not null then
    if snapshot.revision <> p_expected_revision then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'revision_changed',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  version := snapshot.payload ->> 'schemaVersion';
  if version not in ('1', '2', '3', '4', '5', '6') then
    return jsonb_build_object(
      'contract_version', 1,
      'status', 'unsupported_snapshot',
      'revision', snapshot.revision,
      'source_device', jsonb_build_object(
        'id', snapshot.device_id, 'name', snapshot.device_name),
      'uploaded_at', snapshot.uploaded_at,
      'data_updated_at', snapshot.data_updated_at,
      'freshness', 'latest_manual_upload',
      'memory_access', memory_access
    );
  end if;

  if version = '2' then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_schedules')
        is distinct from 'array'
      or jsonb_typeof(snapshot.payload -> 'tables' -> 'local_goals')
        is distinct from 'array' then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'focus_appointments') = 'array'
      and exists (
        select 1
        from jsonb_array_elements(
          snapshot.payload -> 'tables' -> 'focus_appointments') as appointment
        where jsonb_typeof(appointment) = 'object'
          and not jsonb_exists(appointment, 'preparation_seconds')
      ) then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  if version in ('4', '5', '6') then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_national_focus_cards')
        is distinct from 'array' then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
    if exists (
      select 1
      from jsonb_array_elements(
        snapshot.payload -> 'tables' -> 'local_national_focus_cards') as card
      where jsonb_typeof(card) = 'object'
        and not jsonb_exists(card, 'icon_key')
    ) then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  if version in ('5', '6') then
    if jsonb_typeof(snapshot.payload -> 'tables' -> 'local_national_focus_groups')
        is distinct from 'array'
      or exists (
        select 1
        from jsonb_array_elements(
          snapshot.payload -> 'tables' -> 'local_national_focus_cards') as card
        where jsonb_typeof(card) = 'object'
          and (
            not jsonb_exists(card, 'group_id')
            or not jsonb_exists(card, 'parent_group_id')
            or not jsonb_exists(card, 'cascade_source_group_id')
          )
      ) then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  if version = '6' then
    if jsonb_typeof(
        snapshot.payload -> 'tables' -> 'local_national_focus_card_edits')
        is distinct from 'array' then
      return jsonb_build_object(
        'contract_version', 1,
        'status', 'unsupported_snapshot',
        'revision', snapshot.revision,
        'source_device', jsonb_build_object(
          'id', snapshot.device_id, 'name', snapshot.device_name),
        'uploaded_at', snapshot.uploaded_at,
        'data_updated_at', snapshot.data_updated_at,
        'freshness', 'latest_manual_upload',
        'memory_access', memory_access
      );
    end if;
  end if;

  return jsonb_build_object(
    'contract_version', 1,
    'status', 'available',
    'revision', snapshot.revision,
    'schema_version', version,
    'source_device', jsonb_build_object(
      'id', snapshot.device_id, 'name', snapshot.device_name),
    'uploaded_at', snapshot.uploaded_at,
    'data_updated_at', snapshot.data_updated_at,
    'freshness', 'latest_manual_upload',
    'memory_access', memory_access
  );
end;
$$;

revoke all on function public.read_national_focus_mcp_metadata(
  text, bigint, text, boolean
) from public, anon, authenticated;
grant execute on function public.read_national_focus_mcp_metadata(
  text, bigint, text, boolean
) to service_role;
