-- 269: presence detection for the study timer (phase 2).
--
-- Detection runs only in the student's browser (camera, on-device model); no
-- image or video ever leaves the device. When nobody is at the desk for the
-- away threshold, the client calls study_timer_presence_pause with how long
-- the desk has been empty, so those seconds are not counted as study. When the
-- student comes back the client resumes with the normal study_timer_resume,
-- but only for a pause that presence made (paused_by = 'presence').
-- Existing auto-stop rules still apply (a pause over 20 minutes closes the
-- session at its pause start).

alter table private.study_sessions
  add column paused_by text,
  add column resumed_at timestamptz,
  add column presence_pauses smallint not null default 0,
  add column presence_away_seconds integer not null default 0;
update private.study_sessions set paused_by = 'student' where paused_at is not null;
alter table private.study_sessions
  add constraint study_sessions_paused_by_check check ((paused_at is null and paused_by is null) or (paused_at is not null and paused_by in ('student','presence'))),
  add constraint study_sessions_presence_check check (presence_pauses >= 0 and presence_away_seconds >= 0);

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
    'paused_by', s.paused_by, 'presence_pauses', s.presence_pauses, 'presence_away_seconds', s.presence_away_seconds,
    'studied_seconds', private.study_session_seconds(s, now()), 'server_now', now());
$$;

-- A stale pause closes the session; clear paused_by with paused_at.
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
      update private.study_sessions
      set ended_at = s.paused_at, paused_at = null, paused_by = null, end_reason = 'auto_pause'
      where id = s.id;
    end if;
    return;
  end if;
  cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);
  if now() > cap then
    update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
  end if;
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
  update private.study_sessions set paused_at = now(), paused_by = 'student'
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
  set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (now() - paused_at)))::integer),
      presence_away_seconds = presence_away_seconds + case when paused_by = 'presence' then greatest(0, floor(extract(epoch from (now() - paused_at)))::integer) else 0 end,
      paused_at = null, paused_by = null, resumed_at = now()
  where id = target_session_id and student_id = me and ended_at is null and paused_at is not null
  returning * into s;
  if s.id is null then raise exception 'Timer is not paused' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

-- Pause because the desk is empty. away_seconds (0..300) back-dates the pause,
-- never before the session start or the last resume, so nothing is counted twice.
create or replace function public.study_timer_presence_pause(target_session_id uuid, away_seconds integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare me uuid := private.require_active_student(); s private.study_sessions%rowtype;
begin
  if away_seconds is null or away_seconds < 0 or away_seconds > 300 then
    raise exception 'away_seconds must be between 0 and 300' using errcode = '22023';
  end if;
  perform private.study_timer_close_stale(me);
  update private.study_sessions
  set paused_at = greatest(started_at, coalesce(resumed_at, started_at), now() - make_interval(secs => away_seconds)),
      paused_by = 'presence', presence_pauses = least(presence_pauses + 1, 32767)
  where id = target_session_id and student_id = me and ended_at is null and paused_at is null
  returning * into s;
  if s.id is null then raise exception 'Timer is not running' using errcode = '55006'; end if;
  return private.study_session_json(s);
end; $$;

revoke all on function public.study_timer_presence_pause(uuid, integer) from public, anon;
grant execute on function public.study_timer_presence_pause(uuid, integer) to authenticated;
revoke all on function private.study_session_json(private.study_sessions) from public, anon, authenticated;
revoke all on function private.study_timer_close_stale(uuid) from public, anon, authenticated;
