-- Wave 2 / C13: account-level personal signature on the existing account profile
-- channel.
--
-- The signature belongs to the account, like the display time zone: every device
-- reads the one stored value, and it travels with the profile row that is already
-- excluded from the business snapshot. This migration adds no device branch and
-- no second business snapshot table.
--
-- Contract:
--   * personal_signature is a NOT NULL text column defaulting to ''. The empty
--     string means "no signature", so a client never has to distinguish null
--     from empty and a cleared signature is an ordinary value.
--   * The column stores the already-normalized text the client sends: outer
--     whitespace trimmed, runs of interior whitespace collapsed to single
--     spaces, newlines collapsed to a single space. Validation is by character
--     length: the client caps input at 60 graphemes, whose UTF-8 textual form is
--     at most 240 characters, so 240 characters is the server-side bound.
--   * Over-long input raises SQLSTATE 22001 ('string_data_right_truncation'),
--     the same code the display-name and avatar limits already use.
--   * save_profile_account() gains p_personal_signature. When the parameter is
--     null the stored signature is left untouched, so nickname-only and
--     time-zone-only saves never re-assert a cached signature. A blank
--     display_name is additionally accepted while p_personal_signature is not
--     null, matching the existing time-zone-only allowance: an account whose
--     nickname is still unset may set a signature on its own.
--   * The legacy three-argument and five-argument forms remain valid through
--     parameter defaults and never touch the stored signature.

alter table public.profile_accounts
  add column if not exists personal_signature text not null default '';

do $constraint$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profile_accounts_personal_signature_length'
      and conrelid = 'public.profile_accounts'::regclass
  ) then
    alter table public.profile_accounts
      add constraint profile_accounts_personal_signature_length
      check (char_length(personal_signature) <= 240);
  end if;
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profile_accounts_personal_signature_normalized'
      and conrelid = 'public.profile_accounts'::regclass
  ) then
    alter table public.profile_accounts
      add constraint profile_accounts_personal_signature_normalized
      check (personal_signature = btrim(personal_signature));
  end if;
end
$constraint$;

comment on column public.profile_accounts.personal_signature is
  'Account-level personal signature shared by every device. Empty string means no signature. Normalized before storage; at most 240 characters.';

-- One payload shape for reads, saves and initialization. Adding the signature
-- here is the only change: every reader already returns this payload wholesale.
create or replace function public.profile_account_payload(
  stored public.profile_accounts
)
returns jsonb
language sql
stable
set search_path = public, pg_catalog
as $$
  select jsonb_build_object(
    'displayName', stored.display_name,
    'personalSignature', stored.personal_signature,
    'avatarMimeType', stored.avatar_mime_type,
    'avatarBase64',
      case
        when stored.avatar_bytes is null then null
        else encode(stored.avatar_bytes, 'base64')
      end,
    'updatedAt', stored.updated_at,
    'timeZoneId', stored.time_zone_id,
    'timeZoneRevision', stored.time_zone_revision
  );
$$;
revoke all on function public.profile_account_payload(public.profile_accounts)
  from public, anon, authenticated;

-- Replace the five-argument save with the six-argument form rather than adding
-- an overload: PostgREST resolves RPCs by name, and an overload would make the
-- same call ambiguous. Defaults keep the legacy three-argument call working.
drop function if exists public.save_profile_account(
  text, text, boolean, text, bigint
);

create or replace function public.save_profile_account(
  p_display_name text,
  p_avatar_base64 text default null,
  p_clear_avatar boolean default false,
  p_time_zone_id text default null,
  p_time_zone_revision bigint default null,
  p_personal_signature text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_catalog
as $$
declare
  owner_id uuid := auth.uid();
  name_value text := btrim(coalesce(p_display_name, ''));
  signature_value text;
  signature_applied boolean := p_personal_signature is not null;
  keep_avatar boolean :=
    not coalesce(p_clear_avatar, false)
    and (p_avatar_base64 is null or btrim(p_avatar_base64) = '');
  zone_value text;
  zone_applied boolean := false;
  row_exists boolean;
  stored public.profile_accounts;
  avatar_value bytea;
  mime_value text;
begin
  if owner_id is null then
    raise exception 'authenticated user required' using errcode = '42501';
  end if;
  if not public.current_user_is_active() then
    raise exception 'inactive user cannot save profile' using errcode = '42501';
  end if;
  if char_length(name_value) > 128 then
    raise exception 'display name is too long' using errcode = '22001';
  end if;

  -- Normalize the signature the same way the client does before comparing, so
  -- a value that only differs by surrounding whitespace is stored trimmed and
  -- an all-whitespace value becomes the empty string ("no signature").
  if signature_applied then
    signature_value := btrim(
      regexp_replace(
        regexp_replace(p_personal_signature, '\s+', ' ', 'g'),
        '^ | $',
        '',
        'g'
      )
    );
    if char_length(signature_value) > 240 then
      raise exception 'personal signature is too long' using errcode = '22001';
    end if;
  end if;

  -- Serialize this save with any first write for the same owner before deciding
  -- anything. The row lock below only protects an existing row.
  perform pg_advisory_xact_lock(
    hashtextextended('pacta.profile_accounts:' || owner_id::text, 0)
  );

  select * into stored
  from public.profile_accounts
  where user_id = owner_id
  for update;
  row_exists := found;

  if name_value = '' then
    -- An unset nickname may stay unset during a time-zone-only or
    -- signature-only save. It may never clear an existing nickname, and it may
    -- never create a profile row on its own.
    if not row_exists then
      raise exception 'display name is required to create a profile'
        using errcode = '22023';
    end if;
    if stored.display_name <> '' then
      raise exception 'display name cannot be cleared' using errcode = '22023';
    end if;
    if p_time_zone_id is null and not signature_applied then
      raise exception 'display name is required' using errcode = '22023';
    end if;
    name_value := stored.display_name;
  end if;

  if p_time_zone_id is not null then
    zone_value := btrim(p_time_zone_id);
    if char_length(zone_value) = 0 or char_length(zone_value) > 64 then
      raise exception 'time zone is invalid' using errcode = '22023';
    end if;
    if not public.profile_time_zone_is_known(zone_value) then
      raise exception 'time zone is not a known IANA identifier'
        using errcode = '22023';
    end if;
    if p_time_zone_revision is null or p_time_zone_revision < 0 then
      raise exception 'time zone revision is required' using errcode = '22023';
    end if;
    if not row_exists then
      zone_applied := true;
    elsif stored.time_zone_id is null then
      zone_applied := true;
    else
      zone_applied := stored.time_zone_revision = p_time_zone_revision;
    end if;
  end if;

  if keep_avatar then
    avatar_value := null;
    mime_value := null;
  elsif coalesce(p_clear_avatar, false) then
    avatar_value := null;
    mime_value := null;
  else
    begin
      avatar_value := decode(p_avatar_base64, 'base64');
    exception
      when others then
        raise exception 'avatar is not valid base64' using errcode = '22023';
    end;
    if octet_length(avatar_value) > 262144 then
      raise exception 'avatar is limited to 256 KB' using errcode = '22001';
    end if;
    mime_value := public.profile_avatar_mime(avatar_value);
    if mime_value is null then
      raise exception 'avatar must be a PNG or JPEG image'
        using errcode = '22023';
    end if;
  end if;

  insert into public.profile_accounts (
    user_id,
    display_name,
    personal_signature,
    avatar_mime_type,
    avatar_bytes,
    time_zone_id,
    time_zone_revision,
    time_zone_updated_at,
    updated_at
  ) values (
    owner_id,
    name_value,
    coalesce(signature_value, ''),
    case when keep_avatar then null else mime_value end,
    case when keep_avatar then null else avatar_value end,
    zone_value,
    case when zone_applied then 1 else 0 end,
    case when zone_applied then now() else null end,
    now()
  )
  on conflict (user_id) do update
    set display_name = excluded.display_name,
        personal_signature = case
          when signature_applied then excluded.personal_signature
          else profile_accounts.personal_signature
        end,
        avatar_mime_type = case
          when keep_avatar then profile_accounts.avatar_mime_type
          else excluded.avatar_mime_type
        end,
        avatar_bytes = case
          when keep_avatar then profile_accounts.avatar_bytes
          else excluded.avatar_bytes
        end,
        time_zone_id = case
          when zone_applied then excluded.time_zone_id
          else profile_accounts.time_zone_id
        end,
        time_zone_revision = case
          when zone_applied then profile_accounts.time_zone_revision + 1
          else profile_accounts.time_zone_revision
        end,
        time_zone_updated_at = case
          when zone_applied then now()
          else profile_accounts.time_zone_updated_at
        end,
        updated_at = now()
  returning * into stored;

  return public.profile_account_payload(stored)
    || jsonb_build_object(
      'timeZoneConflict',
      p_time_zone_id is not null and not zone_applied
    );
end;
$$;
revoke all on function public.save_profile_account(
  text, text, boolean, text, bigint, text
) from public, anon;
grant execute on function public.save_profile_account(
  text, text, boolean, text, bigint, text
) to authenticated;
