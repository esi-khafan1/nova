-- Rollback 270: restore the 267 version of study_timer_stop.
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
