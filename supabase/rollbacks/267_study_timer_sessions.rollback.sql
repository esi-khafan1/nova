-- Rollback for 267_study_timer_sessions.sql.
-- Removes the timer RPCs so the app can no longer write sessions. The table
-- private.study_sessions and its rows are KEPT (no data is dropped); remove it by
-- hand only if the owner explicitly decides so.

drop function if exists public.study_timer_item_totals(uuid);
drop function if exists public.study_timer_stop(uuid);
drop function if exists public.study_timer_resume(uuid);
drop function if exists public.study_timer_pause(uuid);
drop function if exists public.study_timer_start(uuid, text, integer);
drop function if exists public.study_timer_today();
drop function if exists private.study_timer_close_stale(uuid);
drop function if exists private.require_active_student();
drop function if exists private.study_session_json(private.study_sessions);
drop function if exists private.study_session_seconds(private.study_sessions, timestamptz);
