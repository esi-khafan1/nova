-- Study timer (حالت تمرکز) for the student's daily plan.
--
-- A student starts a timer for one part of today's published plan box, or a
-- free timer on a day without a box. Each start/pause/resume/stop is recorded
-- in private.study_sessions. The timer never ticks a box by itself: the UI
-- suggests the total minutes and the student confirms through the existing
-- set_weekly_plan_item_progress_with_duration RPC.
--
-- Rules (agreed with the owner, 2026-12-16):
--  * one active timer per student (unique partial index), shared by devices;
--  * a running timer closes itself 30 minutes after its planned length
--    ('auto_overtime'); a pause longer than 20 minutes closes it at the pause
--    ('auto_pause'). Closing happens lazily on the next read/start;
--  * a session belongs to the Tehran day it started on;
--  * plan boxes only for today, own published plan, active registration;
--  * read access: the student, the currently assigned counselor, admins.
-- No deletes anywhere. item_id is kept as SET NULL with a label snapshot so a
-- republished plan never removes timer history.

create table private.study_sessions (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete restrict,
  item_id uuid references public.weekly_plan_items(id) on delete set null,
  label text not null,
  study_day date not null,
  planned_minutes smallint not null,
  started_at timestamptz not null default now(),
  paused_at timestamptz,
  paused_seconds integer not null default 0,
  ended_at timestamptz,
  end_reason text,
  created_at timestamptz not null default now(),
  constraint study_sessions_label_check check (char_length(label) between 1 and 160 and label = btrim(label) and label !~ '[[:cntrl:]]'),
  constraint study_sessions_planned_check check (planned_minutes between 5 and 720),
  constraint study_sessions_paused_seconds_check check (paused_seconds >= 0),
  constraint study_sessions_end_check check (ended_at is null or ended_at >= started_at),
  constraint study_sessions_pause_check check (paused_at is null or (ended_at is null and paused_at >= started_at)),
  constraint study_sessions_reason_check check ((ended_at is null and end_reason is null) or (ended_at is not null and end_reason in ('student','auto_overtime','auto_pause')))
);
alter table private.study_sessions enable row level security;
revoke all on table private.study_sessions from public, anon, authenticated;

create unique index study_sessions_one_active_idx on private.study_sessions (student_id) where ended_at is null;
create index study_sessions_student_day_idx on private.study_sessions (student_id, study_day desc);
create index study_sessions_item_idx on private.study_sessions (item_id) where item_id is not null;

-- Seconds actually studied (pauses excluded), at a given moment.
create or replace function private.study_session_seconds(s private.study_sessions, at_time timestamptz)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(0, floor(extract(epoch from (coalesce(s.ended_at, coalesce(s.paused_at, at_time)) - s.started_at)))::integer - s.paused_seconds);
$$;

-- Lazily closes the caller's stale active session (see rules above).
create or replace function private.study_timer_close_stale(target_student_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare s private.study_sessions%rowtype; cap timestamptz;
begin
  select * into s from private.study_sessions where student_id = target_student_id and ended_at is null for update;
  if s.id is null then return; end if;
  if s.paused_at is not null then
    if now() - s.paused_at > interval '20 minutes' then
      update private.study_sessions set ended_at = s.paused_at, paused_at = null, end_reason = 'auto_pause' where id = s.id;
    end if;
    return;
  end if;
  cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);
  if now() > cap then
    update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
  end if;
end; $$;

create or replace function private.study_session_json(s private.study_sessions)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'id', s.id, 'item_id', s.item_id, 'label', s.label, 'study_day', s.study_day,
    'planned_minutes', s.planned_minutes, 'started_at', s.started_at, 'paused_at', s.paused_at,
    'paused_seconds', s.paused_seconds, 'ended_at', s.ended_at, 'end_reason', s.end_reason,
    'studied_seconds', private.study_session_seconds(s, now()), 'server_now', now());
$$;

create or replace function private.require_active_student()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare me uuid := (select auth.uid());
begin
  if me is null or (select private.current_user_role()) is distinct from 'student'::public.app_role
     or not exists (select 1 from public.profiles p where p.id = me and p.registration_status = 'active') then
    raise exception 'Only active students can use the study timer' using errcode = '42501';
  end if;
  return me;
end; $$;

-- Today's sessions of the caller (closes a stale one first).
create or replace function public.study_timer_today()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); today date := timezone('Asia/Tehran', now())::date;
begin
  perform private.study_timer_close_stale(me);
  return jsonb_build_object(
    'today', today, 'server_now', now(),
    'sessions', coalesce((select jsonb_agg(private.study_session_json(s) order by s.started_at)
      from private.study_sessions s where s.student_id = me and (s.study_day = today or s.ended_at is null)), '[]'::jsonb));
end; $$;

create or replace function public.study_timer_start(target_item_id uuid, target_label text, target_planned_minutes integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.require_active_student();
  today date := timezone('Asia/Tehran', now())::date;
  clean_label text := btrim(coalesce(target_label, ''));
  item_subject text;
  created private.study_sessions%rowtype;
begin
  if target_planned_minutes is null or target_planned_minutes not between 5 and 720 then
    raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));
  if target_item_id is not null then
    select item.subject into item_subject
    from public.weekly_plan_items item
    join public.weekly_plans plan on plan.id = item.plan_id
    where item.id = target_item_id and plan.student_id = me and plan.status = 'published'
      and plan.week_start + item.day_of_week = today;
    if item_subject is null then
      raise exception 'Only own published boxes of today can be timed' using errcode = '42501';
    end if;
    if clean_label = '' then clean_label := item_subject; end if;
  end if;
  if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
    raise exception 'Invalid timer label' using errcode = '22023';
  end if;
  perform private.study_timer_close_stale(me);
  if exists (select 1 from private.study_sessions where student_id = me and ended_at is null) then
    raise exception 'Another timer is already running' using errcode = '55006';
  end if;
  insert into private.study_sessions (student_id, item_id, label, study_day, planned_minutes)
  values (me, target_item_id, clean_label, today, target_planned_minutes::smallint)
  returning * into created;
  return private.study_session_json(created);
end; $$;

create or replace function public.study_timer_pause(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions set paused_at = now()
  where id = target_session_id and student_id = me and ended_at is null and paused_at is null
  returning * into s;
  if s.id is null then raise exception 'Timer is not running' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

create or replace function public.study_timer_resume(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (now() - paused_at)))::integer), paused_at = null
  where id = target_session_id and student_id = me and ended_at is null and paused_at is not null
  returning * into s;
  if s.id is null then raise exception 'Timer is not paused' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

create or replace function public.study_timer_stop(target_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set ended_at = coalesce(paused_at, now()), paused_at = null, end_reason = 'student'
  where id = target_session_id and student_id = me and ended_at is null
  returning * into s;
  if s.id is null then
    -- Already closed (for example automatically): return it unchanged.
    select * into s from private.study_sessions where id = target_session_id and student_id = me;
    if s.id is null then raise exception 'Timer not found' using errcode = '42501'; end if;
  end if;
  return private.study_session_json(s);
end; $$;

-- Timer minutes per plan box, for the student and the counselor report.
create or replace function public.study_timer_item_totals(target_student_id uuid)
returns table(item_id uuid, timer_seconds integer, sessions integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (
    ((select auth.uid()) = target_student_id and (select private.current_user_role()) = 'student'::public.app_role)
    or private.counselor_currently_assigned(target_student_id)
    or (select private.current_user_role()) = 'admin'::public.app_role
  ) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select s.item_id, sum(private.study_session_seconds(s, now()))::integer, count(*)::integer
    from private.study_sessions s
    where s.student_id = target_student_id and s.item_id is not null
    group by s.item_id;
end; $$;

revoke all on function private.study_session_seconds(private.study_sessions, timestamptz) from public, anon, authenticated;
revoke all on function private.study_timer_close_stale(uuid) from public, anon, authenticated;
revoke all on function private.study_session_json(private.study_sessions) from public, anon, authenticated;
revoke all on function private.require_active_student() from public, anon, authenticated;
revoke all on function public.study_timer_today() from public, anon;
revoke all on function public.study_timer_start(uuid, text, integer) from public, anon;
revoke all on function public.study_timer_pause(uuid) from public, anon;
revoke all on function public.study_timer_resume(uuid) from public, anon;
revoke all on function public.study_timer_stop(uuid) from public, anon;
revoke all on function public.study_timer_item_totals(uuid) from public, anon;
grant execute on function public.study_timer_today() to authenticated;
grant execute on function public.study_timer_start(uuid, text, integer) to authenticated;
grant execute on function public.study_timer_pause(uuid) to authenticated;
grant execute on function public.study_timer_resume(uuid) to authenticated;
grant execute on function public.study_timer_stop(uuid) to authenticated;
grant execute on function public.study_timer_item_totals(uuid) to authenticated;
