-- 294 (owner 2026-12-31): the free study timer, focus mode and daily wake time work
-- for every real student, not only active ones. A new (incomplete/pending) student
-- sees the panel like a freshly activated account; a disabled student keeps the timer
-- as a reason to come back (plans, exams and reports stay hidden as before).
-- Made-up trial students of new counselors (private.trial_students) stay excluded.
-- Used only by the 9 timer / wake-time RPCs (study_timer_*, student_set_wake_time,
-- student_wake_time_state). Timing a plan box still requires the student's own
-- published box (checked in study_timer_start). Rollback: 294_free_study_timer_all_students.rollback.sql
create or replace function private.require_active_student()
 returns uuid
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare me uuid := (select auth.uid());
begin
  if me is null or (select private.current_user_role()) is distinct from 'student'::public.app_role
     or not exists (select 1 from public.profiles p where p.id = me)
     or exists (select 1 from private.trial_students t where t.student_id = me) then
    raise exception 'Only students can use the study timer' using errcode = '42501';
  end if;
  return me;
end; $function$;
