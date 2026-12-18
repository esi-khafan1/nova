-- Rollback for 272: removes the offline sync entry point. Sessions it created
-- stay (they are ordinary study_sessions rows; never delete production data).
drop function if exists public.study_timer_sync(jsonb);
drop function if exists private.study_timer_clamp(private.study_sessions, timestamptz);
