-- Rollback-only profile RLS, validation, and lifecycle checks for Issue #94.
-- Run against an isolated Supabase project after applying
-- 202611130002_profile_account.sql. Requires one administrator and one
-- non-administrator signed-in user. Every change, including the temporary
-- grant below, is rolled back; non-probe identities are never touched.
begin;

do $setup$
declare
  owner_id uuid;
  other_id uuid;
begin
  select id into owner_id
  from auth.users
  order by created_at
  limit 1;
  if owner_id is null then
    raise exception 'an isolated signed-in user is required';
  end if;
  select id into other_id
  from auth.users
  where id <> owner_id
  order by created_at desc
  limit 1;
  if other_id is null then
    other_id := gen_random_uuid();
  end if;
  delete from public.profile_accounts
  where user_id in (owner_id, other_id);
  perform set_config('profile_test.owner_id', owner_id::text, true);
  perform set_config('profile_test.other_id', other_id::text, true);
end
$setup$;

set local role authenticated;

do $owner_claim$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('profile_test.owner_id'),
    true
  );
end
$owner_claim$;

-- An empty account reads as absent instead of inventing a name.
do $empty_read$
begin
  if public.read_profile_account() is not null then
    raise exception 'absent_profile_was_not_null';
  end if;
end
$empty_read$;

-- A bounded PNG avatar and a trimmed display name round-trip through base64.
do $save_round_trip$
declare
  saved jsonb;
begin
  saved := public.save_profile_account(
    '  小林  ',
    encode(
      decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
        'base64'
      ),
      'base64'
    ),
    false
  );
  if saved ->> 'displayName' <> '小林' then
    raise exception 'display_name_was_not_trimmed';
  end if;
  if saved ->> 'avatarMimeType' <> 'image/png' then
    raise exception 'avatar_mime_was_not_detected';
  end if;
  if saved ->> 'avatarBase64' is null then
    raise exception 'avatar_binary_was_not_stored';
  end if;
  if octet_length(decode(saved ->> 'avatarBase64', 'base64')) > 262144 then
    raise exception 'avatar_exceeded_size_limit';
  end if;
end
$save_round_trip$;

-- Saving without an avatar argument keeps the stored binary.
do $keep_avatar$
declare
  saved jsonb;
begin
  saved := public.save_profile_account('新名字', null, false);
  if saved ->> 'avatarBase64' is null then
    raise exception 'avatar_was_cleared_without_request';
  end if;
end
$keep_avatar$;

-- Explicit clear removes the binary and the mime type together.
do $clear_avatar$
declare
  saved jsonb;
begin
  saved := public.save_profile_account('新名字', null, true);
  if saved ->> 'avatarBase64' is not null
    or saved ->> 'avatarMimeType' is not null then
    raise exception 'avatar_was_not_cleared';
  end if;
end
$clear_avatar$;

-- A display-name-only save after a clear must not resurrect the old binary.
-- The keep semantics come from one atomic upsert, so a concurrent clear or
-- avatar change cannot be undone by a nickname update.
do $keep_after_clear$
declare
  saved jsonb;
begin
  saved := public.save_profile_account('清除后改名', null, false);
  if saved ->> 'avatarBase64' is not null
    or saved ->> 'avatarMimeType' is not null then
    raise exception 'kept_avatar_resurrected_after_clear';
  end if;
end
$keep_after_clear$;

-- Non-image and oversized binaries are rejected before any write.
do $reject_invalid_avatars$
begin
  begin
    perform public.save_profile_account(
      'x', encode('not an image'::bytea, 'base64'), false
    );
    raise exception 'non_image_avatar_was_accepted';
  exception
    when sqlstate '22023' then null;
  end;
  begin
    perform public.save_profile_account(
      'x',
      encode(decode(repeat('ff', 300000), 'hex'), 'base64'),
      false
    );
    raise exception 'oversized_avatar_was_accepted';
  exception
    when sqlstate '22001' then null;
  end;
  begin
    perform public.save_profile_account(repeat('名', 200), null, false);
    raise exception 'overlong_display_name_was_accepted';
  exception
    when sqlstate '22001' then null;
  end;
end
$reject_invalid_avatars$;

-- The table itself grants no direct client read, even for the owner.
do $no_direct_table_access$
begin
  begin
    perform count(*) from public.profile_accounts;
    raise exception 'direct_profile_table_read_was_allowed';
  exception
    when insufficient_privilege then null;
  end;
end
$no_direct_table_access$;

-- Another signed-in user cannot read or overwrite the owner's profile.
do $other_claim$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('profile_test.other_id'),
    true
  );
end
$other_claim$;

do $cross_user_isolation$
declare
  saved jsonb;
begin
  if public.read_profile_account() is not null then
    raise exception 'cross_user_profile_read_leak';
  end if;
  saved := public.save_profile_account('其他用户', null, false);
  if saved ->> 'displayName' <> '其他用户' then
    raise exception 'other_user_profile_was_not_scoped';
  end if;
end
$cross_user_isolation$;

-- The owner's stored profile survives another user's write.
do $owner_claim_again$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('profile_test.owner_id'),
    true
  );
end
$owner_claim_again$;

do $owner_profile_intact$
begin
  if public.read_profile_account() ->> 'displayName' <> '清除后改名' then
    raise exception 'owner_profile_was_overwritten_by_other_user';
  end if;
end
$owner_profile_intact$;

-- Owner-only RLS policies hold if a direct read grant is ever added.
reset role;
grant select on table public.profile_accounts to authenticated;
set local role authenticated;

do $owner_claim_for_rls$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('profile_test.owner_id'),
    true
  );
end
$owner_claim_for_rls$;

do $owner_visibility$
begin
  if not exists (
    select 1 from public.profile_accounts
    where user_id = current_setting('profile_test.owner_id')::uuid
  ) then
    raise exception 'owner_row_was_hidden_by_rls';
  end if;
  if exists (
    select 1 from public.profile_accounts
    where user_id <> current_setting('profile_test.owner_id')::uuid
  ) then
    raise exception 'rls_exposed_another_users_profile';
  end if;
end
$owner_visibility$;

do $other_claim_for_rls$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('profile_test.other_id'),
    true
  );
end
$other_claim_for_rls$;

do $other_visibility$
begin
  if exists (
    select 1 from public.profile_accounts
    where user_id = current_setting('profile_test.owner_id')::uuid
  ) then
    raise exception 'rls_exposed_owner_profile_to_other_user';
  end if;
end
$other_visibility$;

reset role;
revoke select on table public.profile_accounts from authenticated;

-- Account time zone (ticket 02). The account store owns the single value:
-- initialization may create an empty-nickname row, but a normal save may only
-- keep an already-unset name; it can never clear a nickname or create a row.
-- Ordering uses the server-owned revision, never a client timestamp.
reset role;
delete from public.profile_accounts
where user_id = current_setting('profile_test.owner_id')::uuid;
set local role authenticated;

do $time_zone_claim$
begin
  perform set_config(
    'request.jwt.claim.sub',
    current_setting('profile_test.owner_id'),
    true
  );
end
$time_zone_claim$;

-- Only known IANA identifiers are accepted, in both RPCs. A length check alone
-- would let a caller poison the account with "not/a-zone".
do $time_zone_iana_validation$
begin
  begin
    perform public.initialize_profile_time_zone('not/a-zone');
    raise exception 'invalid_iana_was_accepted_by_initialize';
  exception
    when sqlstate '22023' then null;
  end;
  begin
    perform public.initialize_profile_time_zone('Mars/Olympus');
    raise exception 'unknown_iana_was_accepted_by_initialize';
  exception
    when sqlstate '22023' then null;
  end;
end
$time_zone_iana_validation$;

-- A blank name with a zone cannot create a profile row; an unset nickname may
-- only be kept on a row that already exists.
do $time_zone_requires_row$
begin
  begin
    perform public.save_profile_account('', null, false, 'Asia/Tokyo', 0);
    raise exception 'blank_name_created_a_profile_row';
  exception
    when sqlstate '22023' then null;
  end;
  if public.read_profile_account() is not null then
    raise exception 'rejected_blank_save_still_created_a_row';
  end if;
end
$time_zone_requires_row$;

do $time_zone_initialize$
declare
  stored jsonb;
begin
  stored := public.initialize_profile_time_zone('Asia/Tokyo');
  if stored ->> 'displayName' <> '' then
    raise exception 'time_zone_initialization_fabricated_a_nickname';
  end if;
  if stored ->> 'timeZoneId' <> 'Asia/Tokyo' then
    raise exception 'time_zone_initialization_did_not_store_the_zone';
  end if;
  if (stored ->> 'timeZoneRevision')::bigint <> 1 then
    raise exception 'time_zone_initialization_did_not_start_at_revision_one';
  end if;

  -- A second device that also read "no value" must adopt the stored winner and
  -- must not restart or advance the revision.
  stored := public.initialize_profile_time_zone('Europe/London');
  if stored ->> 'timeZoneId' <> 'Asia/Tokyo' then
    raise exception 'initialization_replaced_an_existing_account_zone';
  end if;
  if (stored ->> 'timeZoneRevision')::bigint <> 1 then
    raise exception 'initialization_advanced_an_existing_revision';
  end if;
  if public.read_profile_account() ->> 'timeZoneId' <> 'Asia/Tokyo' then
    raise exception 'initialization_winner_was_not_readable';
  end if;
end
$time_zone_initialize$;

do $time_zone_save_ordering$
declare
  stored jsonb;
begin
  -- An unset nickname stays unset while the time zone changes, and the current
  -- revision is accepted.
  stored := public.save_profile_account(
    '', null, false, 'Europe/London', 1
  );
  if stored ->> 'displayName' <> ''
    or stored ->> 'timeZoneId' <> 'Europe/London' then
    raise exception 'time_zone_only_save_did_not_keep_the_unset_name';
  end if;
  if (stored ->> 'timeZoneRevision')::bigint <> 2 then
    raise exception 'accepted_save_did_not_advance_the_revision';
  end if;

  -- A request based on a superseded revision must not replace the value; it
  -- returns the winner and reports the conflict.
  stored := public.save_profile_account(
    '', null, false, 'Asia/Tokyo', 1
  );
  if stored ->> 'timeZoneId' <> 'Europe/London' then
    raise exception 'stale_revision_overwrote_the_account_zone';
  end if;
  if (stored ->> 'timeZoneRevision')::bigint <> 2 then
    raise exception 'stale_revision_changed_the_revision';
  end if;
  if (stored ->> 'timeZoneConflict')::boolean is not true then
    raise exception 'stale_revision_did_not_report_a_conflict';
  end if;

  -- The next edit uses the adopted revision and is accepted.
  stored := public.save_profile_account(
    '', null, false, 'Asia/Tokyo', 2
  );
  if stored ->> 'timeZoneId' <> 'Asia/Tokyo'
    or (stored ->> 'timeZoneRevision')::bigint <> 3
    or (stored ->> 'timeZoneConflict')::boolean is not false then
    raise exception 'current_revision_edit_did_not_win';
  end if;

  -- A nickname-only save (including the legacy three-argument form) keeps the
  -- stored account zone and its revision.
  stored := public.save_profile_account('恢复昵称', null, false);
  if stored ->> 'timeZoneId' <> 'Asia/Tokyo'
    or (stored ->> 'timeZoneRevision')::bigint <> 3 then
    raise exception 'nickname_save_dropped_the_account_zone';
  end if;

  -- A blank name may never clear an existing nickname.
  begin
    perform public.save_profile_account(
      '', null, false, 'Europe/London', 3
    );
    raise exception 'blank_name_cleared_an_existing_nickname';
  exception
    when sqlstate '22023' then null;
  end;

  -- The zone cannot be changed without naming a revision, so no caller can
  -- reorder edits by a wall clock.
  begin
    perform public.save_profile_account(
      '恢复昵称', null, false, 'Europe/London', null
    );
    raise exception 'missing_revision_was_accepted';
  exception
    when sqlstate '22023' then null;
  end;
  if public.read_profile_account() ->> 'timeZoneId' <> 'Asia/Tokyo' then
    raise exception 'rejected_revisionless_save_changed_the_zone';
  end if;

  -- An invalid IANA identifier is rejected by save as well.
  begin
    perform public.save_profile_account(
      '恢复昵称', null, false, 'not/a-zone', 3
    );
    raise exception 'invalid_iana_was_accepted_by_save';
  exception
    when sqlstate '22023' then null;
  end;
end
$time_zone_save_ordering$;

-- C13: the account-level personal signature shares the profile row, is stored
-- normalized, and an over-long value is rejected with 22001. A save that omits
-- the parameter must leave the stored signature untouched.
do $personal_signature$
declare
  stored jsonb;
begin
  -- Setting a signature on an account whose nickname is already set.
  stored := public.save_profile_account(
    '恢复昵称', null, false, null, null, '  每天读十页  '
  );
  if stored ->> 'personalSignature' <> '每天读十页' then
    raise exception 'signature_was_not_stored_normalized: %',
      stored ->> 'personalSignature';
  end if;
  if stored ->> 'displayName' <> '恢复昵称' then
    raise exception 'signature_save_dropped_the_nickname';
  end if;

  -- A nickname-only save (no signature argument) keeps the stored signature.
  stored := public.save_profile_account('改名后的昵称', null, false);
  if stored ->> 'personalSignature' <> '每天读十页' then
    raise exception 'nickname_save_dropped_the_signature';
  end if;

  -- Interior whitespace and newlines collapse to single spaces.
  stored := public.save_profile_account(
    '改名后的昵称', null, false, null, null, E'第一行\n第二行   第三段'
  );
  if stored ->> 'personalSignature' <> '第一行 第二行 第三段' then
    raise exception 'signature_was_not_collapsed: %',
      stored ->> 'personalSignature';
  end if;

  -- An all-whitespace signature is stored as the empty string, which is the
  -- ordinary "no signature" value, not null and not a rejection.
  stored := public.save_profile_account(
    '改名后的昵称', null, false, null, null, '    '
  );
  if stored ->> 'personalSignature' <> '' then
    raise exception 'blank_signature_did_not_clear';
  end if;

  -- Over-long input is rejected with 22001 and the stored value survives.
  begin
    perform public.save_profile_account(
      '改名后的昵称', null, false, null, null, repeat('长', 241)
    );
    raise exception 'overlong_signature_was_accepted';
  exception
    when sqlstate '22001' then null;
  end;
  if public.read_profile_account() ->> 'personalSignature' <> '' then
    raise exception 'rejected_overlong_signature_changed_the_value';
  end if;

  -- Exactly 240 characters is accepted.
  stored := public.save_profile_account(
    '改名后的昵称', null, false, null, null, repeat('长', 240)
  );
  if char_length(stored ->> 'personalSignature') <> 240 then
    raise exception 'boundary_signature_was_truncated';
  end if;

  -- The column constraint refuses a value written outside the RPC path.
  begin
    update public.profile_accounts
    set personal_signature = repeat('超', 241)
    where user_id = current_setting('profile_test.owner_id')::uuid;
    raise exception 'check_constraint_allowed_an_overlong_value';
  exception
    when sqlstate '23514' then null;
  end;
end
$personal_signature$;

-- A signature may also be set on an account whose nickname is still unset: the
-- blank-name allowance covers the signature parameter the same way it covers
-- the time zone. This block owns its own account because it needs an empty
-- display name.
do $personal_signature_only$
declare
  stored jsonb;
begin
  update public.profile_accounts
  set display_name = ''
  where user_id = current_setting('profile_test.owner_id')::uuid;
  stored := public.save_profile_account(
    '', null, false, null, null, '只设置签名'
  );
  if stored ->> 'personalSignature' <> '只设置签名'
    or stored ->> 'displayName' <> '' then
    raise exception 'signature_only_save_was_rejected';
  end if;
  -- A blank name with neither a zone nor a signature is still rejected, so the
  -- allowance did not widen into "any blank save is fine".
  begin
    perform public.save_profile_account('', null, false);
    raise exception 'blank_name_without_zone_or_signature_was_accepted';
  exception
    when sqlstate '22023' then null;
  end;
  -- Restore the named account for the remaining probes.
  stored := public.save_profile_account('恢复昵称', null, false);
  if stored ->> 'displayName' <> '恢复昵称' then
    raise exception 'signature_only_block_left_the_account_blank';
  end if;
end
$personal_signature_only$;

do $time_zone_validation$
begin
  begin
    perform public.initialize_profile_time_zone('');
    raise exception 'empty_time_zone_was_accepted';
  exception
    when sqlstate '22023' then null;
  end;
  begin
    perform public.initialize_profile_time_zone(null);
    raise exception 'null_time_zone_was_accepted';
  exception
    when sqlstate '22023' then null;
  end;
end
$time_zone_validation$;

reset role;
delete from public.profile_accounts
where user_id = current_setting('profile_test.owner_id')::uuid;

-- Lifecycle removal is delegated to the Auth identity: the profile row and its
-- avatar binary must cascade when that identity is deleted. This checks the
-- wiring only; no probe identity or runtime test identity is deleted here.
do $identity_cascade$
begin
  if not exists (
    select 1
    from pg_constraint as constraint_row
    join pg_class as table_row on table_row.oid = constraint_row.conrelid
    join pg_namespace as schema_row on schema_row.oid = table_row.relnamespace
    where schema_row.nspname = 'public'
      and table_row.relname = 'profile_accounts'
      and constraint_row.contype = 'f'
      and constraint_row.confdeltype = 'c'
  ) then
    raise exception 'profile_accounts_does_not_cascade_from_auth_identity';
  end if;
end
$identity_cascade$;

rollback;
