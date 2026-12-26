-- Rollback 288. Keeps private.student_wake_times and its rows (never delete data).
drop function if exists public.counselor_student_wake_times(uuid);
drop function if exists public.student_set_wake_time(integer);
drop function if exists public.student_wake_time_state();
