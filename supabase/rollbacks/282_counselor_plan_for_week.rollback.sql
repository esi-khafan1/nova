-- Rollback 282 (deploy the previous lib/planner-fresh-state.ts first, or the editor cannot open drafts).
drop function if exists public.counselor_plan_for_week(uuid, date);
notify pgrst, 'reload schema';
