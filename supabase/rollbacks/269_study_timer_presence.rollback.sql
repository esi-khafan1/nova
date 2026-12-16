-- Rollback 269: restores the 267 timer functions and removes the presence RPC.
-- Keeps the new columns and their data (no production data is deleted).
drop function if exists public.study_timer_presence_pause(uuid, integer);
alter table private.study_sessions drop constraint if exists study_sessions_paused_by_check;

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

