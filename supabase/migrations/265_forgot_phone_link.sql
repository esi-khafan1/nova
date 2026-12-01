-- Forgot-password by phone for accounts whose mobile lives only in public.profiles.
--
-- Email/Google signups keep their mobile in public.profiles.phone while
-- auth.users.phone is null, so GoTrue's phone OTP never reaches them. Before the
-- /api/auth/phone "forgot" step sends the OTP, it calls the public RPC below.
-- When exactly one profile carries that number, the matching auth user gets the
-- number attached UNCONFIRMED (phone_confirmed_at stays null). GoTrue then sends
-- the SMS (phone confirmation OTP), verifyOtp type 'sms' sets phone_confirmed_at,
-- and from then on signInWithPassword({phone,password}) works.
--
-- Guarantees:
--  * takes only the phone, returns void (no account info, no oracle);
--  * does nothing when 0 or >1 profiles match, when any auth user already holds
--    the number, or when the matched auth user already has a phone;
--  * only email-confirmed accounts (GoTrue's Signup path would otherwise rewrite
--    identities/metadata of a fully unconfirmed user), never blocked / banned /
--    deleted / SSO / anonymous users, never during a super-admin login operation;
--  * writes auth.users.phone of that single row and nothing else. No deletes.

create or replace function private.attach_profile_phone_for_recovery(target_phone text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
 local_phone text;
 matches uuid[];
 matched uuid;
begin
 -- Only the canonical GoTrue form produced by lib/phone-auth normalizeMobile.
 if target_phone is null or target_phone !~ '^989[0-9]{9}$' then return; end if;
 local_phone := '0' || pg_catalog.substr(target_phone, 3);

 -- Serialize concurrent calls for the same number.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('nova.forgot_phone_link:' || target_phone, 0));

 -- Number already belongs to an auth user (confirmed or not): keep GoTrue's behaviour.
 if exists(select 1 from auth.users u where u.phone = target_phone) then return; end if;

 -- registration_search_phone handles 09…, +989…, 989…, 00989…, spaces and Persian/Arabic digits.
 select pg_catalog.array_agg(m.id) into matches
 from (select p.id from public.profiles p
       where nullif(pg_catalog.btrim(p.phone), '') is not null
         and private.registration_search_phone(p.phone) = local_phone
       limit 2) m;
 if coalesce(pg_catalog.array_length(matches, 1), 0) <> 1 then return; end if;
 matched := matches[1];

 if exists(select 1 from private.student_account_blocks b where b.student_id = matched) then return; end if;
 -- Same condition private.guard_student_login_phone_change would raise on; also skip
 -- while a super-admin login operation for this number is running.
 if exists(select 1 from private.student_login_challenges c
           where (c.target_id = matched or c.phone = target_phone)
             and c.state in ('running', 'unknown') and c.expires_at > pg_catalog.now()) then return; end if;

 begin
  update auth.users u
     set phone = target_phone
   where u.id = matched
     and u.phone is null
     and u.phone_confirmed_at is null
     and coalesce(u.phone_change, '') = ''
     and u.email_confirmed_at is not null
     and u.deleted_at is null
     and u.is_sso_user = false
     and u.is_anonymous = false
     and (u.banned_until is null or u.banned_until <= pg_catalog.now())
     and u.aud = 'authenticated'
     and u.instance_id = '00000000-0000-0000-0000-000000000000'::uuid;
 exception when unique_violation then
  return; -- the number was taken concurrently (e.g. a phone signup); keep that account's behaviour
 end;
end;
$$;

create or replace function public.prepare_phone_recovery(target_phone text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
 perform private.attach_profile_phone_for_recovery(target_phone);
end;
$$;

comment on function public.prepare_phone_recovery(text) is
 'Pre-login forgot-password step: attaches a profile-only mobile (unconfirmed) to its single email-confirmed auth user so GoTrue can send the SMS. Returns nothing.';

revoke all on function private.attach_profile_phone_for_recovery(text) from public, anon, authenticated, service_role;
revoke all on function public.prepare_phone_recovery(text) from public, anon, authenticated, service_role;
grant execute on function public.prepare_phone_recovery(text) to anon, authenticated;

notify pgrst, 'reload schema';
